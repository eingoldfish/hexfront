class_name BuildingDemolishedEvent
extends GameEvent
## A player tore down a building on a tile.

var player_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var building_id: StringName = &""


static func create(builder_id: int, tile: Vector2i, type: BuildingType) -> BuildingDemolishedEvent:
	var event: BuildingDemolishedEvent = BuildingDemolishedEvent.new()
	event.player_id = builder_id
	event.hex = tile
	event.building_id = type.id
	return event
