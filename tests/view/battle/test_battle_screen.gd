extends GutTest
## The battle screen wires the buttons to the battle view.

const A: int = BattleSim.ATTACKER
const D: int = BattleSim.DEFENDER

var _rules: GameRules
var _setup: BattleSetup
var _screen: BattleScreen
var _first: BattleSquad
var _second: BattleSquad
var _enemy: BattleSquad


func before_each() -> void:
	_rules = GameRules.load_default()
	_setup = BattleSetup.new()
	_setup.sim = BattleSim.create(_rules.battle, BattleArena.create(6000, 3400), GameRng.new(5))
	var infantry: UnitType = _rules.units.find(&"infantry")
	var artillery: UnitType = _rules.units.find(&"artillery")
	_first = _setup.sim.add_squad(A, infantry, infantry.max_hit_points(), Vector2i(500, 1200))
	_second = _setup.sim.add_squad(A, artillery, artillery.max_hit_points(), Vector2i(500, 2200))
	_enemy = _setup.sim.add_squad(D, infantry, infantry.max_hit_points(), Vector2i(5500, 1700))
	_screen = BattleScreen.new()
	add_child_autofree(_screen)
	_screen.start(_setup, A, load("res://assets/visual_sets/battle_procedural.tres"), [0, 1] as Array[int])


func test_one_button_per_own_squad_big_enough_for_a_thumb() -> void:
	assert_not_null(_screen.hud.squad_button(_first.id))
	assert_not_null(_screen.hud.squad_button(_second.id))
	assert_null(_screen.hud.squad_button(_enemy.id), "no button for the enemy")
	assert_gte(_screen.hud.squad_button(_first.id).custom_minimum_size.y, BattleHud.BUTTON_HEIGHT)
	assert_string_starts_with(_screen.hud.squad_button(_first.id).text, "Infanterie")
	for path: String in ["%PauseButton", "%SpeedButton", "%RetreatButton", "%AllButton", "%ContinueButton"]:
		assert_gte((_screen.hud.get_node(path) as Button).custom_minimum_size.y, BattleHud.BUTTON_HEIGHT, path)


func test_battle_starts_with_everything_selected() -> void:
	assert_eq(_screen.view.selected(), [_first.id, _second.id] as Array[int])
	assert_true(_screen.hud.squad_button(_first.id).button_pressed)


func test_squad_buttons_select_and_show_strength() -> void:
	_screen.hud.squad_pressed.emit(_second.id)
	assert_eq(_screen.view.selected(), [_second.id] as Array[int])
	assert_false(_screen.hud.squad_button(_first.id).button_pressed)
	assert_true(_screen.hud.squad_button(_second.id).button_pressed)
	_screen.hud.all_pressed.emit()
	assert_eq(_screen.view.selected().size(), 2)
	_first.hit_points = _first.type.hit_points_per_figure * 3
	_screen.view.advance(0.1)
	await wait_process_frames(2)
	assert_string_ends_with(_screen.hud.squad_button(_first.id).text, "3", "figures left")


func test_pause_speed_and_retreat_buttons_reach_the_battle() -> void:
	_screen.hud.pause_toggled.emit(true)
	assert_true(_screen.view.paused)
	_screen.hud.pause_toggled.emit(false)
	_screen.hud.speed_pressed.emit()
	assert_eq(_screen.view.speed, 2)
	assert_eq((_screen.hud.get_node("%SpeedButton") as Button).text, "2×")
	assert_true((_screen.hud.get_node("%RetreatButton") as Button).visible)
	_screen.hud.retreat_pressed.emit()
	assert_true(_setup.sim.outcome().attacker_retreated)


func test_result_is_shown_and_continue_closes_the_screen() -> void:
	watch_signals(_screen)
	_enemy.hit_points = 0
	_screen.view.advance(0.1)
	assert_true(_screen.hud.is_result_shown())
	assert_string_starts_with((_screen.hud.get_node("%ResultLabel") as Label).text, "Sieg!")
	assert_signal_not_emitted(_screen, "closed")
	(_screen.hud.get_node("%ContinueButton") as Button).pressed.emit()
	assert_signal_emitted(_screen, "closed")


func test_result_text_is_told_from_the_players_side() -> void:
	_enemy.hit_points = 0
	assert_string_starts_with(BattleScreen.result_text(_setup.sim, A), "Sieg!")
	assert_string_starts_with(BattleScreen.result_text(_setup.sim, D), "Niederlage!")
	assert_string_contains(BattleScreen.result_text(_setup.sim, A), "Eigene Figuren übrig: %d" % (_first.type.figures + _second.type.figures))
	var retreat: BattleSim = BattleSim.create(_rules.battle, BattleArena.create(6000, 3400), GameRng.new(1))
	retreat.add_squad(A, _first.type, 240, Vector2i(500, 1700))
	retreat.add_squad(D, _first.type, 240, Vector2i(5000, 1700))
	retreat.retreat_attacker()
	assert_string_starts_with(BattleScreen.result_text(retreat, A), "Rückzug!")
	assert_string_starts_with(BattleScreen.result_text(retreat, D), "Angriff abgewehrt!")
