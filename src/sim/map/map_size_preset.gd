class_name MapSizePreset
extends Resource
## A selectable map size (ADR 0005). `radius` is how far the land reaches; around it lie
## `sea_rings` rings of open sea that ships can sail. The map is a hexagon of all hexes
## within map_radius(). Values live in data/map_sizes/*.tres.

@export var id: StringName = &""
@export var display_name: String = ""
@export var radius: int = 0
## Rings of open sea around the land. Must match what the map generator makes of a map of
## map_radius() (MapGenerator.ocean_border_rings); a test checks that.
@export var sea_rings: int = 0
@export var min_players: int = 0
@export var max_players: int = 0


## The radius of the whole map, sea included: what a match is started with.
func map_radius() -> int:
	return radius + sea_rings


func tile_count() -> int:
	return 3 * map_radius() * (map_radius() + 1) + 1
