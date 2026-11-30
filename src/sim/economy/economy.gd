class_name Economy
extends RefCounted
## What cities earn (ADR 0018, ADR 0019). Everything here follows from the cities, their
## territories and the buildings standing there; nothing is stored but the stockpiles.
##
## - Buildings in a city's territory yield resources to the city's owner every turn.
## - Every building lets the city's population grow.
## - The population pays a tax, which is where gold comes from. People of a city with low
##   morale pay only part of it (ADR 0027).
## - Improvements chosen after a city's upgrades can yield resources too, and upgrades of
##   a city that has every improvement yield a fixed amount.


## Inhabitants of a city: the base and what the buildings in its territory add.
static func population(state: GameState, city: City) -> int:
	var total: int = state.rules.economy.base_population
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	for hex: Vector2i in Territory.tiles_of(state, city.id):
		if state.building_at(hex) != null:
			total += building_population(state, hex, owners)
	return total


## Inhabitants the building on `hex` brings: its own and those for every building it helps.
## `owners` is Territory.city_by_hex, passed in because callers ask for many tiles.
static func building_population(state: GameState, hex: Vector2i, owners: Dictionary[Vector2i, int]) -> int:
	var building: BuildingType = state.building_at(hex)
	if building.boosts_building_id == &"" or building.population_per_boosted == 0:
		return building.population
	var helped: int = 0
	for n: Vector2i in _own_neighbours(state, hex, owners):
		if state.buildings.get(n, &"") == building.boosts_building_id:
			helped += 1
	return building.population + helped * building.population_per_boosted


## What the building on `hex` yields each turn: by its level, and more if a building that
## helps its kind stands next to it. The best helper counts, they do not add up.
static func building_yield(state: GameState, hex: Vector2i, owners: Dictionary[Vector2i, int]) -> Dictionary[StringName, int]:
	var building: BuildingType = state.building_at(hex)
	var yields: Dictionary[StringName, int] = Research.building_yield_at_level(state.rules, building, state.building_level(hex))
	var percent: int = boost_percent(state, hex, owners)
	if percent == 0:
		return yields
	for resource_id: StringName in yields:
		@warning_ignore("integer_division")
		yields[resource_id] = yields[resource_id] * (100 + percent) / 100
	return yields


## By how many percent the building on `hex` yields more because of a helper next to it.
static func boost_percent(state: GameState, hex: Vector2i, owners: Dictionary[Vector2i, int]) -> int:
	var building: BuildingType = state.building_at(hex)
	var best: int = 0
	for n: Vector2i in _own_neighbours(state, hex, owners):
		var helper: BuildingType = state.building_at(n)
		if helper != null and helper.boosts_building_id == building.id:
			best = maxi(best, helper.boost_yield_percent)
	return best


## The tiles next to `hex` that lie in a territory of the player `hex` belongs to.
static func _own_neighbours(state: GameState, hex: Vector2i, owners: Dictionary[Vector2i, int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var city: City = state.find_city(owners.get(hex, -1))
	if city == null:
		return result
	for n: Vector2i in HexMath.neighbors(hex):
		var other: City = state.find_city(owners.get(n, -1))
		if other != null and other.owner_id == city.owner_id:
			result.append(n)
	return result


## What a player gets at the start of each of their turns, by resource id.
static func income(state: GameState, player_id: int) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	var rules: EconomyRules = state.rules.economy
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	# Inhabitants by city id: the tax depends on each city's morale.
	var inhabitants: Dictionary[int, int] = {}
	for city: City in state.cities_of(player_id):
		inhabitants[city.id] = rules.base_population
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
		inhabitants[city.id] += building_population(state, hex, owners)
		var yields: Dictionary[StringName, int] = building_yield(state, hex, owners)
		for resource_id: StringName in yields:
			total[resource_id] = total.get(resource_id, 0) + yields[resource_id]
	var tax: int = 0
	for city_id: int in inhabitants:
		@warning_ignore("integer_division")
		tax += inhabitants[city_id] * rules.tax_per_population * Morale.tax_percent(state, state.find_city(city_id)) / 100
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
