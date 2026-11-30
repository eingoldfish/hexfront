class_name ProceduralArmyVisualSet
extends ArmyVisualSet
## Placeholder armies built in code: a small base with three pawns, tinted in the player's
## colour. Final models are decided after the battle prototype in Phase 2 (ADR 0006).

@export var player_colors: Array[Color] = []
@export var hex_size: float = 1.0
## Size of the pawns relative to the hex; the base always fits inside the tile.
@export var figure_scale: float = 1.0
## Vertex colours; the material multiplies them with the player's colour.
@export var base_color: Color = Color(0.8, 0.8, 0.8)
@export var pawn_color: Color = Color.WHITE
@export var reachable_tint: Color = Color(1, 1, 1, 0.35)
@export var selected_tint: Color = Color(1, 0.85, 0.2, 0.6)
@export var attack_tint: Color = Color(0.95, 0.2, 0.15, 0.65)
@export var join_tint: Color = Color(0.2, 0.75, 0.35, 0.65)
@export var strike_tint: Color = Color(1.0, 0.55, 0.1, 0.65)
@export var smoke_color: Color = Color(0.75, 0.75, 0.72)
@export var impact_color: Color = Color(0.35, 0.3, 0.25)

var _army_mesh: Mesh
var _highlight_mesh: Mesh
var _ship_mesh: Mesh
var _fired_mark_mesh: Mesh
var _impact_mesh: Mesh
var _materials: Dictionary[int, Material] = {}
var _highlight_material: StandardMaterial3D


func army_mesh() -> Mesh:
	if _army_mesh == null:
		var s: float = hex_size
		var offsets: Array[Vector3] = [Vector3(-0.2 * s, 0, 0.1 * s), Vector3(0.2 * s, 0, 0.1 * s), Vector3(0, 0, -0.2 * s)]
		_army_mesh = LowPolyMeshes.army_token(0.55 * s, offsets, s * figure_scale, base_color, pawn_color)
	return _army_mesh


## A hull with a mast and a sail, tinted like the army it carries.
func ship_mesh() -> Mesh:
	if _ship_mesh == null:
		_ship_mesh = LowPolyMeshes.ship(hex_size * figure_scale * 0.5, base_color, pawn_color)
	return _ship_mesh


func army_material(player_index: int) -> Material:
	if not _materials.has(player_index):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.albedo_color = _player_color(player_index)
		material.roughness = 1.0
		_materials[player_index] = material
	return _materials[player_index]


func highlight_mesh() -> Mesh:
	if _highlight_mesh == null:
		_highlight_material = StandardMaterial3D.new()
		_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_material.vertex_color_use_as_albedo = true
		_highlight_material.vertex_color_is_srgb = true
		var mesh: ArrayMesh = LowPolyMeshes.hex_prism(hex_size * 0.9, 0.01, Color.WHITE)
		mesh.surface_set_material(0, _highlight_material)
		_highlight_mesh = mesh
	return _highlight_mesh


func reachable_color() -> Color:
	return reachable_tint


func selected_color() -> Color:
	return selected_tint


func attack_color() -> Color:
	return attack_tint


func join_color() -> Color:
	return join_tint


func strike_color() -> Color:
	return strike_tint


func fired_mark_mesh() -> Mesh:
	if _fired_mark_mesh == null:
		_fired_mark_mesh = _puff(0.12 * hex_size, smoke_color)
	return _fired_mark_mesh


func impact_mesh() -> Mesh:
	if _impact_mesh == null:
		_impact_mesh = _puff(0.1 * hex_size, impact_color)
	return _impact_mesh


## A coarse ball with its own unshaded colour.
static func _puff(radius: float, color: Color) -> Mesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.material = material
	return mesh


## Colours repeat if there are more players than colours, so nobody is ever left without one.
func _player_color(player_index: int) -> Color:
	if player_colors.is_empty():
		return Color.WHITE
	return player_colors[player_index % player_colors.size()]
