class_name UpgradeCityCommand
extends Command
## The current player raises one of their cities by a level and chooses an improvement for it
## (ADR 0018, question E). The city must have grown enough: buildings in its territory raise
## its population. The upgrade is paid from the stockpile.

const TYPE: StringName = &"upgrade_city"

var city_id: int = 0
var improvement_id: StringName = &""


static func create(issuing_player_id: int, upgraded_city_id: int, chosen_improvement_id: StringName) -> UpgradeCityCommand:
	var command: UpgradeCityCommand = UpgradeCityCommand.new()
	command.player_id = issuing_player_id
	command.city_id = upgraded_city_id
	command.improvement_id = chosen_improvement_id
	return command


static func from_dict(data: Dictionary) -> UpgradeCityCommand:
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
	if city == null or city.owner_id != player_id:
		return false
	var rules: CityRules = state.rules.city
	var step: CityLevelRule = rules.next_level(city)
	if step == null or rules.find_improvement(improvement_id) == null or city.improvements.has(improvement_id):
		return false
	if Economy.population(state, city) < step.required_population:
		return false
	return state.stockpile_of(player_id).can_pay(step.cost)


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	state.stockpile_of(player_id).pay(state.rules.city.next_level(city).cost)
	city.level += 1
	city.improvements.append(improvement_id)
	# A bigger city may own and see more.
	FogOfWar.reveal_visible(state, player_id)
	return [CityUpgradedEvent.create(city, improvement_id)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id, "improvement_id": String(improvement_id)}
