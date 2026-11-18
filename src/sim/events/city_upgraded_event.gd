class_name CityUpgradedEvent
extends GameEvent
## A city was raised a level. If `has_open_choice`, its owner may now choose an improvement.

var city_id: int = 0
var owner_id: int = 0
var new_level: int = 0
var has_open_choice: bool = false


static func create(city: City) -> CityUpgradedEvent:
	var event: CityUpgradedEvent = CityUpgradedEvent.new()
	event.city_id = city.id
	event.owner_id = city.owner_id
	event.new_level = city.level
	event.has_open_choice = city.open_choices > 0
	return event
