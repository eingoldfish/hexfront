class_name BattleObstacleType
extends Resource
## A single thing figures walk around: a lone tree, a boulder (ADR 0014, question E).
## Obstacles block movement only. Cover and blocked sight come from terrain zones, because a
## player cannot read cover behind one tree from above. `blocks_sight` is there so single
## large rocks can be given that effect later without new code.

@export var id: StringName = &""
## Centimetres. Cells whose centre lies within it cannot be entered.
@export var radius_cm: int = 60
## How often this kind is picked compared to the others.
@export var weight: int = 1
@export var blocks_sight: bool = false
## What the view draws. The simulation ignores it.
@export var visual_key: StringName = &""
