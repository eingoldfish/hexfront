class_name ProceduralBattleVisualSet
extends BattleVisualSet
## Placeholder battle look built from simple shapes: capsules for figures, boxes for heavy
## weapons, cones for trees. Final models are decided after the battle prototype (ADR 0006).

@export var player_colors: Array[Color] = []
@export var ground_color: Color = Color(0.45, 0.6, 0.32)
@export var forest_floor_color: Color = Color(0.2, 0.36, 0.18)
@export var tree_color: Color = Color(0.13, 0.3, 0.14)
@export var hill_color: Color = Color(0.58, 0.66, 0.38)
@export var river_color: Color = Color(0.25, 0.5, 0.8)
@export var weapon_color: Color = Color(0.2, 0.2, 0.22)
@export var fire_color: Color = Color(1.0, 0.9, 0.5)
## Figures are drawn larger than life so they can be read on a phone.
@export var figure_height: float = 2.2
@export var figure_radius: float = 0.55
@export var figure_spacing: float = 1.5

var _figure_mesh: Mesh
var _selection_mesh: Mesh
var _materials: Dictionary[int, Material] = {}
var _plain: Dictionary[Color, Material] = {}
var _weapons: Dictionary[StringName, Mesh] = {}


func ground_material() -> Material:
	return _plain_material(ground_color)


func forest_mesh(radius: float) -> Mesh:
	var floor_mesh: CylinderMesh = CylinderMesh.new()
	floor_mesh.top_radius = radius
	floor_mesh.bottom_radius = radius
	floor_mesh.height = 0.06
	floor_mesh.radial_segments = 14
	floor_mesh.material = _plain_material(forest_floor_color)
	return floor_mesh


## One tree of a forest clump; the view scatters several of them over the clump.
func tree_mesh() -> Mesh:
	var tree: CylinderMesh = CylinderMesh.new()
	tree.top_radius = 0.0
	tree.bottom_radius = 0.8
	tree.height = 2.4
	tree.radial_segments = 6
	tree.material = _plain_material(tree_color)
	return tree


func hill_mesh(radius: float) -> Mesh:
	var hill: CylinderMesh = CylinderMesh.new()
	hill.top_radius = radius * 0.75
	hill.bottom_radius = radius
	hill.height = 0.5
	hill.radial_segments = 16
	hill.material = _plain_material(hill_color)
	return hill


func river_material() -> Material:
	return _plain_material(river_color)


func figure_mesh() -> Mesh:
	if _figure_mesh == null:
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = figure_radius
		capsule.height = figure_height
		capsule.radial_segments = 8
		capsule.rings = 3
		_figure_mesh = capsule
	return _figure_mesh


func weapon_mesh(type_id: StringName) -> Mesh:
	if not _weapons.has(type_id):
		var box: BoxMesh = BoxMesh.new()
		match type_id:
			&"cavalry":
				# The horses, as one long body in front of the riders.
				box.size = Vector3(5.0, 1.2, 1.4)
			&"artillery":
				box.size = Vector3(1.6, 1.3, 4.2)
			_:
				return null
		box.material = _plain_material(weapon_color)
		_weapons[type_id] = box
	return _weapons[type_id]


func figure_material(player_index: int) -> Material:
	if not _materials.has(player_index):
		var color: Color = Color.WHITE
		if not player_colors.is_empty():
			color = player_colors[player_index % player_colors.size()]
		_materials[player_index] = _plain_material(color)
	return _materials[player_index]


func selection_mesh() -> Mesh:
	if _selection_mesh == null:
		var ring: TorusMesh = TorusMesh.new()
		ring.inner_radius = 2.6
		ring.outer_radius = 3.0
		ring.rings = 20
		ring.ring_segments = 4
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.85, 0.2)
		ring.material = material
		_selection_mesh = ring
	return _selection_mesh


func fire_material() -> Material:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = fire_color
	return material


## Rows of three, centred on the squad.
func formation(count: int) -> Array[Vector3]:
	var places: Array[Vector3] = []
	var columns: int = 3
	for i: int in count:
		@warning_ignore("integer_division")
		var row: int = i / columns
		var column: int = i % columns
		places.append(Vector3((column - 1) * figure_spacing, 0.0, row * figure_spacing - figure_spacing * 0.5))
	return places


func _plain_material(color: Color) -> Material:
	if not _plain.has(color):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		_plain[color] = material
	return _plain[color]
