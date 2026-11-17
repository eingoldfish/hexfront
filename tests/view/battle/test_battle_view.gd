extends GutTest
## The battle view on a small hand-made battle: it steps the simulation in real time, turns
## taps into orders and shows what the simulation says (ADR 0009).

const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER

var _rules: GameRules
var _visuals: BattleVisualSet
var _setup: BattleSetup
var _view: BattleView
var _mine: BattleSquad
var _gun: BattleSquad
var _enemy: BattleSquad


func before_each() -> void:
	_rules = GameRules.load_default()
	_visuals = load("res://assets/visual_sets/battle_procedural.tres")
	var arena: BattleArena = BattleArena.create(_rules.battle.arena_width, _rules.battle.arena_height)
	arena.forests.append(Vector3i(3000, 600, 300))
	arena.hills.append(Vector3i(5000, 1700, 600))
	arena.rivers.append(Rect2i(2200, 0, 300, 3400))
	_setup = BattleSetup.new()
	_setup.sim = BattleSim.create(_rules.battle, arena, GameRng.new(11))
	var infantry: UnitType = _rules.units.find(&"infantry")
	var machine_gun: UnitType = _rules.units.find(&"machine_gun")
	_mine = _setup.sim.add_squad(A, infantry, infantry.max_hit_points(), Vector2i(500, 1200))
	_gun = _setup.sim.add_squad(A, machine_gun, machine_gun.max_hit_points(), Vector2i(500, 2200))
	_enemy = _setup.sim.add_squad(D, infantry, infantry.max_hit_points(), Vector2i(5000, 1700))
	_view = BattleView.new()
	add_child_autofree(_view)
	_view.start(_setup, A, _visuals, [0, 1] as Array[int])


func test_shows_every_squad_with_its_figures_and_weapon() -> void:
	assert_eq(_view.figures_shown(_mine.id), _mine.type.figures)
	assert_eq(_view.figures_shown(_gun.id), _gun.type.figures)
	assert_not_null(_view.squad_node(_gun.id).get_node_or_null("Weapon"), "the machine gun stands with its crew")
	assert_null(_view.squad_node(_mine.id).get_node_or_null("Weapon"))
	assert_eq(_view.squad_node(_enemy.id).position, Vector3(50.0, 0.0, 17.0), "centimetres become metres")


func test_time_runs_the_simulation_at_ten_steps_per_second() -> void:
	_view.advance(1.0)
	assert_eq(_setup.sim.steps_done, _rules.battle.steps_per_second)
	_view.advance(0.05)
	assert_eq(_setup.sim.steps_done, _rules.battle.steps_per_second, "half a step is carried over")
	_view.advance(0.05)
	assert_eq(_setup.sim.steps_done, _rules.battle.steps_per_second + 1)


func test_fast_forward_runs_more_steps_and_cycles_through_the_speeds() -> void:
	assert_eq(_view.next_speed(), 2)
	_view.advance(1.0)
	assert_eq(_setup.sim.steps_done, 2 * _rules.battle.steps_per_second)
	assert_eq(_view.next_speed(), 5)
	assert_eq(_view.next_speed(), 1)


func test_pause_stops_time_and_takes_no_orders() -> void:
	_view.select([_mine.id] as Array[int])
	_view.set_paused(true)
	_view.advance(2.0)
	assert_eq(_setup.sim.steps_done, 0)
	_view.tap(Vector2i(2000, 1200))
	assert_false(_mine.has_move_order, "no orders during the pause")
	_view.retreat()
	assert_false(_setup.sim.is_over(), "no retreat during the pause either")
	_view.set_paused(false)
	_view.tap(Vector2i(2000, 1200))
	assert_true(_mine.has_move_order)


func test_tapping_an_own_squad_selects_it_and_the_ground_sends_it_there() -> void:
	_view.tap(_mine.position + Vector2i(150, 100))
	assert_eq(_view.selected(), [_mine.id] as Array[int])
	_view.tap(Vector2i(1800, 900))
	assert_true(_mine.has_move_order)
	assert_eq(_mine.move_target, Vector2i(1800, 900))
	assert_false(_gun.has_move_order, "only the selection moves")
	assert_eq(_view.selected(), [_mine.id] as Array[int], "it stays selected for the next order")


func test_tapping_an_enemy_orders_the_selection_to_attack_it() -> void:
	_view.select_all()
	assert_eq(_view.selected(), [_mine.id, _gun.id] as Array[int])
	_view.tap(_enemy.position)
	assert_eq(_mine.attack_target_id, _enemy.id)
	assert_eq(_gun.attack_target_id, _enemy.id)
	assert_eq(_view.selected().size(), 2, "enemy squads cannot be selected")


func test_the_other_side_is_led_by_the_battle_ai() -> void:
	_setup.sim.order_move(_mine.id, Vector2i(4200, 1700))
	_view.advance(20.0)
	assert_ne(_enemy.attack_target_id, BattleSquad.NO_TARGET, "the enemy answers on its own")
	assert_eq(_gun.attack_target_id, BattleSquad.NO_TARGET, "the player's squads get no orders from the AI")


func test_figures_fall_out_with_the_hit_points_and_dead_squads_disappear() -> void:
	_view.select([_mine.id] as Array[int])
	_mine.hit_points = _mine.type.hit_points_per_figure * 2
	_view.advance(0.1)
	assert_eq(_view.figures_shown(_mine.id), 2)
	_mine.hit_points = 0
	_view.advance(0.1)
	assert_false(_view.squad_node(_mine.id).visible)
	assert_eq(_view.selected().size(), 0, "a destroyed squad is no longer selected")


func test_figures_follow_their_squad_smoothly() -> void:
	_setup.sim.order_move(_mine.id, Vector2i(3000, 1200))
	var start: Vector3 = _view.squad_node(_mine.id).position
	_view.advance(0.1)
	var after_one_step: Vector3 = _view.squad_node(_mine.id).position
	assert_gt(after_one_step.x, start.x, "it moves")
	assert_lt(after_one_step.x, _mine.position.x * BattleView.CM + 0.001, "but does not jump ahead of the squad")
	_view.advance(30.0)
	assert_almost_eq(_view.squad_node(_mine.id).position.x, 30.0, 0.05)


func test_battle_end_is_announced_once() -> void:
	watch_signals(_view)
	_enemy.hit_points = 0
	_view.advance(0.1)
	_view.advance(0.1)
	assert_signal_emit_count(_view, "finished", 1)
	assert_eq(_setup.sim.winner(), A)
	_view.tap(Vector2i(100, 100))
	assert_false(_mine.has_move_order, "no orders after the end")


func test_only_the_attacker_can_retreat() -> void:
	assert_true(_view.can_retreat())
	watch_signals(_view)
	_view.retreat()
	_view.advance(0.1)
	assert_true(_setup.sim.outcome().attacker_retreated)
	assert_signal_emit_count(_view, "finished", 1)
	var defending: BattleView = BattleView.new()
	add_child_autofree(defending)
	var other: BattleSetup = BattleSetup.new()
	other.sim = BattleSim.create(_rules.battle, BattleArena.create(6000, 3400), GameRng.new(1))
	var infantry: UnitType = _rules.units.find(&"infantry")
	other.sim.add_squad(A, infantry, 240, Vector2i(500, 1700))
	other.sim.add_squad(D, infantry, 240, Vector2i(5000, 1700))
	defending.start(other, D, _visuals, [0, 1] as Array[int])
	assert_false(defending.can_retreat())
	defending.retreat()
	assert_false(other.sim.is_over())


func test_camera_shows_the_whole_arena_on_any_screen_shape() -> void:
	var arena: Vector2 = Vector2(60.0, 34.0)
	var pitch: float = deg_to_rad(55.0)
	for aspect: float in [2.22, 1.78, 1.33, 1.0]:
		var size: float = BattleCamera.view_size_for(arena, aspect, pitch, 2.0, 6.0)
		assert_gte(size * aspect, arena.x + 4.0 - 0.001, "width fits at aspect %s" % aspect)
		assert_gte(size, (arena.y + 12.0) * sin(pitch) - 0.001, "depth fits at aspect %s, with room for the buttons" % aspect)
