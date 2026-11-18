class_name UnitType
extends Resource
## A kind of troop, e.g. infantry. Values live in data/units/*.tres (CLAUDE.md rule 6).
## The world map uses the values here; everything about battles is in `battle` (ADR 0016).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Movement points per turn; terrain costs are paid from these (ADR 0005).
@export var movement_points: int = 0
## Tiles within this distance are in sight (ADR 0007).
@export var sight_radius: int = 0
## Mountains may only be entered by armies whose every unit has this (ADR 0005).
@export var can_enter_mountains: bool = false
@export_group("Training")
## Cities can train this troop (ADR 0020). False for troops that only exist by other rules,
## like the militia.
@export var is_trainable: bool = false
## Resource id -> amount, paid when the order is given.
@export var cost: Dictionary[StringName, int] = {}
## Turns from the order until the troop stands in the city, at least 1.
@export var training_turns: int = 1

@export_group("Battle")
## The battle part, put together from building blocks. Every unit type in the game has one.
@export var battle: UnitBattleProfile


## Figures a full troop of this type has; 1 for a type without battle part.
func full_figures() -> int:
	return battle.figures if battle != null else 1
