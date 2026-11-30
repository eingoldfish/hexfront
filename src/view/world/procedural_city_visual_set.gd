class_name ProceduralCityVisualSet
extends CityVisualSet
## Placeholder cities built in code: a ring of small houses with roofs in the owner's
## colour, a tower for a capital, and a thin coloured line as border. Final models come with the
## graphics work after the game loop.

## Same order as the army colours, so a player's cities and armies match.
@export var player_colors: Array[Color] = []
@export var neutral_color: Color = Color(0.72, 0.7, 0.66)
@export var hex_size: float = 1.0
@export var house_scale: float = 1.0
@export var wall_color: Color = Color(0.93, 0.89, 0.8)
## Colours of the placeholder buildings by visual_key; others are drawn as a plain hut.
@export var field_keys: Array[StringName] = []
@export var field_color: Color = Color(0.93, 0.8, 0.3)
@export var building_roof_colors: Dictionary[StringName, Color] = {}
@export var hut_roof_color: Color = Color(0.5, 0.42, 0.35)
@export var border_width: float = 0.07
@export var border_inset_share: float = 0.09
@export var border_alpha: float = 0.9
## The sign over an own city in unrest: a point down, high over the houses.
@export var unrest_color: Color = Color(0.9, 0.15, 0.1)
@export var unrest_mark_height: float = 1.4

const HOUSE_COUNT: int = 5
## Houses stand this far from the tile centre, relative to the hex size.
const RING: float = 0.66
const BORDER_LIFT: float = 0.03
## Where the houses of a building stand, relative to the hex size: the first in front, the
## others beside and behind it, all in the front half of the tile.
const HOUSE_SPOTS: Array[Vector3] = [
	Vector3(0, 0, 0.5), Vector3(-0.36, 0, 0.36), Vector3(0.36, 0, 0.36), Vector3(-0.18, 0, 0.2), Vector3(0.18, 0, 0.2),
]

## Key: (1 for a capital, player index).
var _meshes: Dictionary[Vector2i, Mesh] = {}
var _material: StandardMaterial3D
var _border_mesh: Mesh
var _unrest_mesh: Mesh
var _building_meshes: Dictionary[StringName, Mesh] = {}


func city_mesh(is_capital: bool, player_index: int) -> Mesh:
	var key: Vector2i = Vector2i(1 if is_capital else 0, maxi(player_index, NEUTRAL))
	if not _meshes.has(key):
		# Six places around the centre; the one at the back (-Z) is the tower's.
		var offsets: Array[Vector3] = []
		for i: int in HOUSE_COUNT:
			var angle: float = deg_to_rad(-90.0 + 60.0 * (i + 1))
			offsets.append(Vector3(cos(angle), 0, sin(angle)) * RING * hex_size)
		var back: Vector3 = Vector3(0, 0, -RING * hex_size)
		if not is_capital:
			offsets.append(back)
		_meshes[key] = LowPolyMeshes.town(
			offsets, hex_size * house_scale, wall_color, _color(player_index), is_capital, back
		)
	return _meshes[key]


## Walls keep their own colour and only the roofs wear the owner's, so a city does not look
## like the army standing in it. The colours are in the mesh; one material serves all.
func city_material(_player_index: int) -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
	return _material


## A field is a few flat strips, everything else a hut whose roof colour tells the kinds
## apart. Every level above the first adds a house, so an upgraded building shows it. The
## houses stand in the front half of the tile, so an army in the middle hides little.
func building_mesh(building_key: StringName, level: int = 1) -> Mesh:
	var drawn_level: int = clampi(level, 1, max_drawn_building_level())
	var cache_key: StringName = StringName("%s|%d" % [building_key, drawn_level])
	if not _building_meshes.has(cache_key):
		var is_field: bool = field_keys.has(building_key)
		var roof: Color = building_roof_colors.get(building_key, hut_roof_color)
		# A field has no house of its own: its first house comes with the first upgrade.
		var houses: Array[Vector3] = []
		for i: int in drawn_level - 1 if is_field else drawn_level:
			houses.append(HOUSE_SPOTS[i] * hex_size)
		var mesh: ArrayMesh = LowPolyMeshes.building(
			houses, hex_size * house_scale * 1.3, wall_color, roof, hex_size if is_field else 0.0, field_color
		)
		mesh.surface_set_material(0, city_material(NEUTRAL))
		_building_meshes[cache_key] = mesh
	return _building_meshes[cache_key]


func max_drawn_building_level() -> int:
	return HOUSE_SPOTS.size()


## How many houses the mesh of a building at `level` has (for tests).
func house_count(building_key: StringName, level: int) -> int:
	var drawn_level: int = clampi(level, 1, max_drawn_building_level())
	return drawn_level - 1 if field_keys.has(building_key) else drawn_level


func unrest_mark_mesh() -> Mesh:
	if _unrest_mesh == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tip: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, unrest_mark_height * hex_size, 0))
		st.append_from(LowPolyMeshes.cone(0.16 * hex_size, 0.45 * hex_size, 4, unrest_color, unrest_color, 1.0), 0, tip)
		var dot: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, (unrest_mark_height + 0.12) * hex_size, 0))
		st.append_from(LowPolyMeshes.box(Vector3.ONE * 0.14 * hex_size, unrest_color), 0, dot)
		var mesh: ArrayMesh = st.commit()
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		mesh.surface_set_material(0, material)
		_unrest_mesh = mesh
	return _unrest_mesh


func border_mesh() -> Mesh:
	if _border_mesh == null:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		# A hex edge is as long as the hex size; a little overlap closes the corners.
		var mesh: ArrayMesh = LowPolyMeshes.strip(hex_size * 1.02, border_width * hex_size, BORDER_LIFT, Color.WHITE)
		mesh.surface_set_material(0, material)
		_border_mesh = mesh
	return _border_mesh


func border_color(player_index: int) -> Color:
	var color: Color = _color(player_index)
	color.a = border_alpha
	return color


func border_inset() -> float:
	return border_inset_share * hex_size


## Colours repeat if there are more players than colours, so nobody is ever left without one.
func _color(player_index: int) -> Color:
	if player_index < 0 or player_colors.is_empty():
		return neutral_color
	return player_colors[player_index % player_colors.size()]
