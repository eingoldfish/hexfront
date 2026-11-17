class_name MoveBlockedEvent
extends GameEvent
## An army stopped short of its target: an army its owner had not seen stood on the next tile
## of its route (ADR 0007, addendum of 2026-11-17).

var army_id: int = 0
var owner_id: int = 0
## The occupied tile the army could not enter.
var blocked_hex: Vector2i = Vector2i.ZERO


static func create(army: Army, occupied_hex: Vector2i) -> MoveBlockedEvent:
	var event: MoveBlockedEvent = MoveBlockedEvent.new()
	event.army_id = army.id
	event.owner_id = army.owner_id
	event.blocked_hex = occupied_hex
	return event
