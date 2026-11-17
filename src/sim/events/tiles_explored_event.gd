class_name TilesExploredEvent
extends GameEvent
## A player explored tiles they had not seen before (ADR 0007). Only sent if there are any.

var player_id: int = 0
var hexes: Array[Vector2i] = []


static func create(explorer_id: int, new_hexes: Array[Vector2i]) -> TilesExploredEvent:
	var event: TilesExploredEvent = TilesExploredEvent.new()
	event.player_id = explorer_id
	event.hexes = new_hexes
	return event
