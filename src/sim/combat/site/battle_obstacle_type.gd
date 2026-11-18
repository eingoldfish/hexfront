class_name BattleObstacleType
extends Resource
## A single thing figures walk around: a lone tree, a boulder, a house (ADR 0014, question E).
## Trees and rocks block movement only: a player cannot read cover behind one tree from
## above. Big things like houses set `blocks_sight`, so nobody shoots through them.

@export var id: StringName = &""
## Centimetres. Cells whose centre lies within it cannot be entered.
@export var radius_cm: int = 60
## How often this kind is picked compared to the others when obstacles are scattered. 0 for
## kinds that are only placed on purpose (houses of a town).
@export var weight: int = 1
@export var blocks_sight: bool = false
## What the view draws. The simulation ignores it.
@export var visual_key: StringName = &""
