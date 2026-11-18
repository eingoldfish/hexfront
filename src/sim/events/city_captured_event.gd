class_name CityCapturedEvent
extends GameEvent
## A city changed hands after a battle on its tile.

var city_id: int = 0
var hex: Vector2i = Vector2i.ZERO
## City.NO_OWNER if the city was neutral.
var old_owner_id: int = 0
var new_owner_id: int = 0


static func create(city: City, previous_owner_id: int) -> CityCapturedEvent:
	var event: CityCapturedEvent = CityCapturedEvent.new()
	event.city_id = city.id
	event.hex = city.hex
	event.old_owner_id = previous_owner_id
	event.new_owner_id = city.owner_id
	return event
