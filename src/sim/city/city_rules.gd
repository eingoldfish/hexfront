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


static func load_default() -> CityRules:
	return load(DEFAULT_PATH) as CityRules


func territory_radius(level: int) -> int:
	if territory_radius_by_level.is_empty():
		return 0
	return territory_radius_by_level[clampi(level - City.FIRST_LEVEL, 0, territory_radius_by_level.size() - 1)]


func sight_radius(level: int) -> int:
	return territory_radius(level) + sight_beyond_territory
