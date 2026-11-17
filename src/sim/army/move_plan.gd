class_name MovePlan
extends RefCounted
## How an army gets to a target tile this turn: the tiles it walks and what the walk leaves
## it. Built only by ArmyMovement: plan() gives the intended move, walk() what really happens.

## The tiles walked, start and target included.
var path: Array[Vector2i] = []
## Movement points the army has left after the move.
var movement_left: int = 0
## Set by ArmyMovement.walk() if an army nobody had seen cut the walk short: the tile it
## stands on. The path then ends on the tile before it.
var is_blocked: bool = false
var blocked_hex: Vector2i = Vector2i.ZERO


static func create(walked: Array[Vector2i], points_left: int, blocked_by: Variant = null) -> MovePlan:
	var plan: MovePlan = MovePlan.new()
	plan.path = walked
	plan.movement_left = points_left
	if blocked_by is Vector2i:
		plan.is_blocked = true
		plan.blocked_hex = blocked_by
	return plan
