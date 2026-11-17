class_name ArmyDestroyedEvent
extends GameEvent
## An army lost its last troop and left the map.

var army_id: int = 0
var owner_id: int = 0
var hex: Vector2i = Vector2i.ZERO


static func create(army: Army) -> ArmyDestroyedEvent:
	var event: ArmyDestroyedEvent = ArmyDestroyedEvent.new()
	event.army_id = army.id
	event.owner_id = army.owner_id
	event.hex = army.hex
	return event
