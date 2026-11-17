class_name BattleHud
extends Control
## Buttons of a battle (ADR 0013): pause, speed and retreat at the top, the selection bar
## at the bottom. The bar is built from the player's army: one button per troop, one per
## kind of troop in the army, then "all", "none" and "free". No troop name is written here.
##
## The HUD only reports presses; the battle screen decides what they do.

signal pause_pressed
signal speed_pressed
signal retreat_confirmed
signal troop_pressed(unit_index: int)
signal type_pressed(unit_type_id: StringName)
signal all_pressed
signal clear_pressed
signal free_pressed

## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const BUTTON_SIZE: Vector2 = Vector2(150, 80)
const FONT_SIZE: int = 22
const RETREAT_TEXT: String = "Rückzug"
const RETREAT_CONFIRM_TEXT: String = "Wirklich?"

@onready var _pause_button: Button = %PauseButton
@onready var _speed_button: Button = %SpeedButton
@onready var _retreat_button: Button = %RetreatButton
@onready var _status: Label = %StatusLabel
@onready var _bar: HBoxContainer = %SelectionBar

var _troop_buttons: Dictionary[int, Button] = {}
var _troop_names: Dictionary[int, String] = {}
var _retreat_armed: bool = false


func _ready() -> void:
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	_retreat_button.pressed.connect(_on_retreat_pressed)


## Builds the selection bar for the player's army. `can_retreat` is true for an attacker.
func show_army(army: Army, units: UnitCatalog, can_retreat: bool) -> void:
	for child: Node in _bar.get_children():
		_bar.remove_child(child)
		child.queue_free()
	_troop_buttons.clear()
	_troop_names.clear()
	_retreat_button.visible = can_retreat
	var seen_types: Array[StringName] = []
	for unit_index: int in army.units.size():
		var unit_type: UnitType = units.find(army.units[unit_index].type_id)
		_troop_names[unit_index] = unit_type.display_name
		var button: Button = _add_button("")
		button.pressed.connect(func() -> void: troop_pressed.emit(unit_index))
		_troop_buttons[unit_index] = button
		if not seen_types.has(unit_type.id):
			seen_types.append(unit_type.id)
	# "All of a kind" only helps if the army has more troops than kinds.
	if seen_types.size() < army.units.size():
		for type_id: StringName in seen_types:
			var all_of_kind: Button = _add_button("Alle\n%s" % units.find(type_id).display_name)
			all_of_kind.pressed.connect(func() -> void: type_pressed.emit(type_id))
	_add_button("Alle").pressed.connect(func() -> void: all_pressed.emit())
	_add_button("Keine").pressed.connect(func() -> void: clear_pressed.emit())
	_add_button("Frei").pressed.connect(func() -> void: free_pressed.emit())


## Updates what changes during the battle: figures left per troop, pause, speed.
func show_state(figures_left: Array[int], is_paused: bool, speed: int, status: String) -> void:
	for unit_index: int in _troop_buttons:
		var left: int = figures_left[unit_index] if unit_index < figures_left.size() else 0
		_troop_buttons[unit_index].text = "%s\n%d" % [_troop_names[unit_index], left]
		_troop_buttons[unit_index].disabled = left == 0
	_pause_button.text = "Weiter" if is_paused else "Pause"
	_speed_button.text = "%d×" % speed
	_status.text = status


func troop_button(unit_index: int) -> Button:
	return _troop_buttons.get(unit_index)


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


func _add_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_bar.add_child(button)
	return button
