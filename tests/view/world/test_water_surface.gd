extends GutTest
## The sea as one moving surface: where the coast lies (ShoreMap), which way rivers flow
## (RiverFlow), and how the Kenney set draws water with the effect on and off.

const VISUAL_SET_PATH: String = "res://assets/visual_sets/terrain_kenney.tres"
const SEED: int = 20261120
const RADIUS: int = 12

var _visuals: KenneyTerrainVisualSet
var _catalog: TerrainCatalog


func before_each() -> void:
	_visuals = (load(VISUAL_SET_PATH) as KenneyTerrainVisualSet).duplicate()
	_catalog = TerrainCatalog.load_default()


## An island of seven tiles in the middle of a sea.
func _island(radius: int = 6) -> HexMap:
	var map: HexMap = HexMap.create(radius, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"grassland" if HexMath.distance(hex, HexMap.ORIGIN) <= 1 else &"deep_ocean")
	return map


func _generated() -> HexMap:
	return GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state.map


func _climate(climate_id: StringName) -> TerrainClimate:
	return _catalog.climates[_catalog.climate_index(climate_id)]


func _flat() -> TerrainRelief:
	return _catalog.reliefs[_catalog.relief_index(&"flat")]


# --- Where the coast lies ---


func test_the_shore_map_knows_how_near_the_coast_every_tile_is() -> void:
	var map: HexMap = _island()
	var image: Image = ShoreMap.build(map)
	assert_eq(image.get_size(), Vector2i(13, 13), "one texel per tile of the square around the map")
	var last: float = 2.0
	for distance: int in 6:
		var at: Vector2i = ShoreMap.texel(Vector2i(distance, 0), map.radius)
		var nearness: float = image.get_pixel(at.x, at.y).r
		if distance <= 1:
			assert_almost_eq(nearness, 1.0, 0.01, "land")
		else:
			assert_lt(nearness, last, "further out, less near")
		last = nearness
	var far: Vector2i = ShoreMap.texel(Vector2i(6, 0), map.radius)
	assert_eq(image.get_pixel(far.x, far.y).r, 0.0, "the open sea at the edge")
	assert_eq(image.get_pixel(0, 0).r, 0.0, "nothing outside the map")


func test_the_shore_map_knows_which_neighbours_of_a_water_tile_are_land() -> void:
	var map: HexMap = _island()
	var image: Image = ShoreMap.build(map)
	for hex: Vector2i in map.all_hexes():
		var at: Vector2i = ShoreMap.texel(hex, map.radius)
		var mask: int = roundi(image.get_pixel(at.x, at.y).g * 255.0)
		if not map.get_climate(hex).is_water:
			assert_eq(mask, 0, "land tiles carry no mask")
			continue
		for direction: int in HexMath.DIRECTION_COUNT:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			var is_land: bool = map.contains(other) and not map.get_climate(other).is_water
			assert_eq((mask >> direction) & 1, 1 if is_land else 0, "%s towards %s" % [hex, other])
	assert_eq(ShoreMap.land_mask(map, Vector2i(5, 0)), 0, "far from land")
	assert_gt(ShoreMap.land_mask(map, Vector2i(2, 0)), 0, "next to the island")


# --- Which way rivers flow ---


func test_a_river_flows_along_its_edges_towards_the_water() -> void:
	# All land, a lake in the east, and a river of three edges leading to it.
	var map: HexMap = HexMap.create(5, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"grassland")
	var lake: Vector2i = Vector2i(2, 0)
	map.set_climate(lake, &"shallow_water")
	# The river runs between the row r = 0 and the row r = -1, from west to east, and ends
	# at the corner where the lake begins.
	var edges: Array = [[Vector2i(-1, 0), Vector2i(-1, -1)], [Vector2i(-1, 0), Vector2i(0, -1)], [Vector2i(0, 0), Vector2i(0, -1)], [Vector2i(0, 0), Vector2i(1, -1)], [Vector2i(1, 0), Vector2i(1, -1)], [Vector2i(1, 0), Vector2i(2, -1)]]
	for edge: Array in edges:
		assert_true(map.set_river(edge[0], edge[1], true), "test setup: %s" % [edge])
	var flows: Dictionary[Vector3i, int] = RiverFlow.directions(map)
	assert_eq(flows.size(), edges.size())
	var layout: HexLayout = HexLayout.new()
	var lake_at: Vector3 = layout.to_world(lake)
	for key: Vector3i in flows:
		var hex: Vector2i = Vector2i(key.x, key.y)
		var downstream: Vector2i = RiverFlow.corner(hex, key.z, flows[key])
		var upstream: Vector2i = RiverFlow.corner(hex, key.z, -flows[key])
		assert_lt(_corner_position(layout, downstream).distance_to(lake_at), _corner_position(layout, upstream).distance_to(lake_at), "edge %s flows towards the lake" % key)


## Where a corner lies: it is named by the sum of its three tiles, so a third of that.
func _corner_position(layout: HexLayout, corner: Vector2i) -> Vector3:
	return Vector3(layout.size * HexLayout.SQRT3 * (corner.x + corner.y * 0.5), 0.0, layout.size * 1.5 * corner.y) / 3.0


func test_every_river_of_a_generated_map_has_a_direction() -> void:
	var map: HexMap = _generated()
	var flows: Dictionary[Vector3i, int] = RiverFlow.directions(map)
	var edges: int = 0
	for hex: Vector2i in map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if map.contains(other) and map.has_river(hex, other):
				edges += 1
				assert_true(absi(flows[Vector3i(hex.x, hex.y, direction)]) == 1)
	assert_gt(edges, 0)
	assert_eq(flows.size(), edges)
	assert_eq(RiverFlow.directions(map), flows, "the same map, the same directions")


# --- How the set draws water ---


func test_with_the_effect_on_all_water_wears_the_water_shader() -> void:
	assert_true(_visuals.is_effect_on(KenneyTerrainVisualSet.EFFECT_WATER))
	var map: HexMap = _island()
	var layout: HexLayout = HexLayout.new()
	layout.heights = _visuals.tile_heights(map)
	_visuals.prepare_map(map, layout)
	var water: ShaderMaterial = null
	for climate_id: StringName in [&"deep_ocean", &"shallow_water"]:
		var key: StringName = _visuals.tile_key(_climate(climate_id), _flat(), Vector2i(3, 0))
		var material: ShaderMaterial = _visuals.tile_mesh(key).surface_get_material(0) as ShaderMaterial
		assert_not_null(material, "%s is drawn with a shader" % climate_id)
		assert_true(water == null or material == water, "one material for all water: one surface")
		water = material
	assert_not_null(water.get_shader_parameter(&"shore_map"), "it knows where the coast lies")
	assert_eq(water.get_shader_parameter(&"map_radius"), float(map.radius))
	assert_eq((water.get_shader_parameter(&"edge_dirs") as PackedVector2Array).size(), 6)
	assert_true(water.get_shader_parameter(&"use_foam"))
	var land: Mesh = _visuals.tile_mesh(_visuals.tile_key(_climate(&"grassland"), _flat(), Vector2i(0, 0)))
	assert_true(land.surface_get_material(0) is StandardMaterial3D, "land is untouched")
	# The open sea beyond is the same water, without foam, in the shade of water out of sight.
	var sea: Mesh = _visuals.open_sea_mesh(10.0, &"deep_ocean")
	var beyond: ShaderMaterial = sea.surface_get_material(0) as ShaderMaterial
	assert_not_null(beyond)
	assert_eq(beyond.shader, water.shader)
	assert_false(beyond.get_shader_parameter(&"use_foam"))
	var shade: Color = (sea.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	assert_almost_eq(shade.r, 1.0 - _visuals.dimming, 0.01)
	assert_almost_eq(shade.b, shade.r, 0.001, "a grey shade: the shader brings the colour")


func test_as_one_surface_the_sea_lies_flat() -> void:
	var map: HexMap = _generated()
	var heights: Dictionary[Vector2i, float] = _visuals.tile_heights(map)
	var sea: Dictionary[Vector2i, bool] = TileHeights._sea_tiles(map)
	var levels: Dictionary[float, bool] = {}
	var lowest_land: float = 100.0
	for hex: Vector2i in map.all_hexes():
		if sea.has(hex):
			levels[heights[hex]] = true
		elif not map.get_climate(hex).is_water:
			lowest_land = minf(lowest_land, heights[hex])
	assert_eq(levels.size(), 1, "one level for the whole sea")
	assert_lt(levels.keys()[0], lowest_land, "below all land")
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WATER, false)
	var stepped: Dictionary[Vector2i, float] = _visuals.tile_heights(map)
	levels.clear()
	for hex: Vector2i in sea:
		levels[stepped[hex]] = true
	assert_gt(levels.size(), 2, "as tiles the sea goes down in steps again")
	for hex: Vector2i in map.all_hexes():
		if not map.get_climate(hex).is_water:
			assert_eq(stepped[hex], heights[hex], "the land does not move with the switch")


func test_with_the_effect_off_water_is_the_kits_textured_tile_again() -> void:
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WATER, false)
	var key: StringName = _visuals.tile_key(_climate(&"deep_ocean"), _flat(), Vector2i(3, 0))
	assert_true(_visuals.tile_mesh(key).surface_get_material(0) is StandardMaterial3D)
	assert_true(_visuals.open_sea_mesh(10.0, &"deep_ocean").surface_get_material(0) is StandardMaterial3D)
	assert_eq(_visuals.river_mesh().get_surface_count(), 1, "rivers without running water")


func test_running_rivers_have_banks_and_a_water_surface_of_their_own() -> void:
	var mesh: Mesh = _visuals.river_mesh()
	assert_eq(mesh.get_surface_count(), 2)
	assert_same(mesh.surface_get_material(0), _visuals.material(), "the banks are plain")
	var water: ShaderMaterial = mesh.surface_get_material(1) as ShaderMaterial
	assert_not_null(water, "the water runs")
	assert_gt(water.get_shader_parameter(&"speed"), 0.0)
	var bank: float = _visuals.river_bank_width * _visuals.hex_size
	var stream: float = _visuals.river_water_width * _visuals.hex_size
	for vertex: Vector3 in mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		assert_between(vertex.z, bank - 0.001, bank + stream + 0.001, "the water lies between the banks")
		assert_lt(vertex.y, _visuals.river_bank_height)
	for vertex: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		assert_true(vertex.z <= bank + 0.001 or vertex.z >= bank + stream - 0.001, "the banks lie beside it")
	assert_same(_visuals.river_mesh(), mesh, "built once")


func test_the_map_view_tells_river_pieces_which_way_they_flow() -> void:
	var map: HexMap = _generated()
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(map, _visuals)
	var data: WorldMapView.LayerData = view.layer_data(WorldMapView.LAYER_RIVERS)
	assert_gt(data.base_colors.size(), 0)
	var towards_plus: int = 0
	for color: Color in data.base_colors:
		assert_true(is_equal_approx(color.a, 1.0) or is_equal_approx(color.a, 0.5), "alpha is the direction")
		assert_eq(Color(color.r, color.g, color.b), Color.WHITE, "the colour itself stays free for the dimming")
		if color.a > 0.75:
			towards_plus += 1
	assert_between(towards_plus, 1, data.base_colors.size() - 1, "pieces point both ways")
	# Dimming leaves the direction alone.
	view.apply_visibility({} as Dictionary[Vector2i, bool], 0.45)
	for i: int in data.colors.size():
		assert_eq(data.colors[i].a, data.base_colors[i].a)
