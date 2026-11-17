extends GutTest
## Battles on the world map (ADR 0009): attack, open battle, arena from the tile, result.

const RADIUS: int = 6
const ME: int = 1
const OTHER: int = 2
const ENEMY_HEX: Vector2i = Vector2i(2, 0)
const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER

var _state: GameState
var _session: GameSession
var _mine: Army
var _theirs: Army


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.rng = GameRng.new(2026)
	_state.map = HexMap.create(RADIUS, _state.rules.terrain)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	FogOfWar.reveal_all(_state, ME)
	FogOfWar.reveal_all(_state, OTHER)
	_mine = _state.add_army(ME, Vector2i.ZERO, [&"infantry", &"infantry"] as Array[StringName])
	_theirs = _state.add_army(OTHER, ENEMY_HEX, [&"infantry", &"cavalry"] as Array[StringName])
	_session = GameSession.from_state(_state)


func _attack() -> Array[GameEvent]:
	var command: AttackArmyCommand = AttackArmyCommand.create(ME, _mine.id, ENEMY_HEX)
	assert_true(command.validate(_state))
	return command.apply(_state)


func _full(army: Army) -> Array[int]:
	var result: Array[int] = []
	for unit: Unit in army.units:
		result.append(unit.hit_points)
	return result


func _none(army: Army) -> Array[int]:
	var result: Array[int] = []
	result.resize(army.units.size())
	result.fill(0)
	return result


# --- Attack ---------------------------------------------------------------------------------

func test_attack_walks_up_to_the_enemy_and_opens_a_battle() -> void:
	var events: Array[GameEvent] = _attack()
	assert_eq(_mine.hex, Vector2i(1, 0), "on the tile in front of the enemy")
	assert_eq(_theirs.hex, ENEMY_HEX)
	assert_not_null(_state.pending_battle)
	assert_eq(_state.pending_battle.attacker_army_id, _mine.id)
	assert_eq(_state.pending_battle.defender_army_id, _theirs.id)
	var moved: ArmyMovedEvent = events[0]
	assert_eq(moved.route, [Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	var started: BattleStartedEvent = events.back()
	assert_eq(started.hex, ENEMY_HEX)
	assert_eq(started.attacker_owner_id, ME)
	assert_eq(started.defender_owner_id, OTHER)


func test_attack_from_the_neighbouring_tile_needs_no_walk() -> void:
	_mine.hex = Vector2i(1, 0)
	var events: Array[GameEvent] = _attack()
	assert_eq(events.size(), 1)
	assert_true(events[0] is BattleStartedEvent)
	assert_eq(_mine.hex, Vector2i(1, 0))


func test_attack_needs_the_points_to_get_onto_the_enemys_tile() -> void:
	assert_eq(ArmyMovement.attackable(_state, _mine), [ENEMY_HEX] as Array[Vector2i])
	_mine.movement_left = 3
	assert_false(AttackArmyCommand.create(ME, _mine.id, ENEMY_HEX).validate(_state), "two flat tiles cost four")
	assert_eq(ArmyMovement.attackable(_state, _mine).size(), 0)


func test_only_visible_foreign_armies_can_be_attacked() -> void:
	var own: Army = _state.add_army(ME, Vector2i(0, 1), [&"infantry"] as Array[StringName])
	assert_false(AttackArmyCommand.create(ME, _mine.id, own.hex).validate(_state), "own army")
	assert_false(AttackArmyCommand.create(ME, _mine.id, Vector2i(-1, 0)).validate(_state), "empty tile")
	assert_false(AttackArmyCommand.create(OTHER, _theirs.id, _mine.hex).validate(_state), "not their turn")
	assert_false(MoveArmyCommand.create(ME, _mine.id, ENEMY_HEX).validate(_state), "a move is never an attack")
	# Out of sight: a road would carry the army there, but it cannot attack what it does not see.
	for q: int in 5:
		_state.map.set_road(Vector2i(q, 0), true)
	_theirs.hex = Vector2i(4, 0)
	assert_false(FogOfWar.visible_hexes(_state, ME).has(_theirs.hex))
	assert_false(AttackArmyCommand.create(ME, _mine.id, _theirs.hex).validate(_state))


func test_nothing_else_is_allowed_while_a_battle_is_open() -> void:
	assert_true(_session.submit(AttackArmyCommand.create(ME, _mine.id, ENEMY_HEX)))
	var second: Army = _state.add_army(ME, Vector2i(-3, 0), [&"infantry"] as Array[StringName])
	assert_false(_session.submit(EndTurnCommand.create(ME)))
	assert_false(_session.submit(MoveArmyCommand.create(ME, second.id, Vector2i(-2, 0))))
	assert_false(_session.submit(BuildRoadCommand.create(ME, second.id)))
	assert_false(_session.submit(DebugMoveArmyCommand.create(ME, second.id, Vector2i(-2, 0))))
	assert_false(_session.submit(AttackArmyCommand.create(ME, _mine.id, ENEMY_HEX)))
	assert_true(_session.submit(BattleSetup.auto_resolve(_state)))
	assert_null(_state.pending_battle)
	assert_true(_session.submit(EndTurnCommand.create(ME)), "the match goes on")


# --- Arena and line-up ----------------------------------------------------------------------

func test_squads_follow_the_armies() -> void:
	_mine.units[1].hit_points = 55
	_attack()
	var setup: BattleSetup = BattleSetup.create(_state)
	assert_eq(setup.attacker_squad_ids.size(), 2)
	assert_eq(setup.defender_squad_ids.size(), 2)
	var wounded: BattleSquad = setup.sim.find_squad(setup.attacker_squad_ids[1])
	assert_eq(wounded.hit_points, 55, "troops enter with the losses they carry")
	assert_eq(wounded.side, A)
	assert_eq(setup.sim.find_squad(setup.defender_squad_ids[1]).type.id, &"cavalry")
	assert_eq(setup.sim.find_squad(setup.defender_squad_ids[1]).side, D)


func test_attacker_enters_from_the_side_it_comes_from() -> void:
	_attack()
	var from_west: BattleSetup = BattleSetup.create(_state)
	var attacker_x: int = from_west.sim.find_squad(from_west.attacker_squad_ids[0]).position.x
	var defender_x: int = from_west.sim.find_squad(from_west.defender_squad_ids[0]).position.x
	assert_lt(attacker_x, defender_x)
	_mine.hex = Vector2i(3, 0)
	var from_east: BattleSetup = BattleSetup.create(_state)
	assert_gt(from_east.sim.find_squad(from_east.attacker_squad_ids[0]).position.x, from_east.sim.find_squad(from_east.defender_squad_ids[0]).position.x)
	assert_eq(from_east.sim.find_squad(from_east.attacker_squad_ids[0]).position.x, _state.rules.battle.arena_width - attacker_x, "mirrored")


func test_arena_follows_the_tile() -> void:
	var rules: BattleRules = _state.rules.battle
	var from: Vector2i = Vector2i(1, 0)
	var open_ground: BattleArena = BattleSetup.build_arena(_state.map, from, ENEMY_HEX, rules, GameRng.new(1))
	assert_eq(open_ground.forests.size(), rules.open_ground_clumps)
	assert_eq(open_ground.hills.size(), 0)
	assert_eq(open_ground.rivers.size(), 0)
	_state.map.set_forest(ENEMY_HEX, true)
	_state.map.set_relief(ENEMY_HEX, &"hills")
	_state.map.set_river(from, ENEMY_HEX, true)
	var rough: BattleArena = BattleSetup.build_arena(_state.map, from, ENEMY_HEX, rules, GameRng.new(1))
	assert_eq(rough.forests.size(), rules.forest_clumps)
	assert_eq(rough.hills.size(), rules.hill_count)
	assert_eq(rough.rivers.size(), 1)
	@warning_ignore("integer_division")
	var defender_x: int = rules.arena_width * rules.defender_deploy_percent / 100
	assert_true(rough.is_on_hill(Vector2i(defender_x, rough.hills[0].y)), "the defender holds the high ground")
	@warning_ignore("integer_division")
	var attacker_x: int = rules.arena_width * rules.attacker_deploy_percent / 100
	assert_gt(rough.rivers[0].position.x, attacker_x, "the river lies between the two sides")
	assert_lt(rough.rivers[0].end.x, defender_x)
	for forest: Vector3i in rough.forests:
		assert_gt(forest.x - forest.z, attacker_x - rules.clump_radius_max, "no cover on the attacker's start")
	_state.map.set_river(from, ENEMY_HEX, false)
	_state.map.set_river(ENEMY_HEX, Vector2i(3, 0), true)
	assert_eq(BattleSetup.build_arena(_state.map, from, ENEMY_HEX, rules, GameRng.new(1)).rivers.size(), 0, "a river on another edge is not crossed")


func test_same_battle_same_arena_and_result_and_the_match_rng_is_untouched() -> void:
	_attack()
	var rng_before: Dictionary = _state.rng.to_dict()
	var first: BattleResolvedCommand = BattleSetup.auto_resolve(_state)
	var again: BattleResolvedCommand = BattleSetup.auto_resolve(_state)
	assert_eq(again.to_dict(), first.to_dict())
	assert_eq(BattleSetup.create(_state).sim.arena.forests, BattleSetup.create(_state).sim.arena.forests)
	assert_eq(_state.rng.to_dict(), rng_before, "computing a battle draws nothing from the match's stream")
	assert_true(first.validate(_state))


# --- Result ---------------------------------------------------------------------------------

func test_attacker_wins_takes_the_tile_and_keeps_its_losses() -> void:
	_attack()
	var events: Array[GameEvent] = BattleResolvedCommand.create(ME, A, false, [200, 0] as Array[int], _none(_theirs)).apply(_state)
	assert_null(_state.pending_battle)
	assert_null(_state.find_army(_theirs.id), "the defender is gone")
	assert_eq(_mine.hex, ENEMY_HEX, "the victor takes the field")
	assert_eq(_mine.units.size(), 1, "the destroyed troop is removed")
	assert_eq(_mine.units[0].hit_points, 200)
	assert_eq(_mine.movement_left, 0)
	var report: BattleResolvedEvent = events[0]
	assert_eq(report.winner_id, ME)
	assert_eq(report.attacker_figures_lost, 6 + 1, "one troop destroyed, one figure of the other")
	assert_eq(report.defender_figures_lost, 6 + 4, "infantry and cavalry, all of them")
	assert_true(events[1] is ArmyDestroyedEvent)
	assert_eq((events[1] as ArmyDestroyedEvent).army_id, _theirs.id)
	var advance: ArmyMovedEvent = events[2]
	assert_eq(advance.route, [Vector2i(1, 0), ENEMY_HEX] as Array[Vector2i])


func test_defender_wins_and_the_attacker_is_destroyed() -> void:
	_attack()
	var events: Array[GameEvent] = BattleResolvedCommand.create(ME, D, false, _none(_mine), [100, 120] as Array[int]).apply(_state)
	assert_null(_state.find_army(_mine.id))
	assert_eq(_theirs.hex, ENEMY_HEX)
	assert_eq(_theirs.units[0].hit_points, 100)
	assert_eq((events[0] as BattleResolvedEvent).winner_id, OTHER)
	assert_true(events[1] is ArmyDestroyedEvent)
	assert_eq(events.size(), 2, "nobody moves")


func test_retreat_leaves_the_attacker_where_it_was() -> void:
	_attack()
	var command: BattleResolvedCommand = BattleResolvedCommand.create(ME, D, true, [150, 90] as Array[int], _full(_theirs))
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_mine.hex, Vector2i(1, 0))
	assert_eq(_mine.units.size(), 2)
	assert_eq(_mine.movement_left, 0)
	assert_true((events[0] as BattleResolvedEvent).attacker_retreated)
	assert_eq(events.size(), 1)


func test_both_sides_can_fall_in_the_same_moment() -> void:
	_attack()
	var command: BattleResolvedCommand = BattleResolvedCommand.create(ME, D, false, _none(_mine), _none(_theirs))
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(_state.armies.size(), 0)


func test_results_that_do_not_fit_the_battle_are_refused() -> void:
	assert_false(BattleResolvedCommand.create(ME, A, false, _full(_mine), _none(_theirs)).validate(_state), "no battle open")
	_attack()
	var full_mine: Array[int] = _full(_mine)
	var full_theirs: Array[int] = _full(_theirs)
	assert_false(BattleResolvedCommand.create(OTHER, A, false, full_mine, _none(_theirs)).validate(_state), "not the attacker")
	assert_false(BattleResolvedCommand.create(ME, A, false, [240] as Array[int], _none(_theirs)).validate(_state), "one troop missing")
	assert_false(BattleResolvedCommand.create(ME, A, false, [241, 240] as Array[int], _none(_theirs)).validate(_state), "nobody gains hit points")
	assert_false(BattleResolvedCommand.create(ME, A, false, full_mine, full_theirs).validate(_state), "a winner with living enemies")
	assert_false(BattleResolvedCommand.create(ME, A, true, full_mine, _none(_theirs)).validate(_state), "a winner does not retreat")
	assert_false(BattleResolvedCommand.create(ME, D, false, full_mine, full_theirs).validate(_state), "survivors without a retreat")
	assert_false(BattleResolvedCommand.create(ME, D, true, _none(_mine), full_theirs).validate(_state), "a retreat without survivors")
	assert_false(BattleResolvedCommand.create(ME, 7, false, full_mine, _none(_theirs)).validate(_state), "unknown side")
	assert_true(BattleResolvedCommand.create(ME, A, false, full_mine, _none(_theirs)).validate(_state))


# --- Whole flow, saves and replays ----------------------------------------------------------

func test_a_computed_battle_ends_with_one_army_less_and_replays_exactly() -> void:
	assert_true(_session.submit(AttackArmyCommand.create(ME, _mine.id, ENEMY_HEX)))
	assert_true(_session.submit(BattleSetup.auto_resolve(_state)))
	assert_eq(_state.armies.size(), 1, "one army is left")
	var survivor: Army = _state.armies[0]
	assert_eq(survivor.hex, ENEMY_HEX)
	var replayed: GameSession = GameSession.replay(_session.get_initial_state(), _session.get_history())
	assert_not_null(replayed)
	assert_eq(replayed.state.to_dict(), _state.to_dict())


func test_open_battle_survives_saving_and_loading() -> void:
	_attack()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(saved))
	var loaded: GameState = GameState.from_dict(saved)
	assert_eq(loaded.pending_battle.to_dict(), _state.pending_battle.to_dict())
	assert_eq(loaded.next_battle_id, 2)
	assert_eq(BattleSetup.auto_resolve(loaded).to_dict(), BattleSetup.auto_resolve(_state).to_dict(), "the same battle after loading")


func test_damaged_battles_in_saves_are_rejected() -> void:
	_attack()
	var good: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	var unknown_army: Dictionary = good.duplicate(true)
	unknown_army["pending_battle"]["defender_army_id"] = 99
	assert_false(GameState.is_valid_dict(unknown_army))
	var apart: Dictionary = good.duplicate(true)
	apart["armies"][0]["hex"] = [-3, 0]
	assert_false(GameState.is_valid_dict(apart), "the armies must stand next to each other")
	var missing: Dictionary = good.duplicate(true)
	missing.erase("pending_battle")
	assert_false(GameState.is_valid_dict(missing))
	var future_id: Dictionary = good.duplicate(true)
	future_id["next_battle_id"] = 1
	assert_false(GameState.is_valid_dict(future_id))


func test_battle_commands_roundtrip_through_the_codec() -> void:
	var attack: AttackArmyCommand = AttackArmyCommand.create(ME, 4, Vector2i(-2, 3))
	var parsed_attack: Dictionary = JSON.parse_string(JSON.stringify(attack.to_dict()))
	assert_eq(CommandCodec.from_dict(parsed_attack).to_dict(), attack.to_dict())
	var result: BattleResolvedCommand = BattleResolvedCommand.create(ME, D, true, [150, 0] as Array[int], [240, 120] as Array[int])
	var parsed_result: Dictionary = JSON.parse_string(JSON.stringify(result.to_dict()))
	var decoded: BattleResolvedCommand = CommandCodec.from_dict(parsed_result)
	assert_eq(decoded.to_dict(), result.to_dict())
	assert_eq(decoded.attacker_hit_points, [150, 0] as Array[int])
	assert_null(CommandCodec.from_dict({"type": "battle_resolved", "player_id": 1, "winner_side": 0}))
	assert_push_error("malformed battle_resolved")
