class_name UnitTrainedEvent
extends GameEvent
## A city finished training a troop; it stands in the city now.

var city_id: int = 0
var army_id: int = 0
var unit_type_id: StringName = &""


static func create(city: City, army: Army, type_id: StringName) -> UnitTrainedEvent:
	var event: UnitTrainedEvent = UnitTrainedEvent.new()
	event.city_id = city.id
	event.army_id = army.id
	event.unit_type_id = type_id
	return event
