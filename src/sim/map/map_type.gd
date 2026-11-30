class_name MapType
extends Resource
## A kind of map the player picks for a new match (ADR 0025): how land and sea are laid out.
## Values live in data/map_types/*.tres. The code knows only the ways of shaping the land, no
## names of map types.

enum LandShape {
	## Plates grow into a few continents with sea between them.
	CONTINENTS,
	## Land everywhere inside the open sea around the map; no lakes or inner seas.
	ALL_LAND,
	## A sea in the middle, a ring of land around it, the open sea outside.
	RING,
}

## Stable id used in save files and settings. Renaming it breaks saves.
@export var id: StringName = &""
@export var display_name: String = ""
@export var land_shape: LandShape = LandShape.CONTINENTS

@export_group("Continents")
## Plate size in tiles for this map type; 0 keeps MapGenSettings.tiles_per_plate. Continents
## grow plate by plate, so smaller plates give them finer shapes and room on small maps.
@export var tiles_per_plate: int = 0
## Target share of land among the tiles inside the ocean border.
@export var land_percent: int = 0
## About one continent per this many land tiles, within the bounds below.
@export var land_tiles_per_continent: int = 0
@export var continents_min: int = 0
@export var continents_max: int = 0
## Two continents keep at least this many tiles of water between them.
@export var strait_min_width: int = 0

@export_group("Inner sea")
## Radius of the sea in the middle, in percent of the land radius …
@export var inner_sea_percent_of_radius: int = 0
## … and how far its shore swings in and out, in percent of that sea radius.
@export var inner_sea_wobble_percent: int = 0
## The ring of land never gets wider than on a map of this land radius; bigger maps get a
## bigger inner sea instead. 0: the ring grows with the map.
@export var ring_max_width_at_land_radius: int = 0
## Of the sea a bigger map gains that way, this share becomes large islands …
@export var large_island_percent: int = 0
## … each of at least this many tiles and at most this many per tile of sea radius.
@export var large_island_min_tiles: int = 0
@export var large_island_tiles_per_sea_radius: int = 0
## Straits from the inner sea through the ring to the open sea: one for every this many
## tiles of land radius, at least one, at most the maximum. 0: none.
@export var straits_land_radius_each: int = 0
## Rivers from the inner sea across the ring to the open sea, counted the same way.
@export var connecting_rivers_land_radius_each: int = 0
@export var connections_max: int = 0

@export_group("Islands and lakes")
## Small islands in open water, by the land of the map.
@export var islands_per_1000_land_tiles: int = 0
@export var island_max_tiles: int = 0
## An island keeps this many tiles of water to any other land.
@export var island_min_water_distance: int = 0
## Inland lakes as given by MapGenSettings; without them every enclosed water becomes land.
@export var has_lakes: bool = true
## Rivers per 100 land tiles for this map type; 0 keeps MapGenSettings.rivers_per_100_land_tiles.
@export var rivers_per_100_land_tiles: int = 0
