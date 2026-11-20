extends GutTest
## Trees swaying in the wind: the forests of the world map and the trees of the battle view
## wear a material whose vertex shader moves them; every tree knows where it stands.

const VISUAL_SET_PATH: String = "res://assets/visual_sets/terrain_kenney.tres"

var _visuals: KenneyTerrainVisualSet


func before_each() -> void:
	_visuals = (load(VISUAL_SET_PATH) as KenneyTerrainVisualSet).duplicate()


func test_forests_wear_the_wind_material_with_their_palette() -> void:
	assert_true(_visuals.is_effect_on(KenneyTerrainVisualSet.EFFECT_WIND))
	var usual: ShaderMaterial = _visuals.forest_mesh().surface_get_material(0) as ShaderMaterial
	assert_not_null(usual, "the forest sways")
	assert_eq(usual.shader, _visuals.wind_shader)
	assert_eq(usual.get_shader_parameter(&"albedo_texture"), _visuals.tree_texture)
	assert_gt(usual.get_shader_parameter(&"strength"), 0.0)
	var snow: ShaderMaterial = _visuals.forest_mesh(&"ice").surface_get_material(0) as ShaderMaterial
	assert_not_null(snow)
	assert_ne(snow, usual, "trees in the snow keep their own palette")
	assert_eq(snow.get_shader_parameter(&"albedo_texture"), _visuals.forest_textures[&"ice"])
	var code: String = _visuals.wind_shader.code
	assert_string_contains(code, "void vertex()", "the swaying happens in the vertex shader, so shadows sway along")
	assert_false(code.contains("SCREEN_TEXTURE") or code.contains("DEPTH_TEXTURE"), "no screen or depth reads")


func test_every_vertex_of_a_forest_knows_where_its_tree_stands() -> void:
	var arrays: Array = _visuals.forest_mesh().surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var stands: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	assert_eq(stands.size(), vertices.size())
	var spots: Dictionary[Vector2, bool] = {}
	for i: int in vertices.size():
		spots[stands[i]] = true
		# A vertex lies near the trunk of its own tree, not near another one.
		assert_lt(Vector2(vertices[i].x, vertices[i].z).distance_to(stands[i]), 0.25, "vertex %d belongs to the tree at %s" % [i, stands[i]])
	assert_eq(spots.size(), _visuals.forest_tree_count(), "one spot per tree")
	for spot: Vector2 in _visuals.forest_spots():
		assert_true(spots.has(spot * _visuals.hex_size))


func test_the_wind_can_be_switched_off() -> void:
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WIND, false)
	assert_true(_visuals.forest_mesh().surface_get_material(0) is StandardMaterial3D, "plain textured trees again")
	assert_eq(_visuals.forest_mesh().get_aabb().size, (load(VISUAL_SET_PATH) as KenneyTerrainVisualSet).duplicate().forest_mesh().get_aabb().size, "the same trees either way")


func test_the_trees_of_the_battle_view_sway_too() -> void:
	var battle: ProceduralBattleVisualSet = (load("res://assets/visual_sets/battle_procedural.tres") as ProceduralBattleVisualSet).duplicate()
	assert_gt(battle.wooded_terrains.size(), 0, "test setup: the set knows wooded ground")
	var cover: Mesh = battle.ground_cover_mesh(battle.wooded_terrains[0])
	var swaying: ShaderMaterial = cover.surface_get_material(0) as ShaderMaterial
	assert_not_null(swaying, "trees on wooded ground sway")
	assert_false(swaying.get_shader_parameter(&"use_texture"), "they carry their colours in their vertices")
	assert_almost_eq(swaying.get_shader_parameter(&"strength"), battle.wind_strength, 0.00001)
	if battle.tree_obstacles.size() > 0:
		assert_same(battle.obstacle_mesh(battle.tree_obstacles[0]).surface_get_material(0), swaying, "lone trees share the material")
	# Everything else in the battle stays plain.
	assert_true(battle.ground_material() is StandardMaterial3D)
	var still: ProceduralBattleVisualSet = (load("res://assets/visual_sets/battle_procedural.tres") as ProceduralBattleVisualSet).duplicate()
	still.tree_wind = false
	assert_true(still.ground_cover_mesh(still.wooded_terrains[0]).surface_get_material(0) is StandardMaterial3D, "and with the switch off the trees too")
