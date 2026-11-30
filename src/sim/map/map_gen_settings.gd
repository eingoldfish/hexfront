class_name MapGenSettings
extends Resource
## Tuning values for MapGenerator (ADR 0005). Content lives in data/map_gen/*.tres.
## Everything is an integer (percent or tile counts) so generation stays bit-identical on
## every platform: same seed, same map.

const DEFAULT_PATH: String = "res://data/map_gen/default_map_gen.tres"

@export_group("Size")
## The land radius a player may choose for a new match (ADR 0025). The open sea around it
## comes on top.
@export var land_radius_min: int = 0
@export var land_radius_max: int = 0
@export var land_radius_default: int = 0
## From this land radius on the menu warns that the map may be slow on a phone.
@export var land_radius_slow: int = 0
## Most players a map can take: (land radius - offset) / land radius per player, within
## these bounds.
@export var players_min: int = 0
@export var players_max: int = 0
@export var players_land_radius_offset: int = 0
@export var players_land_radius_per_player: int = 0
## Outer rings that are always water, so the world ends at open sea that ships can sail
## around on: the land radius divided by this, but at least …
@export var ocean_border_land_radius_divisor: int = 0
@export var ocean_border_rings: int = 0
## … and at most this many. Huge maps need no wider sea.
@export var ocean_border_max_rings: int = 0

@export_group("Map types")
## The kinds of map a player can pick (ADR 0025), in the order the menu offers them.
@export var map_types: Array[MapType] = []
@export var default_map_type_id: StringName = &""

@export_group("Land")
## Average plate size in tiles; plates become continents, ocean floor or hill country.
@export var tiles_per_plate: int = 0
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
## A pass of hills crosses a chain every so many tiles, between these two numbers.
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
## A lake covers one to this many tiles.
@export var lake_max_tiles: int = 0
@export var rivers_per_100_land_tiles: int = 0
@export var river_min_edges: int = 0
## How much one relief step counts against one tile of distance to water when a river looks
## for the way downhill.
@export var river_relief_weight: int = 0

@export_group("Climate")
## Belts of latitude from the equator to the poles and their zones (ADR 0025). Latitude is
## |r| / land radius in percent: 0 at the equator, 100 at the last land row.
@export var climate_bands: Array[ClimateBand] = []
## Chance to swap a band's wet and dry zone on a tile, so zones have ragged edges.
@export var climate_noise_percent: int = 0
## The borders between bands swing north and south by up to this many percent of latitude …
@export var band_wobble_percent: int = 0
## … over this many columns of the map from one turn to the next.
@export var band_wobble_columns: int = 0
## Single tiles reach this much further into the neighbouring band.
@export var band_jitter_percent: int = 0
## Patches of land lie up to this many percent of latitude further north or south than they
## are, so zones form blots instead of stripes, in patches about this many tiles across.
@export var band_patch_percent: int = 0
@export var band_patch_tiles: int = 0
## About this share of the land far from water is moist anyway and takes the band's wet zone,
## in patches of the same size. River banks are always moist.
@export var moist_patch_percent: int = 0
## Maps with a smaller land radius have no polar bands: their latitude scale ends where the
## first polar band would begin, so the other zones get the room.
@export var polar_min_land_radius: int = 0

@export_group("Start positions")
## Players start only on landmasses of at least this many passable tiles…
@export var start_min_landmass_tiles: int = 0
## …and on a tile with at least this many passable land neighbours, so nobody starts boxed in.
## Starts also keep out of zones that do not allow them (TerrainZone.allows_start).
@export var start_min_land_neighbors: int = 0

@export_group("Terrain ids")
@export var deep_water_id: StringName = &""
@export var shallow_water_id: StringName = &""


static func load_default() -> MapGenSettings:
	return load(DEFAULT_PATH) as MapGenSettings


## The map type with this id; the default one for an unknown or empty id.
func map_type(type_id: StringName) -> MapType:
	for candidate: MapType in map_types:
		if candidate.id == type_id:
			return candidate
	for candidate: MapType in map_types:
		if candidate.id == default_map_type_id:
			return candidate
	return map_types[0] if not map_types.is_empty() else MapType.new()


func has_map_type(type_id: StringName) -> bool:
	return map_types.any(func(candidate: MapType) -> bool: return candidate.id == type_id)


## Latitude in percent where the first polar band begins: the end of the last warm one.
func polar_latitude_percent() -> int:
	var start: int = 100
	for k: int in range(climate_bands.size() - 1, -1, -1):
		if not climate_bands[k].is_polar:
			break
		start = climate_bands[k - 1].to_latitude_percent if k > 0 else 0
	return start


func clamp_land_radius(land_radius: int) -> int:
	return clampi(land_radius, land_radius_min, land_radius_max)


## Rings of open sea around land of this radius.
func sea_rings(land_radius: int) -> int:
	@warning_ignore("integer_division")
	var rings: int = land_radius / maxi(ocean_border_land_radius_divisor, 1)
	return clampi(rings, ocean_border_rings, maxi(ocean_border_max_rings, ocean_border_rings))


## Radius of the whole map, sea included, for land of this radius: what a match starts with.
func map_radius(land_radius: int) -> int:
	return land_radius + sea_rings(land_radius)


## The land radius of a map of this whole radius: the largest one whose map fits. Every
## map radius has one, also those no land radius leads to exactly (tiny test maps).
func land_radius_of(whole_radius: int) -> int:
	var land_radius: int = whole_radius
	while land_radius > 0 and map_radius(land_radius) > whole_radius:
		land_radius -= 1
	return land_radius


## Most players, the human included, a map with land of this radius can take.
func max_players(land_radius: int) -> int:
	@warning_ignore("integer_division")
	var players: int = (land_radius - players_land_radius_offset) / maxi(players_land_radius_per_player, 1)
	return clampi(players, players_min, players_max)
