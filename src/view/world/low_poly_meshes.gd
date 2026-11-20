class_name LowPolyMeshes
extends RefCounted
## Builds the flat-shaded low-poly shapes of the procedural terrain (ADR 0006).
##
## Every triangle gets its own face normal, which gives the faceted look. Colours are vertex
## colours, so one shared material serves all meshes and MultiMesh instance colours can tint
## them per tile (e.g. hills in the colour of their climate).

const HEX_SIDES: int = 6


## A hexagonal tile with its top face at y = top, reaching down to y = top - thickness.
static func hex_prism(radius: float, thickness: float, color: Color, top: float = 0.0) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var bottom: float = top - thickness
	var lift: Vector3 = Vector3(0, top, 0)
	for i: int in HEX_SIDES:
		var a: Vector3 = _hex_corner(radius, i) + lift
		var b: Vector3 = _hex_corner(radius, (i + 1) % HEX_SIDES) + lift
		_triangle(st, lift, b, a, color)
		var a_low: Vector3 = Vector3(a.x, bottom, a.z)
		var b_low: Vector3 = Vector3(b.x, bottom, b.z)
		_quad(st, a, b, b_low, a_low, color.darkened(0.25))
	return st.commit()


## A flat hexagonal ring at y = 0, facing up: everything between two hexagons of the given
## corner radii. Used for the open sea around the map.
static func hex_ring(inner_radius: float, outer_radius: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for i: int in HEX_SIDES:
		var next: int = (i + 1) % HEX_SIDES
		# Wound like the top of a prism, so the ring faces up and is not culled.
		_quad(
			st, _hex_corner(inner_radius, i), _hex_corner(inner_radius, next),
			_hex_corner(outer_radius, next), _hex_corner(outer_radius, i), color
		)
	return st.commit()


## A wall hanging down from a hexagon of `radius` at y = 0 to y = -`depth`, facing outwards,
## turned like hex_ring(). UV.x runs along the wall in world units, UV.y from 0 at the top to
## 1 at the bottom. Added to `into` as one more surface if given.
static func hex_skirt(radius: float, depth: float, color: Color, into: ArrayMesh = null) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for i: int in HEX_SIDES:
		var from: Vector3 = _hex_corner(radius, i)
		var to: Vector3 = _hex_corner(radius, (i + 1) % HEX_SIDES)
		var down: Vector3 = Vector3(0.0, -depth, 0.0)
		var normal: Vector3 = (from + to).normalized()
		# Wound so the wall faces away from the middle.
		var corners: Array[Vector3] = [from, to + down, to, from, from + down, to + down]
		var uvs: Array[Vector2] = [
			Vector2(i * radius, 0.0), Vector2((i + 1) * radius, 1.0), Vector2((i + 1) * radius, 0.0),
			Vector2(i * radius, 0.0), Vector2(i * radius, 1.0), Vector2((i + 1) * radius, 1.0),
		]
		for corner: int in corners.size():
			st.set_color(color)
			st.set_normal(normal)
			st.set_uv(uvs[corner])
			st.add_vertex(corners[corner])
	return st.commit(into)


## A cone with `sides` faces; `cap_from` (0..1 of the height) starts the cap colour band.
static func cone(
	radius: float, height: float, sides: int, base_color: Color, cap_color: Color, cap_from: float
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_cone(st, Vector3.ZERO, radius, height, sides, base_color, cap_color, cap_from)
	return st.commit()


## Several cones of different size around the tile centre, e.g. a hill range or a massif.
static func cone_cluster(
	offsets: Array[Vector3], radii: PackedFloat32Array, heights: PackedFloat32Array, sides: int,
	base_color: Color, cap_color: Color, cap_from: float
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for i: int in offsets.size():
		_add_cone(st, offsets[i], radii[i], heights[i], sides, base_color, cap_color, cap_from)
	return st.commit()


## A small group of trees: cone crowns on short trunks.
static func tree_group(
	offsets: Array[Vector3], scale: float, crown_color: Color, trunk_color: Color
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for offset: Vector3 in offsets:
		var trunk_height: float = 0.12 * scale
		_add_cone(st, offset, 0.05 * scale, trunk_height, 4, trunk_color, trunk_color, 1.0)
		_add_cone(st, offset + Vector3(0, trunk_height, 0), 0.2 * scale, 0.5 * scale, 6, crown_color, crown_color, 1.0)
	return st.commit()


## Placeholder army figure: a flat hexagonal base with pawns (cone body, small head) on it.
static func army_token(
	base_radius: float, offsets: Array[Vector3], scale: float, base_color: Color, pawn_color: Color
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var base_height: float = 0.06 * scale
	for i: int in HEX_SIDES:
		var a: Vector3 = _hex_corner(base_radius, i) + Vector3(0, base_height, 0)
		var b: Vector3 = _hex_corner(base_radius, (i + 1) % HEX_SIDES) + Vector3(0, base_height, 0)
		_triangle(st, Vector3(0, base_height, 0), b, a, base_color)
		_quad(st, a, b, Vector3(b.x, 0, b.z), Vector3(a.x, 0, a.z), base_color.darkened(0.3))
	for offset: Vector3 in offsets:
		var foot: Vector3 = offset + Vector3(0, base_height, 0)
		var body_height: float = 0.32 * scale
		_add_cone(st, foot, 0.11 * scale, body_height, 6, pawn_color, pawn_color, 1.0)
		var head: Vector3 = foot + Vector3(0, body_height * 0.85, 0)
		_add_cone(st, head, 0.08 * scale, 0.14 * scale, 5, pawn_color, pawn_color, 1.0)
	return st.commit()


## Placeholder town: small houses (box with a pointed roof) at `offsets`, and for a capital
## a tower at `tower_offset`. Houses stand around the tile centre so an army fits in between.
static func town(
	offsets: Array[Vector3], scale: float, wall_color: Color, roof_color: Color,
	with_tower: bool, tower_offset: Vector3
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for offset: Vector3 in offsets:
		_add_house(st, offset, Vector3(0.2, 0.14, 0.2) * scale, 0.12 * scale, wall_color, roof_color)
	if with_tower:
		_add_house(st, tower_offset, Vector3(0.2, 0.5, 0.2) * scale, 0.22 * scale, wall_color, roof_color)
	return st.commit()


## Placeholder building: houses at `offsets` and, if `field_size` is above zero, the strips
## of a field under them. One mesh, so a building is one instance of a MultiMesh.
static func building(
	offsets: Array[Vector3], scale: float, wall_color: Color, roof_color: Color, field_size: float, field_color: Color
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	if field_size > 0.0:
		_add_field(st, field_size, field_color)
	for offset: Vector3 in offsets:
		_add_house(st, offset, Vector3(0.2, 0.14, 0.2) * scale, 0.12 * scale, wall_color, roof_color)
	return st.commit()


## Placeholder field: three flat strips across the tile, like furrows seen from above.
static func field(hex_size: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_field(st, hex_size, color)
	return st.commit()


static func _add_field(st: SurfaceTool, hex_size: float, color: Color) -> void:
	for row: int in [-1, 0, 1]:
		var width: float = hex_size * (1.1 if row == 0 else 0.8)
		_add_box(st, Vector3(0, 0.02, row * 0.38 * hex_size), Vector3(width, 0.04, 0.22 * hex_size), color)


static func _add_house(
	st: SurfaceTool, foot: Vector3, size: Vector3, roof_height: float, wall_color: Color, roof_color: Color
) -> void:
	_add_box(st, foot + Vector3(0, size.y * 0.5, 0), size, wall_color)
	# Four sides turned by 45° make a roof whose edges follow the walls.
	var apex: Vector3 = foot + Vector3(0, size.y + roof_height, 0)
	var h: Vector3 = size * 0.6
	var corners: Array[Vector3] = [
		foot + Vector3(-h.x, size.y, -h.z), foot + Vector3(h.x, size.y, -h.z),
		foot + Vector3(h.x, size.y, h.z), foot + Vector3(-h.x, size.y, h.z),
	]
	for i: int in corners.size():
		_triangle(st, corners[i], apex, corners[(i + 1) % corners.size()], roof_color)


## Placeholder ship: a low hull along local X with a mast and a square sail.
static func ship(length: float, hull_color: Color, sail_color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_box(st, Vector3(0, length * 0.1, 0), Vector3(length, length * 0.2, length * 0.36), hull_color.darkened(0.25))
	_add_box(st, Vector3(length * 0.42, length * 0.14, 0), Vector3(length * 0.3, length * 0.12, length * 0.24), hull_color.darkened(0.25))
	_add_box(st, Vector3(0, length * 0.55, 0), Vector3(length * 0.05, length * 0.7, length * 0.05), hull_color.darkened(0.45))
	_add_box(st, Vector3(length * 0.04, length * 0.6, 0), Vector3(length * 0.04, length * 0.45, length * 0.5), sail_color)
	return st.commit()


## Placeholder battle figure on foot: a cone body with a small head. `height` is the whole
## figure; it stands on the origin.
static func pawn(height: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_cone(st, Vector3.ZERO, height * 0.3, height * 0.75, 6, color, color, 1.0)
	_add_cone(st, Vector3(0, height * 0.62, 0), height * 0.2, height * 0.38, 5, color, color, 1.0)
	return st.commit()


## Placeholder rider: a long low body (the horse) along local Z with a pawn on top.
static func rider(height: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var horse: Color = color.darkened(0.35)
	_add_box(st, Vector3(0, height * 0.28, 0), Vector3(height * 0.32, height * 0.3, height * 0.9), horse)
	_add_cone(st, Vector3(0, height * 0.4, -height * 0.55), height * 0.14, height * 0.35, 4, horse, horse, 1.0)
	_add_cone(st, Vector3(0, height * 0.42, height * 0.05), height * 0.2, height * 0.45, 6, color, color, 1.0)
	_add_cone(st, Vector3(0, height * 0.75, height * 0.05), height * 0.14, height * 0.25, 5, color, color, 1.0)
	return st.commit()


## Placeholder gun: a carriage with a barrel pointing along local -Z and a crewman behind.
static func gun(height: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var metal: Color = Color(0.2, 0.2, 0.22)
	_add_box(st, Vector3(0, height * 0.22, 0), Vector3(height * 0.7, height * 0.2, height * 0.5), color.darkened(0.3))
	_add_box(st, Vector3(0, height * 0.42, -height * 0.45), Vector3(height * 0.16, height * 0.16, height * 1.1), metal)
	_add_cone(st, Vector3(height * 0.45, 0, height * 0.55), height * 0.2, height * 0.6, 6, color, color, 1.0)
	_add_cone(st, Vector3(height * 0.45, height * 0.48, height * 0.55), height * 0.14, height * 0.28, 5, color, color, 1.0)
	return st.commit()


## A box centred at `center`.
static func box(size: Vector3, color: Color, center: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_box(st, center, size, color)
	return st.commit()


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for dy: float in [-1.0, 1.0]:
		for dz: float in [-1.0, 1.0]:
			for dx: float in [-1.0, 1.0]:
				corners.append(center + Vector3(h.x * dx, h.y * dy, h.z * dz))
	# Corner index: bit 0 = +x, bit 1 = +z, bit 2 = +y.
	_quad(st, corners[4], corners[6], corners[7], corners[5], color)
	_quad(st, corners[0], corners[1], corners[3], corners[2], color.darkened(0.4))
	_quad(st, corners[2], corners[3], corners[7], corners[6], color.darkened(0.15))
	_quad(st, corners[1], corners[0], corners[4], corners[5], color.darkened(0.15))
	_quad(st, corners[0], corners[2], corners[6], corners[4], color.darkened(0.25))
	_quad(st, corners[3], corners[1], corners[5], corners[7], color.darkened(0.25))


## A flat strip along local X, centred at the origin; used for river segments on tile edges.
static func strip(length: float, width: float, height: float, color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var x: float = length * 0.5
	var z: float = width * 0.5
	var top_a: Vector3 = Vector3(-x, height, -z)
	var top_b: Vector3 = Vector3(x, height, -z)
	var top_c: Vector3 = Vector3(x, height, z)
	var top_d: Vector3 = Vector3(-x, height, z)
	_quad(st, top_a, top_d, top_c, top_b, color)
	return st.commit()


## A low wall standing along X, from y = 0 up to `height` and `thickness` wide, cut into
## `stripes` upright pieces of equal length that alternate between two colours, starting
## with `color` at the -X end. It has both long sides and a top, no ends and no underside.
static func striped_wall(length: float, height: float, thickness: float, stripes: int, color: Color, other_color: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var z: float = thickness * 0.5
	var piece: float = length / maxi(stripes, 1)
	for i: int in maxi(stripes, 1):
		var from: float = -length * 0.5 + piece * i
		var to: float = from + piece
		var shade: Color = color if i % 2 == 0 else other_color
		# Top, then the side towards +Z and the side towards -Z.
		_quad(st, Vector3(from, height, -z), Vector3(from, height, z), Vector3(to, height, z), Vector3(to, height, -z), shade)
		_quad(st, Vector3(from, height, z), Vector3(from, 0, z), Vector3(to, 0, z), Vector3(to, height, z), shade)
		_quad(st, Vector3(to, height, -z), Vector3(to, 0, -z), Vector3(from, 0, -z), Vector3(from, height, -z), shade)
	return st.commit()


## A flat band along X made of stripes lying side by side, for something that runs along a
## hex edge on one tile: the edge is the line z = 0, the stripes follow each other towards
## +z, each `widths[i]` wide, `heights[i]` above the ground and in `colors[i]`. The band is
## `length` long at the edge and gets shorter further in, cut off at 60 degrees at both
## ends: two such bands on neighbouring edges of one hexagon meet without overlapping.
## With `only`, just the stripes with these indices are built (the others leave their
## place empty); with `into`, they are added to that mesh as one more surface. An end that
## flares gets longer further in instead: it then follows the hexagon's next edge, where
## the band goes on beyond that edge on the neighbouring tile.
static func mitred_band(
	length: float, widths: PackedFloat32Array, heights: PackedFloat32Array, colors: PackedColorArray,
	only: PackedInt32Array = [], into: ArrayMesh = null, left_flares: bool = false, right_flares: bool = false
) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var near: float = 0.0
	var left: float = MITRE if left_flares else -MITRE
	var right: float = MITRE if right_flares else -MITRE
	for i: int in widths.size():
		var far: float = near + widths[i]
		if only.is_empty() or only.has(i):
			var y: float = heights[i]
			_quad(
				st, Vector3(-length * 0.5 - near * left, y, near), Vector3(-length * 0.5 - far * left, y, far),
				Vector3(length * 0.5 + far * right, y, far), Vector3(length * 0.5 + near * right, y, near), colors[i]
			)
		near = far
	return st.commit(into)


## Tangent of 30 degrees: how much a line set in by 1 from a hexagon's edge is shorter at
## each end.
const MITRE: float = 0.5773502691896257


static func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _hex_corner(radius: float, i: int) -> Vector3:
	var angle: float = deg_to_rad(60.0 * i - 30.0)
	return Vector3(radius * cos(angle), 0.0, radius * sin(angle))


static func _add_cone(
	st: SurfaceTool, base: Vector3, radius: float, height: float, sides: int,
	base_color: Color, cap_color: Color, cap_from: float
) -> void:
	var apex: Vector3 = base + Vector3(0, height, 0)
	for i: int in sides:
		var angle_a: float = TAU * i / sides
		var angle_b: float = TAU * (i + 1) / sides
		var a: Vector3 = base + Vector3(radius * cos(angle_a), 0, radius * sin(angle_a))
		var b: Vector3 = base + Vector3(radius * cos(angle_b), 0, radius * sin(angle_b))
		if cap_from >= 1.0:
			_triangle(st, a, apex, b, base_color)
			continue
		# Split each face at cap_from: rock below, snow (cap) above.
		var a_mid: Vector3 = a.lerp(apex, cap_from)
		var b_mid: Vector3 = b.lerp(apex, cap_from)
		_quad(st, a, a_mid, b_mid, b, base_color)
		_triangle(st, a_mid, apex, b_mid, cap_color)


## Adds one triangle with its own face normal. Callers pass the corners counter-clockwise as
## seen from outside; Godot treats clockwise as the front face, so they are emitted reversed.
static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	for vertex: Vector3 in [a, c, b]:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(vertex)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(st, a, b, c, color)
	_triangle(st, a, c, d, color)
