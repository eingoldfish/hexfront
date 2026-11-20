extends GutTest
## The debug sliders for the number and the size of the trees of a forest tile.

var _panel: ForestDebugPanel


func before_each() -> void:
	_panel = ForestDebugPanel.new()
	add_child_autofree(_panel)
	_panel.setup(21)


func test_it_starts_hidden_with_the_sets_own_forest() -> void:
	assert_false(_panel.visible)
	assert_eq(_panel.count_slider().value, 21.0)
	assert_eq(_panel.size_slider().value, 100.0)
	assert_eq(_panel.count_text(), "Bäume je Tile: 21")
	assert_eq(_panel.size_text(), "Baumgröße: 100 %")
	_panel.set_shown(true)
	assert_true(_panel.visible)


func test_moving_a_slider_reports_count_and_size() -> void:
	watch_signals(_panel)
	_panel.count_slider().value = 40.0
	assert_signal_emitted_with_parameters(_panel, "forest_changed", [40, 100])
	assert_eq(_panel.count_text(), "Bäume je Tile: 40")
	_panel.size_slider().value = 60.0
	assert_signal_emitted_with_parameters(_panel, "forest_changed", [40, 60])
	assert_eq(_panel.size_text(), "Baumgröße: 60 %")


func test_the_sliders_keep_to_their_range() -> void:
	_panel.count_slider().value = 500.0
	assert_eq(_panel.count_slider().value, float(ForestDebugPanel.MAX_TREES))
	_panel.count_slider().value = 0.0
	assert_eq(_panel.count_slider().value, float(ForestDebugPanel.MIN_TREES), "a forest keeps at least one tree")
	_panel.size_slider().value = 1.0
	assert_eq(_panel.size_slider().value, float(ForestDebugPanel.MIN_SIZE_PERCENT))


func test_reset_goes_back_to_the_sets_own_forest() -> void:
	_panel.count_slider().value = 5.0
	_panel.size_slider().value = 250.0
	watch_signals(_panel)
	_panel.reset_forest()
	assert_eq(_panel.count_slider().value, 21.0)
	assert_eq(_panel.size_slider().value, 100.0)
	assert_signal_emitted_with_parameters(_panel, "forest_changed", [21, 100])


func test_the_sliders_are_big_enough_for_a_thumb() -> void:
	assert_gte(_panel.count_slider().custom_minimum_size.y, 48.0)
	assert_gte(_panel.size_slider().custom_minimum_size.y, 48.0)
