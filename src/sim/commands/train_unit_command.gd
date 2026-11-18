class_name TrainUnitCommand
extends Command
## The current player orders a troop in one of their cities (ADR 0020). A city trains one
## troop of one kind at a time. The price is paid in full with the order; the troop stands
## in the city after its training time. With `repeat` the city orders the same troop again
## whenever one is done.

const TYPE: StringName = &"train_unit"

var city_id: int = 0
var unit_type_id: StringName = &""
var repeat: bool = false


static func create(issuing_player_id: int, training_city_id: int, type_id: StringName, repeat_order: bool = false) -> TrainUnitCommand:
	var command: TrainUnitCommand = TrainUnitCommand.new()
	command.player_id = issuing_player_id
	command.city_id = training_city_id
	command.unit_type_id = type_id
	command.repeat = repeat_order
	return command


static func from_dict(data: Dictionary) -> TrainUnitCommand:
	return create(int(data["player_id"]), int(data["city_id"]), StringName(String(data["unit_type_id"])), bool(data["repeat"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "city_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "unit_type_id", TYPE_STRING)
		and DictCheck.has_type(data, "repeat", TYPE_BOOL)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var city: City = state.find_city(city_id)
	if city == null or city.owner_id != player_id or city.is_training():
		return false
	var type: UnitType = state.rules.units.find(unit_type_id)
	if type == null or not CityTraining.trainable_types(state, player_id).has(type):
		return false
	return state.stockpile_of(player_id).can_pay(type.cost)


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	var type: UnitType = state.rules.units.find(unit_type_id)
	state.stockpile_of(player_id).pay(type.cost)
	city.training_unit_id = type.id
	city.training_turns_left = maxi(type.training_turns, 1)
	city.repeat_training = repeat
	return [TrainingChangedEvent.create(city)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id, "unit_type_id": String(unit_type_id), "repeat": repeat}
