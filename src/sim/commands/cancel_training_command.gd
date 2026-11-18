class_name CancelTrainingCommand
extends Command
## The current player calls off the training in one of their cities and gets the price of
## the troop back (ADR 0020, question C).

const TYPE: StringName = &"cancel_training"

var city_id: int = 0


static func create(issuing_player_id: int, training_city_id: int) -> CancelTrainingCommand:
	var command: CancelTrainingCommand = CancelTrainingCommand.new()
	command.player_id = issuing_player_id
	command.city_id = training_city_id
	return command


static func from_dict(data: Dictionary) -> CancelTrainingCommand:
	return create(int(data["player_id"]), int(data["city_id"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int(data, "city_id", 0, DictCheck.MAX_SAFE_JSON_INT)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var city: City = state.find_city(city_id)
	return city != null and city.owner_id == player_id and city.is_training()


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	state.stockpile_of(player_id).add(state.rules.units.find(city.training_unit_id).cost)
	city.clear_training()
	return [TrainingChangedEvent.create(city)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id}
