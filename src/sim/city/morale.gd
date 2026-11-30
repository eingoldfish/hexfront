class_name Morale
extends RefCounted
## The morale of a player's city (ADR 0027): how content its people are with their owner,
## from 0 to 100.
##
## A few visible factors add up to a target. At the start of the owner's turn the morale
## moves towards it by a few points (question A). Low morale wants troops in the city; every
## troop missing lowers the morale further, below the target too (unrest, question C). Under
## a set value the people pay only part of their tax (question D). Neutral cities have no
## morale (question G).

## Factor ids, for the view to name them.
const BASE: StringName = &"base"
const CONQUERED: StringName = &"conquered"
const CAPITAL: StringName = &"capital"
const IMPROVEMENT: StringName = &"improvement"
const HUNGER: StringName = &"hunger"
const ENEMY_IN_TERRITORY: StringName = &"enemy_in_territory"
const DISTANCE: StringName = &"distance"


## One part of a city's target: what it is and how much it adds (negative: takes off).
## `improvement_id` names the improvement for IMPROVEMENT.
class Factor:
	var id: StringName
	var amount: int
	var improvement_id: StringName

	func _init(factor_id: StringName, value: int, improvement: StringName = &"") -> void:
		id = factor_id
		amount = value
		improvement_id = improvement


## Everything the target of this city is made of, the base first. Factors that add nothing
## are left out.
static func factors(state: GameState, city: City) -> Array[Factor]:
	var rules: MoraleRules = state.rules.morale
	var result: Array[Factor] = [Factor.new(BASE, rules.base)]
	var conquered: int = conquered_penalty(state, city)
	if conquered > 0:
		result.append(Factor.new(CONQUERED, -conquered))
	if city.capital_of == city.owner_id and city.owner_id != City.NO_OWNER:
		result.append(Factor.new(CAPITAL, rules.capital_bonus))
	for improvement: CityImprovement in state.rules.city.improvements_of(city):
		if improvement.morale_bonus != 0:
			result.append(Factor.new(IMPROVEMENT, improvement.morale_bonus, improvement.id))
	if state.stockpile_of(city.owner_id).amount(rules.hunger_resource_id) <= 0:
		result.append(Factor.new(HUNGER, -rules.hunger_penalty))
	if has_enemy_in_territory(state, city):
		result.append(Factor.new(ENEMY_IN_TERRITORY, -rules.enemy_in_territory_penalty))
	var distance: int = distance_penalty(state, city)
	if distance > 0:
		result.append(Factor.new(DISTANCE, -distance))
	return result


## The value the morale moves towards: the sum of the factors, on the scale.
static func target(state: GameState, city: City) -> int:
	var sum: int = 0
	for factor: Factor in factors(state, city):
		sum += factor.amount
	return clampi(sum, state.rules.morale.min_morale, state.rules.morale.max_morale)


## The city's morale now. A city that has none worked out yet stands at its target.
static func current(state: GameState, city: City) -> int:
	return city.morale if city.morale != City.MORALE_UNSET else target(state, city)


## How much the conquest still weighs: the full penalty in the round of the conquest, a
## little less each round after.
static func conquered_penalty(state: GameState, city: City) -> int:
	if city.conquered_round == City.NEVER_CONQUERED:
		return 0
	var rules: MoraleRules = state.rules.morale
	var rounds: int = maxi(state.turn - city.conquered_round, 0)
	return maxi(rules.conquered_penalty - rounds * rules.conquered_recovery_per_round, 0)


## True while an army of another player stands in the city's territory. Militia counts
## for nobody.
static func has_enemy_in_territory(state: GameState, city: City) -> bool:
	var tiles: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	for army: Army in state.armies:
		if army.owner_id != city.owner_id and not army.is_militia and tiles.get(army.hex, -1) == city.id:
			return true
	return false


## What the way to the owner's capital costs. Without a capital of their own the owner pays
## the most.
static func distance_penalty(state: GameState, city: City) -> int:
	var rules: MoraleRules = state.rules.morale
	var capital: City = capital_of(state, city.owner_id)
	if capital == null:
		return rules.distance_penalty_max
	@warning_ignore("integer_division")
	var steps: int = HexMath.distance(city.hex, capital.hex) / maxi(rules.distance_step_tiles, 1)
	return mini(steps * rules.distance_penalty_per_step, rules.distance_penalty_max)


## The player's own capital, if they still hold it.
static func capital_of(state: GameState, player_id: int) -> City:
	for city: City in state.cities_of(player_id):
		if city.capital_of == player_id:
			return city
	return null


## Troops of the owner standing in the city.
static func garrison(state: GameState, city: City) -> int:
	var army: Army = state.army_at(city.hex)
	return army.units.size() if army != null and army.owner_id == city.owner_id and not army.is_militia else 0


## Troops that must stand in the city at its morale now.
static func required_garrison(state: GameState, city: City) -> int:
	return state.rules.morale.required_garrison(current(state, city))


## Troops missing from the garrison; above 0 the city is in unrest.
static func missing_troops(state: GameState, city: City) -> int:
	return maxi(required_garrison(state, city) - garrison(state, city), 0)


static func has_unrest(state: GameState, city: City) -> bool:
	return not city.is_neutral() and missing_troops(state, city) > 0


## The morale after the next start of the owner's turn, if nothing changes until then:
## towards the target, and lower for every troop missing.
static func next_value(state: GameState, city: City) -> int:
	var rules: MoraleRules = state.rules.morale
	var now: int = current(state, city)
	var aim: int = target(state, city)
	var moved: int = now + clampi(aim - now, -rules.drift_per_round, rules.drift_per_round)
	moved -= missing_troops(state, city) * rules.unrest_penalty_per_missing_troop
	return clampi(moved, rules.min_morale, rules.max_morale)


## Moves the morale of every city of the player one round on. Called at the start of their
## turn, before the income.
static func advance(state: GameState, player_id: int) -> void:
	for city: City in state.cities_of(player_id):
		city.morale = next_value(state, city)


## The share of their tax the people of this city pay, in percent.
static func tax_percent(state: GameState, city: City) -> int:
	if city.is_neutral() or current(state, city) >= state.rules.morale.low_morale_below:
		return 100
	return state.rules.morale.low_morale_tax_percent
