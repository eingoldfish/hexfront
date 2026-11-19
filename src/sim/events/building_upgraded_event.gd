class_name BuildingUpgradedEvent
extends GameEvent
## A player raised a building on a tile by a level.

var player_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var new_level: int = 0


static func create(builder_id: int, tile: Vector2i, level: int) -> BuildingUpgradedEvent:
	var event: BuildingUpgradedEvent = BuildingUpgradedEvent.new()
	event.player_id = builder_id
	event.hex = tile
	event.new_level = level
	return event
