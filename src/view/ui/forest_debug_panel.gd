class_name ForestDebugPanel
extends Control
## Debug aid: two sliders at the right edge to play with the look of the forests, the number
## of trees on a forest tile and their size, and a button that puts both back. Switched on
## in the game menu's debug page. It sits at the edge so the map stays in view while the
## sliders move.
##
## Changes what is drawn, never the game.

signal forest_changed(tree_count: int, size_percent: int)

const MIN_TREES: int = 1
const MAX_TREES: int = 60
## Size of the trees relative to the visual set's own, in percent.
const MIN_SIZE_PERCENT: int = 25
const MAX_SIZE_PERCENT: int = 300
const SIZE_STEP: int = 5
## Touch targets are at least about 48 dp high.
const ROW_HEIGHT: float = 80.0

var _count: HSlider
var _size: HSlider
var _count_label: Label
var _size_label: Label
var _default_count: int = MIN_TREES


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.grow_vertical = Control.GROW_DIRECTION_BOTH
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_right", 16)
	add_child(margin)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiStyle.panel())
	margin.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	panel.add_child(column)
	_count_label = _label(column)
	_count = _slider(column, MIN_TREES, MAX_TREES, 1)
	_size_label = _label(column)
	_size = _slider(column, MIN_SIZE_PERCENT, MAX_SIZE_PERCENT, SIZE_STEP)
	var reset: Button = Button.new()
	reset.text = "Zurücksetzen"
	reset.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	reset.add_theme_font_size_override(&"font_size", 20)
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(reset_forest)
	column.add_child(reset)
	_size.set_value_no_signal(100)
	_show_values()
	visible = false


## Sets the count slider to the visual set's own number of trees; "reset" goes back to it
## and to the set's own size.
func setup(tree_count: int) -> void:
	_default_count = tree_count
	_count.set_value_no_signal(tree_count)
	_size.set_value_no_signal(100)
	_show_values()


func set_shown(shown: bool) -> void:
	visible = shown


func count_slider() -> HSlider:
	return _count


func size_slider() -> HSlider:
	return _size


func count_text() -> String:
	return _count_label.text


func size_text() -> String:
	return _size_label.text


func reset_forest() -> void:
	_count.set_value_no_signal(_default_count)
	_size.set_value_no_signal(100)
	_on_changed(0.0)


func _label(parent: Container) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", 20)
	parent.add_child(label)
	return label


func _slider(parent: Container, low: int, high: int, step: int) -> HSlider:
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(320, ROW_HEIGHT)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_changed)
	parent.add_child(slider)
	return slider


func _on_changed(_value: float) -> void:
	_show_values()
	forest_changed.emit(roundi(_count.value), roundi(_size.value))


func _show_values() -> void:
	_count_label.text = "Bäume je Tile: %d" % roundi(_count.value)
	_size_label.text = "Baumgröße: %d %%" % roundi(_size.value)
