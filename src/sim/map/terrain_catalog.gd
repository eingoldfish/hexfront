class_name TerrainCatalog
extends Resource
## All terrain layers of the game plus the movement modifiers that are not tied to one tile
## type (forest, river crossings). Loaded from data/terrain/terrain_catalog.tres.
##
## Tiles store indices into `climates` and `reliefs`; save files store the ids, so reordering
## or extending these lists never breaks old saves.

const DEFAULT_PATH: String = "res://data/terrain/terrain_catalog.tres"

@export var climates: Array[TerrainClimate] = []
@export var reliefs: Array[TerrainRelief] = []
## How land looks (ADR 0025); each zone follows the rules of one climate.
@export var zones: Array[TerrainZone] = []
## The zone a land tile gets when only its climate is known: a tile set to a climate, and
## maps from saves made before the zones.
@export var default_zone_by_climate: Dictionary[StringName, StringName] = {}
## Climate of a freshly created map before the generator runs.
@export var default_climate_id: StringName = &""
## Relief every water tile and every new tile has.
@export var flat_relief_id: StringName = &""
@export var forest_extra_move_cost: int = 0
@export var river_crossing_extra_cost: int = 0
## Cost of a step from one road tile onto a neighbouring road tile, instead of the terrain
## costs (ADR 0008). Roads never make impassable tiles passable.
@export var road_move_cost: int = 0
## Protection in percent for an army defending in a forest, and for one attacked across a
## river, in a computed battle (ADR 0015, question A3). They add to the relief's bonus.
@export var forest_defense_bonus_percent: int = 0
@export var river_defense_bonus_percent: int = 0


static func load_default() -> TerrainCatalog:
	return load(DEFAULT_PATH) as TerrainCatalog


## Index of the climate with this id, or -1.
func climate_index(climate_id: StringName) -> int:
	for i: int in climates.size():
		if climates[i].id == climate_id:
			return i
	return -1


## Index of the zone with this id, or -1.
func zone_index(zone_id: StringName) -> int:
	for i: int in zones.size():
		if zones[i].id == zone_id:
			return i
	return -1


## Index of the zone a tile of this climate gets by default, or -1 (water has no zone).
func default_zone_index(climate_id: StringName) -> int:
	return zone_index(default_zone_by_climate.get(climate_id, &""))


## Index of the relief with this id, or -1.
func relief_index(relief_id: StringName) -> int:
	for i: int in reliefs.size():
		if reliefs[i].id == relief_id:
			return i
	return -1
