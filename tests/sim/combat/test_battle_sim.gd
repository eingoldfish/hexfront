extends GutTest
## The battle simulation step by step (ADR 0010), on an open arena unless a test adds terrain.

const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER

var _rules: GameRules
var _infantry: UnitType
var _cavalry: UnitType
var _artillery: UnitType
var _arena: BattleArena
var _sim: BattleSim


func before_each() -> void:
	_rules = GameRules.load_default()
	_infantry = _rules.units.find(&"infantry")
	_cavalry = _rules.units.find(&"cavalry")
	_artillery = _rules.units.find(&"artillery")
	_arena = BattleArena.create(_rules.battle.arena_width, _rules.battle.arena_height)
	_sim = BattleSim.create(_rules.battle, _arena, GameRng.new(7))


func _squad(side: int, type: UnitType, position: Vector2i) -> BattleSquad:
	return _sim.add_squad(side, type, type.max_hit_points(), position)


func _steps(count: int) -> void:
	for _i: int in count:
		_sim.step()


## Damage `shooter_type` does to a full infantry squad standing at `target_position` within
## `steps` steps, from 1000 cm away, averaged over many battles with different seeds.
func _average_damage(shooter_type: UnitType, target_position: Vector2i, steps: int, arena: BattleArena) -> int:
	var total: int = 0
	var runs: int = 200
	for run: int in runs:
		var sim: BattleSim = BattleSim.create(_rules.battle, arena, GameRng.new(1000 + run))
		sim.add_squad(A, shooter_type, shooter_type.max_hit_points(), target_position - Vector2i(1000, 0))
		# A huge squad that survives the test, so damage is not cut off by its death.
		var target: BattleSquad = sim.add_squad(D, _artillery, 1_000_000, target_position)
		# It only takes the fire; shooting back would thin out the squad under test.
		target.cooldown = 100_000
		for _i: int in steps:
			sim.step()
		total += 1_000_000 - target.hit_points
	@warning_ignore("integer_division")
	return total / runs


func test_squad_walks_to_its_move_target_at_its_speed() -> void:
	var squad: BattleSquad = _squad(A, _infantry, Vector2i(1000, 1000))
	_squad(D, _infantry, Vector2i(5900, 3300))
	_sim.order_move(squad.id, Vector2i(2000, 1000))
	_steps(10)
	assert_eq(squad.position, Vector2i(1000 + 10 * _infantry.battle_speed, 1000))
	assert_true(squad.moved_last_step)
	_steps(100)
	assert_eq(squad.position, Vector2i(2000, 1000), "stops at the target")
	assert_false(squad.moved_last_step)


func test_orders_outside_the_arena_end_at_its_edge() -> void:
	var squad: BattleSquad = _squad(A, _infantry, Vector2i(100, 100))
	_squad(D, _infantry, Vector2i(5900, 3300))
	_sim.order_move(squad.id, Vector2i(-500, 100))
	_steps(20)
	assert_eq(squad.position, Vector2i(0, 100))


func test_river_halves_the_speed() -> void:
	_arena.rivers.append(Rect2i(0, 0, 6000, 3400))
	var squad: BattleSquad = _squad(A, _infantry, Vector2i(1000, 1000))
	_squad(D, _infantry, Vector2i(5900, 3300))
	_sim.order_move(squad.id, Vector2i(3000, 1000))
	_steps(10)
	@warning_ignore("integer_division")
	var wading: int = _infantry.battle_speed * _rules.battle.river_speed_percent / 100
	assert_eq(squad.position.x, 1000 + 10 * wading)


func test_squads_fire_on_their_own_at_enemies_in_range() -> void:
	_squad(A, _infantry, Vector2i(1000, 1000))
	var target: BattleSquad = _squad(D, _infantry, Vector2i(2000, 1000))
	_steps(100)
	assert_lt(target.hit_points, _infantry.max_hit_points())


func test_out_of_range_means_no_fire() -> void:
	_squad(A, _infantry, Vector2i(1000, 1000))
	var target: BattleSquad = _squad(D, _artillery, Vector2i(1000 + _infantry.range_max + 10, 1000))
	target.cooldown = 100_000
	_steps(100)
	assert_eq(target.hit_points, _artillery.max_hit_points())


func test_attack_order_closes_in_until_in_range_then_fires() -> void:
	var squad: BattleSquad = _squad(A, _infantry, Vector2i(500, 1000))
	var target: BattleSquad = _squad(D, _artillery, Vector2i(4000, 1000))
	target.cooldown = 100_000
	_sim.order_attack(squad.id, target.id)
	_steps(150)
	assert_lte(BattleMath.distance(squad.position, target.position), _infantry.range_max)
	assert_gt(BattleMath.distance(squad.position, target.position), _infantry.range_max - _infantry.battle_speed - 1, "no closer than needed")
	assert_lt(target.hit_points, _artillery.max_hit_points())


func test_a_new_order_replaces_the_old_one() -> void:
	var squad: BattleSquad = _squad(A, _infantry, Vector2i(500, 1000))
	var target: BattleSquad = _squad(D, _infantry, Vector2i(5500, 1000))
	_sim.order_attack(squad.id, target.id)
	_sim.order_move(squad.id, Vector2i(500, 2000))
	_steps(60)
	assert_eq(squad.position, Vector2i(500, 2000))
	assert_eq(squad.attack_target_id, BattleSquad.NO_TARGET)


func test_artillery_must_set_up_again_after_moving() -> void:
	var gun: BattleSquad = _squad(A, _artillery, Vector2i(1000, 1000))
	var target: BattleSquad = _squad(D, _artillery, Vector2i(2500, 1000))
	target.hit_points = 1_000_000
	target.cooldown = 100_000
	_sim.order_move(gun.id, Vector2i(1000 + _artillery.battle_speed, 1000))
	_steps(1)
	assert_eq(gun.setup_left, _artillery.setup_time)
	_steps(_artillery.setup_time)
	assert_eq(target.hit_points, 1_000_000, "still setting up")
	_steps(_artillery.fire_interval + _rules.battle.shell_flight_steps + 20)
	assert_lt(target.hit_points, 1_000_000, "deployed and firing")


func test_close_combat_is_a_weapon_with_a_very_short_range() -> void:
	var riders: BattleSquad = _squad(A, _cavalry, Vector2i(1000, 1000))
	var target: BattleSquad = _squad(D, _artillery, Vector2i(3000, 1000))
	target.hit_points = 1_000_000
	target.cooldown = 100_000
	_sim.order_attack(riders.id, target.id)
	_steps(10)
	assert_eq(target.hit_points, 1_000_000, "nothing happens until the riders are upon the enemy")
	_steps(60)
	assert_lte(BattleMath.distance(riders.position, target.position), _cavalry.range_max)
	assert_lt(target.hit_points, 1_000_000)


func test_artillery_cannot_fire_at_close_range() -> void:
	var gun: BattleSquad = _squad(A, _artillery, Vector2i(1000, 1000))
	var close: BattleSquad = _squad(D, _infantry, Vector2i(1000 + _artillery.range_min - 100, 1000))
	close.cooldown = 100_000
	assert_false(_sim.can_fire_at(gun, close))
	_sim.order_attack(gun.id, close.id)
	_steps(100)
	assert_eq(gun.position, Vector2i(1000, 1000), "it does not walk into the enemy either")
	assert_eq(close.hit_points, _infantry.max_hit_points())


func test_shell_lands_late_where_the_target_stood() -> void:
	# A squad fast enough to leave the blast while the shell is in the air.
	var runner_type: UnitType = _infantry.duplicate()
	@warning_ignore("integer_division")
	runner_type.battle_speed = _artillery.blast_radius / _rules.battle.shell_flight_steps + 20
	_squad(A, _artillery, Vector2i(500, 1000))
	var target: BattleSquad = _squad(D, runner_type, Vector2i(3000, 1000))
	target.cooldown = 100_000
	_steps(1)
	assert_eq(_sim.shells.size(), 1)
	assert_eq(_sim.shells[0].impact_point, Vector2i(3000, 1000))
	_sim.order_move(target.id, Vector2i(3000, 3000))
	_steps(_rules.battle.shell_flight_steps)
	assert_eq(_sim.shells.size(), 0, "landed")
	assert_gt(BattleMath.distance(target.position, Vector2i(3000, 1000)), _artillery.blast_radius)
	assert_eq(target.hit_points, runner_type.max_hit_points(), "ran out of the blast")


func test_shell_hits_every_enemy_in_the_blast_and_no_friend() -> void:
	var gun: BattleSquad = _squad(A, _artillery, Vector2i(500, 1000))
	var friend: BattleSquad = _squad(A, _infantry, Vector2i(3000, 1100))
	var first: BattleSquad = _squad(D, _infantry, Vector2i(3000, 1000))
	var second: BattleSquad = _squad(D, _infantry, Vector2i(3200, 1000))
	var far: BattleSquad = _squad(D, _infantry, Vector2i(3000 + _artillery.blast_radius + 50, 2500))
	for squad: BattleSquad in [friend, first, second, far]:
		squad.cooldown = 100_000
	gun.attack_target_id = first.id
	_steps(_rules.battle.shell_flight_steps * 12)
	assert_lt(first.hit_points, _infantry.max_hit_points())
	assert_lt(second.hit_points, _infantry.max_hit_points(), "close enough to be caught")
	assert_eq(far.hit_points, _infantry.max_hit_points())
	assert_eq(friend.hit_points, _infantry.max_hit_points())


func test_forest_blocks_muskets_and_cannons_but_not_indirect_fire() -> void:
	_arena.forests.append(Vector3i(2000, 1000, 300))
	var rifle: BattleSquad = _squad(A, _infantry, Vector2i(1300, 1000))
	var cannon: BattleSquad = _squad(A, _artillery, Vector2i(600, 1000))
	var mortar_type: UnitType = _artillery.duplicate()
	mortar_type.indirect_fire = true
	var mortar: BattleSquad = _squad(A, mortar_type, Vector2i(600, 1100))
	var behind: BattleSquad = _squad(D, _infantry, Vector2i(2700, 1000))
	assert_false(_sim.can_fire_at(rifle, behind), "no line of sight")
	assert_false(_sim.can_fire_at(cannon, behind), "cannons fire directly (ADR 0011)")
	assert_true(_sim.can_fire_at(mortar, behind), "a weapon that fires in an arc reaches over the trees")


func test_forest_gives_cover() -> void:
	var open_ground: BattleArena = BattleArena.create(6000, 3400)
	var wooded: BattleArena = BattleArena.create(6000, 3400)
	wooded.forests.append(Vector3i(3000, 1000, 300))
	var in_open: int = _average_damage(_infantry, Vector2i(3000, 1000), 300, open_ground)
	var in_cover: int = _average_damage(_infantry, Vector2i(3000, 1000), 300, wooded)
	assert_gt(in_open, 0)
	assert_almost_eq(float(in_cover), in_open * _rules.battle.forest_accuracy_percent / 100.0, in_open * 0.08)


func test_long_range_fire_is_less_accurate() -> void:
	var chance_close: int = _sim.hit_chance(_infantry, Vector2i(3000, 1000), 500, _infantry.range_max)
	var chance_far: int = _sim.hit_chance(_infantry, Vector2i(3000, 1000), _infantry.range_max, _infantry.range_max)
	assert_eq(chance_close, _infantry.accuracy_percent)
	@warning_ignore("integer_division")
	assert_eq(chance_far, _infantry.accuracy_percent * _rules.battle.long_range_accuracy_percent / 100)


func test_hill_extends_the_range() -> void:
	var shooter: BattleSquad = _squad(A, _infantry, Vector2i(1000, 1000))
	var target: BattleSquad = _squad(D, _infantry, Vector2i(1000 + _infantry.range_max + 200, 1000))
	assert_false(_sim.can_fire_at(shooter, target))
	_arena.hills.append(Vector3i(1000, 1000, 300))
	assert_true(_sim.can_fire_at(shooter, target))
	assert_false(_sim.can_fire_at(target, shooter), "the squad below gains nothing")


func test_a_squad_that_lost_figures_fires_weaker() -> void:
	var full: int = _average_damage(_infantry, Vector2i(3000, 1000), 300, _arena)
	var half_type: UnitType = _infantry.duplicate()
	@warning_ignore("integer_division")
	half_type.figures = _infantry.figures / 2
	var half: int = _average_damage(half_type, Vector2i(3000, 1000), 300, _arena)
	assert_almost_eq(float(half), full / 2.0, full * 0.08)


func test_effectiveness_scales_the_damage() -> void:
	var bonus: int = 150
	var bonus_type: UnitType = _infantry.duplicate()
	bonus_type.effectiveness = {_artillery.target_class: bonus} as Dictionary[StringName, int]
	var neutral_type: UnitType = _infantry.duplicate()
	neutral_type.effectiveness = {} as Dictionary[StringName, int]
	var with_bonus: int = _average_damage(bonus_type, Vector2i(3000, 1000), 300, _arena)
	var without: int = _average_damage(neutral_type, Vector2i(3000, 1000), 300, _arena)
	assert_almost_eq(float(with_bonus), without * bonus / 100.0, without * 0.08)


func test_battle_ends_when_one_side_is_destroyed() -> void:
	var strong: BattleSquad = _squad(A, _infantry, Vector2i(1000, 1000))
	var weak: BattleSquad = _squad(D, _infantry, Vector2i(2000, 1000))
	weak.hit_points = 1
	weak.cooldown = 100_000
	assert_eq(_sim.winner(), BattleSim.NO_WINNER)
	_steps(200)
	assert_true(_sim.is_over())
	assert_eq(_sim.winner(), A)
	var done_at: int = _sim.steps_done
	_steps(10)
	assert_eq(_sim.steps_done, done_at, "a finished battle does not go on")
	var outcome: BattleOutcome = _sim.outcome()
	assert_eq(outcome.winner_side, A)
	assert_false(outcome.attacker_retreated)
	assert_eq(outcome.hit_points[weak.id], 0)
	assert_eq(outcome.hit_points[strong.id], strong.hit_points)


func test_retreat_ends_the_battle_and_costs_a_share_of_the_survivors() -> void:
	var first: BattleSquad = _squad(A, _infantry, Vector2i(1000, 1000))
	var second: BattleSquad = _squad(A, _cavalry, Vector2i(1000, 1500))
	var defender: BattleSquad = _squad(D, _infantry, Vector2i(5000, 1000))
	first.hit_points = 40
	_sim.retreat_attacker()
	var loss: int = _rules.battle.retreat_loss_percent
	@warning_ignore("integer_division")
	assert_eq(first.hit_points, 40 - 40 * loss / 100)
	@warning_ignore("integer_division")
	assert_eq(second.hit_points, _cavalry.max_hit_points() - _cavalry.max_hit_points() * loss / 100)
	assert_eq(defender.hit_points, _infantry.max_hit_points())
	assert_eq(_sim.winner(), D)
	assert_true(_sim.outcome().attacker_retreated)
	_sim.retreat_attacker()
	assert_eq(first.hit_points, 30, "retreating twice costs once")


func test_same_seed_and_orders_give_the_same_battle() -> void:
	var outcomes: Array[Dictionary] = []
	for _run: int in 2:
		var sim: BattleSim = BattleSim.create(_rules.battle, _arena, GameRng.new(99))
		var squads: Array[BattleSquad] = []
		for i: int in 3:
			squads.append(sim.add_squad(A, [_infantry, _cavalry, _artillery][i], 60, Vector2i(600, 800 + 700 * i)))
			squads.append(sim.add_squad(D, [_infantry, _cavalry, _artillery][i], 60, Vector2i(5400, 800 + 700 * i)))
		sim.order_attack(squads[0].id, squads[1].id)
		for step: int in 600:
			if step == 100:
				sim.order_move(squads[1].id, Vector2i(3000, 300))
			sim.step()
		var positions: Dictionary[int, Vector2i] = {}
		for squad: BattleSquad in sim.squads:
			positions[squad.id] = squad.position
		outcomes.append({"hp": sim.outcome().hit_points, "positions": positions, "steps": sim.steps_done})
	assert_eq(outcomes[0], outcomes[1])
