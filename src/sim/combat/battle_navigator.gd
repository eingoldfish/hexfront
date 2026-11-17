class_name BattleNavigator
extends RefCounted
## Finds ways across a battle site for single figures (ADR 0015, question E).
##
## Most of the time the way to a goal is a straight line and nothing needs to be computed.
## Only if walls, water or obstacles are in the way, the figure follows a distance field:
## every cell knows how many steps it is from the goal, and the figure walks to whichever
## neighbour is closer. One field serves every figure with the same goal, and fields are
## kept, so a troop sent somewhere shares one.
##
## Godot's own navigation is not used: it lives in the scene tree and works with floats
## (CLAUDE.md rule 1).

const UNREACHABLE: int = -1
## Fields kept at most; the oldest is dropped first.
const MAX_FIELDS: int = 24
## Goals within a block of this many cells squared share a field.
const GOAL_BLOCK_CELLS: int = 3
const _STEPS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var _site: BattleSite
var _fields: Dictionary[int, PackedInt32Array] = {}
var _field_order: Array[int] = []


func _init(site: BattleSite) -> void:
	_site = site


## True if a figure can walk from `from` to `to` in a straight line.
func is_line_walkable(from: Vector2i, to: Vector2i) -> bool:
	var index: int = _site.index_at(from)
	if not _site.is_walkable_index(index):
		return false
	var delta: Vector2i = to - from
	# Sampled at half a cell, so no cell on the line is skipped.
	var samples: int = maxi(absi(delta.x), absi(delta.y)) * 2 / _site.rules.cell_cm + 1
	for i: int in range(1, samples + 1):
		var next: int = _site.index_at(from + delta * i / samples)
		if next == index:
			continue
		if not _site.can_step_index(index, next):
			return false
		index = next
	return true


## The point to walk to next on the way from `from` to `goal`: the goal itself if the line
## is free, otherwise the centre of the neighbouring cell that is closer to it. Returns
## false if there is no way.
func next_point(from: Vector2i, goal: Vector2i, into: BattleFigure) -> bool:
	if is_line_walkable(from, goal):
		into.has_waypoint = false
		return true
	var goal_index: int = _site.index_at(goal)
	var from_index: int = _site.index_at(from)
	if goal_index < 0 or from_index < 0:
		return false
	var field: PackedInt32Array = _field(_shared_goal(goal_index))
	if field[from_index] == UNREACHABLE:
		return false
	var cell: Vector2i = Vector2i(from_index % _site.columns, from_index / _site.columns)
	var best: Vector2i = cell
	var best_distance: int = field[from_index]
	for step: Vector2i in _STEPS:
		var next: Vector2i = cell + step
		if next.x < 0 or next.y < 0 or next.x >= _site.columns or next.y >= _site.rows:
			continue
		var next_index: int = next.y * _site.columns + next.x
		if field[next_index] == UNREACHABLE or field[next_index] >= best_distance:
			continue
		if not _site.can_step_index(from_index, next_index):
			continue
		# No cutting corners: a diagonal step needs both cells beside it.
		if step.x != 0 and step.y != 0:
			var side_a: int = cell.y * _site.columns + next.x
			var side_b: int = next.y * _site.columns + cell.x
			if not _site.can_step_index(from_index, side_a) or not _site.can_step_index(from_index, side_b):
				continue
		best = next
		best_distance = field[next_index]
	if best == cell:
		return false
	into.has_waypoint = true
	into.waypoint = _site.cell_center(best)
	return true


## Goals close to each other share one field: the middle cell of the block of cells the goal
## lies in, if a figure can get from there to the goal directly. Figures chasing different
## enemies in the same corner then need one field, not one each. The last stretch to the
## real goal is walked in a straight line anyway.
func _shared_goal(goal_index: int) -> int:
	var column: int = goal_index % _site.columns
	var row: int = goal_index / _site.columns
	var middle_column: int = column / GOAL_BLOCK_CELLS * GOAL_BLOCK_CELLS + GOAL_BLOCK_CELLS / 2
	var middle_row: int = row / GOAL_BLOCK_CELLS * GOAL_BLOCK_CELLS + GOAL_BLOCK_CELLS / 2
	if middle_column >= _site.columns or middle_row >= _site.rows:
		return goal_index
	var middle: Vector2i = Vector2i(middle_column, middle_row)
	if is_line_walkable(_site.cell_center(middle), _site.cell_center(Vector2i(column, row))):
		return middle_row * _site.columns + middle_column
	return goal_index


## Steps from every cell to the goal cell, counted over cells one can step between.
func _field(goal_index: int) -> PackedInt32Array:
	if _fields.has(goal_index):
		return _fields[goal_index]
	var field: PackedInt32Array = []
	field.resize(_site.columns * _site.rows)
	field.fill(UNREACHABLE)
	var columns: int = _site.columns
	var rows: int = _site.rows
	if _site.is_walkable_index(goal_index):
		field[goal_index] = 0
		var queue: PackedInt32Array = [goal_index]
		var head: int = 0
		while head < queue.size():
			var index: int = queue[head]
			head += 1
			var column: int = index % columns
			var distance: int = field[index] + 1
			if column > 0 and field[index - 1] == UNREACHABLE and _site.can_step_index(index, index - 1):
				field[index - 1] = distance
				queue.append(index - 1)
			if column < columns - 1 and field[index + 1] == UNREACHABLE and _site.can_step_index(index, index + 1):
				field[index + 1] = distance
				queue.append(index + 1)
			if index >= columns and field[index - columns] == UNREACHABLE and _site.can_step_index(index, index - columns):
				field[index - columns] = distance
				queue.append(index - columns)
			if index < columns * (rows - 1) and field[index + columns] == UNREACHABLE and _site.can_step_index(index, index + columns):
				field[index + columns] = distance
				queue.append(index + columns)
	if _field_order.size() >= MAX_FIELDS:
		_fields.erase(_field_order.pop_front())
	_fields[goal_index] = field
	_field_order.append(goal_index)
	return field
