class_name MapGenSettings
extends Resource
## Tuning values for MapGenerator (ADR 0005). Content lives in data/map_gen/*.tres.
## Everything is an integer (percent or tile counts) so generation stays bit-identical on
## every platform: same seed, same map.

const DEFAULT_PATH: String = "res://data/map_gen/default_map_gen.tres"

@export_group("Land")
## Average plate size in tiles; plates become continents or ocean floor.
@export var tiles_per_plate: int = 0
## Target share of land among the tiles inside the ocean border.
@export var land_percent: int = 0
## Outer rings that are always deep ocean, so the world ends at sea.
@export var ocean_border_rings: int = 0
@export var coastline_passes: int = 0
@export var coastline_flip_percent: int = 0

@export_group("Mountains")
## Chance per plate boundary for a high chain (hills, mountains, high mountains),
## a medium chain (hills, mountains) or hill country. The rest gets no chain.
@export var chain_high_percent: int = 0
@export var chain_medium_percent: int = 0
@export var chain_hills_percent: int = 0
## Chance that a high-mountain core tile stays high mountains instead of mountains.
@export var high_mountain_keep_percent: int = 0
## Chance that a chain core tile is lowered by one step, forming a pass.
@export var pass_percent: int = 0
@export var scattered_hills_percent: int = 0

@export_group("Water")
@export var lakes_per_100_land_tiles: int = 0
@export var lake_min_coast_distance: int = 0
@export var rivers_per_100_land_tiles: int = 0
@export var river_min_edges: int = 0
## How much one relief step counts against one tile of distance to water when a river looks
## for the way downhill.
@export var river_relief_weight: int = 0

@export_group("Climate")
## Latitude is |r| / radius in percent: 0 at the equator, 100 at the poles.
@export var ice_latitude_percent: int = 0
@export var tundra_latitude_percent: int = 0
@export var desert_latitude_min_percent: int = 0
@export var desert_latitude_max_percent: int = 0
@export var desert_min_coast_distance: int = 0
@export var desert_percent: int = 0
## Land up to this distance from water is grassland, further inland plains.
@export var grassland_max_coast_distance: int = 0
## Chance to swap grassland and plains, so climate zones have ragged edges.
@export var climate_noise_percent: int = 0

@export_group("Start positions")
## Players start only on landmasses of at least this many passable tiles…
@export var start_min_landmass_tiles: int = 0
## …and on a tile with at least this many passable land neighbours, so nobody starts boxed in.
@export var start_min_land_neighbors: int = 0

@export_group("Terrain ids")
@export var deep_water_id: StringName = &""
@export var shallow_water_id: StringName = &""
@export var grassland_id: StringName = &""
@export var plains_id: StringName = &""
@export var desert_id: StringName = &""
@export var tundra_id: StringName = &""
@export var ice_id: StringName = &""


static func load_default() -> MapGenSettings:
	return load(DEFAULT_PATH) as MapGenSettings
