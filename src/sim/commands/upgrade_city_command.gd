class_name UpgradeCityCommand
extends Command
## The current player raises one of their cities by a level (ADR 0018, question E). The city
## must have grown enough: buildings in its territory raise its population. The upgrade is
## paid from the stockpile.
##
## Afterwards the owner chooses an improvement with ChooseImprovementCommand. Cities can be
## raised without end; once a city has every improvement, an upgrade brings income instead.

const TYPE: StringName = &"upgrade_city"

var city_id: int = 0


static func create(issuing_player_id: int, upgraded_city_id: int) -> UpgradeCityCommand:
	var command: UpgradeCityCommand = UpgradeCityCommand.new()
	command.player_id = issuing_player_id
	command.city_id = upgraded_city_id
	return command


static func from_dict(data: Dictionary) -> UpgradeCityCommand:
	return create(int(data["player_id"]), int(data["city_id"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int(data, "city_id", 0, DictCheck.MAX_SAFE_JSON_INT)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var city: City = state.find_city(city_id)
	if city == null or city.owner_id != player_id:
		return false
	var step: CityLevelRule = state.rules.city.next_level(city)
	if step == null or Economy.population(state, city) < step.required_population:
		return false
	return state.stockpile_of(player_id).can_pay(step.cost)


func apply(state: GameState) -> Array[GameEvent]:
	var city: City = state.find_city(city_id)
	var rules: CityRules = state.rules.city
	state.stockpile_of(player_id).pay(rules.next_level(city).cost)
	if Research.next_upgrade_brings_choice(state, city):
		city.open_choices += 1
	city.level += 1
	# A bigger city may own and see more.
	FogOfWar.reveal_visible(state, player_id)
	return [CityUpgradedEvent.create(city)]


func payload_to_dict() -> Dictionary:
	return {"city_id": city_id}
