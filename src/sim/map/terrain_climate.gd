class_name TerrainClimate
extends Resource
## Climate/ground layer of a tile (ADR 0005), e.g. grassland, desert or deep ocean.
## Values live in data/terrain/climates/*.tres, not in code (CLAUDE.md rule 6).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Water tiles are seas and lakes; land armies cannot enter them.
@export var is_water: bool = false
## Base cost for a land army to enter the tile, before relief, forest and rivers.
@export var move_cost: int = 0
## Chance in percent that the map generator puts forest on a tile of this climate.
@export var forest_percent: int = 0
