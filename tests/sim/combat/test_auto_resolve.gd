extends GutTest
## The computed battle (ADR 0015, question A). Only basics are checked: it ends, it is
## repeatable, its result is legal, and a clearly stronger army wins. No tight bounds on
## win rates: balance comes later.

const ME: int = BattleTestWorld.ME
const SEEDS: int = 40


func _figures_left(figures: Array[int]) -> int:
	var total: int = 0
	for left: int in figures:
		total += left
	return total


## A troop that exists only here, to show a new troop needs no change to the calculation.
func _rules_with_war_dog() -> GameRules:
	var bite: AttackAbility = AttackAbility.new()
	bite.id = &"bite"
	bite.range_max = 150
	bite.interval_steps = 8
	bite.accuracy_percent = 80
	bite.damage = 9
	bite.effectiveness = {&"gun": 150}
	var profile: UnitBattleProfile = UnitBattleProfile.new()
	profile.figures = 3
	profile.hit_points_per_figure = 70
	profile.speed = 50
	profile.radius = 60
	profile.tags = [&"beast"] as Array[StringName]
	profile.abilities = [bite] as Array[BattleAbility]
	var war_dog: UnitType = UnitType.new()
	war_dog.id = &"war_dog"
	war_dog.movement_points = 4
	war_dog.sight_radius = 2
	war_dog.battle = profile
	var rules: GameRules = GameRules.load_default()
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.unit_types = rules.units.unit_types.duplicate()
	catalog.unit_types.append(war_dog)
	rules.units = catalog
	return rules


func test_same_battle_gives_the_same_result() -> void:
	var first: GameState = BattleTestWorld.with_battle(7, [&"infantry", &"cavalry"], [&"infantry", &"artillery"])
	var second: GameState = BattleTestWorld.with_battle(7, [&"infantry", &"cavalry"], [&"infantry", &"artillery"])
	assert_eq(AutoResolve.resolve(first).to_dict(), AutoResolve.resolve(second).to_dict())
	assert_eq(AutoResolve.resolve(first).to_dict(), AutoResolve.resolve(first).to_dict(), "asking twice changes nothing")


func test_result_depends_on_the_seed() -> void:
	var results: Dictionary[String, bool] = {}
	for seed_value: int in range(1, SEEDS + 1):
		var state: GameState = BattleTestWorld.with_battle(seed_value, [&"infantry", &"infantry"], [&"infantry", &"infantry"])
		results[JSON.stringify(AutoResolve.resolve(state).to_dict())] = true
	assert_gt(results.size(), 1, "some randomness is part of the calculation")


func test_calculation_leaves_the_match_random_stream_alone() -> void:
	var state: GameState = BattleTestWorld.with_battle(3, [&"infantry"], [&"cavalry"])
	var before: Dictionary = state.rng.to_dict()
	AutoResolve.resolve(state)
	assert_eq(state.rng.to_dict(), before)


func test_every_mix_of_troops_ends_with_a_legal_result() -> void:
	# Armies are put together by the player, so any mix must work, single troops included.
	var mixes: Array[Array] = [
		[&"infantry"], [&"cavalry"], [&"artillery"], [&"mountain_infantry"],
		[&"cavalry", &"cavalry"], [&"artillery", &"artillery", &"artillery", &"artillery"],
		[&"infantry", &"infantry", &"cavalry", &"artillery"],
	]
	for attacker_mix: Array in mixes:
		for defender_mix: Array in mixes:
			var state: GameState = BattleTestWorld.with_battle(5, attacker_mix, defender_mix)
			var result: BattleResolvedCommand = AutoResolve.resolve(state)
			assert_true(result.validate(state), "%s against %s: %s" % [attacker_mix, defender_mix, result.to_dict()])
			assert_ne(result.outcome, BattleOutcome.ATTACKER_RETREATED, "%s against %s ran into the round limit" % [attacker_mix, defender_mix])


func test_clearly_stronger_army_wins() -> void:
	var attacker_wins: int = 0
	var defender_wins: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var strong_attacker: GameState = BattleTestWorld.with_battle(seed_value, [&"infantry", &"infantry", &"infantry", &"infantry"], [&"infantry"])
		if AutoResolve.resolve(strong_attacker).outcome == BattleOutcome.ATTACKER_WON:
			attacker_wins += 1
		var strong_defender: GameState = BattleTestWorld.with_battle(seed_value, [&"infantry"], [&"infantry", &"infantry", &"infantry", &"infantry"])
		if AutoResolve.resolve(strong_defender).outcome == BattleOutcome.DEFENDER_WON:
			defender_wins += 1
	assert_eq(attacker_wins, SEEDS, "four troops against one of the same kind")
	assert_eq(defender_wins, SEEDS)


func test_winner_pays_for_the_victory() -> void:
	var state: GameState = BattleTestWorld.with_battle(2, [&"infantry", &"infantry"], [&"infantry"])
	var result: BattleResolvedCommand = AutoResolve.resolve(state)
	assert_eq(result.outcome, BattleOutcome.ATTACKER_WON)
	assert_lt(_figures_left(result.attacker_figures), 16, "the loser fought back")
	assert_gt(_figures_left(result.attacker_figures), 0)


func test_strengths_against_tags_count() -> void:
	# The sabre is twice as good against guns, the cannon no better than usual against riders.
	var cavalry_beats_guns: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var state: GameState = BattleTestWorld.with_battle(seed_value, [&"cavalry"], [&"artillery"])
		if AutoResolve.resolve(state).outcome == BattleOutcome.ATTACKER_WON:
			cavalry_beats_guns += 1
	assert_gt(cavalry_beats_guns, SEEDS / 2)


func test_terrain_protects_the_defender() -> void:
	var map: HexMap = BattleTestWorld.state().map
	var origin: Vector2i = Vector2i.ZERO
	var hex: Vector2i = Vector2i(1, 0)
	assert_eq(AutoResolve.defender_bonus_percent(map, origin, hex), 0, "open flat land")
	map.set_forest(hex, true)
	var forest: int = AutoResolve.defender_bonus_percent(map, origin, hex)
	assert_gt(forest, 0)
	map.set_relief(hex, &"hills")
	var forest_hills: int = AutoResolve.defender_bonus_percent(map, origin, hex)
	assert_gt(forest_hills, forest)
	map.set_river(origin, hex, true)
	assert_gt(AutoResolve.defender_bonus_percent(map, origin, hex), forest_hills, "bonuses add up")
	assert_eq(AutoResolve.defender_bonus_percent(map, Vector2i(2, -1), hex), forest_hills, "the river only counts if crossed")


func test_protected_defender_loses_fewer_figures() -> void:
	var open_left: int = 0
	var covered_left: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var open: GameState = BattleTestWorld.state(seed_value)
		var covered: GameState = BattleTestWorld.state(seed_value)
		covered.map.set_forest(Vector2i(1, 0), true)
		covered.map.set_river(Vector2i.ZERO, Vector2i(1, 0), true)
		for state: GameState in [open, covered]:
			var attacker: Army = BattleTestWorld.army(state, ME, Vector2i.ZERO, [&"infantry"])
			BattleTestWorld.army(state, BattleTestWorld.OTHER, Vector2i(1, 0), [&"infantry"])
			AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(state)
		open_left += _figures_left(AutoResolve.resolve(open).defender_figures)
		covered_left += _figures_left(AutoResolve.resolve(covered).defender_figures)
	assert_gt(covered_left, open_left)


func test_made_up_troop_is_computed_without_new_code() -> void:
	var rules: GameRules = _rules_with_war_dog()
	var state: GameState = BattleTestWorld.with_battle(9, [&"war_dog", &"war_dog"], [&"artillery"], rules)
	var result: BattleResolvedCommand = AutoResolve.resolve(state)
	assert_true(result.validate(state))
	assert_eq(result.outcome, BattleOutcome.ATTACKER_WON, "six dogs that are good against guns beat two guns")


func test_correction_value_changes_a_troops_strength() -> void:
	var rules: GameRules = _rules_with_war_dog()
	var weak: UnitBattleProfile = rules.units.find(&"war_dog").battle
	weak.auto_resolve_percent = 1
	var state: GameState = BattleTestWorld.with_battle(9, [&"war_dog", &"war_dog"], [&"artillery"], rules)
	assert_eq(AutoResolve.resolve(state).outcome, BattleOutcome.DEFENDER_WON)
