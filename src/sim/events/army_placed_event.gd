class_name ArmyPlacedEvent
extends GameEvent
## An army was put on another tile without walking there (debug tool).

var army_id: int = 0
var owner_id: int = 0
var from: Vector2i = Vector2i.ZERO
var to: Vector2i = Vector2i.ZERO


static func create(army: Army, old_hex: Vector2i, new_hex: Vector2i) -> ArmyPlacedEvent:
	var event: ArmyPlacedEvent = ArmyPlacedEvent.new()
	event.army_id = army.id
	event.owner_id = army.owner_id
	event.from = old_hex
	event.to = new_hex
	return event
