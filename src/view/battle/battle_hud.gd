class_name BattleHud
extends Control
## Buttons of a battle (ADR 0009): one per own squad plus "all" at the bottom; pause, speed
## and retreat at the top right; the result with "continue" when the battle is over.
## It only emits signals; the screen that owns it talks to the BattleView.

signal squad_pressed(squad_id: int)
signal all_pressed
signal pause_toggled(paused: bool)
signal speed_pressed
signal retreat_pressed
signal continue_pressed

## Roughly 48 dp on a phone after the canvas stretch (CLAUDE.md touch targets).
const BUTTON_HEIGHT: float = 80.0

var _squad_buttons: Dictionary[int, Button] = {}

@onready var _squad_row: HBoxContainer = %SquadRow
@onready var _all_button: Button = %AllButton
@onready var _pause_button: Button = %PauseButton
@onready var _speed_button: Button = %SpeedButton
@onready var _retreat_button: Button = %RetreatButton
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	_all_button.pressed.connect(func() -> void: all_pressed.emit())
	_pause_button.toggled.connect(func(pressed: bool) -> void: pause_toggled.emit(pressed))
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	_retreat_button.pressed.connect(func() -> void: retreat_pressed.emit())
	_continue_button.pressed.connect(func() -> void: continue_pressed.emit())


## One button per squad of the player, in this order.
func set_squads(squad_ids: Array[int], names: Array[String]) -> void:
	for button: Button in _squad_buttons.values():
		_squad_row.remove_child(button)
		button.free()
	_squad_buttons.clear()
	for i: int in squad_ids.size():
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(170.0, BUTTON_HEIGHT)
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.add_theme_font_size_override(&"font_size", 22)
		button.text = names[i]
		var squad_id: int = squad_ids[i]
		button.pressed.connect(func() -> void: squad_pressed.emit(squad_id))
		_squad_row.add_child(button)
		_squad_row.move_child(button, i)
		_squad_buttons[squad_id] = button


## Shows which squads are selected and how strong each one still is.
func show_squads(selected: Array[int], figures_alive: Dictionary[int, int], names: Dictionary[int, String]) -> void:
	for squad_id: int in _squad_buttons:
		var button: Button = _squad_buttons[squad_id]
		var alive: int = figures_alive.get(squad_id, 0)
		button.set_pressed_no_signal(selected.has(squad_id))
		button.disabled = alive <= 0
		button.text = "%s  %d" % [names.get(squad_id, ""), alive]


func set_speed(speed: int) -> void:
	_speed_button.text = "%d×" % speed


func set_retreat_available(available: bool) -> void:
	_retreat_button.visible = available


## Ends the battle on screen: the result replaces the battle buttons.
func show_result(text: String) -> void:
	_result_label.text = text
	_result_panel.visible = true
	_retreat_button.disabled = true
	_pause_button.disabled = true


func is_result_shown() -> bool:
	return _result_panel.visible


func squad_button(squad_id: int) -> Button:
	return _squad_buttons.get(squad_id)
