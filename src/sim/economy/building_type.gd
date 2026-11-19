class_name BuildingType
extends Resource
## Something a player builds on a tile in the territory of one of their cities (ADR 0019):
## a field, a sawmill, a mine. It yields resources every turn and lets the city's population
## grow. An "action" is paid for like a building but leaves nothing standing: clearing a
## forest for wood, planting a new one.
##
## Where it may stand is data too, so new buildings need no new code.

enum Forest { ANY, REQUIRED, FORBIDDEN }

@export var id: StringName = &""
@export var display_name: String = ""
## Resource id -> amount, paid when the order is given.
@export var cost: Dictionary[StringName, int] = {}

## Resource id -> amount for raising the building by one level. Which levels there are
## follows from the tech tree (Research.max_building_level).
@export var upgrade_cost: Dictionary[StringName, int] = {}

@export_group("Effect")
## Resource id -> amount the owner of the territory gets at the start of each of their turns.
@export var yield_per_turn: Dictionary[StringName, int] = {}
## How much the population of the city grows by this building.
@export var population: int = 0
## An action is done at once and leaves no building on the tile.
@export var is_action: bool = false
## Resource id -> amount, paid out once when built.
@export var one_time_yield: Dictionary[StringName, int] = {}
@export var removes_forest: bool = false
@export var plants_forest: bool = false

@export_group("Where")
@export var forest: Forest = Forest.ANY
## Climates of the tile it may stand on; empty means any land. Never water.
@export var allowed_climate_ids: Array[StringName] = []
## Reliefs of the tile it may stand on; empty means any.
@export var allowed_relief_ids: Array[StringName] = []
## It must stand at the water: on land with a tile of water next to it.
@export var needs_coast: bool = false
## The technology (TechType id) a player needs to build it; empty for none.
@export var required_tech_id: StringName = &""

@export_group("Look")
## What the view draws. The simulation ignores it.
@export var visual_key: StringName = &""


## True if the terrain of `hex` allows this building. Ownership, other buildings and the
## price are the command's business.
func fits_terrain(map: HexMap, hex: Vector2i) -> bool:
	var climate: TerrainClimate = map.get_climate(hex)
	if climate.is_water:
		return false
	if not allowed_climate_ids.is_empty() and not allowed_climate_ids.has(climate.id):
		return false
	if not allowed_relief_ids.is_empty() and not allowed_relief_ids.has(map.get_relief(hex).id):
		return false
	if needs_coast and not SeaTravel.is_coast(map, hex):
		return false
	match forest:
		Forest.REQUIRED:
			return map.has_forest(hex)
		Forest.FORBIDDEN:
			return not map.has_forest(hex)
	return true
