class_name CityMilitia
extends RefCounted
## The militia that defends a city without an army in it (concept decision 8, ADR 0018).
##
## It is no standing army: it is called up when the city is attacked, at full strength every
## time, and goes home when the battle is over. How strong it is follows from the city's
## level and the city rules.


## The troops called up for this city.
static func unit_type_ids(city: City, rules: CityRules) -> Array[StringName]:
	var ids: Array[StringName] = []
	for _i: int in maxi(city.level * rules.militia_units_per_level, 1):
		ids.append(rules.militia_unit_id)
	return ids


## How many figures stand up for this city, for anyone weighing an attack.
static func figure_count(city: City, rules: GameRules) -> int:
	var total: int = 0
	for type_id: StringName in unit_type_ids(city, rules.city):
		total += rules.units.find(type_id).battle.figures
	return total


## Calls the militia up as an army on the city's tile. Commands call this.
static func call_up(state: GameState, city: City) -> Army:
	var army: Army = state.add_army(city.owner_id, city.hex, unit_type_ids(city, state.rules.city))
	army.is_militia = true
	army.movement_left = 0
	return army
