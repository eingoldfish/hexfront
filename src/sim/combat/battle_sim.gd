class_name BattleSim
extends RefCounted
## The played battle as a pure simulation (ADR 0015): fixed steps, integers only, no scene.
##
## Every figure is simulated on its own. In each step the figures whose turn it is decide
## what they want (their unit type's behaviour, ADR 0017), then all move, then all use their
## abilities (ADR 0016). The simulation itself knows no troop by name and no ability by
## kind: it only runs what the building blocks in the data ask for.
##
## Guns of nearby armies on the world map support the battle from beyond the site
## (BattleSupport, ADR 0028 H).
##
## The view runs step() at the battle's speed and draws `figures` and `effects`; orders
## come in through give_order(). When the battle is over, result_command() gives the
## BattleResolvedCommand for the world map (ADR 0002). Same seed and same orders at the
## same steps give the same battle.

var site: BattleSite
var rules: BattleRules
var figures: Array[BattleFigure] = []
var step_count: int = 0
## One of the BattleOutcome ids once the battle is over, empty before.
var outcome: StringName = &""
## What happened in the last step, for the view.
var effects: Array[BattleEffect] = []
## Guns beyond the site that can fire into the battle once each.
var supports: Array[BattleSupport] = []

var _rng: GameRng
var _navigator: BattleNavigator
var _impacts: Array[BattleImpact] = []
## Effects of support called between two steps, shown with the next one.
var _called_effects: Array[BattleEffect] = []
## Figures per troop at the start, to report survivors per troop: [side][unit_index].
var _unit_counts: Array[int] = [0, 0]


## The battle for the state's pending battle. `held_owner_id` is the human player whose
## figures hold their place until told otherwise (ADR 0017); -1 if nobody's do.
static func from_state(state: GameState, held_owner_id: int = -1) -> BattleSim:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	var battle_site: BattleSite = BattleSiteGenerator.for_tile(state, battle.hex)
	var sim: BattleSim = BattleSim.new(battle_site, state.rules.battle, battle.rng(state))
	# The attacker starts at the side of the site that faces the tile they came from.
	var from_side: int = HexMath.direction_to(battle.hex, battle.origin_hex)
	sim.deploy(BattleFigure.ATTACKER, attacker, state.rules.units, battle_site.attacker_centers[from_side], attacker.owner_id == held_owner_id)
	sim.deploy(BattleFigure.DEFENDER, defender, state.rules.units, battle_site.defender_center, defender.owner_id == held_owner_id)
	var support_ids: Array = [battle.attacker_support, battle.defender_support]
	for side: int in support_ids.size():
		for army_id: int in support_ids[side]:
			var guns: Army = state.find_army(army_id)
			var support: BattleSupport = BattleSupport.of_army(guns, state.rules.units, side) if guns != null else null
			if support == null:
				continue
			support.from_point = battle_site.attacker_centers[_side_toward(battle.hex, guns.hex)]
			support.fires_by_itself = guns.owner_id != held_owner_id
			sim.supports.append(support)
	return sim


## The side of the site that faces `to` best when seen from `from`, as a direction index.
static func _side_toward(from: Vector2i, to: Vector2i) -> int:
	var best: int = 0
	for direction: int in HexMath.DIRECTIONS.size():
		if HexMath.distance(from + HexMath.DIRECTIONS[direction], to) < HexMath.distance(from + HexMath.DIRECTIONS[best], to):
			best = direction
	return best


func _init(battle_site: BattleSite, battle_rules: BattleRules, rng: GameRng) -> void:
	site = battle_site
	rules = battle_rules
	_rng = rng
	_navigator = BattleNavigator.new(battle_site)


## Puts an army's figures on the site around `center`, troop by troop. With `hold` they get
## the order to stay where they are.
func deploy(side: int, army: Army, units: UnitCatalog, center: Vector2i, hold: bool = false) -> void:
	_unit_counts[side] = army.units.size()
	var spacing: int = rules.formation_gap_cm
	var total: int = 0
	for unit: Unit in army.units:
		spacing = maxi(spacing, 2 * units.find(unit.type_id).battle.radius + rules.formation_gap_cm)
		total += unit.figures
	var places: Array[Vector2i] = BattleDeployment.places(site, center, spacing, total)
	var next_place: int = 0
	for unit_index: int in army.units.size():
		var unit: Unit = army.units[unit_index]
		var unit_type: UnitType = units.find(unit.type_id)
		for _figure: int in unit.figures:
			if next_place >= places.size():
				push_error("BattleSim: no room to place all figures of an army")
				return
			var figure: BattleFigure = BattleFigure.new()
			figure.id = figures.size()
			figure.side = side
			figure.unit_index = unit_index
			figure.unit_type = unit_type
			figure.profile = unit_type.battle
			figure.position = places[next_place]
			figure.hit_points = unit_type.battle.hit_points_per_figure
			figure.cooldowns.resize(unit_type.battle.abilities.size())
			figure.cooldowns.fill(0)
			# Figures take turns deciding, so the work is spread over the steps.
			figure.next_think_step = figure.id % rules.think_interval_steps
			if hold:
				figure.order = BattleOrder.move_to(figure.position)
			figures.append(figure)
			next_place += 1


# --- Orders (ADR 0013, ADR 0017) ---


## Gives figures an order; it replaces the one they had and takes effect at once. For a move
## order the figures are spread around the point instead of all heading for the same spot.
func give_order(figure_ids: Array[int], order: BattleOrder) -> void:
	var receivers: Array[BattleFigure] = _living(figure_ids)
	if order.kind == BattleOrder.MOVE:
		var spacing: int = rules.formation_gap_cm
		for figure: BattleFigure in receivers:
			spacing = maxi(spacing, 2 * figure.profile.radius + rules.formation_gap_cm)
		var places: Array[Vector2i] = BattleDeployment.places(site, order.point, spacing, receivers.size())
		for i: int in receivers.size():
			# Without enough free places the rest heads for the point itself.
			receivers[i].order = BattleOrder.move_to(places[i] if i < places.size() else order.point)
			receivers[i].next_think_step = step_count
	else:
		for figure: BattleFigure in receivers:
			figure.order = order
			figure.next_think_step = step_count


## Takes the order back: the figures act on their own again.
func release(figure_ids: Array[int]) -> void:
	for figure: BattleFigure in _living(figure_ids):
		figure.order = null
		figure.next_think_step = step_count


## The attacker breaks off the battle. It costs a share of the figures still alive.
func retreat() -> void:
	if is_over():
		return
	var living: Array[BattleFigure] = living_of(BattleFigure.ATTACKER)
	var losses: int = living.size() * rules.retreat_loss_percent / 100
	# At least one figure gets away, or it would not be a retreat.
	losses = mini(losses, living.size() - 1)
	for i: int in losses:
		# Spread over the army: every so-manieth figure, not the first troop only.
		living[i * living.size() / losses].is_alive = false
	outcome = BattleOutcome.ATTACKER_RETREATED


# --- Support from beyond the site (ADR 0028, H) ---


## True if these guns may still be called.
func can_call_support(index: int) -> bool:
	return index >= 0 and index < supports.size() and not supports[index].is_used and not is_over()


## Calls the guns onto a point: every gun fires one shell, the shells land a little apart
## in time and place after their flight. Once per battle. False if they cannot fire.
func call_support(index: int, point: Vector2i) -> bool:
	if not can_call_support(index):
		return false
	var support: BattleSupport = supports[index]
	support.is_used = true
	support.target_point = point
	var shot: BattleEffect = BattleEffect.create(BattleEffect.SHOT, support.shells[0].visual_key, support.from_point, point)
	shot.flight_steps = rules.support_flight_steps
	_called_effects.append(shot)
	var scatter: int = rules.support_scatter_cm
	for i: int in support.shells.size():
		var impact: BattleImpact = BattleImpact.new()
		impact.due_step = step_count + rules.support_flight_steps + i * rules.support_volley_gap_steps
		impact.point = point + Vector2i(_rng.range_int(-scatter, scatter), _rng.range_int(-scatter, scatter))
		impact.side = support.side
		impact.ability = support.shells[i]
		# Aimed from afar but not at the edge of its range: no loss of accuracy for distance.
		impact.fired_from = impact.point
		add_impact(impact)
		support.last_landing_step = impact.due_step
	return true


## Where guns of a bot fire: at the figure with the most enemies of theirs within one
## shell's blast of it, the largest group.
func best_support_point(support: BattleSupport) -> Vector2i:
	var targets: Array[BattleFigure] = living_of(1 - support.side)
	var reach: int = maxi(support.blast_radius(), rules.formation_gap_cm)
	var best_point: Vector2i = site.defender_center
	var best_count: int = 0
	for candidate: BattleFigure in targets:
		var count: int = 0
		for other: BattleFigure in targets:
			if distance_squared(candidate.position, other.position) <= reach * reach:
				count += 1
		if count > best_count:
			best_count = count
			best_point = candidate.position
	return best_point


## The armies whose guns fired into this battle, for the world map.
func fired_support_army_ids() -> Array[int]:
	var result: Array[int] = []
	for support: BattleSupport in supports:
		if support.is_used:
			result.append(support.army_id)
	return result


func _call_supports_by_themselves() -> void:
	for i: int in supports.size():
		if supports[i].fires_by_itself and not supports[i].is_used:
			call_support(i, best_support_point(supports[i]))


# --- Running ---


func is_over() -> bool:
	return outcome != &""


## Advances the battle by one step.
func step() -> void:
	if is_over():
		return
	effects.clear()
	_call_supports_by_themselves()
	effects.append_array(_called_effects)
	_called_effects.clear()
	_land_impacts()
	for figure: BattleFigure in figures:
		if figure.is_alive and figure.next_think_step <= step_count and not is_over():
			_think(figure)
	for figure: BattleFigure in figures:
		if figure.is_alive:
			_move(figure)
	_separate()
	for figure: BattleFigure in figures:
		if figure.is_alive and not is_over():
			_use_abilities(figure)
	step_count += 1


## The result for the world map: outcome, figures left per troop, guns that fired.
func result_command(attacker_owner_id: int) -> BattleResolvedCommand:
	var command: BattleResolvedCommand = BattleResolvedCommand.create(
		attacker_owner_id, outcome, figures_left(BattleFigure.ATTACKER), figures_left(BattleFigure.DEFENDER)
	)
	command.fired_army_ids = fired_support_army_ids()
	return command


## Living figures per troop of a side, in the order of the army's units.
func figures_left(side: int) -> Array[int]:
	var left: Array[int] = []
	left.resize(_unit_counts[side])
	left.fill(0)
	for figure: BattleFigure in figures:
		if figure.is_alive and figure.side == side:
			left[figure.unit_index] += 1
	return left


# --- What the building blocks may ask and do ---


func figure(figure_id: int) -> BattleFigure:
	return figures[figure_id] if figure_id >= 0 and figure_id < figures.size() else null


func living_of(side: int) -> Array[BattleFigure]:
	var result: Array[BattleFigure] = []
	for candidate: BattleFigure in figures:
		if candidate.is_alive and candidate.side == side:
			result.append(candidate)
	return result


func enemies_of(of: BattleFigure) -> Array[BattleFigure]:
	return living_of(1 - of.side)


## The living figures of the same troop, the figure itself included.
func squad_of(of: BattleFigure) -> Array[BattleFigure]:
	var result: Array[BattleFigure] = []
	for candidate: BattleFigure in figures:
		if candidate.is_alive and candidate.side == of.side and candidate.unit_index == of.unit_index:
			result.append(candidate)
	return result


## The closest living enemy, or null. With `tag` only enemies that have it; with
## `within` only those at most that far away.
func nearest_enemy(of: BattleFigure, tag: StringName = &"", within: int = -1) -> BattleFigure:
	var best: BattleFigure = null
	var best_squared: int = 0
	for enemy: BattleFigure in enemies_of(of):
		if tag != &"" and not enemy.profile.has_tag(tag):
			continue
		var squared: int = distance_squared(of.position, enemy.position)
		if within >= 0 and squared > within * within:
			continue
		if best == null or squared < best_squared:
			best = enemy
			best_squared = squared
	return best


static func distance_squared(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return d.x * d.x + d.y * d.y


static func distance(a: Vector2i, b: Vector2i) -> int:
	return isqrt(distance_squared(a, b))


## Whole-number square root, rounded down. The float root is only a first guess that is
## corrected, so the result is the same on every device.
static func isqrt(value: int) -> int:
	if value <= 0:
		return 0
	var root: int = int(sqrt(float(value)))
	while root * root > value:
		root -= 1
	while (root + 1) * (root + 1) <= value:
		root += 1
	return root


## True if nothing that blocks sight lies between two points. The ground right around both
## ends does not count: a figure at the edge of a wood can shoot out and be shot at, one
## deep inside is hidden (ADR 0011, question g).
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	var delta: Vector2i = to - from
	var samples: int = maxi(absi(delta.x), absi(delta.y)) * 2 / site.rules.cell_cm + 1
	var edge: int = site.rules.cell_cm * 3 / 2
	var edge_squared: int = edge * edge
	for i: int in range(1, samples):
		var point: Vector2i = from + delta * i / samples
		if distance_squared(point, from) <= edge_squared or distance_squared(point, to) <= edge_squared:
			continue
		var index: int = site.index_at(point)
		if index >= 0 and site.blocks_sight_index(index):
			return false
	return true


## How much harder a figure at this position is to hit, in percent.
func cover_percent_at(point: Vector2i) -> int:
	var index: int = site.index_at(point)
	return site.terrain_at_index(index).cover_percent if index >= 0 else 0


## True with a chance of `percent` in 100, from the battle's own random stream.
func roll(percent: int) -> bool:
	return _rng.chance(clampi(percent, 0, 100), 100)


## Takes hit points off a figure; at zero it is out of the battle.
func hurt(victim: BattleFigure, damage: int) -> void:
	if not victim.is_alive or is_over():
		return
	victim.hit_points -= damage
	if victim.hit_points <= 0:
		victim.hit_points = 0
		victim.is_alive = false
		_check_end()


## Lets a shot take effect later, when it has flown its time.
func add_impact(impact: BattleImpact) -> void:
	_impacts.append(impact)


func add_effect(effect: BattleEffect) -> void:
	effects.append(effect)


## The next point on a figure's way to its goal. False if there is no way.
func find_way(walker: BattleFigure) -> bool:
	return _navigator.next_point(walker.position, walker.goal, walker)


# --- The step, part by part ---


func _think(figure_now: BattleFigure) -> void:
	figure_now.next_think_step = step_count + rules.think_interval_steps
	var behavior: FigureBehavior = figure_now.profile.behavior
	if behavior == null or not behavior.decide(figure_now, self):
		figure_now.target_id = BattleFigure.NO_TARGET
		figure_now.stand()
	if figure_now.has_goal and not find_way(figure_now):
		figure_now.stand()


func _move(walker: BattleFigure) -> void:
	if not walker.has_goal:
		walker.still_steps += 1
		return
	var here: int = site.index_at(walker.position)
	var speed: int = maxi(walker.profile.speed * site.terrain_at_index(here).speed_percent_for(walker.profile.tags) / 100, 1)
	var aim: Vector2i = walker.waypoint if walker.has_waypoint else walker.goal
	var delta: Vector2i = aim - walker.position
	var left: int = isqrt(delta.x * delta.x + delta.y * delta.y)
	var next: Vector2i = aim if left <= speed else walker.position + delta * speed / left
	if left == 0 or not _can_go(here, next):
		# Arrived, or something is in the way after all: decide anew next step.
		walker.still_steps += 1
		if not walker.has_waypoint or left > 0:
			walker.stand()
			walker.next_think_step = mini(walker.next_think_step, step_count + 1)
		elif not find_way(walker):
			walker.stand()
		return
	walker.position = next
	walker.still_steps = 0
	if left <= speed:
		if walker.has_waypoint:
			# Reached a point on the way round an obstacle: on to the next one.
			if not find_way(walker):
				walker.stand()
		elif distance_squared(walker.position, walker.goal) == 0:
			walker.stand()


func _can_go(from_index: int, to_point: Vector2i) -> bool:
	var to_index: int = site.index_at(to_point)
	return to_index == from_index or site.can_step_index(from_index, to_index)


## Figures that stand in each other push apart, so a troop does not end up as one heap.
func _separate() -> void:
	for i: int in figures.size():
		var first: BattleFigure = figures[i]
		if not first.is_alive:
			continue
		for j: int in range(i + 1, figures.size()):
			var second: BattleFigure = figures[j]
			if not second.is_alive:
				continue
			var room: int = first.profile.radius + second.profile.radius
			var delta: Vector2i = second.position - first.position
			if absi(delta.x) >= room or absi(delta.y) >= room:
				continue
			var apart: int = isqrt(delta.x * delta.x + delta.y * delta.y)
			if apart >= room:
				continue
			# Exactly on top of each other there is no direction; take a fixed one.
			var push: Vector2i = Vector2i(room / 2, 0) if apart == 0 else delta * (room - apart) / (2 * apart)
			_push(second, push)
			_push(first, -push)


func _push(pushed: BattleFigure, by: Vector2i) -> void:
	var target: Vector2i = pushed.position + by
	if _can_go(site.index_at(pushed.position), target):
		pushed.position = target


func _use_abilities(user: BattleFigure) -> void:
	for i: int in user.profile.abilities.size():
		if user.cooldowns[i] > 0:
			user.cooldowns[i] -= 1
			continue
		var wait: int = user.profile.abilities[i].use(user, self)
		if wait > 0:
			user.cooldowns[i] = wait


func _land_impacts() -> void:
	var waiting: Array[BattleImpact] = []
	for impact: BattleImpact in _impacts:
		if impact.due_step > step_count:
			waiting.append(impact)
		elif not is_over():
			impact.ability.land(impact, self)
	_impacts = waiting


func _check_end() -> void:
	if living_of(BattleFigure.DEFENDER).is_empty():
		outcome = BattleOutcome.ATTACKER_WON
	elif living_of(BattleFigure.ATTACKER).is_empty():
		outcome = BattleOutcome.DEFENDER_WON


func _living(figure_ids: Array[int]) -> Array[BattleFigure]:
	var result: Array[BattleFigure] = []
	for figure_id: int in figure_ids:
		var candidate: BattleFigure = figure(figure_id)
		if candidate != null and candidate.is_alive:
			result.append(candidate)
	return result
