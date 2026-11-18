class_name BattleSite
extends RefCounted
## The ground a battle is fought on: a hexagon made of square cells (ADR 0014).
##
## Built by BattleSiteGenerator from a tile's profile. The battle simulation asks only this
## grid: how fast is it here, is there cover, is sight blocked, can I step there, how high is
## it. The view reads the same grid and the obstacle list to draw the site.
##
## Positions are centimetres with the centre of the hexagon at (0, 0); x points east and y
## south, like x and z of the world map. Cells are addressed by column and row.

const FLAG_INSIDE: int = 1
const FLAG_RAMP: int = 2
const FLAG_OBSTACLE: int = 4
## An obstacle that hides what is behind it stands here.
const FLAG_BLOCKS_SIGHT: int = 8

## Outward directions of the six sides, times 1000, in the order of HexMath.DIRECTIONS.
const SIDE_NORMALS: Array[Vector2i] = [
	Vector2i(1000, 0), Vector2i(500, -866), Vector2i(-500, -866),
	Vector2i(-1000, 0), Vector2i(-500, 866), Vector2i(500, 866),
]
const _NEIGHBOUR_STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var rules: BattleSiteRules
var profile: BattleSiteProfile
var columns: int = 0
var rows: int = 0
## Where troops start: the defender in the middle, an attacker near the side they came over.
var defender_center: Vector2i = Vector2i.ZERO
var attacker_centers: Array[Vector2i] = []
## Obstacles as parallel lists: index into rules.obstacles, and the position in centimetres.
var obstacle_kinds: PackedInt32Array = []
var obstacle_x: PackedInt32Array = []
var obstacle_y: PackedInt32Array = []

var _terrain: PackedByteArray = []
var _level: PackedByteArray = []
var _flags: PackedByteArray = []
var _walk_cache: PackedByteArray = []


## An empty site of open ground: the hexagon is marked, nothing else.
static func create(site_rules: BattleSiteRules, site_profile: BattleSiteProfile) -> BattleSite:
	var site: BattleSite = BattleSite.new()
	site.rules = site_rules
	site.profile = site_profile
	var cell: int = site_rules.cell_cm
	# Width is twice the apothem, height twice the radius; both rounded up to whole cells.
	site.columns = (2 * site_rules.apothem_cm() + cell - 1) / cell
	site.rows = (2 * site_rules.radius_cm + cell - 1) / cell
	var count: int = site.columns * site.rows
	site._terrain.resize(count)
	site._level.resize(count)
	site._flags.resize(count)
	site._terrain.fill(site_rules.terrain_index(site_rules.open_terrain_id))
	var apothem: int = site_rules.apothem_cm()
	for row: int in site.rows:
		for column: int in site.columns:
			var point: Vector2i = site.cell_center(Vector2i(column, row))
			var inside: bool = true
			for normal: Vector2i in SIDE_NORMALS:
				if side_distance(point, normal) > apothem:
					inside = false
					break
			if inside:
				site._flags[row * site.columns + column] = FLAG_INSIDE
	var inset: int = apothem - site_rules.attacker_inset_cm
	for normal: Vector2i in SIDE_NORMALS:
		site.attacker_centers.append(Vector2i(normal.x * inset / 1000, normal.y * inset / 1000))
	return site


## How far `point` lies in the direction of a side, measured from the centre.
static func side_distance(point: Vector2i, normal: Vector2i) -> int:
	return (point.x * normal.x + point.y * normal.y) / 1000


func cell_center(cell: Vector2i) -> Vector2i:
	var size: int = rules.cell_cm
	return Vector2i(
		cell.x * size + size / 2 - columns * size / 2,
		cell.y * size + size / 2 - rows * size / 2
	)


## The cell a position lies in. May be outside the grid; is_inside() tells.
func cell_at(point: Vector2i) -> Vector2i:
	var size: int = rules.cell_cm
	# Shifted to be positive first: integer division rounds towards zero.
	return Vector2i(
		(point.x + columns * size / 2 + size * 1024) / size - 1024,
		(point.y + rows * size / 2 + size * 1024) / size - 1024
	)


func is_inside(cell: Vector2i) -> bool:
	return _in_grid(cell) and _flags[_index(cell)] & FLAG_INSIDE != 0


func terrain_at(cell: Vector2i) -> BattleTerrainType:
	return rules.terrains[_terrain[_index(cell)]]


## Height step of a cell: 0 is the ground, 1 a plateau.
func level_at(cell: Vector2i) -> int:
	return _level[_index(cell)]


## A way up or down: here two neighbouring cells of different height are connected.
func is_ramp(cell: Vector2i) -> bool:
	return _in_grid(cell) and _flags[_index(cell)] & FLAG_RAMP != 0


func has_obstacle(cell: Vector2i) -> bool:
	return _in_grid(cell) and _flags[_index(cell)] & FLAG_OBSTACLE != 0


## True if a figure can stand in the cell.
func is_walkable(cell: Vector2i) -> bool:
	if not is_inside(cell) or has_obstacle(cell):
		return false
	return terrain_at(cell).passable


## True if a figure can go from a cell to its neighbour. Between cells of different height
## there is a wall nobody gets up or down, unless one of the two is part of a ramp.
func can_step(from: Vector2i, to: Vector2i) -> bool:
	if not is_walkable(from) or not is_walkable(to):
		return false
	return level_at(from) == level_at(to) or is_ramp(from) or is_ramp(to)


## Every cell that can be reached on foot from `start`: 1 for reached, 0 for not, by cell
## index (row * columns + column).
func reachable_cells(start: Vector2i) -> PackedByteArray:
	var reached: PackedByteArray = []
	reached.resize(columns * rows)
	if not is_walkable(start):
		return reached
	var open: Array[Vector2i] = [start]
	reached[_index(start)] = 1
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for step: Vector2i in _NEIGHBOUR_STEPS:
			var next: Vector2i = cell + step
			if _in_grid(next) and reached[_index(next)] == 0 and can_step(cell, next):
				reached[_index(next)] = 1
				open.append(next)
	return reached


func cell_index(cell: Vector2i) -> int:
	return _index(cell)


## Index of the cell a position lies in, or -1 outside the grid. With can_step_index() this
## is the fast path for code that asks about many cells per step (movement, line of sight).
func index_at(point: Vector2i) -> int:
	var size: int = rules.cell_cm
	var column: int = (point.x + columns * size / 2 + size * 1024) / size - 1024
	var row: int = (point.y + rows * size / 2 + size * 1024) / size - 1024
	if column < 0 or row < 0 or column >= columns or row >= rows:
		return -1
	return row * columns + column


func is_walkable_index(index: int) -> bool:
	return index >= 0 and _walkable()[index] != 0


## can_step() by cell index.
func can_step_index(from: int, to: int) -> bool:
	var walk: PackedByteArray = _walkable()
	if from < 0 or to < 0 or walk[from] == 0 or walk[to] == 0:
		return false
	return _level[from] == _level[to] or (_flags[from] | _flags[to]) & FLAG_RAMP != 0


func terrain_at_index(index: int) -> BattleTerrainType:
	return rules.terrains[_terrain[index]]


## True if the ground or an obstacle in this cell hides what is behind it.
func blocks_sight_index(index: int) -> bool:
	return _flags[index] & FLAG_BLOCKS_SIGHT != 0 or rules.terrains[_terrain[index]].blocks_sight


## 1 for every cell a figure can stand in. Built on first use; the generator's setters
## throw it away, so it is always up to date.
func _walkable() -> PackedByteArray:
	if _walk_cache.is_empty():
		_walk_cache.resize(columns * rows)
		for index: int in _walk_cache.size():
			var open: bool = _flags[index] & FLAG_INSIDE != 0 and _flags[index] & FLAG_OBSTACLE == 0
			_walk_cache[index] = 1 if open and rules.terrains[_terrain[index]].passable else 0
	return _walk_cache


## For the generator only.
func set_terrain(cell: Vector2i, terrain_index: int) -> void:
	_terrain[_index(cell)] = terrain_index
	_walk_cache.clear()


## For the generator only.
func set_level(cell: Vector2i, level: int) -> void:
	_level[_index(cell)] = level


## For the generator only.
func add_flag(cell: Vector2i, flag: int) -> void:
	_flags[_index(cell)] |= flag
	_walk_cache.clear()


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func _index(cell: Vector2i) -> int:
	return cell.y * columns + cell.x
