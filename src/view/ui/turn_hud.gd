class_name TurnHud
extends Control
## Bottom-right bar: current round and player, "build road" for the selected army and the
## "end turn" button.
## Emits a signal instead of changing the game; main turns it into a command.

signal end_turn_pressed
signal build_road_pressed
signal army_pressed
signal refill_pressed

@onready var _label: Label = %TurnLabel
@onready var _button: Button = %EndTurnButton
@onready var _build_road_button: Button = %BuildRoadButton
@onready var _army_button: Button = %ArmyButton
@onready var _refill_button: Button = %RefillButton


func _ready() -> void:
	_button.pressed.connect(func() -> void: end_turn_pressed.emit())
	_build_road_button.pressed.connect(func() -> void: build_road_pressed.emit())
	_army_button.pressed.connect(func() -> void: army_pressed.emit())
	_refill_button.pressed.connect(func() -> void: refill_pressed.emit())


## Shows the button only when the selected army may build a road where it stands.
func set_build_road_available(available: bool) -> void:
	_build_road_button.visible = available


## Shows "Armee" while an own army is selected: it opens the list of its troops.
func set_army_available(available: bool) -> void:
	_army_button.visible = available


func is_army_available() -> bool:
	return _army_button.visible


## Shows "Auffüllen" with its price while the selected army can be refilled where it stands;
## disabled if the player cannot pay.
func set_refill(available: bool, price: String = "", affordable: bool = true) -> void:
	_refill_button.visible = available
	_refill_button.text = "Auffüllen" if price == "" else "Auffüllen · %s" % price
	_refill_button.disabled = not affordable


func is_refill_available() -> bool:
	return _refill_button.visible


func refill_text() -> String:
	return _refill_button.text


func is_build_road_available() -> bool:
	return _build_road_button.visible


## Shows the round and whose turn it is; the button only works on the human's turn.
func show_state(state: GameState, human_player_id: int) -> void:
	var player: PlayerState = state.current_player()
	_label.text = "Runde %d · %s" % [state.turn, player.display_name]
	_button.disabled = player.id != human_player_id or state.is_over


func is_end_turn_enabled() -> bool:
	return not _button.disabled
