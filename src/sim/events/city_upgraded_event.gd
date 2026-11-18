class_name CityUpgradedEvent
extends GameEvent
## A city was raised a level and got the improvement its owner chose.

var city_id: int = 0
var new_level: int = 0
var improvement_id: StringName = &""


static func create(city: City, chosen_improvement_id: StringName) -> CityUpgradedEvent:
	var event: CityUpgradedEvent = CityUpgradedEvent.new()
	event.city_id = city.id
	event.new_level = city.level
	event.improvement_id = chosen_improvement_id
	return event
