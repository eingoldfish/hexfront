class_name BattleHud
extends Control
## Buttons of a battle (ADR 0013): pause, speed and retreat at the top, the selection bar
## at the bottom. The bar is built from the player's army: one button per kind of troop in
## it, showing how many figures of that kind are left, then "all", "none" and "free". A kind
## button switches its kind in or out of the selection, so several kinds can be picked
## together (addendum to ADR 0013). No troop name is written here.
##
## Top left, one "Beschuss" button for each of the player's guns beyond the site (ADR 0028,
## H): pressed, it waits for the target; after firing it stays dead.
##
## The HUD only reports presses; the battle screen decides what they do.

signal pause_pressed
signal speed_pressed
signal retreat_confirmed
signal type_pressed(unit_type_id: StringName)
signal all_pressed
signal clear_pressed
signal free_pressed
## The player's guns beyond the site with this number shall fire.
signal support_pressed(index: int)

## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const BUTTON_SIZE: Vector2 = Vector2(150, 80)
const FONT_SIZE: int = 22
const RETREAT_TEXT: String = "Rückzug"
const RETREAT_CONFIRM_TEXT: String = "Wirklich?"
const SELECTED_COLOR: Color = Color(1.0, 0.85, 0.2)
const SELECTED_TEXT_COLOR: Color = Color(0.1, 0.1, 0.1)
const SUPPORT_TEXT: String = "Beschuss"
const SUPPORT_AIMING_TEXT: String = "Ziel antippen"
const SUPPORT_USED_TEXT: String = "Abgefeuert"

@onready var _pause_button: Button = %PauseButton
@onready var _speed_button: Button = %SpeedButton
@onready var _retreat_button: Button = %RetreatButton
@onready var _status: Label = %StatusLabel
@onready var _bar: HBoxContainer = %SelectionBar
@onready var _support: Control = %Support
@onready var _support_row: HBoxContainer = %SupportRow

var _type_buttons: Dictionary[StringName, Button] = {}
var _type_names: Dictionary[StringName, String] = {}
var _retreat_armed: bool = false
var _support_buttons: Array[Button] = []


func _ready() -> void:
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	_retreat_button.pressed.connect(_on_retreat_pressed)


## Builds the selection bar for the player's army. `can_retreat` is true for an attacker.
func show_army(army: Army, units: UnitCatalog, can_retreat: bool) -> void:
	for child: Node in _bar.get_children():
		_bar.remove_child(child)
		child.queue_free()
	_type_buttons.clear()
	_type_names.clear()
	_retreat_button.visible = can_retreat
	for unit: Unit in army.units:
		if _type_buttons.has(unit.type_id):
			continue
		var type_id: StringName = unit.type_id
		_type_names[type_id] = units.find(type_id).display_name
		var button: Button = _add_button("")
		# Shown pressed while its kind is selected; the screen sets that, not the press.
		button.toggle_mode = true
		button.add_theme_stylebox_override(&"pressed", _selected_style())
		button.add_theme_color_override(&"font_pressed_color", SELECTED_TEXT_COLOR)
		button.pressed.connect(func() -> void: type_pressed.emit(type_id))
		_type_buttons[type_id] = button
	_add_button("Alle").pressed.connect(func() -> void: all_pressed.emit())
	_add_button("Keine").pressed.connect(func() -> void: clear_pressed.emit())
	_add_button("Frei").pressed.connect(func() -> void: free_pressed.emit())


## Builds one button for each of the player's guns beyond the site; none hides the row.
func show_supports(count: int) -> void:
	for button: Button in _support_buttons:
		_support_row.remove_child(button)
		button.queue_free()
	_support_buttons.clear()
	for i: int in count:
		var button: Button = Button.new()
		button.custom_minimum_size = BUTTON_SIZE
		button.add_theme_font_size_override(&"font_size", FONT_SIZE)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_stylebox_override(&"pressed", _selected_style())
		button.add_theme_color_override(&"font_pressed_color", SELECTED_TEXT_COLOR)
		button.toggle_mode = true
		button.pressed.connect(func() -> void: support_pressed.emit(i))
		_support_row.add_child(button)
		_support_buttons.append(button)
	_support.visible = count > 0
	show_support_state([] as Array[bool], -1, false)


## Which guns have fired, which one waits for its target (-1 for none), and whether guns
## can be called now at all.
func show_support_state(used: Array[bool], aiming: int, can_fire: bool) -> void:
	var numbered: bool = _support_buttons.size() > 1
	for i: int in _support_buttons.size():
		var button: Button = _support_buttons[i]
		var is_used: bool = i < used.size() and used[i]
		if is_used:
			button.text = SUPPORT_USED_TEXT
		elif i == aiming:
			button.text = SUPPORT_AIMING_TEXT
		else:
			button.text = "%s %d" % [SUPPORT_TEXT, i + 1] if numbered else SUPPORT_TEXT
		button.disabled = is_used or not can_fire
		button.set_pressed_no_signal(i == aiming)


func support_buttons() -> Array[Button]:
	return _support_buttons.duplicate()


## Updates what changes during the battle: figures left per kind of troop, which kinds are
## selected, pause, speed.
func show_state(
	figures_by_type: Dictionary[StringName, int], selected_types: Array[StringName],
	is_paused: bool, speed: int, status: String
) -> void:
	for type_id: StringName in _type_buttons:
		var left: int = figures_by_type.get(type_id, 0)
		var button: Button = _type_buttons[type_id]
		button.text = "%s\n%d" % [_type_names[type_id], left]
		button.disabled = left == 0
		button.set_pressed_no_signal(selected_types.has(type_id))
	_pause_button.text = "Weiter" if is_paused else "Pause"
	_speed_button.text = "%d×" % speed
	_status.text = status


func type_button(unit_type_id: StringName) -> Button:
	return _type_buttons.get(unit_type_id)


func bar_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for child: Node in _bar.get_children():
		if child is Button and not child.is_queued_for_deletion():
			result.append(child)
	return result


## Retreat costs figures, so it takes two presses: the first only asks.
func _on_retreat_pressed() -> void:
	if not _retreat_armed:
		_retreat_armed = true
		_retreat_button.text = RETREAT_CONFIRM_TEXT
		get_tree().create_timer(3.0).timeout.connect(_disarm_retreat)
		return
	_disarm_retreat()
	retreat_confirmed.emit()


func _disarm_retreat() -> void:
	_retreat_armed = false
	_retreat_button.text = RETREAT_TEXT


## The look of a kind button whose kind is selected: the colour of the marks under the
## selected figures, so bar and battlefield say the same thing.
func _selected_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = SELECTED_COLOR
	style.set_corner_radius_all(6)
	return style


func _add_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_bar.add_child(button)
	return button
