class_name TurnStartedEvent
extends GameEvent
## The next player's turn began. `turn` is the round number, which rises after the last player.

var player_id: int = 0
var turn: int = 0


static func create(next_player_id: int, round_number: int) -> TurnStartedEvent:
	var event: TurnStartedEvent = TurnStartedEvent.new()
	event.player_id = next_player_id
	event.turn = round_number
	return event
