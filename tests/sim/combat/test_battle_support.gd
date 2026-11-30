extends GutTest
## Guns beyond the site that support a played battle (ADR 0028, H): the player calls them
## once onto a point, a bot's fire at the start at the largest group.

const ATTACKER: int = BattleFigure.ATTACKER
const DEFENDER: int = BattleFigure.DEFENDER
const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER

var _state: GameState
var _my_guns: Army
var _their_guns: Army


## My infantry attacks theirs; my guns stand two tiles from the battle, theirs one.
func before_each() -> void:
	_state = BattleTestWorld.state(4)
	var attacker: Army = BattleTestWorld.army(_state, ME, Vector2i.ZERO, [&"infantry"])
	_my_guns = BattleTestWorld.army(_state, ME, Vector2i(-1, 0), [&"artillery", &"artillery"])
	BattleTestWorld.army(_state, OTHER, Vector2i(1, 0), [&"infantry"])
	_their_guns = BattleTestWorld.army(_state, OTHER, Vector2i(2, 0), [&"artillery"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(_state)


func _support_of(battle: BattleSim, army: Army) -> int:
	for i: int in battle.supports.size():
		if battle.supports[i].army_id == army.id:
			return i
	return -1


func _area_impacts(battle: BattleSim) -> int:
	return battle.effects.filter(
		func(effect: BattleEffect) -> bool: return effect.kind == BattleEffect.IMPACT and effect.radius > 0
	).size()


func _hit_points(battle: BattleSim, side: int) -> int:
	var total: int = 0
	for figure: BattleFigure in battle.living_of(side):
		total += figure.hit_points
	return total


func test_guns_in_range_join_the_battle_beyond_the_site() -> void:
	var battle: BattleSim = BattleSim.from_state(_state, ME)
	assert_eq(battle.supports.size(), 2)
	var mine: BattleSupport = battle.supports[_support_of(battle, _my_guns)]
	var theirs: BattleSupport = battle.supports[_support_of(battle, _their_guns)]
	assert_eq(mine.side, ATTACKER)
	assert_eq(theirs.side, DEFENDER)
	assert_eq(mine.shells.size(), 4, "one shell per gun of both troops")
	assert_false(mine.fires_by_itself, "the player calls their own guns")
	assert_true(theirs.fires_by_itself)
	assert_lt(mine.from_point.x, 0, "my guns stand west of the battle")
	assert_gt(theirs.from_point.x, 0)


func test_called_shells_land_after_their_flight_around_the_point() -> void:
	var battle: BattleSim = BattleSim.from_state(_state, ME)
	var theirs: int = _support_of(battle, _their_guns)
	battle.supports[theirs].is_used = true
	var mine: int = _support_of(battle, _my_guns)
	var point: Vector2i = battle.site.defender_center
	assert_true(battle.call_support(mine, point))
	var landed: int = 0
	for step: int in battle.rules.support_flight_steps:
		battle.step()
		landed += _area_impacts(battle)
	assert_eq(landed, 0, "nothing lands while the shells fly")
	BattleSimFixture.run(battle, 1)
	assert_eq(_area_impacts(battle), 1, "the first gun's shell")
	for step: int in 3 * battle.rules.support_volley_gap_steps:
		battle.step()
		landed += _area_impacts(battle)
	assert_eq(landed, 3, "the other guns follow a little later")
	assert_eq(battle.supports[mine].target_point, point)


func test_the_shells_hurt_the_enemy_where_they_land() -> void:
	var hurt: int = 0
	for seed_value: int in 10:
		var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry", &"infantry"], null, true, true, null, seed_value)
		var support: BattleSupport = BattleSupport.of_army(BattleSimFixture.army(ME, [&"artillery", &"artillery"]), UnitCatalog.load_default(), ATTACKER)
		battle.supports.append(support)
		var before_mine: int = _hit_points(battle, ATTACKER)
		var before: int = _hit_points(battle, DEFENDER)
		battle.call_support(0, battle.site.defender_center)
		BattleSimFixture.run(battle, battle.rules.support_flight_steps + 10)
		assert_eq(_hit_points(battle, ATTACKER), before_mine, "own figures far away are not hit")
		if _hit_points(battle, DEFENDER) < before:
			hurt += 1
	assert_gt(hurt, 7, "four shells into a crowd of sixteen nearly always hit someone")


func test_each_battery_fires_once_per_battle() -> void:
	var battle: BattleSim = BattleSim.from_state(_state, ME)
	var mine: int = _support_of(battle, _my_guns)
	assert_true(battle.can_call_support(mine))
	assert_true(battle.call_support(mine, Vector2i.ZERO))
	assert_false(battle.can_call_support(mine))
	assert_false(battle.call_support(mine, Vector2i.ZERO), "a second call does nothing")
	assert_false(battle.call_support(7, Vector2i.ZERO))
	assert_false(battle.call_support(-1, Vector2i.ZERO))


func test_a_bots_guns_fire_at_the_start_at_the_largest_group() -> void:
	var battle: BattleSim = BattleSim.from_state(_state, ME)
	var theirs: BattleSupport = battle.supports[_support_of(battle, _their_guns)]
	assert_false(theirs.is_used)
	battle.step()
	assert_true(theirs.is_used)
	assert_false(battle.supports[_support_of(battle, _my_guns)].is_used, "mine wait for the player")
	var near: int = 0
	for figure: BattleFigure in battle.living_of(ATTACKER):
		if BattleSim.distance(figure.position, theirs.target_point) <= theirs.blast_radius():
			near += 1
	assert_gt(near, 3, "aimed into the middle of my troop, not at a straggler")


func test_the_largest_group_is_found() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var support: BattleSupport = BattleSupport.of_army(BattleSimFixture.army(OTHER, [&"artillery"]), UnitCatalog.load_default(), DEFENDER)
	var mine: Array[BattleFigure] = battle.living_of(ATTACKER)
	# All but one figure crowd together far from the last.
	for i: int in mine.size() - 1:
		mine[i].position = Vector2i(2000 + i * 10, 2000)
	mine[mine.size() - 1].position = Vector2i(-3000, -3000)
	assert_lt(BattleSim.distance(battle.best_support_point(support), Vector2i(2000, 2000)), 100)


func test_the_result_names_the_guns_that_fired_and_the_map_marks_them() -> void:
	var battle: BattleSim = BattleSim.from_state(_state, ME)
	battle.step()
	battle.retreat()
	var command: BattleResolvedCommand = battle.result_command(ME)
	assert_eq(command.fired_army_ids, [_their_guns.id] as Array[int], "only the bot's guns fired")
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(_their_guns.fired_in_round, _state.turn)
	assert_eq(_my_guns.fired_in_round, 0, "unused guns may still fire on the map")


func test_same_seed_and_same_calls_give_the_same_battle() -> void:
	var results: Array[String] = []
	for _run: int in 2:
		var state: GameState = BattleTestWorld.state(4)
		var attacker: Army = BattleTestWorld.army(state, ME, Vector2i.ZERO, [&"infantry"])
		BattleTestWorld.army(state, ME, Vector2i(-1, 0), [&"artillery"])
		BattleTestWorld.army(state, OTHER, Vector2i(1, 0), [&"infantry"])
		BattleTestWorld.army(state, OTHER, Vector2i(2, 0), [&"artillery"])
		AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(state)
		var battle: BattleSim = BattleSim.from_state(state, ME)
		battle.release(BattleSimFixture.ids_of(battle, ATTACKER))
		BattleSimFixture.run(battle, 25)
		battle.call_support(0, battle.site.defender_center)
		BattleSimFixture.run_to_end(battle)
		results.append("%s %s %s" % [battle.outcome, battle.figures_left(ATTACKER), battle.figures_left(DEFENDER)])
	assert_eq(results[0], results[1])
