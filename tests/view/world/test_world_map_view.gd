extends GutTest

var _map: HexMap
var _visuals: TerrainVisualSet
var _view: WorldMapView


func before_all() -> void:
	# Dry land: a small map with plenty of land, rivers and coast to draw.
	var settings: MapGenSettings = MapGenSettings.load_default()
	_map = MapGenerator.generate(GameRng.new(42), 8, TerrainCatalog.load_default(), settings, settings.map_type(&"dry_land"))
	_visuals = load("res://assets/visual_sets/terrain_procedural.tres")


func before_each() -> void:
	_view = WorldMapView.new()
	add_child_autofree(_view)
	_view.show_map(_map, _visuals)


func _count(filter: Callable) -> int:
	return _map.all_hexes().filter(filter).size()


func _instances(layer_name: StringName) -> int:
	var layer: MultiMeshInstance3D = _view.layer(layer_name)
	return 0 if layer == null else layer.multimesh.instance_count


func test_one_tile_instance_per_hex() -> void:
	assert_eq(_instances(WorldMapView.LAYER_TILES), _map.tile_count())
	assert_eq(_view.layer_data(WorldMapView.LAYER_TILES).transforms.size(), _map.tile_count())


func test_tile_colours_and_positions_follow_the_map() -> void:
	var data: WorldMapView.LayerData = _view.layer_data(WorldMapView.LAYER_TILES)
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		var climate: TerrainClimate = _map.get_climate(hex)
		var zone: TerrainZone = _map.get_zone(hex)
		assert_eq(data.colors[i], _visuals.tile_color(climate.id, zone.id if zone != null else &""))
		assert_eq(data.transforms[i].origin, _view.layout.to_world(hex) + Vector3(0, _visuals.tile_offset(climate), 0))


func test_relief_layers_match_the_map() -> void:
	for relief_id: StringName in [&"hills", &"mountains", &"high_mountains"]:
		var expected: int = _count(func(h: Vector2i) -> bool:
			return _map.get_relief(h).id == relief_id and not _map.get_climate(h).is_water)
		assert_eq(_instances(relief_id), expected, String(relief_id))
	assert_null(_view.layer(&"flat"), "flat land has no decoration layer")


func test_forest_layer_matches_the_map() -> void:
	assert_eq(_instances(WorldMapView.LAYER_FOREST), _count(func(h: Vector2i) -> bool: return _map.has_forest(h)))


func test_one_river_segment_per_river_edge() -> void:
	var edges: int = 0
	for hex: Vector2i in _map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if _map.contains(other) and _map.has_river(hex, other):
				edges += 1
	assert_gt(edges, 0, "test map should have rivers")
	assert_eq(_instances(WorldMapView.LAYER_RIVERS), edges)


func test_river_segments_lie_on_the_shared_edge() -> void:
	var data: WorldMapView.LayerData = _view.layer_data(WorldMapView.LAYER_RIVERS)
	for t: Transform3D in data.transforms:
		# An edge midpoint is half a hex width from both tile centres, so it lies between hexes.
		var nearest: Vector3 = _view.layout.to_world(_view.layout.from_world(t.origin))
		assert_almost_eq(t.origin.distance_to(nearest), _view.layout.hex_width() * 0.5, 0.001)
		assert_gt(t.basis.determinant(), 0.0, "mirrored segment would be culled")


func test_rebuilding_replaces_the_layers() -> void:
	_view.show_map(_map, _visuals)
	await wait_frames(1)
	assert_eq(_view.get_children().filter(func(n: Node) -> bool: return n.name == "Tiles").size(), 1)


func test_view_does_not_change_the_map() -> void:
	var before: Dictionary = _map.to_dict()
	_view.show_map(_map, _visuals)
	assert_eq(_map.to_dict(), before)


func test_road_layers_follow_the_map() -> void:
	var map: HexMap = HexMap.create(4, TerrainCatalog.load_default())
	for hex: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 2)]:
		map.set_road(hex, true)
	_view.show_map(map, _visuals)
	assert_eq(_instances(WorldMapView.LAYER_ROAD_HUBS), 4, "a hub on every road tile")
	assert_eq(_instances(WorldMapView.LAYER_ROADS), 2, "pieces only between neighbouring road tiles")
	map.set_road(Vector2i(0, 1), true)
	_view.refresh_roads(map, _visuals)
	assert_eq(_instances(WorldMapView.LAYER_ROAD_HUBS), 5)
	assert_eq(_instances(WorldMapView.LAYER_ROADS), 5, "(0,1) links to (0,0), (1,0) and (0,2)")
	for t: Transform3D in _view.layer_data(WorldMapView.LAYER_ROADS).transforms:
		assert_gt(t.basis.determinant(), 0.0, "mirrored road piece would be culled")


# --- The open sea around the map (Philipp, 2026-11-19) ---


func test_the_sea_goes_on_beyond_the_map_without_an_edge() -> void:
	var sea: MeshInstance3D = _view.get_node(String(WorldMapView.LAYER_OPEN_SEA))
	assert_not_null(sea)
	var edge_climate: TerrainClimate = _map.get_climate(Vector2i(_map.radius, 0))
	assert_true(edge_climate.is_water, "test setup: the map ends in water")
	# It starts under the outermost tiles and reaches far beyond every view.
	var box: AABB = sea.mesh.get_aabb()
	assert_gt(box.size.x, _view.world_radius(_map) * 20.0)
	var water_top: float = _visuals.tile_offset(edge_climate)
	assert_lt(sea.position.y, water_top, "under the tops of the water tiles, so they hide its inner rim")
	assert_gt(sea.position.y, water_top - 0.05, "but so little that their sides do not show")
	assert_gt(sea.position.y, WorldMapView.BASE_DROP, "above the dark plate under the map")


func test_the_open_sea_wears_the_colour_of_deep_water_out_of_sight() -> void:
	var visuals: ProceduralTerrainVisualSet = _visuals
	var edge_climate: TerrainClimate = _map.get_climate(Vector2i(_map.radius, 0))
	var mesh: ArrayMesh = visuals.open_sea_mesh(10.0, edge_climate.id)
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var expected: Color = visuals.tile_color(edge_climate.id) * Color(1.0 - visuals.dimming, 1.0 - visuals.dimming, 1.0 - visuals.dimming, 1.0)
	assert_gt(colors.size(), 0)
	# Regression: wound the wrong way round, the sea faced down and was not drawn at all.
	var prism_top: Vector3 = (LowPolyMeshes.hex_prism(1.0, 0.2, Color.WHITE).surface_get_arrays(0)[Mesh.ARRAY_NORMAL] as PackedVector3Array)[0]
	assert_gt(prism_top.y, 0.9, "test setup: the first face of a prism is its top")
	for normal: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL] as PackedVector3Array:
		assert_almost_eq(normal.y, prism_top.y, 0.01, "the sea faces the same way as the top of a tile")
	# Mesh colours are stored in 8 bits per channel, hence the tolerance.
	for color: Color in colors:
		assert_almost_eq(color.r, expected.r, 0.01)
		assert_almost_eq(color.g, expected.g, 0.01)
		assert_almost_eq(color.b, expected.b, 0.01)

