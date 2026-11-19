class_name PlayerEliminatedEvent
extends GameEvent
## A player lost their last city and is out of the match.

var player_id: int = 0


static func create(eliminated_id: int) -> PlayerEliminatedEvent:
	var event: PlayerEliminatedEvent = PlayerEliminatedEvent.new()
	event.player_id = eliminated_id
	return event
