class_name ImprovementDialog
extends Control
## Shown after a city was raised a level: every improvement the city can still get, one
## button each (ADR 0018). "Später" closes it; the choice stays open and can be made from the
## city's tile.
##
## Emits a signal instead of changing the game; main turns it into a command.

signal improvement_chosen(city_id: int, improvement_id: StringName)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0

var _title: Label
var _grid: GridContainer
var _city_id: int = -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Covers the map while open, so no tap goes through to it.
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	# Opaque, unlike the bars on the map: other panels must not shine through the choices.
	var style: StyleBoxFlat = UiStyle.panel()
	style.bg_color.a = 1.0
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 26)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	# Two columns keep five and more choices on a phone in landscape.
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	column.add_child(grid)
	_grid = grid
	var later: Button = _button("Später")
	later.pressed.connect(close)
	column.add_child(later)
	visible = false


## Opens for a city that is owed an improvement; does nothing if it is owed none.
func show_for(state: GameState, city: City) -> void:
	if city.open_choices <= 0:
		return
	_city_id = city.id
	_title.text = "Stufe %d erreicht – wähle eine Verbesserung" % city.level
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for improvement: CityImprovement in state.rules.city.open_improvements(city):
		var button: Button = _button(TilePanel.improvement_text(improvement, state.rules.resources))
		button.pressed.connect(func() -> void:
			improvement_chosen.emit(_city_id, improvement.id)
			close())
		_grid.add_child(button)
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func title() -> String:
	return _title.text


## The texts of the choices, in order (for tests).
func choices() -> Array[String]:
	var result: Array[String] = []
	for child: Node in _grid.get_children():
		result.append((child as Button).text)
	return result


## Presses the choice at `index`, as a tap would (for tests).
func press_choice(index: int) -> void:
	(_grid.get_child(index) as Button).pressed.emit()


static func _button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(360, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 22)
	return button
