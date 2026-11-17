class_name BattleSiteView
extends Node3D
## Draws a battle site (ADR 0014): the ground as one mesh, plateaus raised with walls and
## sloping ramps, trees and rocks as MultiMeshes. A handful of draw calls whatever the site
## looks like (CLAUDE.md, mobile performance). Built once per battle; reads the site only.
##
## One world unit is one metre; the site's centimetres are divided by 100. Site x is world
## x, site y is world z, like on the world map.

const CM: float = 0.01
## The ground outside the hexagon, so the site stands out as a slab.
const OUTSIDE_HEIGHT: float = -1.2
const LAYER_GROUND: StringName = &"Ground"
## Share of the cells of wooded ground that get a tree.
const COVER_PERCENT: int = 55

var _site: BattleSite
var _visuals: BattleVisualSet
## Height of every cell's surface in metres, by cell index.
var _heights: PackedFloat32Array = []
## How many instances each MultiMesh layer got, by layer name (for tests: a MultiMesh
## cannot be read back without a real renderer).
var layer_counts: Dictionary[StringName, int] = {}


static func to_world(point_cm: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3(point_cm.x * CM, height, point_cm.y * CM)


## World radius of the site, for the camera's limits.
func world_radius() -> float:
	return _site.rules.radius_cm * CM


## Height of the ground under a site position, in metres.
func height_at(point_cm: Vector2i) -> float:
	var index: int = _site.index_at(point_cm)
	return _heights[index] if index >= 0 else 0.0


func show_site(site: BattleSite, visuals: BattleVisualSet) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	layer_counts.clear()
	_site = site
	_visuals = visuals
	_compute_heights()
	_add_ground()
	_add_ground_cover()
	_add_obstacles()


# --- Heights ---


func _compute_heights() -> void:
	var step: float = _visuals.step_height()
	_heights.resize(_site.columns * _site.rows)
	for row: int in _site.rows:
		for column: int in _site.columns:
			var cell: Vector2i = Vector2i(column, row)
			var index: int = _site.cell_index(cell)
			if not _site.is_inside(cell):
				_heights[index] = OUTSIDE_HEIGHT
			elif _site.is_ramp(cell):
				_heights[index] = _ramp_level(cell) * step
			else:
				_heights[index] = _site.level_at(cell) * step - _visuals.ground_drop(_site.terrain_at(cell).visual_key)


## A ramp cell lies between the heights around it: the average over its surroundings turns
## the wall into a slope.
func _ramp_level(cell: Vector2i) -> float:
	var sum: float = 0.0
	var count: int = 0
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var other: Vector2i = cell + Vector2i(dx, dy)
			if _site.is_inside(other):
				sum += _site.level_at(other)
				count += 1
	return sum / count


## Height of a cell's corner. Flat cells are flat; the corners of ramp cells meet their
## neighbours half way, so a ramp is one smooth surface.
func _corner_height(cell: Vector2i, corner: Vector2i) -> float:
	if not _site.is_ramp(cell):
		return _heights[_site.cell_index(cell)]
	var sum: float = 0.0
	var count: int = 0
	for dy: int in [-1, 0]:
		for dx: int in [-1, 0]:
			var other: Vector2i = cell + corner + Vector2i(dx, dy)
			if _site.is_inside(other):
				sum += _heights[_site.cell_index(other)]
				count += 1
	return sum / count


# --- Ground ---


func _add_ground() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var climate: StringName = _site.profile.climate_id
	for row: int in _site.rows:
		for column: int in _site.columns:
			var cell: Vector2i = Vector2i(column, row)
			if not _site.is_inside(cell):
				continue
			var color: Color = _visuals.ground_color(
				_site.terrain_at(cell).visual_key, climate, _site.level_at(cell) > 0, _site.is_ramp(cell)
			)
			# A faint chequer makes distances and movement readable on plain ground.
			if (column + row) % 2 == 0:
				color = color.darkened(0.04)
			_quad(st, _corner(cell, Vector2i(0, 0)), _corner(cell, Vector2i(1, 0)), _corner(cell, Vector2i(1, 1)), _corner(cell, Vector2i(0, 1)), color)
			_add_skirt(st, cell, Vector2i(1, 0))
			_add_skirt(st, cell, Vector2i(0, 1))
			_add_skirt(st, cell, Vector2i(-1, 0))
			_add_skirt(st, cell, Vector2i(0, -1))
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = LAYER_GROUND
	instance.mesh = st.commit()
	instance.material_override = _visuals.ground_material()
	add_child(instance)


## Closes the gap to a neighbouring cell that lies lower along their shared edge: the wall
## of a plateau, the side of a ramp, a river bank, the rim of the site.
func _add_skirt(st: SurfaceTool, cell: Vector2i, towards: Vector2i) -> void:
	var neighbour: Vector2i = cell + towards
	# The two corners of the shared edge, as corners of this cell.
	var first: Vector2i = Vector2i(maxi(towards.x, 0), maxi(towards.y, 0))
	var second: Vector2i = first + Vector2i(absi(towards.y), absi(towards.x))
	var top_a: Vector3 = _corner(cell, first)
	var top_b: Vector3 = _corner(cell, second)
	var low_a: float = _neighbour_corner_height(neighbour, cell + first)
	var low_b: float = _neighbour_corner_height(neighbour, cell + second)
	if top_a.y - low_a < 0.01 and top_b.y - low_b < 0.01:
		return
	var bottom_a: Vector3 = Vector3(top_a.x, minf(low_a, top_a.y), top_a.z)
	var bottom_b: Vector3 = Vector3(top_b.x, minf(low_b, top_b.y), top_b.z)
	# Wound so the face looks away from this cell.
	if towards.x - towards.y > 0:
		_quad(st, top_a, bottom_a, bottom_b, top_b, _visuals.wall_color())
	else:
		_quad(st, top_b, bottom_b, bottom_a, top_a, _visuals.wall_color())


## Height the neighbouring cell has at a grid corner (given in cell coordinates).
func _neighbour_corner_height(neighbour: Vector2i, grid_corner: Vector2i) -> float:
	if not _site.is_inside(neighbour):
		return OUTSIDE_HEIGHT
	return _corner_height(neighbour, grid_corner - neighbour)


func _corner(cell: Vector2i, corner: Vector2i) -> Vector3:
	var size: int = _site.rules.cell_cm
	var center: Vector2i = _site.cell_center(cell)
	var point: Vector2i = center + Vector2i((corner.x * 2 - 1) * size / 2, (corner.y * 2 - 1) * size / 2)
	return to_world(point, _corner_height(cell, corner))


## Corners a, b, c, d go round the face clockwise as seen from its front.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for triangle: Array in [[a, b, c], [a, c, d]]:
		var normal: Vector3 = ((triangle[2] as Vector3) - (triangle[0] as Vector3)).cross((triangle[1] as Vector3) - (triangle[0] as Vector3)).normalized()
		for vertex: Vector3 in triangle:
			st.set_color(color)
			st.set_normal(normal)
			st.add_vertex(vertex)


# --- Things on the ground ---


## Trees on wooded ground, each shifted and sized a little by a hash of its cell, so a
## forest does not stand in rows.
func _add_ground_cover() -> void:
	var by_key: Dictionary[StringName, Array] = {}
	for row: int in _site.rows:
		for column: int in _site.columns:
			var cell: Vector2i = Vector2i(column, row)
			if not _site.is_inside(cell) or _site.is_ramp(cell):
				continue
			var key: StringName = _site.terrain_at(cell).visual_key
			if _visuals.ground_cover_mesh(key) == null:
				continue
			if not by_key.has(key):
				by_key[key] = [] as Array[Transform3D]
			var noise: int = _cell_hash(cell)
			# Not on every cell: figures in a forest must stay visible between the trees.
			if noise % 100 >= COVER_PERCENT:
				continue
			var shift: Vector2i = Vector2i(noise % 120 - 60, (noise / 128) % 120 - 60)
			var scale: float = 0.8 + ((noise / 16384) % 50) * 0.01
			var origin: Vector3 = to_world(_site.cell_center(cell) + shift, _heights[_site.cell_index(cell)])
			(by_key[key] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), origin))
	for key: StringName in by_key:
		_add_layer(StringName("Cover_%s" % key), _visuals.ground_cover_mesh(key), by_key[key])


func _add_obstacles() -> void:
	var by_kind: Dictionary[int, Array] = {}
	for i: int in _site.obstacle_kinds.size():
		var kind: int = _site.obstacle_kinds[i]
		if not by_kind.has(kind):
			by_kind[kind] = [] as Array[Transform3D]
		var point: Vector2i = Vector2i(_site.obstacle_x[i], _site.obstacle_y[i])
		(by_kind[kind] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY, to_world(point, height_at(point))))
	for kind: int in by_kind:
		var obstacle: BattleObstacleType = _site.rules.obstacles[kind]
		_add_layer(StringName("Obstacle_%s" % obstacle.id), _visuals.obstacle_mesh(obstacle.visual_key), by_kind[kind])


func _add_layer(layer_name: StringName, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = layer_name
	instance.multimesh = multimesh
	add_child(instance)
	layer_counts[layer_name] = transforms.size()


static func _cell_hash(cell: Vector2i) -> int:
	var h: int = (cell.x * 374761393 + cell.y * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return h ^ (h >> 16)
