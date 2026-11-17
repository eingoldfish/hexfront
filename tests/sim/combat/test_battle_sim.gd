extends GutTest
## The played battle as a simulation (ADR 0015). Basics only: battles end, are repeatable,
## obey orders and keep to the ground. No bounds on who wins or how long it takes.

const ATTACKER: int = BattleFigure.ATTACKER
const DEFENDER: int = BattleFigure.DEFENDER
const ME: int = BattleTestWorld.ME


func _fingerprint(battle: BattleSim) -> String:
	var text: String = "%s@%d:" % [battle.outcome, battle.step_count]
	for figure: BattleFigure in battle.figures:
		text += "%d,%d,%d,%d;" % [figure.position.x, figure.position.y, figure.hit_points, int(figure.is_alive)]
	return text


# --- From the world map and back ---


func test_battle_is_set_up_from_the_pending_battle() -> void:
	var state: GameState = BattleTestWorld.with_battle(4, [&"infantry", &"cavalry"], [&"artillery"])
	var battle: BattleSim = BattleSim.from_state(state)
	assert_eq(battle.living_of(ATTACKER).size(), 8 + 5, "one figure per figure of the army")
	assert_eq(battle.living_of(DEFENDER).size(), 2)
	assert_eq(battle.figures_left(ATTACKER), [8, 5] as Array[int])
	# with_battle() attacks (1, 0) from (0, 0): the attacker comes from the west.
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_lt(figure.position.x, -2500, "the attacker starts on the side they came from")
	for figure: BattleFigure in battle.living_of(DEFENDER):
		assert_lt(BattleSim.distance(figure.position, Vector2i.ZERO), 1500, "the defender starts in the middle")


func test_setting_up_and_running_leaves_the_match_random_stream_alone() -> void:
	var state: GameState = BattleTestWorld.with_battle(4, [&"infantry"], [&"infantry"])
	var before: Dictionary = state.rng.to_dict()
	BattleSimFixture.run(BattleSim.from_state(state), 200)
	assert_eq(state.rng.to_dict(), before)


func test_nobody_starts_on_top_of_somebody_else() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry", &"infantry", &"cavalry", &"artillery"], [&"infantry", &"cavalry"])
	var taken: Dictionary[Vector2i, bool] = {}
	for figure: BattleFigure in battle.figures:
		assert_false(taken.has(figure.position), "two figures at %s" % figure.position)
		taken[figure.position] = true
		assert_true(battle.site.is_walkable(battle.site.cell_at(figure.position)))


func test_defender_on_hills_starts_on_the_plateau() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.height_steps = 1
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry", &"artillery"], BattleSimFixture.site(profile))
	for figure: BattleFigure in battle.living_of(DEFENDER):
		assert_eq(battle.site.level_at(battle.site.cell_at(figure.position)), 1)
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_eq(battle.site.level_at(battle.site.cell_at(figure.position)), 0)


func test_battle_without_orders_ends_for_every_mix_of_troops() -> void:
	# Armies are put together by the player: single troops and any mix must work.
	var mixes: Array[Array] = [
		[&"infantry"], [&"cavalry"], [&"artillery"],
		[&"infantry", &"infantry", &"cavalry", &"artillery"],
	]
	for attacker_mix: Array in mixes:
		for defender_mix: Array in mixes:
			var state: GameState = BattleTestWorld.with_battle(6, attacker_mix, defender_mix)
			var battle: BattleSim = BattleSim.from_state(state)
			assert_true(BattleSimFixture.run_to_end(battle), "%s against %s never ended" % [attacker_mix, defender_mix])
			var result: BattleResolvedCommand = battle.result_command(ME)
			assert_true(result.validate(state), "%s against %s: %s" % [attacker_mix, defender_mix, result.to_dict()])
			assert_ne(result.outcome, BattleOutcome.ATTACKER_RETREATED, "nobody ordered a retreat")


func test_same_seed_and_orders_give_the_same_battle() -> void:
	var fingerprints: Array[String] = []
	for _run: int in 2:
		var state: GameState = BattleTestWorld.with_battle(8, [&"infantry", &"cavalry"], [&"infantry", &"artillery"])
		var battle: BattleSim = BattleSim.from_state(state)
		BattleSimFixture.run(battle, 40)
		battle.give_order(BattleSimFixture.ids_of(battle, ATTACKER), BattleOrder.move_to(Vector2i(-2000, 1500)))
		BattleSimFixture.run(battle, 150)
		battle.release(BattleSimFixture.ids_of(battle, ATTACKER))
		BattleSimFixture.run_to_end(battle)
		fingerprints.append(_fingerprint(battle))
	assert_eq(fingerprints[0], fingerprints[1])


func test_different_seeds_give_different_battles() -> void:
	var first: BattleSim = BattleSim.from_state(BattleTestWorld.with_battle(1, [&"infantry"], [&"infantry"]))
	var second: BattleSim = BattleSim.from_state(BattleTestWorld.with_battle(2, [&"infantry"], [&"infantry"]))
	BattleSimFixture.run_to_end(first)
	BattleSimFixture.run_to_end(second)
	assert_ne(_fingerprint(first), _fingerprint(second))


func test_nothing_happens_after_the_end() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"cavalry"], [&"artillery"])
	assert_true(BattleSimFixture.run_to_end(battle))
	var at_end: String = _fingerprint(battle)
	BattleSimFixture.run(battle, 50)
	assert_eq(_fingerprint(battle), at_end)


func test_figures_stay_on_ground_they_can_stand_on() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.has_forest = true
	profile.height_steps = 1
	profile.river_sides[BattleSimFixture.EAST] = true
	profile.shore_sides[2] = true
	var site: BattleSite = BattleSiteGenerator.generate(profile, BattleSiteRules.load_default(), GameRng.new(5))
	var battle: BattleSim = BattleSimFixture.sim([&"infantry", &"infantry", &"cavalry", &"artillery"], [&"infantry", &"cavalry", &"artillery"], site)
	while not battle.is_over() and battle.step_count < 6000:
		battle.step()
		if battle.step_count % 7 != 0:
			continue
		for figure: BattleFigure in battle.figures:
			if figure.is_alive:
				assert_true(site.is_walkable(site.cell_at(figure.position)), "step %d: figure %d at %s" % [battle.step_count, figure.id, figure.position])
	assert_true(battle.is_over(), "the battle ends on difficult ground too")


func test_dead_figures_neither_move_nor_fight() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"])
	for figure: BattleFigure in battle.living_of(DEFENDER):
		battle.hurt(figure, 9999)
		if battle.living_of(DEFENDER).size() == 1:
			break
	var dead: Array[BattleFigure] = battle.figures.filter(func(f: BattleFigure) -> bool: return not f.is_alive)
	assert_eq(dead.size(), 7)
	var places: Array[Vector2i] = []
	for figure: BattleFigure in dead:
		places.append(figure.position)
	BattleSimFixture.run(battle, 300)
	for i: int in dead.size():
		assert_eq(dead[i].position, places[i])
		assert_eq(dead[i].hit_points, 0)


# --- Orders (ADR 0013, ADR 0017) ---


func test_held_side_stays_put_while_the_other_acts() -> void:
	var state: GameState = BattleTestWorld.with_battle(3, [&"infantry", &"cavalry"], [&"infantry"])
	var battle: BattleSim = BattleSim.from_state(state, ME)
	var mine_before: Array[Vector2i] = BattleSimFixture.positions(battle, ATTACKER)
	var theirs_before: Array[Vector2i] = BattleSimFixture.positions(battle, DEFENDER)
	BattleSimFixture.run(battle, 60)
	assert_eq(BattleSimFixture.positions(battle, ATTACKER), mine_before, "the player's figures wait for orders")
	assert_ne(BattleSimFixture.positions(battle, DEFENDER), theirs_before, "the bot's figures act at once")


func test_released_figures_act_on_their_own() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var before: Array[Vector2i] = BattleSimFixture.positions(battle, ATTACKER)
	BattleSimFixture.run(battle, 30)
	assert_eq(BattleSimFixture.positions(battle, ATTACKER), before)
	battle.release(BattleSimFixture.ids_of(battle, ATTACKER))
	BattleSimFixture.run(battle, 30)
	assert_ne(BattleSimFixture.positions(battle, ATTACKER), before)
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_null(figure.order)


func test_move_order_spreads_figures_around_the_point_and_they_stay() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var point: Vector2i = Vector2i(3500, -3000)
	battle.give_order(BattleSimFixture.ids_of(battle, ATTACKER), BattleOrder.move_to(point))
	battle.step()
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_true(figure.has_goal, "an order takes effect at once")
	BattleSimFixture.run(battle, 400)
	var places: Dictionary[Vector2i, bool] = {}
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_lt(BattleSim.distance(figure.position, point), 600, "figure %d arrived" % figure.id)
		places[figure.order.point] = true
	assert_eq(places.size(), 8, "everyone has a place of their own")
	var arrived: Array[Vector2i] = BattleSimFixture.positions(battle, ATTACKER)
	BattleSimFixture.run(battle, 100)
	assert_eq(BattleSimFixture.positions(battle, ATTACKER), arrived, "they stay and do not run after anyone")


func test_single_figure_can_be_sent_off_alone() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"cavalry"], [&"infantry"], null, true, true)
	var rider: BattleFigure = battle.living_of(ATTACKER)[0]
	var others: Array[BattleFigure] = battle.living_of(ATTACKER).filter(func(f: BattleFigure) -> bool: return f != rider)
	var before: Array[Vector2i] = []
	for figure: BattleFigure in others:
		before.append(figure.position)
	battle.give_order([rider.id] as Array[int], BattleOrder.move_to(Vector2i(4000, 3500)))
	BattleSimFixture.run(battle, 200)
	assert_lt(BattleSim.distance(rider.position, Vector2i(4000, 3500)), 200)
	for i: int in others.size():
		# The rider may have brushed past them, but they kept their places.
		assert_lt(BattleSim.distance(others[i].position, before[i]), 150, "figure %d did not come along" % others[i].id)


func test_attack_order_aims_at_the_named_troop_and_ends_with_it() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry", &"infantry"], [&"infantry", &"artillery"], null, true, true)
	var mine: Array[int] = BattleSimFixture.ids_of(battle, ATTACKER)
	battle.give_order(mine, BattleOrder.attack(DEFENDER, 1))
	BattleSimFixture.run(battle, 20)
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_eq(battle.figure(figure.target_id).unit_index, 1, "the guns, not the infantry standing nearer")
		assert_true(figure.has_goal, "and they go after them")
	for figure: BattleFigure in battle.living_of(DEFENDER):
		if figure.unit_index == 1:
			battle.hurt(figure, 9999)
	assert_eq(battle.figures_left(DEFENDER)[1], 0)
	BattleSimFixture.run(battle, 10)
	for figure: BattleFigure in battle.living_of(ATTACKER):
		assert_null(figure.order, "order done: the figure is free again")
		assert_eq(battle.figure(figure.target_id).unit_index, 0, "and turns to whoever is left")


func test_orders_to_the_dead_are_ignored() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var victim: BattleFigure = battle.living_of(ATTACKER)[0]
	battle.hurt(victim, 9999)
	battle.give_order([victim.id, 9999] as Array[int], BattleOrder.move_to(Vector2i.ZERO))
	battle.release([victim.id, -3] as Array[int])
	assert_eq(victim.order.point, victim.position, "still the order it died with")


func test_retreat_ends_the_battle_at_a_price() -> void:
	var state: GameState = BattleTestWorld.with_battle(3, [&"infantry", &"infantry"], [&"infantry"])
	var battle: BattleSim = BattleSim.from_state(state, ME)
	BattleSimFixture.run(battle, 20)
	battle.retreat()
	assert_true(battle.is_over())
	assert_eq(battle.outcome, BattleOutcome.ATTACKER_RETREATED)
	var left: Array[int] = battle.figures_left(ATTACKER)
	assert_eq(left[0] + left[1], 16 - 16 * battle.rules.retreat_loss_percent / 100)
	assert_gt(left[0], 0, "the loss is spread over the army")
	assert_gt(left[1], 0)
	assert_true(battle.result_command(ME).validate(state))


func test_last_figure_gets_away_on_retreat() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var mine: Array[BattleFigure] = battle.living_of(ATTACKER)
	for i: int in range(1, mine.size()):
		battle.hurt(mine[i], 9999)
	battle.retreat()
	assert_eq(battle.living_of(ATTACKER).size(), 1)


# --- Ground, sight and shots ---


func test_way_up_a_plateau_leads_over_a_ramp() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.height_steps = 1
	var site: BattleSite = BattleSimFixture.site(profile, 3)
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [], site, true)
	var walker: BattleFigure = battle.living_of(ATTACKER)[0]
	assert_false(BattleNavigator.new(site).is_line_walkable(walker.position, Vector2i.ZERO), "test setup: a wall is in the way")
	battle.give_order([walker.id] as Array[int], BattleOrder.move_to(Vector2i.ZERO))
	var used_ramp: bool = false
	for _step: int in 900:
		battle.step()
		used_ramp = used_ramp or site.is_ramp(site.cell_at(walker.position))
	assert_lt(BattleSim.distance(walker.position, Vector2i.ZERO), 200, "arrived on top")
	assert_eq(site.level_at(site.cell_at(walker.position)), 1)
	assert_true(used_ramp)


func test_figure_sent_into_water_goes_to_the_nearest_place_it_can_stand() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.shore_sides[3] = true
	var site: BattleSite = BattleSimFixture.site(profile)
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [], site, true)
	var walker: BattleFigure = battle.living_of(ATTACKER)[0]
	var in_the_water: Vector2i = Vector2i(-6500, 0)
	assert_false(site.is_walkable(site.cell_at(in_the_water)), "test setup")
	battle.give_order([walker.id] as Array[int], BattleOrder.move_to(in_the_water))
	BattleSimFixture.run(battle, 700)
	assert_false(walker.has_goal, "it arrived and stands")
	assert_true(site.is_walkable(site.cell_at(walker.position)))
	assert_lt(BattleSim.distance(walker.position, in_the_water), 1600, "at the shore, as near as it gets")


func test_no_way_at_all_makes_a_figure_stand_instead_of_hang() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.height_steps = 1
	var site: BattleSite = BattleSimFixture.site(profile, 3)
	# Close every ramp: the plateau can no longer be reached.
	var water: int = site.rules.terrain_index(site.rules.water_terrain_id)
	for row: int in site.rows:
		for column: int in site.columns:
			if site.is_ramp(Vector2i(column, row)):
				site.set_terrain(Vector2i(column, row), water)
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [], site, true)
	var walker: BattleFigure = battle.living_of(ATTACKER)[0]
	var start: Vector2i = walker.position
	walker.order = BattleOrder.move_to(Vector2i.ZERO)
	BattleSimFixture.run(battle, 50)
	assert_false(walker.has_goal)
	assert_eq(walker.position, start)


func test_forest_between_two_points_blocks_sight() -> void:
	var site: BattleSite = BattleSimFixture.site()
	var forest: int = site.rules.terrain_index(site.rules.forest_terrain_id)
	for row: int in site.rows:
		for column: int in range(33, 37):
			if site.is_inside(Vector2i(column, row)):
				site.set_terrain(Vector2i(column, row), forest)
	var battle: BattleSim = BattleSim.new(site, BattleRules.load_default(), GameRng.new(1))
	assert_false(battle.has_line_of_sight(Vector2i(-3000, 0), Vector2i(3000, 0)), "through the wood")
	assert_true(battle.has_line_of_sight(Vector2i(-3000, 0), Vector2i(-1500, 2000)), "on the same side")
	assert_true(battle.has_line_of_sight(Vector2i(-3000, 0), Vector2i(-500, 0)), "at a figure at the edge of the wood")
	assert_true(battle.has_line_of_sight(Vector2i(-500, 0), Vector2i(-3000, 0)), "and out from the edge")
	assert_false(battle.has_line_of_sight(Vector2i(-3000, 0), Vector2i(100, 0)), "but not at one deep inside")
	assert_gt(battle.cover_percent_at(Vector2i(100, 0)), 0)
	assert_eq(battle.cover_percent_at(Vector2i(-3000, 0)), 0)


func test_square_root_is_exact() -> void:
	for value: int in [0, 1, 2, 3, 4, 15, 16, 17, 99, 100, 101, 999_999, 1_000_000, 123_456_789_012]:
		var root: int = BattleSim.isqrt(value)
		assert_true(root * root <= value and (root + 1) * (root + 1) > value, "isqrt(%d) = %d" % [value, root])


# --- The attack block in a battle (ADR 0016) ---


func _attack(range_max: int, blast: int = 0, flight: int = 0) -> AttackAbility:
	var attack: AttackAbility = AttackAbility.new()
	attack.id = &"test_shot"
	attack.range_max = range_max
	attack.interval_steps = 30
	attack.accuracy_percent = 100
	attack.damage = 15
	attack.blast_radius = blast
	attack.flight_steps = flight
	return attack


func test_cover_and_long_range_lower_the_chance_to_hit() -> void:
	var attack: AttackAbility = _attack(1000)
	attack.accuracy_percent = 80
	var rules: BattleRules = BattleRules.load_default()
	assert_eq(attack.hit_chance_percent(300, 0, rules), 80)
	assert_eq(attack.hit_chance_percent(300, 50, rules), 40, "a target in cover")
	assert_lt(attack.hit_chance_percent(900, 0, rules), 80, "at the far end of the range")
	assert_lt(attack.hit_chance_percent(900, 50, rules), attack.hit_chance_percent(900, 0, rules))


func test_figure_attacks_only_standing_in_range_and_with_a_target() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var shooter: BattleFigure = battle.living_of(ATTACKER)[0]
	var victim: BattleFigure = battle.living_of(DEFENDER)[0]
	var attack: AttackAbility = _attack(1000)
	shooter.target_id = BattleFigure.NO_TARGET
	shooter.still_steps = 5
	assert_eq(attack.use(shooter, battle), 0, "no target")
	shooter.target_id = victim.id
	assert_eq(attack.use(shooter, battle), 0, "out of range")
	shooter.position = victim.position + Vector2i(500, 0)
	shooter.still_steps = 0
	assert_eq(attack.use(shooter, battle), 0, "still moving")
	shooter.still_steps = 1
	assert_eq(attack.use(shooter, battle), 30, "used: ready again after its interval")
	assert_eq(victim.hit_points, victim.profile.hit_points_per_figure - 15)
	shooter.target_id = battle.living_of(ATTACKER)[1].id
	assert_eq(attack.use(shooter, battle), 0, "never at one's own side")


func test_single_shot_hits_one_figure_an_area_shot_everyone_near() -> void:
	for blast: int in [0, 400]:
		var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
		var shooter: BattleFigure = battle.living_of(ATTACKER)[0]
		var victim: BattleFigure = battle.living_of(DEFENDER)[0]
		shooter.position = victim.position + Vector2i(500, 0)
		shooter.target_id = victim.id
		shooter.still_steps = 3
		_attack(1000, blast).use(shooter, battle)
		var hurt: int = 0
		for figure: BattleFigure in battle.living_of(DEFENDER):
			if figure.hit_points < figure.profile.hit_points_per_figure:
				hurt += 1
		if blast == 0:
			assert_eq(hurt, 1)
		else:
			assert_gt(hurt, 1, "figures standing close together are all hit")
		for figure: BattleFigure in battle.living_of(ATTACKER):
			assert_eq(figure.hit_points, figure.profile.hit_points_per_figure, "never one's own side")


func test_shot_with_flight_time_lands_later() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"], null, true, true)
	var shooter: BattleFigure = battle.living_of(ATTACKER)[0]
	var victim: BattleFigure = battle.living_of(DEFENDER)[0]
	shooter.position = victim.position + Vector2i(500, 0)
	shooter.target_id = victim.id
	shooter.still_steps = 3
	_attack(1000, 0, 6).use(shooter, battle)
	assert_eq(victim.hit_points, victim.profile.hit_points_per_figure, "still in the air")
	assert_eq(battle.effects.size(), 1)
	assert_eq(battle.effects[0].kind, BattleEffect.SHOT)
	assert_eq(battle.effects[0].flight_steps, 6)
	BattleSimFixture.run(battle, 7)
	assert_lt(victim.hit_points, victim.profile.hit_points_per_figure)


# --- A troop that exists only here (ADR 0016) ---


func test_made_up_troop_fights_without_any_new_code() -> void:
	var bite: AttackAbility = _attack(160)
	bite.id = &"bite"
	bite.accuracy_percent = 80
	bite.interval_steps = 8
	var always_attack: BehaviorRule = BehaviorRule.new()
	always_attack.action = AttackNearestAction.new()
	var pack: FigureBehavior = FigureBehavior.new()
	pack.rules = [always_attack] as Array[BehaviorRule]
	var profile: UnitBattleProfile = UnitBattleProfile.new()
	profile.figures = 4
	profile.hit_points_per_figure = 60
	profile.speed = 55
	profile.radius = 50
	profile.tags = [&"beast"] as Array[StringName]
	profile.abilities = [bite] as Array[BattleAbility]
	profile.behavior = pack
	var war_dog: UnitType = UnitType.new()
	war_dog.id = &"war_dog"
	war_dog.battle = profile
	assert_eq(", ".join(profile.problems()), "")
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.unit_types = UnitCatalog.load_default().unit_types.duplicate()
	catalog.unit_types.append(war_dog)
	var battle: BattleSim = BattleSimFixture.sim([&"war_dog", &"war_dog"], [&"artillery"], null, false, false, catalog)
	assert_true(BattleSimFixture.run_to_end(battle))
	assert_eq(battle.outcome, BattleOutcome.ATTACKER_WON, "eight dogs against two guns")
