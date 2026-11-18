class_name CityRules
extends Resource
## Values for cities (ADR 0018). Loaded from data/rules/city_rules.tres. Starting values,
## not balancing.

const DEFAULT_PATH: String = "res://data/rules/city_rules.tres"

@export_group("Placement")
## The map gets about one city per this many tiles of open land, capitals included.
@export var land_tiles_per_city: int = 0
## Cities are at least this many tiles apart, so their territories do not eat each other.
@export var min_city_distance: int = 0
## Neutral cities stand only on landmasses of at least this many passable tiles, so none
## ends up alone on a rock in the sea.
@export var min_landmass_tiles: int = 0

@export_group("Territory")
## Radius of the territory by city level: entry 0 is level 1. Levels beyond the list use the
## last entry.
@export var territory_radius_by_level: Array[int] = []
## A city sees its territory and this many tiles beyond it.
@export var sight_beyond_territory: int = 0

@export_group("Militia")
## The troop that defends a city without an army in it.
@export var militia_unit_id: StringName = &""
## That many of them per city level …
@export var militia_units_per_level: int = 0
## … but never more than this: the militia fights as one army.
@export var militia_units_max: int = 0

@export_group("Growth")
## What each upgrade takes: entry 0 raises a city from level 1 to 2. Cities can be raised
## without end: beyond the list every further level needs the last entry's population and
## costs the last entry's price plus `further_upgrade_cost_step` once more each time.
@export var upgrades: Array[CityLevelRule] = []
@export var further_upgrade_cost_step: Dictionary[StringName, int] = {}
## What a player chooses between after an upgrade. Each can be chosen once per city.
@export var improvements: Array[CityImprovement] = []
## Resource id -> amount per turn for every upgrade that brought no improvement, because the
## city already had them all.
@export var plain_upgrade_yield: Dictionary[StringName, int] = {}


static func load_default() -> CityRules:
	return load(DEFAULT_PATH) as CityRules


func territory_radius(level: int) -> int:
	if territory_radius_by_level.is_empty():
		return 0
	return territory_radius_by_level[clampi(level - City.FIRST_LEVEL, 0, territory_radius_by_level.size() - 1)]


func sight_radius(level: int) -> int:
	return territory_radius(level) + sight_beyond_territory


## What the next upgrade of this city takes. Never null for valid rules: cities can be
## raised without end (see `upgrades`); null only at the technical limit of saved levels.
func next_level(city: City) -> CityLevelRule:
	var index: int = city.level - City.FIRST_LEVEL
	if upgrades.is_empty() or index < 0 or city.level >= City.MAX_LEVEL:
		return null
	if index < upgrades.size():
		return upgrades[index]
	var last: CityLevelRule = upgrades.back()
	var step: CityLevelRule = CityLevelRule.new()
	step.required_population = last.required_population
	step.cost = last.cost.duplicate()
	var beyond: int = index - upgrades.size() + 1
	for resource_id: StringName in further_upgrade_cost_step:
		step.cost[resource_id] = step.cost.get(resource_id, 0) + beyond * further_upgrade_cost_step[resource_id]
	return step


## True if the next upgrade of this city lets its owner choose an improvement; otherwise it
## brings `plain_upgrade_yield`.
func next_upgrade_brings_choice(city: City) -> bool:
	return city.improvements.size() + city.open_choices < improvements.size()


## How many upgrades of this city brought no improvement.
func plain_upgrades_of(city: City) -> int:
	return maxi(city.level - City.FIRST_LEVEL - city.improvements.size() - city.open_choices, 0)


func find_improvement(improvement_id: StringName) -> CityImprovement:
	for improvement: CityImprovement in improvements:
		if improvement.id == improvement_id:
			return improvement
	return null


## The improvements this city has, in the order they were chosen. Unknown ids are skipped.
func improvements_of(city: City) -> Array[CityImprovement]:
	var result: Array[CityImprovement] = []
	for improvement_id: StringName in city.improvements:
		var improvement: CityImprovement = find_improvement(improvement_id)
		if improvement != null:
			result.append(improvement)
	return result


## The improvements this city can still choose.
func open_improvements(city: City) -> Array[CityImprovement]:
	return improvements.filter(func(improvement: CityImprovement) -> bool: return not city.improvements.has(improvement.id))


## How far this city sees: its territory, a bit beyond, and what its improvements add.
func sight_radius_of(city: City) -> int:
	var radius: int = sight_radius(city.level)
	for improvement: CityImprovement in improvements_of(city):
		radius += improvement.extra_sight
	return radius


## How many troops of militia this city calls up.
func militia_units_of(city: City) -> int:
	var units: int = city.level * militia_units_per_level
	for improvement: CityImprovement in improvements_of(city):
		units += improvement.extra_militia_units
	return clampi(units, 1, maxi(militia_units_max, 1))


## Protection the city's improvements give its defenders in a computed battle, in percent.
func defense_bonus_percent_of(city: City) -> int:
	var bonus: int = 0
	for improvement: CityImprovement in improvements_of(city):
		bonus += improvement.defense_bonus_percent
	return bonus


## True if a wall surrounds the town in a played battle.
func has_wall(city: City) -> bool:
	return improvements_of(city).any(func(improvement: CityImprovement) -> bool: return improvement.has_wall)
