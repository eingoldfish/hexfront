extends GutTest
## The debug sliders for the tilt and the turn of the map view.

var _panel: CameraDebugPanel


func before_each() -> void:
	_panel = CameraDebugPanel.new()
	add_child_autofree(_panel)
	_panel.setup(50.0, 0.0)


func test_it_starts_hidden_with_the_cameras_angles() -> void:
	assert_false(_panel.visible)
	assert_eq(_panel.pitch_slider().value, 50.0)
	assert_eq(_panel.yaw_slider().value, 0.0)
	assert_eq(_panel.pitch_text(), "Neigung: 50°")
	assert_eq(_panel.yaw_text(), "Drehung: 0°")
	_panel.set_shown(true)
	assert_true(_panel.visible)


func test_moving_a_slider_reports_both_angles() -> void:
	watch_signals(_panel)
	_panel.pitch_slider().value = 30.0
	assert_signal_emitted_with_parameters(_panel, "angles_changed", [30.0, 0.0])
	assert_eq(_panel.pitch_text(), "Neigung: 30°")
	_panel.yaw_slider().value = -90.0
	assert_signal_emitted_with_parameters(_panel, "angles_changed", [30.0, -90.0])
	assert_eq(_panel.yaw_text(), "Drehung: -90°")


func test_reset_puts_both_back() -> void:
	_panel.pitch_slider().value = 80.0
	_panel.yaw_slider().value = 120.0
	watch_signals(_panel)
	_panel.reset_angles()
	assert_signal_emitted_with_parameters(_panel, "angles_changed", [50.0, 0.0])
	assert_eq(_panel.pitch_slider().value, 50.0)
	assert_eq(_panel.yaw_slider().value, 0.0)


func test_the_sliders_cover_the_useful_range_and_are_big_enough() -> void:
	assert_eq(_panel.pitch_slider().min_value, WorldCamera.MIN_PITCH_DEGREES, "the camera allows no flatter view")
	assert_eq(_panel.pitch_slider().max_value, 90.0, "straight down")
	assert_eq(_panel.yaw_slider().min_value, -180.0)
	assert_eq(_panel.yaw_slider().max_value, 180.0)
	for slider: HSlider in [_panel.pitch_slider(), _panel.yaw_slider()]:
		assert_gte(slider.custom_minimum_size.y, 80.0, "big enough for a thumb")


func test_the_panel_lets_taps_through_beside_it() -> void:
	assert_eq(_panel.mouse_filter, Control.MOUSE_FILTER_IGNORE)
