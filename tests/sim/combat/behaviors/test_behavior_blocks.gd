extends GutTest
## The blocks figure behaviours are built from (ADR 0017), each on a small held battle
## where nothing moves unless the test says so.

const ATTACKER: int = BattleFigure.ATTACKER
const DEFENDER: int = BattleFigure.DEFENDER

var _battle: BattleSim
var _me: BattleFigure


func before_each() -> void:
	_battle = BattleSimFixture.sim([&"infantry"], [&"infantry", &"artillery"], null, true, true)
	_me = _battle.living_of(ATTACKER)[0]
	_me.order = null


func _enemy(unit_index: int) -> BattleFigure:
	for figure: BattleFigure in _battle.living_of(DEFENDER):
		if figure.unit_index == unit_index:
			return figure
	return null


func _rule(action: BehaviorAction, condition: BehaviorCondition = null) -> BehaviorRule:
	var rule: BehaviorRule = BehaviorRule.new()
	rule.action = action
	if condition != null:
		rule.conditions = [condition] as Array[BehaviorCondition]
	return rule


func test_behaviours_of_the_game_are_complete() -> void:
	for unit_type: UnitType in UnitCatalog.load_default().unit_types:
		assert_not_null(unit_type.battle.behavior, "%s would only stand around" % unit_type.id)
		assert_eq(", ".join(unit_type.battle.behavior.problems()), "", String(unit_type.id))
		var first: BehaviorRule = unit_type.battle.behavior.rules[0]
		assert_is(first.action, FollowOrderAction, "%s: orders come first" % unit_type.id)


func test_has_order() -> void:
	var condition: HasOrderCondition = HasOrderCondition.new()
	assert_false(condition.holds(_me, _battle))
	_me.order = BattleOrder.move_to(Vector2i.ZERO)
	assert_true(condition.holds(_me, _battle))


func test_enemy_in_reach_depends_on_the_figures_own_reach() -> void:
	var condition: EnemyInReachCondition = EnemyInReachCondition.new()
	assert_false(condition.holds(_me, _battle), "the enemy is far off at the start")
	_me.position = _enemy(0).position + Vector2i(_me.max_reach() - 50, 0)
	assert_true(condition.holds(_me, _battle))
	condition.tag = &"no_such_tag"
	assert_false(condition.holds(_me, _battle))


func test_enemy_with_tag_and_enemy_closer_than() -> void:
	var with_tag: EnemyWithTagCondition = EnemyWithTagCondition.new()
	with_tag.tag = &"gun"
	assert_true(with_tag.holds(_me, _battle))
	with_tag.tag = &"mounted"
	assert_false(with_tag.holds(_me, _battle))
	var closer: EnemyCloserThanCondition = EnemyCloserThanCondition.new()
	closer.distance_cm = 500
	assert_false(closer.holds(_me, _battle))
	_me.position = _enemy(0).position + Vector2i(300, 0)
	assert_true(closer.holds(_me, _battle))
	closer.tag = &"mounted"
	assert_false(closer.holds(_me, _battle))


func test_far_from_squad_and_regroup() -> void:
	var condition: FarFromSquadCondition = FarFromSquadCondition.new()
	condition.distance_cm = 1500
	assert_false(condition.holds(_me, _battle), "standing with the troop")
	_me.position += Vector2i(0, 3000)
	assert_true(condition.holds(_me, _battle))
	assert_true(RegroupAction.new().decide(_me, _battle))
	assert_true(_me.has_goal)
	assert_lt(BattleSim.distance(_me.goal, _battle.living_of(ATTACKER)[1].position), 1500, "heading back to the others")


func test_figure_alone_has_no_troop_to_stay_with() -> void:
	for other: BattleFigure in _battle.living_of(ATTACKER):
		if other != _me:
			_battle.hurt(other, 9999)
	var condition: FarFromSquadCondition = FarFromSquadCondition.new()
	condition.distance_cm = 1
	assert_false(condition.holds(_me, _battle))
	assert_false(RegroupAction.new().decide(_me, _battle))


func test_attack_nearest_walks_up_then_stands() -> void:
	var action: AttackNearestAction = AttackNearestAction.new()
	assert_true(action.decide(_me, _battle))
	var victim: BattleFigure = _battle.figure(_me.target_id)
	assert_eq(victim, _battle.nearest_enemy(_me))
	assert_true(_me.has_goal, "out of reach: go there")
	assert_eq(_me.goal, victim.position)
	_me.position = victim.position + Vector2i(_me.max_reach() / 2, 0)
	assert_true(action.decide(_me, _battle))
	assert_false(_me.has_goal, "in reach: stand and fight")


func test_attack_nearest_can_be_limited_to_a_tag() -> void:
	var action: AttackNearestAction = AttackNearestAction.new()
	action.tag = &"gun"
	_me.position = _enemy(0).position + Vector2i(200, 0)
	assert_true(action.decide(_me, _battle))
	assert_true(_battle.figure(_me.target_id).profile.has_tag(&"gun"), "not the infantry right next to it")
	action.tag = &"mounted"
	assert_false(action.decide(_me, _battle), "nothing of that kind: the next rule gets its turn")


func test_keep_distance_backs_away_from_the_nearest_enemy() -> void:
	var action: KeepDistanceAction = KeepDistanceAction.new()
	action.distance_cm = 1500
	assert_false(action.decide(_me, _battle), "far enough already")
	var threat: BattleFigure = _enemy(0)
	_me.position = threat.position + Vector2i(400, 0)
	assert_true(action.decide(_me, _battle))
	assert_true(_me.has_goal)
	assert_gte(BattleSim.distance(_me.goal, threat.position), 1400)
	assert_eq(_me.goal.y, threat.position.y, "straight away from it")


func test_hold_stays_and_picks_only_targets_in_reach() -> void:
	var action: HoldAction = HoldAction.new()
	_me.walk_to(Vector2i.ZERO)
	assert_true(action.decide(_me, _battle))
	assert_false(_me.has_goal)
	assert_eq(_me.target_id, BattleFigure.NO_TARGET)
	_me.position = _enemy(0).position + Vector2i(500, 0)
	action.decide(_me, _battle)
	assert_ne(_me.target_id, BattleFigure.NO_TARGET)


func test_follow_order_without_order_passes() -> void:
	assert_false(FollowOrderAction.new().decide(_me, _battle))


func test_follow_move_order_fights_from_its_place_without_chasing() -> void:
	var action: FollowOrderAction = FollowOrderAction.new()
	var place: Vector2i = _enemy(0).position + Vector2i(600, 0)
	_me.order = BattleOrder.move_to(place)
	assert_true(action.decide(_me, _battle))
	assert_eq(_me.goal, place)
	assert_eq(_me.target_id, BattleFigure.NO_TARGET, "no fighting on the way")
	_me.position = place
	assert_true(action.decide(_me, _battle))
	assert_false(_me.has_goal)
	assert_ne(_me.target_id, BattleFigure.NO_TARGET, "an enemy in reach is fought")
	_me.order = BattleOrder.move_to(_me.position)
	_me.position += Vector2i(6000, 0)
	_me.order.point = _me.position
	action.decide(_me, _battle)
	assert_eq(_me.target_id, BattleFigure.NO_TARGET, "enemies out of reach are left alone")
	assert_false(_me.has_goal)


func test_first_rule_that_applies_and_finds_something_to_do_wins() -> void:
	var never: EnemyWithTagCondition = EnemyWithTagCondition.new()
	never.tag = &"no_such_tag"
	var hunt_riders: AttackNearestAction = AttackNearestAction.new()
	hunt_riders.tag = &"mounted"
	var behavior: FigureBehavior = FigureBehavior.new()
	behavior.rules = [
		_rule(RegroupAction.new(), never),
		_rule(hunt_riders),
		_rule(HoldAction.new()),
		_rule(AttackNearestAction.new()),
	] as Array[BehaviorRule]
	_me.walk_to(Vector2i.ZERO)
	assert_true(behavior.decide(_me, _battle))
	assert_false(_me.has_goal, "rule 1 did not apply, rule 2 found no riders, rule 3 holds")


func test_behaviour_without_a_fitting_rule_decides_nothing() -> void:
	var behavior: FigureBehavior = FigureBehavior.new()
	assert_gt(behavior.problems().size(), 0, "no rules at all is a mistake in the data")
	behavior.rules = [_rule(FollowOrderAction.new())] as Array[BehaviorRule]
	assert_false(behavior.decide(_me, _battle))
	# Give the figure this behaviour instead of its troop's own and let the battle run it.
	_me.profile = _me.profile.duplicate()
	_me.profile.behavior = behavior
	_me.walk_to(Vector2i.ZERO)
	_battle.release([_me.id] as Array[int])
	_battle.step()
	assert_false(_me.has_goal, "the figure then simply stands")
