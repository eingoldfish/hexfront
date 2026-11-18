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
## That many of them per city level.
@export var militia_units_per_level: int = 0

@export_group("Growth")
## What each upgrade takes: entry 0 raises a city from level 1 to 2. A city can reach one
## level more than there are entries.
@export var upgrades: Array[CityLevelRule] = []
## What a player chooses between at every upgrade.
@export var improvements: Array[CityImprovement] = []


static func load_default() -> CityRules:
	return load(DEFAULT_PATH) as CityRules


func territory_radius(level: int) -> int:
	if territory_radius_by_level.is_empty():
		return 0
	return territory_radius_by_level[clampi(level - City.FIRST_LEVEL, 0, territory_radius_by_level.size() - 1)]


func sight_radius(level: int) -> int:
	return territory_radius(level) + sight_beyond_territory


func max_level() -> int:
	return City.FIRST_LEVEL + upgrades.size()


## What the next upgrade of this city takes, or null if it is at the highest level.
func next_level(city: City) -> CityLevelRule:
	var index: int = city.level - City.FIRST_LEVEL
	return upgrades[index] if index >= 0 and index < upgrades.size() else null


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
	return maxi(units, 1)
