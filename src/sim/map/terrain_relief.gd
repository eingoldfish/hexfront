class_name TerrainRelief
extends Resource
## Relief layer of a tile (ADR 0005): flat, hills, mountains or high mountains.
## Values live in data/terrain/reliefs/*.tres, not in code (CLAUDE.md rule 6).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Added to the climate's move_cost.
@export var extra_move_cost: int = 0
## Only units with the mountain ability may enter (mountains).
@export var requires_mountain_ability: bool = false
## Nobody may enter (high mountains).
@export var impassable: bool = false
