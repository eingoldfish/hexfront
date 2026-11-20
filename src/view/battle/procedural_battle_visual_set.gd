class_name ProceduralBattleVisualSet
extends BattleVisualSet
## Placeholder looks for the battle, built in code. Colours, sizes and which shape stands
## for which troop are exported, so they are tuned in the .tres, not here. Final models are
## decided after the battle prototype (ADR 0006).

@export_group("Ground")
@export var climate_colors: Dictionary[StringName, Color] = {}
@export var default_ground_color: Color = Color(0.47, 0.74, 0.32)
## Ground colours by a terrain's visual_key; kinds not listed take the climate's colour.
@export var terrain_colors: Dictionary[StringName, Color] = {}
@export var terrain_drops: Dictionary[StringName, float] = {}
## Mixed into the ground colour on a plateau and on a ramp.
@export var raised_tint: Color = Color(0.78, 0.74, 0.55)
@export var ramp_color: Color = Color(0.72, 0.62, 0.42)
@export var cliff_color: Color = Color(0.5, 0.47, 0.43)
@export var step_height_m: float = 3.0

@export_group("Things")
@export var crown_color: Color = Color(0.18, 0.49, 0.23)
@export var trunk_color: Color = Color(0.42, 0.29, 0.17)
@export var rock_color: Color = Color(0.55, 0.53, 0.51)
## Trees sway in the wind (the same shader as the forests of the world map). Off for weak
## devices or to compare.
@export var tree_wind: bool = true
## How far a point one metre up a tree moves; it grows with the square of the height.
@export var wind_strength: float = 0.0035
@export var wind_speed: float = 1.2
## Terrain keys that get trees on every cell.
@export var wooded_terrains: Array[StringName] = []
## Obstacle keys drawn as a tree; every other obstacle is a rock.
@export var tree_obstacles: Array[StringName] = []
## Obstacle keys drawn as a house.
@export var house_obstacles: Array[StringName] = []
## Obstacle keys drawn as a piece of wall.
@export var wall_obstacles: Array[StringName] = []
@export var wall_stone_color: Color = Color(0.6, 0.58, 0.55)
@export var house_wall_color: Color = Color(0.93, 0.89, 0.8)
@export var house_roof_color: Color = Color(0.62, 0.33, 0.25)
## Figures of nobody: the militia of a neutral city.
@export var neutral_color: Color = Color(0.72, 0.7, 0.66)

@export_group("Figures")
## Which shape stands for which unit type: pawn, rider or gun. Unknown types are pawns.
@export var figure_shapes: Dictionary[StringName, StringName] = {}
## Figures are drawn larger than they are, so they can be made out on a phone.
@export var figure_height_m: float = 3.4
@export var player_colors: Array[Color] = []
@export var selected_tint: Color = Color(1, 0.85, 0.2, 0.9)
@export var smoke_color: Color = Color(0.9, 0.9, 0.9)

const WIND_SHADER: Shader = preload("res://assets/shaders/tree_wind.gdshader")

var _tree_material: ShaderMaterial
var _material: StandardMaterial3D
var _meshes: Dictionary[StringName, Mesh] = {}


func ground_material() -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
	return _material


func ground_color(terrain_key: StringName, climate_id: StringName, is_raised: bool, is_ramp: bool) -> Color:
	if is_ramp:
		return ramp_color
	var color: Color = terrain_colors.get(terrain_key, climate_colors.get(climate_id, default_ground_color))
	return color.lerp(raised_tint, 0.45) if is_raised else color


func ground_drop(terrain_key: StringName) -> float:
	return terrain_drops.get(terrain_key, 0.0)


func wall_color() -> Color:
	return cliff_color


func step_height() -> float:
	return step_height_m


func ground_cover_mesh(terrain_key: StringName) -> Mesh:
	if not wooded_terrains.has(terrain_key):
		return null
	return _cached(&"cover_tree", func() -> Mesh:
		return _as_tree(LowPolyMeshes.tree_group([Vector3.ZERO] as Array[Vector3], 5.5, crown_color, trunk_color)))


func obstacle_mesh(obstacle_key: StringName) -> Mesh:
	if tree_obstacles.has(obstacle_key):
		return _cached(&"lone_tree", func() -> Mesh:
			return _as_tree(LowPolyMeshes.tree_group([Vector3.ZERO] as Array[Vector3], 10.0, crown_color.lightened(0.12), trunk_color)))
	if house_obstacles.has(obstacle_key):
		# About 4.5 m wide and 6 m to the ridge: clearly bigger than a figure.
		return _cached(&"house", func() -> Mesh:
			return _with_material(LowPolyMeshes.town(
				[Vector3.ZERO] as Array[Vector3], 22.0, house_wall_color, house_roof_color, false, Vector3.ZERO
			)))
	if wall_obstacles.has(obstacle_key):
		# A block taller than a figure; the pieces stand close enough to read as one wall.
		return _cached(&"wall", func() -> Mesh:
			return _with_material(LowPolyMeshes.box(Vector3(3.2, 4.5, 3.2), wall_stone_color, Vector3(0, 2.25, 0))))
	return _cached(&"rock", func() -> Mesh:
		return _with_material(LowPolyMeshes.cone(1.4, 1.3, 5, rock_color, rock_color, 1.0)))


func figure_mesh(unit_type_id: StringName) -> Mesh:
	var shape: StringName = figure_shapes.get(unit_type_id, &"pawn")
	return _cached(StringName("figure_%s" % shape), func() -> Mesh:
		match shape:
			&"rider":
				return _with_material(LowPolyMeshes.rider(figure_height_m * 1.25, Color.WHITE))
			&"gun":
				return _with_material(LowPolyMeshes.gun(figure_height_m * 0.9, Color.WHITE))
		return _with_material(LowPolyMeshes.pawn(figure_height_m, Color.WHITE)))


func player_color(player_index: int) -> Color:
	if player_index < 0:
		return neutral_color
	if player_colors.is_empty():
		return Color.WHITE
	return player_colors[player_index % player_colors.size()]


func selection_mesh() -> Mesh:
	return _cached(&"selection", func() -> Mesh:
		var mesh: ArrayMesh = LowPolyMeshes.hex_prism(figure_height_m * 0.45, 0.05, Color.WHITE, 0.12)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		mesh.surface_set_material(0, material)
		return mesh)


func selection_color() -> Color:
	return selected_tint


func effect_mesh() -> Mesh:
	return _cached(&"puff", func() -> Mesh:
		var mesh: ArrayMesh = LowPolyMeshes.cone(1.0, 1.0, 6, Color.WHITE, Color.WHITE, 1.0)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		mesh.surface_set_material(0, material)
		return mesh)


func effect_color(_ability_key: StringName) -> Color:
	return smoke_color


func _cached(key: StringName, build: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = build.call()
	return _meshes[key]


## Trees get the swaying material; without wind they are plain like everything else.
func _as_tree(mesh: ArrayMesh) -> ArrayMesh:
	if not tree_wind:
		return _with_material(mesh)
	if _tree_material == null:
		_tree_material = ShaderMaterial.new()
		_tree_material.shader = WIND_SHADER
		# The trees carry their colours in their vertices.
		_tree_material.set_shader_parameter(&"use_texture", false)
		_tree_material.set_shader_parameter(&"strength", wind_strength)
		_tree_material.set_shader_parameter(&"speed", wind_speed)
	mesh.surface_set_material(0, _tree_material)
	return mesh


func _with_material(mesh: ArrayMesh) -> ArrayMesh:
	mesh.surface_set_material(0, ground_material())
	return mesh
