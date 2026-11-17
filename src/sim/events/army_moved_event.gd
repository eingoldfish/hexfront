class_name ArmyMovedEvent
extends GameEvent
## An army walked from tile to tile.

var army_id: int = 0
var owner_id: int = 0
## The tiles walked, start and end included; neighbours follow each other.
var route: Array[Vector2i] = []


static func create(army: Army, walked: Array[Vector2i]) -> ArmyMovedEvent:
	var event: ArmyMovedEvent = ArmyMovedEvent.new()
	event.army_id = army.id
	event.owner_id = army.owner_id
	event.route = walked
	return event
