extends GutTest
## Ranged weapons on the world map and in support of battles (ADR 0028).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER

var _state: GameState


func before_each() -> void:
	_state = BattleTestWorld.state()


func _army(owner: int, hex: Vector2i, types: Array) -> Army:
	return BattleTestWorld.army(_state, owner, hex, types)


func _strike(army: Army, target: Vector2i) -> RangedStrikeCommand:
	return RangedStrikeCommand.create(army.owner_id, army.id, target)


func _figures(army: Army) -> int:
	return army.figure_count()


# --- Data ---


func test_artillery_fires_two_tiles_with_the_accuracy_of_its_cannon() -> void:
	var units: UnitCatalog = _state.rules.units
	var artillery: UnitType = units.find(&"artillery")
	assert_true(artillery.has_ranged_strike())
	assert_eq(artillery.ranged_strike_range, 2)
	assert_eq(artillery.ranged_strike_accuracy(), 60, "one source for the battle and the map (CLAUDE.md rule 5)")
	assert_eq(artillery.ranged_strike_kills_against([&"foot"] as Array[StringName]), 2)
	assert_eq(artillery.ranged_strike_kills_against([&"mounted"] as Array[StringName]), 1)
	for type_id: StringName in [&"infantry", &"cavalry", &"mountain_infantry", &"militia"]:
		assert_false(units.find(type_id).has_ranged_strike(), String(type_id))


# --- Who may fire at what ---


func test_an_army_with_guns_fires_at_enemies_it_sees_within_range() -> void:
	var guns: Army = _army(ME, Vector2i.ZERO, [&"artillery", &"infantry"])
	_army(OTHER, Vector2i(2, 0), [&"infantry"])
	_army(OTHER, Vector2i(3, 0), [&"infantry"])
	_army(ME, Vector2i(0, 1), [&"infantry"])
	assert_eq(RangedStrike.targets(_state, guns), [Vector2i(2, 0)] as Array[Vector2i], "two tiles, not three, not my own")
	assert_true(_strike(guns, Vector2i(2, 0)).validate(_state))
	assert_false(_strike(guns, Vector2i(3, 0)).validate(_state))
	assert_false(_strike(guns, Vector2i(0, 1)).validate(_state))


func test_an_army_without_guns_cannot_fire() -> void:
	var foot: Army = _army(ME, Vector2i.ZERO, [&"infantry"])
	_army(OTHER, Vector2i(1, 0), [&"infantry"])
	assert_false(_strike(foot, Vector2i(1, 0)).validate(_state))


## Firing and moving exclude each other (ADR 0028, D), and guns fire once per round.
func test_firing_and_moving_exclude_each_other() -> void:
	var guns: Army = _army(ME, Vector2i.ZERO, [&"artillery"])
	_army(OTHER, Vector2i(2, 0), [&"infantry", &"infantry"])
	guns.movement_left -= 1
	assert_false(_strike(guns, Vector2i(2, 0)).validate(_state), "it has moved")
	guns.movement_left = guns.movement_points(_state.rules.units)
	_strike(guns, Vector2i(2, 0)).apply(_state)
	assert_eq(guns.movement_left, 0, "after firing it stays where it is")
	assert_eq(guns.fired_in_round, _state.turn)
	guns.movement_left = guns.movement_points(_state.rules.units)
	assert_false(_strike(guns, Vector2i(2, 0)).validate(_state), "once per round")
	_state.turn += 1
	assert_true(_strike(guns, Vector2i(2, 0)).validate(_state), "next round again")


func test_only_in_the_own_turn_and_not_during_a_battle() -> void:
	var guns: Army = _army(OTHER, Vector2i.ZERO, [&"artillery"])
	_army(ME, Vector2i(2, 0), [&"infantry"])
	assert_false(_strike(guns, Vector2i(2, 0)).validate(_state), "not OTHER's turn")
	var mine: Army = _army(ME, Vector2i(-2, 0), [&"artillery"])
	_army(OTHER, Vector2i(-4, 0), [&"infantry"])
	var attacker: Army = _army(ME, Vector2i(3, -3), [&"infantry"])
	_army(OTHER, Vector2i(4, -3), [&"infantry"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(4, -3)).apply(_state)
	assert_false(_strike(mine, Vector2i(-4, 0)).validate(_state), "a battle is waiting for its result")


# --- Damage ---


func test_hits_kill_figures_and_infantry_loses_two_per_hit() -> void:
	var lost_foot: int = 0
	var lost_horse: int = 0
	for seed_value: int in 40:
		var rng: GameRng = GameRng.new(seed_value)
		var state: GameState = BattleTestWorld.state(seed_value)
		var guns: Army = BattleTestWorld.army(state, ME, Vector2i.ZERO, [&"artillery"])
		var foot: Army = BattleTestWorld.army(state, OTHER, Vector2i(2, 0), [&"infantry"])
		var horse: Army = BattleTestWorld.army(state, OTHER, Vector2i(0, 2), [&"cavalry"])
		lost_foot += foot.figure_count() - RangedStrike.fire(guns, foot, 2, 0, state.rules.units, rng)[0]
		lost_horse += horse.figure_count() - RangedStrike.fire(guns, horse, 2, 0, state.rules.units, rng)[0]
	# Two guns, 60 % each: about 1.2 hits a volley.
	assert_between(lost_horse, 30, 66, "about one figure a volley")
	assert_between(lost_foot, 60, 132, "about two figures a volley against infantry")


func test_cover_lowers_the_hits() -> void:
	var open: int = 0
	var walled: int = 0
	for seed_value: int in 60:
		var state: GameState = BattleTestWorld.state(seed_value)
		var guns: Army = BattleTestWorld.army(state, ME, Vector2i.ZERO, [&"artillery"])
		var target: Army = BattleTestWorld.army(state, OTHER, Vector2i(2, 0), [&"cavalry"])
		open += 5 - RangedStrike.fire(guns, target, 2, 0, state.rules.units, GameRng.new(seed_value))[0]
		walled += 5 - RangedStrike.fire(guns, target, 2, 75, state.rules.units, GameRng.new(seed_value))[0]
	assert_lt(walled, open)


func test_a_strike_is_applied_to_the_target_and_reported() -> void:
	var guns: Army = _army(ME, Vector2i.ZERO, [&"artillery", &"artillery"])
	var target: Army = _army(OTHER, Vector2i(2, 0), [&"infantry", &"cavalry"])
	var before: int = _figures(target)
	var events: Array[GameEvent] = _strike(guns, Vector2i(2, 0)).apply(_state)
	var report: RangedStrikeEvent = events[0] as RangedStrikeEvent
	assert_not_null(report)
	assert_eq(report.target_army_id, target.id)
	assert_eq(report.figures_lost, before - _figures(target))
	assert_eq(report.owner_id, ME)


func test_a_target_without_figures_leaves_the_map() -> void:
	var guns: Army = _army(ME, Vector2i.ZERO, [&"artillery", &"artillery", &"artillery", &"artillery"])
	var target: Army = _army(OTHER, Vector2i(2, 0), [&"infantry"])
	target.units[0].figures = 1
	var destroyed: bool = false
	for seed_value: int in 20:
		_state.rng = GameRng.new(seed_value)
		var events: Array[GameEvent] = _strike(guns, Vector2i(2, 0)).apply(_state)
		if events.size() > 1:
			assert_is(events[1], ArmyDestroyedEvent)
			assert_null(_state.find_army(target.id))
			destroyed = true
			break
		guns.fired_in_round = 0
		guns.movement_left = guns.movement_points(_state.rules.units)
	assert_true(destroyed)


func test_same_seed_same_strike() -> void:
	var results: Array[int] = []
	for _i: int in 2:
		var state: GameState = BattleTestWorld.state(7)
		var guns: Army = BattleTestWorld.army(state, ME, Vector2i.ZERO, [&"artillery", &"artillery"])
		var target: Army = BattleTestWorld.army(state, OTHER, Vector2i(2, 0), [&"infantry", &"infantry"])
		RangedStrikeCommand.create(ME, guns.id, Vector2i(2, 0)).apply(state)
		results.append(target.figure_count())
	assert_eq(results[0], results[1])


# --- Support in battle (ADR 0028, G and I) ---


func test_guns_in_range_support_both_sides_of_a_battle() -> void:
	var attacker: Army = _army(ME, Vector2i.ZERO, [&"infantry"])
	var my_guns: Army = _army(ME, Vector2i(-1, 0), [&"artillery"])
	var far_guns: Army = _army(ME, Vector2i(-3, 0), [&"artillery"])
	var defender: Army = _army(OTHER, Vector2i(1, 0), [&"infantry"])
	var their_guns: Army = _army(OTHER, Vector2i(3, 0), [&"artillery"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(_state)
	assert_eq(_state.pending_battle.attacker_support, [my_guns.id] as Array[int], "two tiles to the battle; the far guns are out of range")
	assert_eq(_state.pending_battle.defender_support, [their_guns.id] as Array[int])
	assert_false(_state.pending_battle.attacker_support.has(far_guns.id))
	assert_false(_state.pending_battle.supporters().has(defender.id))


func test_guns_that_fired_or_moved_do_not_support() -> void:
	var attacker: Army = _army(ME, Vector2i.ZERO, [&"infantry"])
	var fired: Army = _army(ME, Vector2i(-1, 0), [&"artillery"])
	var moved: Army = _army(ME, Vector2i(0, -1), [&"artillery"])
	var their_moved: Army = _army(OTHER, Vector2i(2, 0), [&"artillery"])
	_army(OTHER, Vector2i(1, 0), [&"infantry"])
	fired.fired_in_round = _state.turn
	moved.movement_left -= 1
	their_moved.movement_left = 0
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(_state)
	assert_eq(_state.pending_battle.attacker_support, [] as Array[int])
	assert_eq(_state.pending_battle.defender_support, [their_moved.id] as Array[int], "outside its own turn moving does not matter")


func test_the_computed_battle_uses_the_support_and_marks_it_fired() -> void:
	var weakened: int = 0
	for seed_value: int in 30:
		var with_guns: GameState = BattleTestWorld.state(seed_value)
		var attacker: Army = BattleTestWorld.army(with_guns, ME, Vector2i.ZERO, [&"infantry"])
		var guns: Army = BattleTestWorld.army(with_guns, ME, Vector2i(-1, 0), [&"artillery", &"artillery"])
		BattleTestWorld.army(with_guns, OTHER, Vector2i(1, 0), [&"infantry"])
		AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(with_guns)
		var command: BattleResolvedCommand = AutoResolve.resolve(with_guns)
		assert_eq(command.fired_army_ids, [guns.id] as Array[int])
		assert_true(command.validate(with_guns))
		command.apply(with_guns)
		assert_eq(guns.fired_in_round, with_guns.turn, "seed %d" % seed_value)
		assert_eq(guns.movement_left, 0, "supporting in its own turn ends its move")
		var without: GameState = BattleTestWorld.state(seed_value)
		var alone: Army = BattleTestWorld.army(without, ME, Vector2i.ZERO, [&"infantry"])
		BattleTestWorld.army(without, OTHER, Vector2i(1, 0), [&"infantry"])
		AttackArmyCommand.create(ME, alone.id, Vector2i(1, 0)).apply(without)
		var plain: BattleResolvedCommand = AutoResolve.resolve(without)
		if command.defender_figures[0] < plain.defender_figures[0] or command.outcome != plain.outcome:
			weakened += 1
	assert_gt(weakened, 10, "the support makes a difference")


func test_a_played_battle_may_leave_the_support_unused() -> void:
	var attacker: Army = _army(ME, Vector2i.ZERO, [&"infantry"])
	var guns: Army = _army(ME, Vector2i(-1, 0), [&"artillery"])
	_army(OTHER, Vector2i(1, 0), [&"infantry"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(_state)
	var command: BattleResolvedCommand = BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_RETREATED, [6] as Array[int], [8] as Array[int])
	command.apply(_state)
	assert_eq(guns.fired_in_round, 0)
	var stranger: Army = _army(OTHER, Vector2i(-3, 1), [&"infantry"])
	var bogus: BattleResolvedCommand = BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_RETREATED, [6] as Array[int], [8] as Array[int])
	bogus.fired_army_ids = [stranger.id] as Array[int]
	assert_false(bogus.validate(_state), "only armies that may support can be marked as fired")


# --- Saving ---


func test_strikes_and_support_survive_saving_and_replays() -> void:
	var guns: Army = _army(ME, Vector2i.ZERO, [&"artillery"])
	guns.fired_in_round = 3
	assert_eq(Army.from_dict(guns.to_dict()).fired_in_round, 3)
	var old: Dictionary = guns.to_dict()
	old.erase("fired_in_round")
	assert_true(Army.is_valid_dict(old, _state.rules.units, 8), "a save from before ranged strikes")
	assert_eq(Army.from_dict(old).fired_in_round, 0)
	var strike: Command = CommandCodec.from_dict(RangedStrikeCommand.create(ME, 4, Vector2i(2, -1)).to_dict())
	assert_is(strike, RangedStrikeCommand)
	assert_eq((strike as RangedStrikeCommand).target, Vector2i(2, -1))
	var resolved: BattleResolvedCommand = BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_WON, [3] as Array[int], [0] as Array[int])
	resolved.fired_army_ids = [5, 9] as Array[int]
	var back: BattleResolvedCommand = CommandCodec.from_dict(resolved.to_dict()) as BattleResolvedCommand
	assert_eq(back.fired_army_ids, [5, 9] as Array[int])
	var battle: PendingBattle = PendingBattle.new()
	battle.number = 1
	battle.attacker_support = [2] as Array[int]
	battle.defender_support = [7, 8] as Array[int]
	var data: Dictionary = JSON.parse_string(JSON.stringify(battle.to_dict()))
	assert_true(PendingBattle.is_valid_dict(data))
	assert_eq(PendingBattle.from_dict(data).defender_support, [7, 8] as Array[int])
	data.erase("attacker_support")
	data.erase("defender_support")
	assert_true(PendingBattle.is_valid_dict(data), "a save from before ranged strikes")
