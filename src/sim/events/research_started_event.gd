class_name ResearchStartedEvent
extends GameEvent
## A player began researching a technology.

var player_id: int = 0
var tech_id: StringName = &""


static func create(researcher_id: int, started_id: StringName) -> ResearchStartedEvent:
	var event: ResearchStartedEvent = ResearchStartedEvent.new()
	event.player_id = researcher_id
	event.tech_id = started_id
	return event
