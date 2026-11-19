class_name CameraDebugPanel
extends Control
## Debug aid: two sliders at the left edge to play with the map's perspective, the tilt of
## the camera and the turn of the map around its vertical axis, and a button that puts both
## back. Switched on in the game menu's debug page. It sits at the edge so the map stays in
## view while the sliders move.
##
## Changes what is drawn, never the game. The game itself keeps its fixed view (ADR 0006).

signal angles_changed(pitch_degrees: float, yaw_degrees: float)

const MIN_PITCH: float = 15.0
const MAX_PITCH: float = 90.0
const MAX_YAW: float = 180.0
## Touch targets are at least about 48 dp high.
const ROW_HEIGHT: float = 80.0

var _pitch: HSlider
var _yaw: HSlider
var _pitch_label: Label
var _yaw_label: Label
var _default_pitch: float = 50.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	margin.grow_vertical = Control.GROW_DIRECTION_BOTH
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 16)
	add_child(margin)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiStyle.panel())
	margin.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	panel.add_child(column)
	_pitch_label = _label(column)
	_pitch = _slider(column, MIN_PITCH, MAX_PITCH)
	_yaw_label = _label(column)
	_yaw = _slider(column, -MAX_YAW, MAX_YAW)
	var reset: Button = Button.new()
	reset.text = "Zurücksetzen"
	reset.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	reset.add_theme_font_size_override(&"font_size", 20)
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(reset_angles)
	column.add_child(reset)
	_show_values()
	visible = false


## Sets the sliders to the camera's own angles; "reset" goes back to this tilt and no turn.
func setup(pitch_degrees: float, yaw_degrees: float) -> void:
	_default_pitch = pitch_degrees
	_pitch.set_value_no_signal(pitch_degrees)
	_yaw.set_value_no_signal(yaw_degrees)
	_show_values()


func set_shown(shown: bool) -> void:
	visible = shown


func pitch_slider() -> HSlider:
	return _pitch


func yaw_slider() -> HSlider:
	return _yaw


func pitch_text() -> String:
	return _pitch_label.text


func yaw_text() -> String:
	return _yaw_label.text


func reset_angles() -> void:
	_pitch.set_value_no_signal(_default_pitch)
	_yaw.set_value_no_signal(0.0)
	_on_changed(0.0)


func _label(parent: Container) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", 20)
	parent.add_child(label)
	return label


func _slider(parent: Container, low: float, high: float) -> HSlider:
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(320, ROW_HEIGHT)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_changed)
	parent.add_child(slider)
	return slider


func _on_changed(_value: float) -> void:
	_show_values()
	angles_changed.emit(_pitch.value, _yaw.value)


func _show_values() -> void:
	_pitch_label.text = "Neigung: %d°" % roundi(_pitch.value)
	_yaw_label.text = "Drehung: %d°" % roundi(_yaw.value)
