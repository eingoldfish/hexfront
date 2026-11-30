class_name ChooseImprovementCommand
extends Command
## The owner of a city chooses the improvement an upgrade entitles it to (ADR 0018,
## question E). The choice does not have to be made at once: it stays open, also over a save.

const TYPE: StringName = &"choose_improvement"

var city_id: int = 0
var improvement_id: StringName = &""


static func create(issuing_player_id: int, improved_city_id: int, chosen_improvement_id: StringName) -> ChooseImprovementCommand:
	var command: ChooseImprovementCommand = ChooseImprovementCommand.new()
	command.player_id = issuing_player_id
	command.city_id = improved_city_id
	command.improvement_id = chosen_improvement_id
	return command


static func from_dict(data: Dictionary) -> ChooseImprovementCommand:
	return create(int(data["player_id"]), int(data["city_id"]), StringName(String(data["improvement_id"])))


static func is_valid_payload(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "city_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "improvement_id", TYPE_STRING)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var city: City = state.find_city(city_id)
	if city == null or city.owner_id != player_id or city.open_choices <= 0:
		return false
	var improvement: CityImprovement = state.rules.city.find_improvement(improvement_id)
	return improvement != null and Research.open_improvements(state, city).has(improvement)


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	city.open_choices -= 1
	city.improvements.append(improvement_id)
	# A watchtower shows more at once.
	FogOfWar.reveal_visible(state, player_id)
	return [CityImprovedEvent.create(city, improvement_id)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id, "improvement_id": String(improvement_id)}
