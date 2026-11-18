class_name CityImprovedEvent
extends GameEvent
## A city got the improvement its owner chose.

var city_id: int = 0
var improvement_id: StringName = &""


static func create(city: City, chosen_improvement_id: StringName) -> CityImprovedEvent:
	var event: CityImprovedEvent = CityImprovedEvent.new()
	event.city_id = city.id
	event.improvement_id = chosen_improvement_id
	return event
