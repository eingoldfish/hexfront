class_name TurnHud
extends Control
## Bottom-right bar: current round and player, and the "end turn" button.
## Emits a signal instead of changing the game; main turns it into a command.

signal end_turn_pressed

@onready var _label: Label = %TurnLabel
@onready var _button: Button = %EndTurnButton


func _ready() -> void:
	_button.pressed.connect(func() -> void: end_turn_pressed.emit())


## Shows the round and whose turn it is; the button only works on the human's turn.
func show_state(state: GameState, human_player_id: int) -> void:
	var player: PlayerState = state.current_player()
	_label.text = "Runde %d · %s" % [state.turn, player.display_name]
	_button.disabled = player.id != human_player_id


func is_end_turn_enabled() -> bool:
	return not _button.disabled
