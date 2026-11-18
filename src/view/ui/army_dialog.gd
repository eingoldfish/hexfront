class_name ArmyDialog
extends Control
## The troops of the selected army (ADR 0020, questions G and K). Tap troops to choose them,
## then send the chosen ones off ("Auswahl ziehen": the map then shows where they can go) or
## disband them. Disbanding asks once more, because there is no refund.
##
## Emits signals instead of changing the game; main turns them into commands.

signal move_chosen(unit_indices: Array[int])
signal disband_chosen(army_id: int, unit_indices: Array[int])

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
const DISBAND_TEXT: String = "Auswahl auflösen"
const DISBAND_CONFIRM_TEXT: String = "Wirklich auflösen?"

var _title: Label
var _units: GridContainer
var _move_button: Button
var _disband_button: Button
var _army_id: int = -1
var _is_disband_armed: bool = false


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
	_units = GridContainer.new()
	_units.columns = 2
	_units.add_theme_constant_override(&"h_separation", 8)
	_units.add_theme_constant_override(&"v_separation", 8)
	column.add_child(_units)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	column.add_child(actions)
	_move_button = _button("Auswahl ziehen")
	_move_button.pressed.connect(func() -> void:
		move_chosen.emit(chosen())
		close())
	actions.add_child(_move_button)
	_disband_button = _button(DISBAND_TEXT)
	_disband_button.pressed.connect(_on_disband_pressed)
	actions.add_child(_disband_button)
	var done: Button = _button("Schließen")
	done.pressed.connect(close)
	actions.add_child(done)
	visible = false


## Opens with the troops of `army`, none chosen.
func show_for(state: GameState, army: Army) -> void:
	_army_id = army.id
	_title.text = "Armee: Truppen antippen, um sie zu wählen"
	for child: Node in _units.get_children():
		_units.remove_child(child)
		child.queue_free()
	for unit: Unit in army.units:
		var toggle: Button = _button(unit_text(unit, state.rules.units))
		toggle.toggle_mode = true
		toggle.toggled.connect(func(_pressed: bool) -> void: _on_choice_changed())
		_units.add_child(toggle)
	_on_choice_changed()
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Indices of the chosen troops, in the order of the army.
func chosen() -> Array[int]:
	var indices: Array[int] = []
	for i: int in _units.get_child_count():
		if (_units.get_child(i) as Button).button_pressed:
			indices.append(i)
	return indices


## The texts of the troops, in order (for tests).
func unit_texts() -> Array[String]:
	var result: Array[String] = []
	for child: Node in _units.get_children():
		result.append((child as Button).text)
	return result


## Chooses or lets go the troop at `index`, as a tap would (for tests).
func toggle_unit(index: int) -> void:
	var toggle: Button = _units.get_child(index)
	toggle.button_pressed = not toggle.button_pressed


func press_move() -> void:
	_move_button.pressed.emit()


func press_disband() -> void:
	_disband_button.pressed.emit()


func is_move_enabled() -> bool:
	return not _move_button.disabled


func disband_text() -> String:
	return _disband_button.text


## E.g. "Infanterie 6/8".
static func unit_text(unit: Unit, units: UnitCatalog) -> String:
	var type: UnitType = units.find(unit.type_id)
	if type == null:
		return "%s %d" % [unit.type_id, unit.figures]
	return "%s %d/%d" % [type.display_name, unit.figures, type.full_figures()]


func _on_choice_changed() -> void:
	var any: bool = not chosen().is_empty()
	_move_button.disabled = not any
	_disband_button.disabled = not any
	# A changed choice needs a fresh confirmation.
	_is_disband_armed = false
	_disband_button.text = DISBAND_TEXT


func _on_disband_pressed() -> void:
	if not _is_disband_armed:
		_is_disband_armed = true
		_disband_button.text = DISBAND_CONFIRM_TEXT
		return
	disband_chosen.emit(_army_id, chosen())
	close()


static func _button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 22)
	return button
