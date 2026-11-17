extends GutTest
## The battle AI gives the orders a player could give (ADR 0009).

const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER

var _rules: GameRules
var _infantry: UnitType
var _machine_gun: UnitType
var _artillery: UnitType
var _sim: BattleSim


func before_each() -> void:
	_rules = GameRules.load_default()
	_infantry = _rules.units.find(&"infantry")
	_machine_gun = _rules.units.find(&"machine_gun")
	_artillery = _rules.units.find(&"artillery")
	var arena: BattleArena = BattleArena.create(_rules.battle.arena_width, _rules.battle.arena_height)
	_sim = BattleSim.create(_rules.battle, arena, GameRng.new(3))


func _squad(side: int, type: UnitType, position: Vector2i) -> BattleSquad:
	return _sim.add_squad(side, type, type.max_hit_points(), position)


func test_attacker_goes_for_the_enemy() -> void:
	var mine: BattleSquad = _squad(A, _infantry, Vector2i(500, 1700))
	var theirs: BattleSquad = _squad(D, _infantry, Vector2i(5500, 1700))
	BattleAi.give_orders(_sim, A)
	assert_eq(mine.attack_target_id, theirs.id)
	_sim.step()
	assert_gt(mine.position.x, 500)


func test_defender_holds_until_the_fight_reaches_it() -> void:
	_squad(A, _infantry, Vector2i(500, 1700))
	var defender: BattleSquad = _squad(D, _infantry, Vector2i(5500, 1700))
	var second: BattleSquad = _squad(D, _machine_gun, Vector2i(5500, 2300))
	BattleAi.give_orders(_sim, D)
	_sim.step()
	assert_eq(defender.position, Vector2i(5500, 1700))
	assert_eq(defender.attack_target_id, BattleSquad.NO_TARGET)
	second.hit_points -= 1
	BattleAi.give_orders(_sim, D)
	assert_ne(defender.attack_target_id, BattleSquad.NO_TARGET, "one of its squads was hit: it strikes back")


func test_defender_fires_at_enemies_that_come_into_range() -> void:
	var attacker: BattleSquad = _squad(A, _infantry, Vector2i(4500, 1700))
	var defender: BattleSquad = _squad(D, _infantry, Vector2i(5500, 1700))
	BattleAi.give_orders(_sim, D)
	assert_eq(defender.attack_target_id, attacker.id)
	assert_eq(defender.position, Vector2i(5500, 1700))


func test_deployed_weapons_stay_put_while_they_can_fire() -> void:
	var gun: BattleSquad = _squad(A, _machine_gun, Vector2i(1000, 1700))
	var near: BattleSquad = _squad(D, _infantry, Vector2i(1000 + _machine_gun.range_max - 100, 1700))
	_squad(D, _artillery, Vector2i(5500, 1700))
	BattleAi.give_orders(_sim, A)
	_sim.step()
	assert_eq(gun.position, Vector2i(1000, 1700), "fires from where it is deployed")
	assert_eq(gun.attack_target_id, near.id)


func test_squads_prefer_the_enemy_they_are_most_effective_against() -> void:
	var rifles: BattleSquad = _squad(A, _infantry, Vector2i(500, 1700))
	_squad(D, _infantry, Vector2i(3000, 1700))
	var gun: BattleSquad = _squad(D, _artillery, Vector2i(5500, 1700))
	BattleAi.give_orders(_sim, A)
	assert_eq(rifles.attack_target_id, gun.id, "infantry hunts the guns, even behind a closer enemy")


func test_artillery_backs_away_from_enemies_inside_its_minimum_range() -> void:
	var gun: BattleSquad = _squad(D, _artillery, Vector2i(3000, 1700))
	var close: BattleSquad = _squad(A, _infantry, Vector2i(3000 - _artillery.range_min + 200, 1700))
	BattleAi.give_orders(_sim, D)
	assert_true(gun.has_move_order)
	assert_gt(gun.move_target.x, 3000, "away from the enemy")
	assert_gte(BattleMath.distance(gun.move_target, close.position), _artillery.range_min)


func test_dead_squads_get_no_orders_and_no_enemies_means_no_orders() -> void:
	var lonely: BattleSquad = _squad(A, _infantry, Vector2i(500, 1700))
	var dead: BattleSquad = _squad(D, _infantry, Vector2i(5500, 1700))
	dead.hit_points = 0
	BattleAi.give_orders(_sim, A)
	BattleAi.give_orders(_sim, D)
	assert_eq(lonely.attack_target_id, BattleSquad.NO_TARGET)
	assert_false(lonely.has_move_order)
	assert_eq(dead.attack_target_id, BattleSquad.NO_TARGET)
