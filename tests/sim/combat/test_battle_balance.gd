extends GutTest
## Balance on real arenas (ADR 0010): battles started from the world map, on every kind of
## tile, computed with the battle AI on both sides. Fixed seeds, so the numbers are stable.

const ME: int = 1
const OTHER: int = 2
const RUNS: int = 40
const INF: StringName = &"infantry"
const MG: StringName = &"machine_gun"
const ART: StringName = &"artillery"
const MIXED: Array[StringName] = [INF, INF, MG, ART]
const RIFLES: Array[StringName] = [INF, INF, INF, INF]


## Attacker wins in percent (x) and average length in seconds (y) over RUNS battles on a tile
## with this terrain. Fails if a battle only ended through the step limit.
func _series(attackers: Array[StringName], defenders: Array[StringName], forest: bool, hills: bool, river: bool) -> Vector2i:
	var wins: int = 0
	var steps: int = 0
	var steps_per_second: int = 1
	for run: int in RUNS:
		var state: GameState = GameState.new()
		state.players = [PlayerState.create(ME, "A", false), PlayerState.create(OTHER, "B", true)] as Array[PlayerState]
		state.rng = GameRng.new(1000 + run)
		state.map = HexMap.create(4, state.rules.terrain)
		for hex: Vector2i in state.map.all_hexes():
			state.map.set_climate(hex, &"grassland")
		var target: Vector2i = Vector2i(1, 0)
		state.map.set_forest(target, forest)
		if hills:
			state.map.set_relief(target, &"hills")
		state.map.set_river(Vector2i.ZERO, target, river)
		FogOfWar.reveal_all(state, ME)
		var army: Army = state.add_army(ME, Vector2i.ZERO, attackers)
		state.add_army(OTHER, target, defenders)
		AttackArmyCommand.create(ME, army.id, target).apply(state)
		var outcome: BattleOutcome = AutoResolve.run(BattleSetup.create(state).sim)
		assert_false(outcome.attacker_retreated, "seed %d found no end" % (1000 + run))
		if outcome.winner_side == BattleSim.ATTACKER:
			wins += 1
		steps += outcome.steps
		steps_per_second = state.rules.battle.steps_per_second
	@warning_ignore("integer_division")
	return Vector2i(wins * 100 / RUNS, steps / RUNS / steps_per_second)


func test_equal_armies_are_even_on_every_kind_of_tile() -> void:
	var tiles: Dictionary[String, Array] = {
		"open": [false, false, false],
		"forest": [true, false, false],
		"hills": [false, true, false],
		"river": [false, false, true],
		"forest, hills and river": [true, true, true],
	}
	for tile: String in tiles:
		var terrain: Array = tiles[tile]
		var result: Vector2i = _series(MIXED, MIXED, terrain[0], terrain[1], terrain[2])
		assert_between(result.x, 25, 75, "%s: attacker wins %d %%" % [tile, result.x])
		assert_between(result.y, 45, 180, "%s: %d s" % [tile, result.y])


func test_the_circle_holds_on_real_arenas() -> void:
	assert_gte(_series([INF] as Array[StringName], [ART] as Array[StringName], false, false, false).x, 80, "infantry overruns artillery")
	assert_lte(_series([INF] as Array[StringName], [MG] as Array[StringName], false, false, false).x, 35, "the machine gun stops infantry")
	assert_gte(_series([ART] as Array[StringName], [MG] as Array[StringName], false, false, false).x, 65, "artillery breaks the machine gun")


func test_a_mixed_army_holds_its_ground_against_infantry_alone() -> void:
	var open_ground: int = _series(RIFLES, MIXED, false, false, false).x
	assert_between(open_ground, 30, 75, "four infantry attacking a mixed army win %d %%" % open_ground)


func test_high_ground_helps_the_defender() -> void:
	var open_ground: int = _series(RIFLES, MIXED, false, false, false).x
	var uphill: int = _series(RIFLES, MIXED, false, true, false).x
	assert_lt(uphill, open_ground, "attacking uphill: %d %%, on open ground: %d %%" % [uphill, open_ground])
