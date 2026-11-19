class_name TroopsJoinedEvent
extends GameEvent
## Troops left their army and walked over to another army of the same player, which took
## them in. They are no army of their own on the way, so no ArmyMovedEvent tells of it; the
## view plays this walk with a figure that goes away when it arrives.

var owner_id: int = 0
## The army that took the troops in.
var host_army_id: int = 0
## The tiles walked, from the tile the troops left to the host's tile, both included.
var route: Array[Vector2i] = []
## How many troops walked over.
var unit_count: int = 0


static func create(owner: int, host: Army, walked: Array[Vector2i], units: int) -> TroopsJoinedEvent:
	var event: TroopsJoinedEvent = TroopsJoinedEvent.new()
	event.owner_id = owner
	event.host_army_id = host.id
	event.route = walked
	event.unit_count = units
	return event
