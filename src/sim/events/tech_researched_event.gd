class_name TechResearchedEvent
extends GameEvent
## A player finished researching a technology.

var player_id: int = 0
var tech_id: StringName = &""


static func create(researcher_id: int, researched_id: StringName) -> TechResearchedEvent:
	var event: TechResearchedEvent = TechResearchedEvent.new()
	event.player_id = researcher_id
	event.tech_id = researched_id
	return event
