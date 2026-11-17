extends GutTest
## The rules a match is played with are loaded once and travel with its GameState.

const SEED: int = 11
const RADIUS: int = 14
const FAST_POINTS: int = 9


func _players() -> Array[PlayerState]:
	return [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState]


## The game's rules, but with infantry only, and that has FAST_POINTS movement points.
func _fast_infantry_rules() -> GameRules:
	var rules: GameRules = GameRules.load_default()
	var infantry: UnitType = rules.units.find(&"infantry").duplicate()
	infantry.movement_points = FAST_POINTS
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.unit_types = [infantry] as Array[UnitType]
	rules.units = catalog
	# The starting army may only name troops of this smaller catalog.
	rules.army = rules.army.duplicate()
	rules.army.starting_units = [&"infantry", &"infantry"] as Array[StringName]
	return rules


func test_default_rules_are_complete() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_not_null(rules.units)
	assert_not_null(rules.army)
	assert_not_null(rules.terrain)
	assert_not_null(rules.map_gen)


func test_a_match_keeps_one_set_of_rules() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), RADIUS)
	assert_not_null(state.rules)
	assert_same(state.map.catalog, state.rules.terrain, "the map uses the match's terrain")
	# Held by the state, so a later load hands out the same objects instead of new copies.
	assert_same(GameRules.load_default().units, state.rules.units)


func test_a_match_plays_with_the_rules_it_was_given() -> void:
	var rules: GameRules = _fast_infantry_rules()
	var session: GameSession = GameSession.start(SEED, _players(), RADIUS, rules)
	assert_same(session.state.rules, rules)
	var army: Army = session.state.armies_of(1)[0]
	assert_eq(army.movement_left, FAST_POINTS, "start movement from the given rules")
	army.movement_left = 0
	assert_true(session.submit(EndTurnCommand.create(1)))
	assert_true(session.submit(EndTurnCommand.create(2)))
	assert_eq(army.movement_left, FAST_POINTS, "refill from the given rules")


func test_loading_and_replaying_keep_the_given_rules() -> void:
	var rules: GameRules = _fast_infantry_rules()
	var session: GameSession = GameSession.start(SEED, _players(), RADIUS, rules)
	assert_true(session.submit(EndTurnCommand.create(1)))
	var data: Dictionary = session.state.to_dict()
	assert_true(GameState.is_valid_dict(data, rules))
	assert_same(GameState.from_dict(data, rules).rules, rules)
	var replayed: GameSession = GameSession.replay(session.get_initial_state(), session.get_history(), rules)
	assert_same(replayed.state.rules, rules)
	assert_eq(replayed.state.to_dict(), data)
