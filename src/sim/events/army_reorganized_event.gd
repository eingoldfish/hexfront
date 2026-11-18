class_name ArmyReorganizedEvent
extends GameEvent
## Troops left an army, joined one, formed a new one, were refilled or disbanded. The armies
## on the map may have changed; the view catches up from the state.

var player_id: int = 0
var hex: Vector2i = Vector2i.ZERO


static func create(owner_id: int, tile: Vector2i) -> ArmyReorganizedEvent:
	var event: ArmyReorganizedEvent = ArmyReorganizedEvent.new()
	event.player_id = owner_id
	event.hex = tile
	return event
