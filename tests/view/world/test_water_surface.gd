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
	var towards_plus: int = 0
	var total: int = 0
	var layers: Array[WorldMapView.LayerData] = []
	for variant: int in 4:
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.river_layer_name(variant))
		if data == null:
			continue
		layers.append(data)
		for color: Color in data.base_colors:
			total += 1
			assert_true(is_equal_approx(color.a, 1.0) or is_equal_approx(color.a, 0.5), "alpha is the direction")
			assert_eq(Color(color.r, color.g, color.b), Color.WHITE, "the colour itself stays free for the dimming")
			if color.a > 0.75:
				towards_plus += 1
	assert_gt(total, 0)
	assert_between(towards_plus, 1, total - 1, "pieces point both ways")
	# Dimming leaves the direction alone.
	view.apply_visibility({} as Dictionary[Vector2i, bool], 0.45)
	for data: WorldMapView.LayerData in layers:
		for i: int in data.colors.size():
			assert_eq(data.colors[i].a, data.base_colors[i].a)


## A river that turns from one tile onto the next does not stop short of the corner: the
## two pieces touch along the edge between their tiles.
func test_river_pieces_reach_the_corner_where_the_river_goes_on() -> void:
	var map: HexMap = _generated()
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(map, _visuals)
	var width: float = (_visuals.river_bank_width * 2.0 + _visuals.river_water_width) * _visuals.hex_size
	var half: float = _visuals.hex_size * 0.5
	var flared_ends: int = 0
	var cut_ends: int = 0
	var edges: int = 0
	for variant: int in 4:
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.river_layer_name(variant))
		if data == null:
			continue
		for piece: Transform3D in data.transforms:
			edges += 1
			var own: Vector2i = view.layout.from_world(piece * Vector3(0, 0, 0.1))
			var across: Vector2i = view.layout.from_world(piece * Vector3(0, 0, -0.1))
			var direction: int = HexMath.direction_to(own, across)
			for side: int in [-1, 1]:
				var flares: bool = variant & (WorldMapView.COAST_RIGHT_FLARES if side > 0 else WorldMapView.COAST_LEFT_FLARES) != 0
				# The tile beside the piece at this end.
				var beside: Vector2i = view.layout.from_world(piece * Vector3(side * (half + 0.3), 0, 0.3))
				assert_eq(HexMath.distance(beside, own), 1)
				assert_ne(beside, across)
				var goes_on_here: bool = map.contains(beside) and map.has_river(own, beside) and view.layout.height_of(own) <= view.layout.height_of(beside)
				assert_eq(flares, not goes_on_here, "piece on %s towards %s, end at %s" % [own, across, beside])
				if flares:
					flared_ends += 1
					# The far corner of a flared end lies on the edge to the tile beside it.
					var corner: Vector3 = piece * Vector3(side * (half + width * LowPolyMeshes.MITRE), 0, width)
					var to_own: float = Vector2(corner.x, corner.z).distance_to(Vector2(view.layout.to_world(own).x, view.layout.to_world(own).z))
					var to_beside: float = Vector2(corner.x, corner.z).distance_to(Vector2(view.layout.to_world(beside).x, view.layout.to_world(beside).z))
					assert_almost_eq(to_own, to_beside, 0.001, "it reaches the edge between %s and %s" % [own, beside])
				else:
					cut_ends += 1
	assert_gt(edges, 0)
	assert_gt(flared_ends, 0)
	assert_gt(cut_ends, 0, "bends on one tile are still cut to fit")


# --- The strip of sand along the coast ---


func test_a_strip_of_sand_lies_in_the_water_along_every_edge_to_land() -> void:
	var map: HexMap = _island()
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(map, _visuals)
	var expected: int = 0
	for hex: Vector2i in map.all_hexes():
		if map.get_climate(hex).is_water:
			for other: Vector2i in HexMath.neighbors(hex):
				if map.contains(other) and not map.get_climate(other).is_water:
					expected += 1
	var pieces: int = 0
	var half_width: float = view.layout.hex_width() * 0.5
	for variant: int in 4:
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.coast_layer_name(variant))
		if data == null:
			continue
		for i: int in data.transforms.size():
			pieces += 1
			var piece: Transform3D = data.transforms[i]
			var own: Vector2i = view.layout.from_world(piece * Vector3(0, 0, 0.1))
			var beyond: Vector2i = view.layout.from_world(piece * Vector3(0, 0, -0.1))
			assert_eq(own, data.hexes[i], "the strip belongs to the tile it lies on")
			assert_true(map.get_climate(own).is_water, "it lies in the water")
			assert_false(map.get_climate(beyond).is_water, "along an edge to land")
			assert_almost_eq(piece.origin.y, view.layout.height_of(own), 0.0001, "on the height of the water")
			var centre: Vector3 = view.layout.to_world(own)
			assert_almost_eq(Vector2(piece.origin.x - centre.x, piece.origin.z - centre.z).length(), half_width, 0.001)
	assert_eq(pieces, expected)
	assert_gt(expected, 10)


func test_the_strips_of_neighbouring_tiles_meet_without_a_gap() -> void:
	# Around the island every water tile at the coast has a water tile beside it at both
	# ends of its strips or a second strip of its own: ends flare or are cut short to fit.
	var map: HexMap = _island()
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(map, _visuals)
	var width: float = _visuals.coast_width * _visuals.hex_size
	var inner_ends: Array[Vector3] = []
	for variant: int in 4:
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.coast_layer_name(variant))
		if data == null:
			continue
		var bounds: AABB = _visuals.coast_mesh(variant & WorldMapView.COAST_LEFT_FLARES != 0, variant & WorldMapView.COAST_RIGHT_FLARES != 0).get_aabb()
		assert_almost_eq(bounds.size.z, width, 0.001)
		for piece: Transform3D in data.transforms:
			# The two corners of the strip's far side, where it meets the next strip.
			var left_flares: bool = variant & WorldMapView.COAST_LEFT_FLARES != 0
			var right_flares: bool = variant & WorldMapView.COAST_RIGHT_FLARES != 0
			var half: float = _visuals.hex_size * 0.5
			var reach: float = width * LowPolyMeshes.MITRE
			inner_ends.append(piece * Vector3(-half - (reach if left_flares else -reach), 0, width))
			inner_ends.append(piece * Vector3(half + (reach if right_flares else -reach), 0, width))
	for i: int in inner_ends.size():
		var partners: int = 0
		for j: int in inner_ends.size():
			if i != j and Vector2(inner_ends[i].x - inner_ends[j].x, inner_ends[i].z - inner_ends[j].z).length() < 0.001:
				partners += 1
		assert_eq(partners, 1, "end %d of the beach meets exactly one other strip" % i)


func test_the_beach_can_be_switched_off_and_moves_the_foam() -> void:
	var map: HexMap = _island()
	var layout: HexLayout = HexLayout.new()
	_visuals.prepare_map(map, layout)
	var key: StringName = _visuals.tile_key(_climate(&"deep_ocean"), _flat(), Vector2i(3, 0))
	var water: ShaderMaterial = _visuals.tile_mesh(key).surface_get_material(0)
	assert_almost_eq(water.get_shader_parameter(&"foam_offset"), _visuals.coast_width * _visuals.hex_size, 0.0001, "the foam begins where the beach ends")
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_COAST, false)
	assert_null(_visuals.coast_mesh(false, false))
	_visuals.prepare_map(map, layout)
	key = _visuals.tile_key(_climate(&"deep_ocean"), _flat(), Vector2i(3, 0))
	water = _visuals.tile_mesh(key).surface_get_material(0)
	assert_eq(water.get_shader_parameter(&"foam_offset"), 0.0, "without a beach the foam lies at the edge")
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(map, _visuals)
	for variant: int in 4:
		assert_null(view.layer(WorldMapView.coast_layer_name(variant)))


# --- The edge of the map ---


func _open_sea_materials(map: HexMap) -> Mesh:
	var layout: HexLayout = HexLayout.new()
	layout.heights = _visuals.tile_heights(map)
	_visuals.prepare_map(map, layout)
	return _visuals.open_sea_mesh(layout.hex_width() * map.radius, &"deep_ocean")


func test_the_sea_beyond_the_map_fades_into_the_haze() -> void:
	var map: HexMap = _island()
	var sea: Mesh = _open_sea_materials(map)
	assert_eq(sea.get_surface_count(), 1, "one endless surface, no wall")
	var water: ShaderMaterial = sea.surface_get_material(0)
	assert_true(water.get_shader_parameter(&"use_fade"))
	var world_radius: float = HexLayout.new().hex_width() * (map.radius + 1)
	assert_gt(water.get_shader_parameter(&"fade_begin"), world_radius, "nothing on the map itself fades")
	assert_gt(water.get_shader_parameter(&"fade_end"), water.get_shader_parameter(&"fade_begin"))
	assert_gt(maxf(sea.get_aabb().size.x, sea.get_aabb().size.z), world_radius * 20.0, "the sea reaches beyond every view")
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_EDGE, false)
	water = _open_sea_materials(map).surface_get_material(0)
	assert_false(water.get_shader_parameter(&"use_fade"), "the fading has its own switch")


func test_with_the_waterfall_the_sea_ends_a_little_beyond_the_map_and_falls() -> void:
	assert_false(_visuals.is_effect_on(KenneyTerrainVisualSet.EFFECT_WATERFALL), "off unless asked for")
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WATERFALL, true)
	var map: HexMap = _island()
	var inner: float = HexLayout.new().hex_width() * map.radius
	var sea: Mesh = _open_sea_materials(map)
	assert_eq(sea.get_surface_count(), 2, "the rim of the sea and the wall of falling water")
	var rim: float = inner + _visuals.waterfall_rim * _visuals.hex_size
	assert_almost_eq(maxf(sea.get_aabb().size.x, sea.get_aabb().size.z), rim * 2.0, 0.01, "the sea ends at the rim, corner to corner")
	assert_almost_eq(sea.get_aabb().position.y, -_visuals.waterfall_depth, 0.001, "the fall hangs down from it")
	var water: ShaderMaterial = sea.surface_get_material(0)
	assert_false(water.get_shader_parameter(&"use_fade"), "a sea that falls has no distance to fade into")
	var fall: ShaderMaterial = sea.surface_get_material(1) as ShaderMaterial
	assert_not_null(fall)
	assert_eq(fall.shader, _visuals.waterfall_shader)
	# The wall faces away from the middle, so it is seen from outside and not from the map.
	var arrays: Array = sea.surface_get_arrays(1)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for triangle: int in vertices.size() / 3:
		var a: Vector3 = vertices[triangle * 3]
		var b: Vector3 = vertices[triangle * 3 + 1]
		var c: Vector3 = vertices[triangle * 3 + 2]
		# Godot's front faces are wound clockwise: their normal is (c - a) x (b - a).
		var facing: Vector3 = (c - a).cross(b - a)
		var outwards: Vector3 = Vector3(a.x + b.x + c.x, 0.0, a.z + b.z + c.z)
		assert_gt(facing.dot(outwards), 0.0, "triangle %d faces outwards" % triangle)
	for i: int in vertices.size():
		assert_almost_eq(uvs[i].y, 0.0 if is_zero_approx(vertices[i].y) else 1.0, 0.001, "UV.y runs from the rim down")
