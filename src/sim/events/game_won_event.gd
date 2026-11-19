class_name GameWonEvent
extends GameEvent
## The match is decided.

var winner_id: int = 0


static func create(winning_player_id: int) -> GameWonEvent:
	var event: GameWonEvent = GameWonEvent.new()
	event.winner_id = winning_player_id
	return event
