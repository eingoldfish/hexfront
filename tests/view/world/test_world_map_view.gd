extends GutTest

var _map: HexMap
var _visuals: TerrainVisualSet
var _view: WorldMapView


func before_all() -> void:
	_map = MapGenerator.generate(GameRng.new(42), 8, TerrainCatalog.load_default(), MapGenSettings.load_default())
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
		assert_eq(data.colors[i], _visuals.tile_color(climate.id))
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
