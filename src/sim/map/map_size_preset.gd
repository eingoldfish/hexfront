class_name MapSizePreset
extends Resource
## A selectable map size (ADR 0005). The map is a hexagon of all hexes within `radius`.
## Values live in data/map_sizes/*.tres.

@export var id: StringName = &""
@export var display_name: String = ""
@export var radius: int = 0
@export var min_players: int = 0
@export var max_players: int = 0


func tile_count() -> int:
	return 3 * radius * (radius + 1) + 1
