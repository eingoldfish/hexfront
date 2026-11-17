class_name MovePlan
extends RefCounted
## How an army gets to a target tile this turn: the tiles it walks and what the walk leaves
## it. Built only by ArmyMovement.plan().

## The tiles walked, start and target included.
var path: Array[Vector2i] = []
## Movement points the army has left after the move.
var movement_left: int = 0


static func create(walked: Array[Vector2i], points_left: int) -> MovePlan:
	var plan: MovePlan = MovePlan.new()
	plan.path = walked
	plan.movement_left = points_left
	return plan
