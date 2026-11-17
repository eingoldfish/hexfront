extends GutTest
## Computed battles (ADR 0010): the same simulation with the battle AI on both sides.
## Also the balance checks for the three troops of the first era.

const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER
const RUNS: int = 40
const INF: StringName = &"infantry"
const MG: StringName = &"machine_gun"
const ART: StringName = &"artillery"

var _rules: GameRules


func before_each() -> void:
	_rules = GameRules.load_default()


## A battle on open ground: the sides face each other across the arena, squads in a column.
func _battle(attackers: Array[StringName], defenders: Array[StringName], seed_value: int, rules: BattleRules = null) -> BattleSim:
	var battle_rules: BattleRules = rules if rules != null else _rules.battle
	var arena: BattleArena = BattleArena.create(battle_rules.arena_width, battle_rules.arena_height)
	var sim: BattleSim = BattleSim.create(battle_rules, arena, GameRng.new(seed_value))
	for i: int in attackers.size():
		var type: UnitType = _rules.units.find(attackers[i])
		sim.add_squad(A, type, type.max_hit_points(), Vector2i(500, 700 + 600 * i))
	for i: int in defenders.size():
		var type: UnitType = _rules.units.find(defenders[i])
		sim.add_squad(D, type, type.max_hit_points(), Vector2i(5500, 700 + 600 * i))
	return sim


## Attacker wins in percent and average length in seconds over RUNS battles. Fails the test
## if a battle only ended through the step limit.
func _series(attackers: Array[StringName], defenders: Array[StringName]) -> Vector2i:
	var wins: int = 0
	var steps: int = 0
	for run: int in RUNS:
		var outcome: BattleOutcome = AutoResolve.run(_battle(attackers, defenders, run))
		assert_false(outcome.attacker_retreated, "%s vs %s (seed %d) found no end" % [attackers, defenders, run])
		if outcome.winner_side == A:
			wins += 1
		steps += outcome.steps
	@warning_ignore("integer_division")
	return Vector2i(wins * 100 / RUNS, steps / RUNS / _rules.battle.steps_per_second)


func test_a_computed_battle_ends_with_a_winner_and_plausible_losses() -> void:
	var sim: BattleSim = _battle([INF, INF, MG, ART] as Array[StringName], [INF, INF, MG, ART] as Array[StringName], 1)
	var outcome: BattleOutcome = AutoResolve.run(sim)
	assert_true(sim.is_over())
	assert_true(outcome.winner_side == A or outcome.winner_side == D)
	assert_false(outcome.attacker_retreated)
	assert_eq(outcome.hit_points.size(), 8)
	var loser_alive: int = 0
	var winner_alive: int = 0
	for squad: BattleSquad in sim.squads:
		assert_between(outcome.hit_points[squad.id], 0, squad.type.max_hit_points())
		if outcome.hit_points[squad.id] > 0:
			if squad.side == outcome.winner_side:
				winner_alive += 1
			else:
				loser_alive += 1
	assert_eq(loser_alive, 0, "the loser is destroyed")
	assert_gt(winner_alive, 0)


func test_same_seed_same_battle_other_seed_other_battle() -> void:
	var line_up: Array[StringName] = [INF, INF, MG, ART]
	var first: BattleOutcome = AutoResolve.run(_battle(line_up, line_up, 5))
	var again: BattleOutcome = AutoResolve.run(_battle(line_up, line_up, 5))
	assert_eq(again.hit_points, first.hit_points)
	assert_eq(again.steps, first.steps)
	var differs: bool = false
	for seed_value: int in range(6, 12):
		if AutoResolve.run(_battle(line_up, line_up, seed_value)).hit_points != first.hit_points:
			differs = true
	assert_true(differs, "chance plays a part")


func test_step_limit_counts_as_the_attackers_retreat() -> void:
	var short_rules: BattleRules = _rules.battle.duplicate()
	short_rules.max_auto_steps = 20
	var sim: BattleSim = _battle([INF] as Array[StringName], [INF] as Array[StringName], 1, short_rules)
	var outcome: BattleOutcome = AutoResolve.run(sim)
	assert_eq(outcome.steps, 20)
	assert_true(outcome.attacker_retreated)
	assert_eq(outcome.winner_side, D)
	@warning_ignore("integer_division")
	var kept: int = 100 - short_rules.retreat_loss_percent
	@warning_ignore("integer_division")
	assert_eq(outcome.hit_points[sim.squads[0].id], sim.squads[0].type.max_hit_points() * kept / 100)


## The circle from ADR 0010: each troop beats one and loses to another.
func test_infantry_overruns_artillery() -> void:
	assert_gte(_series([INF] as Array[StringName], [ART] as Array[StringName]).x, 80)
	assert_lte(_series([ART] as Array[StringName], [INF] as Array[StringName]).x, 20)


func test_machine_gun_stops_infantry() -> void:
	assert_lte(_series([INF] as Array[StringName], [MG] as Array[StringName]).x, 40, "attacking a deployed machine gun")
	assert_gte(_series([MG] as Array[StringName], [INF] as Array[StringName]).x, 60)


func test_artillery_breaks_the_machine_gun() -> void:
	assert_gte(_series([ART] as Array[StringName], [MG] as Array[StringName]).x, 80)
	assert_lte(_series([MG] as Array[StringName], [ART] as Array[StringName]).x, 20)


func test_equal_armies_have_even_chances_and_fight_for_about_two_minutes() -> void:
	var mixed: Vector2i = _series([INF, INF, MG, ART] as Array[StringName], [INF, INF, MG, ART] as Array[StringName])
	assert_between(mixed.x, 20, 80, "mixed armies: attacker wins %d %%" % mixed.x)
	assert_between(mixed.y, 45, 180, "mixed armies: %d s" % mixed.y)
	var rifles: Vector2i = _series([INF, INF, INF, INF] as Array[StringName], [INF, INF, INF, INF] as Array[StringName])
	assert_between(rifles.x, 20, 80, "infantry only: attacker wins %d %%" % rifles.x)
	assert_between(rifles.y, 45, 180, "infantry only: %d s" % rifles.y)
