extends GutTest
## The battle screen (ADR 0013): running the battle, selecting, giving orders, the buttons.

const SCREEN_SCENE: PackedScene = preload("res://src/view/battle/battle_screen.tscn")
const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const ATTACKER: int = BattleFigure.ATTACKER
const DEFENDER: int = BattleFigure.DEFENDER
## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const MIN_TOUCH_HEIGHT: float = 80.0

var _state: GameState
var _screen: BattleScreen


func _start(attacker_types: Array, defender_types: Array, human: int = ME) -> void:
	_state = BattleTestWorld.with_battle(5, attacker_types, defender_types)
	_screen = SCREEN_SCENE.instantiate()
	add_child_autofree(_screen)
	_screen.start(_state, human)


func _hud() -> BattleHud:
	return _screen.get_node("%BattleHud")


func _own(index: int = 0) -> BattleFigure:
	return _screen.sim.living_of(ATTACKER)[index]


func _texts(buttons: Array[Button]) -> Array[String]:
	var result: Array[String] = []
	for button: Button in buttons:
		result.append(button.text.replace("\n", " "))
	return result


# --- Running ---


func test_battle_starts_paused_with_the_players_figures_holding() -> void:
	_start([&"infantry"], [&"infantry"])
	assert_true(_screen.is_paused)
	_screen.advance(2.0)
	assert_eq(_screen.sim.step_count, 0, "nothing runs in the pause")
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		assert_not_null(figure.order, "the player's figures wait for orders")
	for figure: BattleFigure in _screen.sim.living_of(DEFENDER):
		assert_null(figure.order)


func test_time_runs_the_simulation_at_the_chosen_speed() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	_screen.advance(0.5)
	assert_eq(_screen.sim.step_count, 5, "ten steps per second")
	assert_eq(_screen.speed(), 1)
	_screen.next_speed()
	assert_eq(_screen.speed(), 2)
	_screen.advance(0.25)
	assert_eq(_screen.sim.step_count, 10)
	_screen.next_speed()
	assert_eq(_screen.speed(), 4)
	_screen.next_speed()
	assert_eq(_screen.speed(), 1, "back to normal")


func test_a_long_frame_runs_only_so_many_steps() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	_screen.advance(30.0)
	assert_eq(_screen.sim.step_count, BattleScreen.MAX_STEPS_PER_FRAME, "the battle slows down instead of freezing the game")
	_screen.advance(0.1)
	assert_lte(_screen.sim.step_count, BattleScreen.MAX_STEPS_PER_FRAME + 2, "the missed time is not caught up")


func test_finished_battle_hands_back_a_valid_result() -> void:
	_start([&"cavalry", &"cavalry"], [&"artillery"])
	watch_signals(_screen)
	_screen.toggle_pause()
	_screen.selection.select_all()
	_screen.release_selection()
	var frames: int = 0
	while not _screen.sim.is_over() and frames < 5000:
		_screen.advance(0.5)
		frames += 1
	assert_true(_screen.sim.is_over())
	assert_signal_not_emitted(_screen, "finished", "the end stays on screen for a moment")
	_screen.advance(BattleScreen.END_SECONDS + 0.1)
	assert_signal_emitted(_screen, "finished")
	var command: BattleResolvedCommand = get_signal_parameters(_screen, "finished")[0]
	assert_true(command.validate(_state))
	_screen.advance(5.0)
	assert_signal_emit_count(_screen, "finished", 1)


# --- Selecting (ADR 0013, question B) ---


func test_first_tap_takes_the_troop_second_tap_the_figure() -> void:
	_start([&"infantry", &"cavalry"], [&"infantry"])
	var rider: BattleFigure = _screen.sim.living_of(ATTACKER).filter(func(f: BattleFigure) -> bool: return f.unit_index == 1)[0]
	_screen.on_ground_tapped(rider.position)
	assert_eq(_screen.selection.ids().size(), 5, "the whole troop of the tapped figure")
	assert_true(_screen.selection.is_troop_selected(1))
	_screen.on_ground_tapped(rider.position)
	assert_eq(_screen.selection.ids(), [rider.id] as Array[int], "now only this figure")


func test_tap_picks_the_nearest_figure_within_a_fingers_width() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.on_ground_tapped(_own().position + Vector2i(60, 40))
	assert_false(_screen.selection.is_empty(), "close enough")
	_screen.selection.clear()
	_screen.on_ground_tapped(_own().position + Vector2i(0, 5000))
	assert_true(_screen.selection.is_empty(), "nobody there")


func test_kind_buttons_add_up_and_switch_off_again() -> void:
	_start([&"infantry", &"infantry", &"cavalry", &"artillery"], [&"infantry"])
	var hud: BattleHud = _hud()
	var infantry: StringName = _state.rules.units.find(&"infantry").id
	var cavalry: StringName = _state.rules.units.find(&"cavalry").id
	hud.type_button(infantry).pressed.emit()
	assert_eq(_screen.selection.ids().size(), 16, "every figure of that kind, whatever its troop")
	hud.type_button(cavalry).pressed.emit()
	assert_eq(_screen.selection.ids().size(), 21, "the second kind joins the first")
	assert_true(hud.type_button(infantry).button_pressed, "both buttons show as selected")
	assert_true(hud.type_button(cavalry).button_pressed)
	hud.type_button(infantry).pressed.emit()
	assert_eq(_screen.selection.ids().size(), 5, "pressing again takes that kind out")
	assert_false(hud.type_button(infantry).button_pressed)
	assert_true(hud.type_button(cavalry).button_pressed)
	hud.all_pressed.emit()
	assert_eq(_screen.selection.ids().size(), 23)
	for button: Button in [hud.type_button(infantry), hud.type_button(cavalry)]:
		assert_true(button.button_pressed, "\"all\" lights every kind")
	hud.clear_pressed.emit()
	assert_true(_screen.selection.is_empty())
	assert_false(hud.type_button(cavalry).button_pressed)


func test_two_kinds_move_with_one_tap() -> void:
	_start([&"infantry", &"cavalry", &"artillery"], [&"infantry"])
	_screen.toggle_pause()
	_hud().type_button(_state.rules.units.find(&"infantry").id).pressed.emit()
	_hud().type_button(_state.rules.units.find(&"cavalry").id).pressed.emit()
	var point: Vector2i = Vector2i(-3000, 3500)
	_screen.on_ground_tapped(point)
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		var was_sent: bool = BattleSim.distance(figure.order.point, point) < 1200
		assert_eq(was_sent, figure.unit_index != 2, "infantry and cavalry go, the guns stay")


func test_kind_button_shows_a_partly_selected_kind_as_not_selected() -> void:
	_start([&"infantry", &"infantry"], [&"infantry"])
	var button: Button = _hud().type_button(_state.rules.units.find(&"infantry").id)
	_screen.on_ground_tapped(_own().position)
	assert_eq(_screen.selection.ids().size(), 8, "one troop of two, picked on the site")
	assert_false(button.button_pressed)
	button.pressed.emit()
	assert_eq(_screen.selection.ids().size(), 16, "the button completes the kind")
	assert_true(button.button_pressed)


func test_enemy_figures_cannot_be_selected() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.on_ground_tapped(_screen.sim.living_of(DEFENDER)[0].position)
	assert_true(_screen.selection.is_empty())


# --- Guns beyond the site (ADR 0028, H) ---


## My infantry attacks; two batteries of mine and one of theirs stand in range.
func _start_with_guns() -> void:
	_state = BattleTestWorld.state(5)
	var attacker: Army = BattleTestWorld.army(_state, ME, Vector2i.ZERO, [&"infantry"])
	BattleTestWorld.army(_state, ME, Vector2i(-1, 0), [&"artillery"])
	BattleTestWorld.army(_state, ME, Vector2i(0, 1), [&"artillery"])
	BattleTestWorld.army(_state, OTHER, Vector2i(1, 0), [&"infantry"])
	BattleTestWorld.army(_state, OTHER, Vector2i(2, 0), [&"artillery"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(_state)
	_screen = SCREEN_SCENE.instantiate()
	add_child_autofree(_screen)
	_screen.start(_state, ME)


func _figures_view() -> BattleFiguresView:
	return _screen.get_node("%BattleFigures")


func test_one_button_for_each_of_the_players_batteries() -> void:
	_start_with_guns()
	assert_eq(_texts(_hud().support_buttons()), ["Beschuss 1", "Beschuss 2"] as Array[String], "the bot's guns get no button")
	for button: Button in _hud().support_buttons():
		assert_true(button.disabled, "no calls in the pause, like orders")
		assert_gte(button.size.y, MIN_TOUCH_HEIGHT)
	_screen.toggle_pause()
	for button: Button in _hud().support_buttons():
		assert_false(button.disabled)


func test_no_guns_no_buttons() -> void:
	_start([&"infantry"], [&"infantry"])
	assert_true(_hud().support_buttons().is_empty())
	assert_false(_hud().get_node("%Support").visible)


func test_button_then_tap_fires_once_at_the_tapped_point() -> void:
	_start_with_guns()
	_screen.toggle_pause()
	_screen.selection.select_all()
	_hud().support_buttons()[1].pressed.emit()
	assert_eq(_screen.aiming_support(), 1)
	assert_eq(_hud().support_buttons()[1].text, "Ziel antippen")
	var point: Vector2i = Vector2i(500, -800)
	var before: Array[Vector2i] = []
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		before.append(figure.order.point)
	_screen.on_ground_tapped(point)
	var called: Array[BattleSupport] = _screen.sim.supports.filter(func(s: BattleSupport) -> bool: return s.side == ATTACKER and s.is_used)
	assert_eq(called.size(), 1, "only the guns of that button")
	assert_eq(called[0].target_point, point)
	for i: int in before.size():
		assert_eq(_screen.sim.living_of(ATTACKER)[i].order.point, before[i], "the tap was no move order")
	assert_eq(_screen.aiming_support(), BattleScreen.NOT_AIMING)
	assert_eq(_hud().support_buttons()[1].text, "Abgefeuert")
	assert_true(_hud().support_buttons()[1].disabled)
	_hud().support_buttons()[1].pressed.emit()
	assert_eq(_screen.aiming_support(), BattleScreen.NOT_AIMING, "fired guns cannot aim again")


func test_target_ring_shows_until_the_shells_are_down() -> void:
	_start_with_guns()
	_screen.toggle_pause()
	_screen.advance(0.15)
	assert_eq(_figures_view().target_count(), 1, "the bot's guns fired at the start")
	_hud().support_buttons()[0].pressed.emit()
	_screen.on_ground_tapped(Vector2i.ZERO)
	_screen.advance(0.0)
	assert_eq(_figures_view().target_count(), 2)
	for _frame: int in 20:
		_screen.advance(0.5)
	assert_eq(_figures_view().target_count(), 0)


func test_pressing_again_or_pausing_stops_aiming() -> void:
	_start_with_guns()
	_screen.toggle_pause()
	_hud().support_buttons()[0].pressed.emit()
	_hud().support_buttons()[0].pressed.emit()
	assert_eq(_screen.aiming_support(), BattleScreen.NOT_AIMING)
	_hud().support_buttons()[0].pressed.emit()
	_screen.toggle_pause()
	assert_eq(_screen.aiming_support(), BattleScreen.NOT_AIMING)
	_screen.toggle_pause()
	_hud().support_buttons()[0].pressed.emit()
	_screen.on_ground_tapped(Vector2i(900000, 0))
	assert_eq(_screen.aiming_support(), BattleScreen.NOT_AIMING, "a tap off the site stops aiming")
	assert_false(_screen.sim.supports.any(func(s: BattleSupport) -> bool: return s.side == ATTACKER and s.is_used), "and fires nothing")


func test_the_result_reports_the_guns_that_fired() -> void:
	_start_with_guns()
	watch_signals(_screen)
	_screen.toggle_pause()
	_hud().support_buttons()[0].pressed.emit()
	_screen.on_ground_tapped(Vector2i.ZERO)
	_screen.advance(0.2)
	_screen.retreat()
	_screen.advance(BattleScreen.END_SECONDS + 0.1)
	var command: BattleResolvedCommand = get_signal_parameters(_screen, "finished")[0]
	assert_eq(command.fired_army_ids.size(), 2, "mine that I called and the bot's")
	assert_true(command.validate(_state))


# --- Orders (ADR 0013, questions D and E) ---


func test_no_orders_in_the_pause_but_selection_works() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.on_ground_tapped(_own().position)
	assert_false(_screen.selection.is_empty(), "selecting is allowed")
	assert_false(_screen.can_give_orders())
	var before: Vector2i = _own().order.point
	_screen.on_ground_tapped(Vector2i(0, 4000))
	assert_eq(_own().order.point, before, "the tap on the ground changed nothing")
	_screen.release_selection()
	assert_not_null(_own().order)


func test_tap_on_the_ground_sends_the_selection_there() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	_screen.selection.select_all()
	var point: Vector2i = Vector2i(-3000, 3500)
	_screen.on_ground_tapped(point)
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		assert_eq(figure.order.kind, BattleOrder.MOVE)
		assert_lt(BattleSim.distance(figure.order.point, point), 800)
	assert_eq(_screen.selection.ids().size(), 8, "the selection stays after an order")


func test_tap_outside_the_site_is_no_order() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	_screen.selection.select_all()
	var before: Vector2i = _own().order.point
	_screen.on_ground_tapped(Vector2i(50000, 0))
	assert_eq(_own().order.point, before)


func test_tap_on_an_enemy_orders_an_attack_on_its_troop() -> void:
	_start([&"infantry"], [&"infantry", &"artillery"])
	_screen.toggle_pause()
	_screen.selection.select_all()
	var gun: BattleFigure = _screen.sim.living_of(DEFENDER).filter(func(f: BattleFigure) -> bool: return f.unit_index == 1)[0]
	_screen.on_ground_tapped(gun.position)
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		assert_eq(figure.order.kind, BattleOrder.ATTACK)
		assert_eq(figure.order.target_side, DEFENDER)
		assert_eq(figure.order.target_unit_index, 1)


func test_free_button_takes_the_order_back() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	_screen.selection.select_troop(0)
	_hud().free_pressed.emit()
	for figure: BattleFigure in _screen.sim.living_of(ATTACKER):
		assert_null(figure.order)


func test_orders_without_selection_do_nothing() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	var before: Vector2i = _own().order.point
	_screen.on_ground_tapped(Vector2i(0, 4000))
	assert_eq(_own().order.point, before)


func test_defending_player_commands_the_defender() -> void:
	_start([&"infantry"], [&"cavalry"], OTHER)
	for figure: BattleFigure in _screen.sim.living_of(DEFENDER):
		assert_not_null(figure.order, "the human's figures hold")
	_screen.on_ground_tapped(_screen.sim.living_of(DEFENDER)[0].position)
	assert_eq(_screen.selection.ids().size(), 5)
	_screen.retreat()
	assert_false(_screen.sim.is_over(), "only the attacker can retreat")
	assert_false((_hud().get_node("%RetreatButton") as Button).visible)


# --- Buttons ---


func test_bar_has_one_button_per_kind_of_troop_with_its_figures() -> void:
	_start([&"infantry", &"infantry", &"cavalry"], [&"infantry"])
	var units: UnitCatalog = _state.rules.units
	assert_eq(_texts(_hud().bar_buttons()), [
		"%s 16" % units.find(&"infantry").display_name, "%s 5" % units.find(&"cavalry").display_name,
		"Alle", "Keine", "Frei",
	] as Array[String], "no button per troop, and the count is of the whole kind")


func test_bar_stays_short_however_many_troops_of_a_kind() -> void:
	_start([&"infantry", &"infantry", &"infantry", &"infantry"], [&"infantry"])
	assert_eq(_hud().bar_buttons().size(), 1 + 3)


func test_buttons_are_big_enough_to_touch() -> void:
	_start([&"infantry", &"cavalry"], [&"infantry"])
	for button: Button in _hud().bar_buttons():
		assert_gte(button.custom_minimum_size.y, MIN_TOUCH_HEIGHT, button.text)
	for node_name: String in ["PauseButton", "SpeedButton", "RetreatButton"]:
		assert_gte((_hud().get_node("%" + node_name) as Button).custom_minimum_size.y, MIN_TOUCH_HEIGHT, node_name)


func test_kind_button_counts_down_and_goes_dead_with_its_kind() -> void:
	_start([&"infantry", &"cavalry"], [&"infantry"])
	_screen.toggle_pause()
	var cavalry: Button = _hud().type_button(_state.rules.units.find(&"cavalry").id)
	var riders: Array[BattleFigure] = _screen.sim.living_of(ATTACKER).filter(func(f: BattleFigure) -> bool: return f.unit_index == 1)
	_screen.sim.hurt(riders[0], 9999)
	_screen.advance(0.2)
	assert_string_ends_with(cavalry.text, "4")
	assert_false(cavalry.disabled)
	for rider: BattleFigure in riders:
		_screen.sim.hurt(rider, 9999)
	_screen.advance(0.2)
	assert_string_ends_with(cavalry.text, "0")
	assert_true(cavalry.disabled)
	assert_false(_hud().type_button(_state.rules.units.find(&"infantry").id).disabled)


func test_pause_and_speed_buttons_show_what_they_do() -> void:
	_start([&"infantry"], [&"infantry"])
	var pause: Button = _hud().get_node("%PauseButton")
	var speed: Button = _hud().get_node("%SpeedButton")
	assert_eq(pause.text, "Weiter")
	pause.pressed.emit()
	assert_false(_screen.is_paused)
	assert_eq(pause.text, "Pause")
	speed.pressed.emit()
	assert_eq(speed.text, "2×")


func test_retreat_needs_a_second_press() -> void:
	_start([&"infantry"], [&"infantry"])
	_screen.toggle_pause()
	var retreat: Button = _hud().get_node("%RetreatButton")
	assert_true(retreat.visible)
	retreat.pressed.emit()
	assert_false(_screen.sim.is_over(), "the first press only asks")
	assert_eq(retreat.text, BattleHud.RETREAT_CONFIRM_TEXT)
	retreat.pressed.emit()
	assert_true(_screen.sim.is_over())
	assert_eq(_screen.sim.outcome, BattleOutcome.ATTACKER_RETREATED)


# --- Input ---


func test_tap_on_screen_becomes_a_position_on_the_site() -> void:
	_start([&"infantry"], [&"infantry"])
	var input: BattleInput = _screen.get_node("%BattleInput")
	var camera: WorldCamera = _screen.get_node("%BattleCamera")
	camera.focus_on(Vector3(12.0, 0.0, -7.0))
	watch_signals(input)
	var center: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	for pressed: bool in [true, false]:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = 0
		touch.position = center
		touch.pressed = pressed
		input._unhandled_input(touch)
	assert_signal_emitted(input, "ground_tapped")
	var point: Vector2i = get_signal_parameters(input, "ground_tapped")[0]
	assert_almost_eq(point.x, 1200, 5)
	assert_almost_eq(point.y, -700, 5)


func test_camera_starts_over_the_players_figures_and_stays_on_the_site() -> void:
	_start([&"infantry"], [&"infantry"])
	var camera: WorldCamera = _screen.get_node("%BattleCamera")
	var own: Vector2i = _own().position
	assert_lt(Vector2(camera.focus.x, camera.focus.z).distance_to(Vector2(own) * BattleSiteView.CM), 6.0)
	camera.pan_pixels(Vector2(-100000, 0))
	assert_lte(Vector2(camera.focus.x, camera.focus.z).length(), 80.01, "the camera stays within the site")
