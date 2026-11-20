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
## Outer rings that are always water, so the world ends at open sea that ships can sail
## around on: at least this many …
@export var ocean_border_rings: int = 0
## … and on bigger maps this share of the radius, in thousandths (rounded down).
@export var ocean_border_per_mille_of_radius: int = 0
## How the land frays out towards that sea, so the coast does not follow the map's hexagon:
## chance in percent for land to stay land, for the land ring next to the ocean border, the
## ring inside that, and so on. No cities stand in these rings.
@export var coast_fade_percents: Array[int] = []
## The land edge only frays out on maps that keep at least this radius of full land inside.
@export var coast_fade_min_inner_radius: int = 0
@export var coastline_passes: int = 0
@export var coastline_flip_percent: int = 0

@export_group("Mountains")
## Mountains and high mountains stand only in mountain chains, and a map has few of them:
## about this many per 1000 land tiles …
@export var mountain_chains_per_1000_land_tiles: int = 0
## … give or take this many, but at least one.
@export var mountain_chain_count_spread: int = 0
## A chain is a line of this many tiles at least …
@export var mountain_chain_min_tiles: int = 0
## … and at most this many percent of the map's radius.
@export var mountain_chain_max_percent_of_radius: int = 0
## Chains keep this many tiles apart, so two never grow into one wide massif.
@export var mountain_chain_separation: int = 0
## Chance for a chain to sidestep by one direction for a single tile: small wiggles.
@export var mountain_chain_turn_percent: int = 0
## Chance per tile that the chain changes its course for good: this makes it crooked.
@export var mountain_chain_bend_percent: int = 0
## How far a chain may bend away from the course it started on, in steps of 60 degrees.
## Two keeps it from curling back onto itself.
@export var mountain_chain_max_bend: int = 0
## Plain chains: chance that the second row of mountains is missing at a tile, and chance
## that it changes to the other side of the line. Both make the chain uneven.
@export var mountain_chain_gap_percent: int = 0
@export var mountain_chain_side_switch_percent: int = 0
## Share of the chains that are high: a ridge of high mountains with mountains on both
## sides, three tiles wide. The others are two tiles of mountains wide. The first chain of
## a map is always high, so every map has high mountains.
@export var chain_high_percent: int = 0
## Whether the land around a chain rises in steps, so hills ring the mountains. Without
## it only the slopes of a high ridge are raised (to mountains) and a chain is bare rock.
@export var mountain_foothills: bool = true
## Elevation level of a pass: 1 for a pass of hills, 0 for a gap of flat land.
@export_range(0, 1) var mountain_pass_level: int = 1
## A pass crosses a chain every so many tiles, between these two numbers.
@export var mountain_pass_spacing_min: int = 0
@export var mountain_pass_spacing_max: int = 0
## Chance for a plate boundary to become hill country.
@export var chain_hills_percent: int = 0
## Chance that a high-mountain core tile stays high mountains instead of mountains.
@export var high_mountain_keep_percent: int = 0
## At most this many ridge tiles of high mountains in a row; then the ridge dips to mountains.
@export var high_mountain_max_run: int = 0
## After a run of ridge tiles, at least this many tiles of the line stay mountains.
@export var high_mountain_min_gap: int = 0
## Chance that a tile of hill country stays flat, so hill country has gaps.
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
## The cold zones are not cut off along a straight line: along the map their edge lies up
## to this many latitude percent nearer to the equator or to the pole: half of it for the
## whole north or south of a map, half of it changing along the map. 0 keeps the straight line.
@export var cold_shift_percent: int = 0
## Tiles from one point where that shift is drawn to the next; in between it changes evenly.
@export var cold_shift_span: int = 1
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
