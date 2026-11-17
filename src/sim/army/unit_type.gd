class_name UnitType
extends Resource
## A kind of troop, e.g. infantry. Values live in data/units/*.tres (CLAUDE.md rule 6).
## Combat values (hit points, damage) follow with the combat formula ADR in Phase 2.

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Movement points per turn; terrain costs are paid from these (ADR 0005).
@export var movement_points: int = 0
## Tiles within this distance are in sight (ADR 0007).
@export var sight_radius: int = 0
## Mountains may only be entered by armies whose every unit has this (ADR 0005).
@export var can_enter_mountains: bool = false
