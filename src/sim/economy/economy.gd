class_name Economy
extends RefCounted
## What cities earn (ADR 0018, ADR 0019). Everything here follows from the cities, their
## territories and the buildings standing there; nothing is stored but the stockpiles.
##
## - Buildings in a city's territory yield resources to the city's owner every turn.
## - Every building lets the city's population grow.
## - The population pays a tax, which is where gold comes from.
## - Improvements chosen after a city's upgrades can yield resources too, and upgrades of
##   a city that has every improvement yield a fixed amount.


## Inhabitants of a city: the base and what the buildings in its territory add.
static func population(state: GameState, city: City) -> int:
	var total: int = state.rules.economy.base_population
	for hex: Vector2i in Territory.tiles_of(state, city.id):
		var building: BuildingType = state.building_at(hex)
		if building != null:
			total += building.population
	return total


## What a player gets at the start of each of their turns, by resource id.
static func income(state: GameState, player_id: int) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	var rules: EconomyRules = state.rules.economy
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	var inhabitants: int = 0
	for city: City in state.cities_of(player_id):
		inhabitants += rules.base_population
		for improvement: CityImprovement in state.rules.city.improvements_of(city):
			for resource_id: StringName in improvement.yield_per_turn:
				total[resource_id] = total.get(resource_id, 0) + improvement.yield_per_turn[resource_id]
		var plain: int = state.rules.city.plain_upgrades_of(city)
		for resource_id: StringName in state.rules.city.plain_upgrade_yield:
			total[resource_id] = total.get(resource_id, 0) + plain * state.rules.city.plain_upgrade_yield[resource_id]
	for hex: Vector2i in state.buildings:
		var city: City = state.find_city(owners.get(hex, -1))
		if city == null or city.owner_id != player_id:
			continue
		var building: BuildingType = state.building_at(hex)
		inhabitants += building.population
		var yields: Dictionary[StringName, int] = Research.building_yield_at_level(state.rules, building, state.building_level(hex))
		for resource_id: StringName in yields:
			total[resource_id] = total.get(resource_id, 0) + yields[resource_id]
	var tax: int = inhabitants * rules.tax_per_population
	if tax > 0:
		total[rules.tax_resource_id] = total.get(rules.tax_resource_id, 0) + tax
	return total


## Pays a player their income. The end-turn command calls this for the player whose turn
## begins.
static func collect(state: GameState, player_id: int) -> void:
	state.stockpile_of(player_id).add(paid_income(state, player_id))


## What a player is really paid: their income, and for a bot the share of it the match's
## difficulty gives it (ADR 0023, question F). Amounts are rounded down, but a bot that earns
## something is paid at least 1 of it.
static func paid_income(state: GameState, player_id: int) -> Dictionary[StringName, int]:
	var earned: Dictionary[StringName, int] = income(state, player_id)
	var player: PlayerState = state.find_player(player_id)
	var level: BotDifficultyLevel = state.rules.bots.level(state.difficulty)
	if player == null or not player.is_bot or level == null or level.income_percent == 100:
		return earned
	var paid: Dictionary[StringName, int] = {}
	for resource_id: StringName in earned:
		@warning_ignore("integer_division")
		paid[resource_id] = maxi(earned[resource_id] * level.income_percent / 100, 1 if earned[resource_id] > 0 else 0)
	return paid
