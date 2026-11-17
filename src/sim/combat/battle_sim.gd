class_name BattleSim
extends RefCounted
## A battle as a pure simulation in fixed steps (ADR 0010).
##
## The battle view runs the steps in real time and auto-resolve runs the very same steps
## without a picture, so there is one combat calculation, not two (CLAUDE.md rule 5).
## Everything is whole numbers and all chance comes from the GameRng handed in, so the same
## orders at the same steps always give the same battle.
##
## Each step, every living squad in id order either moves (towards its move order, or
## towards an attack target it cannot fire at yet) or stands. A standing squad first sets
## up, then fires whenever its weapon is ready: at its attack target if it can, otherwise
## at the closest enemy it can reach.

const ATTACKER: int = 0
const DEFENDER: int = 1
const NO_WINNER: int = -1

var rules: BattleRules
var arena: BattleArena
var squads: Array[BattleSquad] = []
var shells: Array[BattleShell] = []
## What was fired and what landed in the last step, for the view. Cleared every step.
var shots: Array[BattleShot] = []
var steps_done: int = 0
var _rng: GameRng
var _next_squad_id: int = 1
var _attacker_retreated: bool = false


static func create(battle_rules: BattleRules, battle_arena: BattleArena, rng: GameRng) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.rules = battle_rules
	sim.arena = battle_arena
	sim._rng = rng
	return sim


func add_squad(side: int, type: UnitType, hit_points: int, position: Vector2i) -> BattleSquad:
	var squad: BattleSquad = BattleSquad.new()
	squad.id = _next_squad_id
	_next_squad_id += 1
	squad.side = side
	squad.type = type
	squad.hit_points = hit_points
	squad.position = arena.clamp_point(position)
	# Squads start the battle deployed; only moving costs the setup time again.
	squads.append(squad)
	return squad


func find_squad(squad_id: int) -> BattleSquad:
	for squad: BattleSquad in squads:
		if squad.id == squad_id:
			return squad
	return null


## Orders a squad to go to a point. Replaces any earlier order.
func order_move(squad_id: int, point: Vector2i) -> void:
	var squad: BattleSquad = find_squad(squad_id)
	if squad == null or not squad.is_alive() or is_over():
		return
	squad.has_move_order = true
	squad.move_target = arena.clamp_point(point)
	squad.attack_target_id = BattleSquad.NO_TARGET


## Orders a squad to attack an enemy squad: it closes in until it can fire and keeps at it.
## Replaces any earlier order.
func order_attack(squad_id: int, target_id: int) -> void:
	var squad: BattleSquad = find_squad(squad_id)
	var target: BattleSquad = find_squad(target_id)
	if squad == null or target == null or not squad.is_alive() or target.side == squad.side or is_over():
		return
	squad.has_move_order = false
	squad.attack_target_id = target_id


## The attacker breaks off (ADR 0009). Its surviving squads pay the retreat loss.
func retreat_attacker() -> void:
	if is_over():
		return
	_attacker_retreated = true
	for squad: BattleSquad in squads:
		if squad.side == ATTACKER and squad.is_alive():
			@warning_ignore("integer_division")
			var loss: int = squad.hit_points * rules.retreat_loss_percent / 100
			squad.hit_points = maxi(squad.hit_points - loss, 1)


func is_over() -> bool:
	return winner() != NO_WINNER


## The winning side, or NO_WINNER while both sides still fight.
func winner() -> int:
	if _attacker_retreated or not _has_living(ATTACKER):
		return DEFENDER
	if not _has_living(DEFENDER):
		return ATTACKER
	return NO_WINNER


func outcome() -> BattleOutcome:
	var result: BattleOutcome = BattleOutcome.new()
	result.winner_side = winner()
	result.attacker_retreated = _attacker_retreated
	result.steps = steps_done
	for squad: BattleSquad in squads:
		result.hit_points[squad.id] = maxi(squad.hit_points, 0)
	return result


## Advances the battle by one step. Does nothing once it is over.
func step() -> void:
	if is_over():
		return
	steps_done += 1
	shots.clear()
	for squad: BattleSquad in squads:
		if squad.is_alive():
			_act(squad)
	_fly_shells()


## Effective range of a squad where it stands (hills let it fire farther).
func range_of(squad: BattleSquad) -> int:
	if arena.is_on_hill(squad.position):
		@warning_ignore("integer_division")
		return squad.type.range_max * rules.hill_range_percent / 100
	return squad.type.range_max


## True if `shooter` could fire at `target` from where both stand now.
func can_fire_at(shooter: BattleSquad, target: BattleSquad) -> bool:
	if not target.is_alive() or target.side == shooter.side:
		return false
	var gap_squared: int = BattleMath.distance_squared(shooter.position, target.position)
	var reach: int = range_of(shooter)
	if gap_squared > reach * reach or gap_squared < shooter.type.range_min * shooter.type.range_min:
		return false
	# Artillery fires in an arc over whatever stands in between.
	return shooter.type.blast_radius > 0 or arena.has_line_of_sight(shooter.position, target.position)


## Chance in percent that one figure of `type` hits a squad standing at `target_position`
## from `distance` away, with `reach` as the shooter's range.
func hit_chance(type: UnitType, target_position: Vector2i, distance: int, reach: int) -> int:
	var chance: int = type.accuracy_percent
	if arena.is_in_forest(target_position):
		@warning_ignore("integer_division")
		chance = chance * rules.forest_accuracy_percent / 100
	if distance * 100 > reach * rules.long_range_start_percent:
		@warning_ignore("integer_division")
		chance = chance * rules.long_range_accuracy_percent / 100
	return chance


func _act(squad: BattleSquad) -> void:
	squad.moved_last_step = false
	squad.cooldown = maxi(squad.cooldown - 1, 0)
	var destination: Vector2i = _destination(squad)
	if destination != squad.position:
		_move(squad, destination)
		return
	if squad.setup_left > 0:
		squad.setup_left -= 1
		return
	if squad.cooldown > 0:
		return
	var target: BattleSquad = _pick_target(squad)
	if target != null:
		_fire(squad, target)


## Where the squad wants to be this step: its move target, or closer to an attack target it
## cannot fire at; its own position if it has nowhere to go.
func _destination(squad: BattleSquad) -> Vector2i:
	if squad.has_move_order:
		if squad.position == squad.move_target:
			squad.has_move_order = false
		return squad.move_target
	var target: BattleSquad = find_squad(squad.attack_target_id)
	if target == null or not target.is_alive():
		squad.attack_target_id = BattleSquad.NO_TARGET
		return squad.position
	if can_fire_at(squad, target):
		return squad.position
	# Too close for this weapon: closing in further would not help, so hold.
	var gap_squared: int = BattleMath.distance_squared(squad.position, target.position)
	if gap_squared < squad.type.range_min * squad.type.range_min:
		return squad.position
	return target.position


func _move(squad: BattleSquad, destination: Vector2i) -> void:
	var speed: int = squad.type.battle_speed
	if arena.is_in_river(squad.position):
		@warning_ignore("integer_division")
		speed = maxi(speed * rules.river_speed_percent / 100, 1)
	squad.position = arena.clamp_point(BattleMath.move_towards(squad.position, destination, speed))
	squad.moved_last_step = true
	# Moving undoes the setup: the squad has to deploy again before it fires.
	squad.setup_left = squad.type.setup_time


## The attack target if the squad can fire at it, otherwise the closest enemy it can fire
## at (lowest id on a tie), or null.
func _pick_target(squad: BattleSquad) -> BattleSquad:
	var ordered: BattleSquad = find_squad(squad.attack_target_id)
	if ordered != null and can_fire_at(squad, ordered):
		return ordered
	var best: BattleSquad = null
	var best_gap: int = 0
	for other: BattleSquad in squads:
		if not can_fire_at(squad, other):
			continue
		var gap: int = BattleMath.distance_squared(squad.position, other.position)
		if best == null or gap < best_gap:
			best = other
			best_gap = gap
	return best


func _fire(squad: BattleSquad, target: BattleSquad) -> void:
	squad.cooldown = squad.type.fire_interval
	_note_shot(squad.id, squad.position, target.position, 0)
	if squad.type.blast_radius > 0:
		var shell: BattleShell = BattleShell.new()
		shell.side = squad.side
		shell.type = squad.type
		shell.figures = squad.figures_alive()
		shell.impact_point = target.position
		shell.steps_left = rules.shell_flight_steps
		shells.append(shell)
		return
	var distance: int = BattleMath.distance(squad.position, target.position)
	_salvo(squad.type, squad.figures_alive(), target, hit_chance(squad.type, target.position, distance, range_of(squad)))


## Every figure rolls once; each hit does the weapon's damage against this kind of target.
func _salvo(type: UnitType, figures: int, target: BattleSquad, chance: int) -> void:
	@warning_ignore("integer_division")
	var damage: int = maxi(type.damage * type.effectiveness_against(target.type.target_class) / 100, 1)
	for _figure: int in figures:
		if _rng.chance(chance, 100):
			target.hit_points -= damage
	target.hit_points = maxi(target.hit_points, 0)


func _fly_shells() -> void:
	var flying: Array[BattleShell] = []
	for shell: BattleShell in shells:
		shell.steps_left -= 1
		if shell.steps_left > 0:
			flying.append(shell)
		else:
			_explode(shell)
	shells = flying


## The shell hits every enemy squad within its blast radius.
func _explode(shell: BattleShell) -> void:
	var radius: int = shell.type.blast_radius
	_note_shot(BattleSquad.NO_TARGET, shell.impact_point, shell.impact_point, radius)
	for squad: BattleSquad in squads:
		if squad.side == shell.side or not squad.is_alive():
			continue
		if BattleMath.distance_squared(squad.position, shell.impact_point) <= radius * radius:
			# No long-range penalty: the gunners aimed at the point, not at the squad.
			_salvo(shell.type, shell.figures, squad, hit_chance(shell.type, squad.position, 0, 1))


func _note_shot(shooter_id: int, from: Vector2i, to: Vector2i, blast_radius: int) -> void:
	var shot: BattleShot = BattleShot.new()
	shot.shooter_id = shooter_id
	shot.from = from
	shot.to = to
	shot.blast_radius = blast_radius
	shots.append(shot)


func _has_living(side: int) -> bool:
	for squad: BattleSquad in squads:
		if squad.side == side and squad.is_alive():
			return true
	return false
