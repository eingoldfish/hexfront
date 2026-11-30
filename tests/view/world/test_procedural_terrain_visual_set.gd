extends GutTest

const VISUAL_SET_PATH: String = "res://assets/visual_sets/terrain_procedural.tres"

var _visuals: ProceduralTerrainVisualSet
var _catalog: TerrainCatalog


func before_all() -> void:
	_visuals = load(VISUAL_SET_PATH)
	_catalog = TerrainCatalog.load_default()


func _all_meshes() -> Dictionary[String, Mesh]:
	var meshes: Dictionary[String, Mesh] = {
		"tile": _visuals.tile_mesh(),
		"forest": _visuals.forest_mesh(),
		"river": _visuals.river_mesh(),
		"base": _visuals.base_mesh(10.0),
	}
	for relief: TerrainRelief in _catalog.reliefs:
		var mesh: Mesh = _visuals.relief_mesh(relief.id)
		if mesh != null:
			meshes[String(relief.id)] = mesh
	return meshes


func test_every_climate_has_a_colour() -> void:
	for climate: TerrainClimate in _catalog.climates:
		assert_true(_visuals.climate_colors.has(climate.id), "no colour for %s" % climate.id)


## ADR 0025: the zones differ only in colour, so each has its own.
func test_every_zone_has_its_own_colour() -> void:
	var seen: Dictionary[Color, StringName] = {}
	for zone: TerrainZone in _catalog.zones:
		assert_true(_visuals.zone_colors.has(zone.id), "no colour for %s" % zone.id)
		var color: Color = _visuals.tile_color(zone.climate_id, zone.id)
		assert_false(seen.has(color), "%s looks like %s" % [zone.id, seen.get(color, &"")])
		seen[color] = zone.id
	assert_eq(_visuals.forest_tint(&"no zone"), Color.WHITE)


func test_every_raised_relief_has_a_decoration() -> void:
	for relief: TerrainRelief in _catalog.reliefs:
		if relief.elevation_level == 0:
			assert_null(_visuals.relief_mesh(relief.id), "flat land needs no decoration")
		else:
			assert_not_null(_visuals.relief_mesh(relief.id), "no mesh for %s" % relief.id)


func test_meshes_are_cached() -> void:
	assert_same(_visuals.tile_mesh(), _visuals.tile_mesh())
	assert_same(_visuals.relief_mesh(&"mountains"), _visuals.relief_mesh(&"mountains"))


func test_water_lies_lower_than_land() -> void:
	var water: TerrainClimate = _catalog.climates[_catalog.climate_index(&"deep_ocean")]
	var land: TerrainClimate = _catalog.climates[_catalog.climate_index(&"grassland")]
	assert_lt(_visuals.tile_offset(water), _visuals.tile_offset(land))


func test_all_meshes_share_one_vertex_colour_material() -> void:
	var shared: Material = _visuals.material()
	assert_true((shared as StandardMaterial3D).vertex_color_use_as_albedo)
	for key: String in _all_meshes():
		var mesh: Mesh = _all_meshes()[key]
		assert_gt(mesh.get_surface_count(), 0, key)
		assert_same(mesh.surface_get_material(0), shared, key)


## Godot draws a triangle's front side when its corners run clockwise as seen from outside,
## i.e. from the side its normal points to. A wrong order makes faces vanish in the game.
func test_every_triangle_faces_outward_and_is_wound_for_godot() -> void:
	for key: String in _all_meshes():
		var arrays: Array = _all_meshes()[key].surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_eq(vertices.size() % 3, 0, key)
		var wrong: int = 0
		for i: int in range(0, vertices.size(), 3):
			var winding: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i])
			if winding.dot(normals[i]) > 0.0:
				wrong += 1
		assert_eq(wrong, 0, "%s: %d triangles wound the wrong way" % [key, wrong])


func test_tile_top_faces_up() -> void:
	var arrays: Array = _visuals.tile_mesh().surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var top_faces: int = 0
	for i: int in range(0, vertices.size(), 3):
		if is_zero_approx(vertices[i].y) and is_zero_approx(vertices[i + 1].y) and is_zero_approx(vertices[i + 2].y):
			top_faces += 1
			assert_gt(normals[i].y, 0.9)
	assert_eq(top_faces, 6)
