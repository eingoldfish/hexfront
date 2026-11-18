class_name TrainingChangedEvent
extends GameEvent
## What a city trains changed: an order was given, cancelled, or set to repeat or not.

var city_id: int = 0


static func create(city: City) -> TrainingChangedEvent:
	var event: TrainingChangedEvent = TrainingChangedEvent.new()
	event.city_id = city.id
	return event
