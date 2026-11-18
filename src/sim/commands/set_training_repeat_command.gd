class_name SetTrainingRepeatCommand
extends Command
## The current player switches the repeating of a city's training on or off (ADR 0020,
## question B). It only changes what happens when the troop in training is done.

const TYPE: StringName = &"set_training_repeat"

var city_id: int = 0
var repeat: bool = false


static func create(issuing_player_id: int, training_city_id: int, repeat_order: bool) -> SetTrainingRepeatCommand:
	var command: SetTrainingRepeatCommand = SetTrainingRepeatCommand.new()
	command.player_id = issuing_player_id
	command.city_id = training_city_id
	command.repeat = repeat_order
	return command


static func from_dict(data: Dictionary) -> SetTrainingRepeatCommand:
	return create(int(data["player_id"]), int(data["city_id"]), bool(data["repeat"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "city_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "repeat", TYPE_BOOL)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var city: City = state.find_city(city_id)
	return city != null and city.owner_id == player_id and city.is_training() and city.repeat_training != repeat


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	city.repeat_training = repeat
	return [TrainingChangedEvent.create(city)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id, "repeat": repeat}
