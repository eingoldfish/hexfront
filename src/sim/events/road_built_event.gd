class_name RoadBuiltEvent
extends GameEvent
## A road was built on a tile (ADR 0008).

var player_id: int = 0
var hex: Vector2i = Vector2i.ZERO


static func create(builder_id: int, road_hex: Vector2i) -> RoadBuiltEvent:
	var event: RoadBuiltEvent = RoadBuiltEvent.new()
	event.player_id = builder_id
	event.hex = road_hex
	return event
