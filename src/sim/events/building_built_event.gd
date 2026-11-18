class_name BuildingBuiltEvent
extends GameEvent
## A player built something on a tile, or carried out an action there.

var player_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var building_id: StringName = &""
## The tile's forest was cleared or planted: the map looks different now.
var forest_changed: bool = false


static func create(builder_id: int, tile: Vector2i, type: BuildingType) -> BuildingBuiltEvent:
	var event: BuildingBuiltEvent = BuildingBuiltEvent.new()
	event.player_id = builder_id
	event.hex = tile
	event.building_id = type.id
	event.forest_changed = type.removes_forest or type.plants_forest
	return event
