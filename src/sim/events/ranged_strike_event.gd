class_name RangedStrikeEvent
extends GameEvent
## An army's guns fired at an enemy army on the world map (ADR 0028). If the target lost its
## last troop, an ArmyDestroyedEvent follows.

var army_id: int = 0
var owner_id: int = 0
var from_hex: Vector2i = Vector2i.ZERO
var target_army_id: int = 0
var target_owner_id: int = 0
var target_hex: Vector2i = Vector2i.ZERO
var figures_lost: int = 0


static func create(shooter: Army, target: Army, lost: int) -> RangedStrikeEvent:
	var event: RangedStrikeEvent = RangedStrikeEvent.new()
	event.army_id = shooter.id
	event.owner_id = shooter.owner_id
	event.from_hex = shooter.hex
	event.target_army_id = target.id
	event.target_owner_id = target.owner_id
	event.target_hex = target.hex
	event.figures_lost = lost
	return event
