extends GutTest
## What the player sees of cities: models on explored tiles and borders around territories.

const RADIUS: int = 7
const ME: int = 1
const OTHER: int = 2

var _state: GameState
var _layout: HexLayout = HexLayout.new()
var _visuals: CityVisualSet
var _view: CitiesView
var _mine: City
var _theirs: City


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	_mine = _state.add_city(Vector2i.ZERO, ME, true)
	_theirs = _state.add_city(Vector2i(5, 0), OTHER, true)
	FogOfWar.reveal_visible(_state, ME)
	_visuals = load("res://assets/visual_sets/cities_procedural.tres")
	_view = CitiesView.new()
	add_child_autofree(_view)
	_view.setup(_layout, _visuals)


func test_every_city_gets_a_model_on_its_tile() -> void:
	_view.sync(_state, ME)
	assert_eq(_view.model(_mine.id).position, _layout.to_world(_mine.hex))
	assert_eq(_view.model(_theirs.id).position, _layout.to_world(_theirs.hex))
	assert_not_null(_view.model(_mine.id).mesh)


func test_cities_on_unexplored_tiles_are_hidden() -> void:
	_view.sync(_state, ME)
	assert_true(_view.model(_mine.id).visible)
	assert_false(_view.model(_theirs.id).visible)
	FogOfWar.reveal_around(_state, ME, _theirs.hex, 0)
	_view.sync(_state, ME)
	assert_true(_view.model(_theirs.id).visible)


func test_the_debug_view_shows_every_city() -> void:
	_view.sync(_state, ME, true)
	assert_true(_view.model(_theirs.id).visible)


func test_a_city_wears_its_owners_colour() -> void:
	var neutral: City = _state.add_city(Vector2i(-4, 0), City.NO_OWNER, false)
	_view.sync(_state, ME)
	assert_same(_view.model(_mine.id).mesh, _visuals.city_mesh(true, 0))
	assert_same(_view.model(_theirs.id).mesh, _visuals.city_mesh(true, 1))
	assert_same(_view.model(neutral.id).mesh, _visuals.city_mesh(false, CityVisualSet.NEUTRAL))
	assert_ne(_visuals.city_mesh(true, 0), _visuals.city_mesh(true, 1))
	assert_not_null(_view.model(_mine.id).material_override)
	_theirs.owner_id = ME
	_view.sync(_state, ME)
	assert_same(_view.model(_theirs.id).mesh, _visuals.city_mesh(true, 0))


func test_capital_and_town_look_different() -> void:
	assert_ne(_visuals.city_mesh(true, 0), _visuals.city_mesh(false, 0))
	assert_same(_visuals.city_mesh(true, 0), _visuals.city_mesh(true, 0), "meshes are built once")


func test_the_border_runs_around_the_territory() -> void:
	_view.sync(_state, ME)
	# A lone city of radius 1: six outer tiles with three outward edges each.
	assert_eq(_view.border_edges().size(), 18)
	for edge: Vector3i in _view.border_edges():
		var hex: Vector2i = Vector2i(edge.x, edge.y)
		assert_eq(HexMath.distance(hex, _mine.hex), 1)
		assert_eq(HexMath.distance(HexMath.neighbor(hex, edge.z), _mine.hex), 2)
	assert_eq((_view.get_node("Borders") as MultiMeshInstance3D).multimesh.instance_count, 18)


func test_the_border_is_a_low_wall_of_upright_bright_and_dark_stripes() -> void:
	var set: ProceduralCityVisualSet = _visuals
	var arrays: Array = _visuals.border_mesh().surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
	# Brightness of every dash, from one end of the edge to the other; a triangle belongs
	# to the dash its middle lies in.
	var by_dash: Dictionary[int, float] = {}
	for triangle: int in indices.size() / 3:
		var middle: float = 0.0
		for corner: int in 3:
			middle += vertices[indices[triangle * 3 + corner]].x / 3.0
		var dash: int = floori((middle / set.hex_size + 0.5) * set.border_dashes)
		for corner: int in 3:
			var shade: float = colors[indices[triangle * 3 + corner]].r
			assert_almost_eq(shade, by_dash.get(dash, shade), 0.01, "dash %d has one colour" % dash)
			by_dash[dash] = shade
	assert_eq(by_dash.size(), set.border_dashes)
	assert_eq(set.border_dashes % 2, 0, "even, so the pattern goes on around a corner")
	for dash: int in set.border_dashes:
		# Vertex colours are stored in 8 bits.
		assert_almost_eq(by_dash[dash], 1.0 if dash % 2 == 0 else set.border_dark_share, 0.01, "dash %d" % dash)
	var bounds: AABB = _visuals.border_mesh().get_aabb()
	assert_almost_eq(bounds.size.x, set.hex_size, 0.001, "as long as a tile edge")
	assert_almost_eq(bounds.position.y, 0.0, 0.001, "it stands on the tile")
	assert_almost_eq(bounds.size.y, set.border_height * set.hex_size, 0.001, "upright stripes")
	assert_gt(bounds.size.y, bounds.size.z, "taller than thick: stripes standing up, not lying down")
	assert_lte(bounds.size.z * 0.5, _visuals.border_inset() + 0.001, "all of it on its own tile")
	# Every stripe is as wide as high or narrower, so it reads as an upright bar.
	assert_lte(set.hex_size / set.border_dashes, bounds.size.y * 1.3)


func test_every_piece_of_border_stands_on_its_own_tile() -> void:
	# Tiles at different heights, as the world map draws them.
	var heights: Dictionary[Vector2i, float] = {}
	for hex: Vector2i in _state.map.all_hexes():
		heights[hex] = 0.06 * posmod(hex.x - hex.y, 3) + (0.3 if hex.x > 0 else 0.0)
	_layout.heights = heights
	_view.sync(_state, ME)
	var edges: Array[Vector3i] = _view.border_edges()
	var transforms: Array[Transform3D] = _view.border_transforms()
	assert_eq(transforms.size(), edges.size())
	for i: int in edges.size():
		var hex: Vector2i = Vector2i(edges[i].x, edges[i].y)
		var other: Vector2i = HexMath.neighbor(hex, edges[i].z)
		var centre: Vector3 = _layout.to_world(hex)
		assert_almost_eq(transforms[i].origin.y, centre.y, 0.0001, "piece of %s lies on its tile's height" % hex)
		assert_almost_eq(transforms[i].basis.y, Vector3.UP, Vector3.ONE * 0.0001, "flat, not tilted towards %s" % other)
		assert_almost_eq(transforms[i].basis.x.y, 0.0, 0.0001)
		# Inside its own tile: nearer to its own centre than to the neighbour's.
		var flat: Vector3 = Vector3(transforms[i].origin.x, 0, transforms[i].origin.z)
		var own: Vector3 = Vector3(centre.x, 0, centre.z)
		var their: Vector3 = _layout.to_world(other)
		assert_lt(flat.distance_to(own), flat.distance_to(Vector3(their.x, 0, their.z)))
	_layout.heights = {}


## Both ends of every piece, on the ground.
func _piece_ends(piece: Transform3D) -> Array[Vector3]:
	var half: Vector3 = piece.basis.x * (_layout.size * 0.5)
	var middle: Vector3 = Vector3(piece.origin.x, 0, piece.origin.z)
	return [middle - Vector3(half.x, 0, half.z), middle + Vector3(half.x, 0, half.z)]


func test_the_pieces_of_a_border_join_into_one_unbroken_line() -> void:
	# A second city of mine right next to the first: the outline then has corners that
	# turn outward and corners that turn inward.
	_state.add_city(Vector2i(2, -1), ME, false)
	FogOfWar.reveal_all(_state, ME)
	_view.sync(_state, ME)
	var edges: Array[Vector3i] = _view.border_edges()
	var transforms: Array[Transform3D] = _view.border_transforms()
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(_state)
	var checked: int = 0
	for i: int in edges.size():
		var city_id: int = owners[Vector2i(edges[i].x, edges[i].y)]
		for end: Vector3 in _piece_ends(transforms[i]):
			var joined: int = 0
			for j: int in edges.size():
				if j == i or owners[Vector2i(edges[j].x, edges[j].y)] != city_id:
					continue
				for other_end: Vector3 in _piece_ends(transforms[j]):
					if end.distance_to(other_end) < 0.001:
						joined += 1
			assert_eq(joined, 1, "end of piece %s meets exactly one other piece of its border" % edges[i])
			checked += 1
	assert_gt(checked, 40)


func test_neutral_cities_have_no_border() -> void:
	var village: City = _state.add_city(Vector2i(-2, 0), City.NO_OWNER, false)
	FogOfWar.reveal_all(_state, ME)
	_view.sync(_state, ME)
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(_state)
	assert_true(owners.values().has(village.id), "the village has a territory")
	var mine: int = 0
	for edge: Vector3i in _view.border_edges():
		var owner_city: City = _state.find_city(owners[Vector2i(edge.x, edge.y)])
		assert_false(owner_city.is_neutral(), "no piece of border on the village's tiles (%s)" % edge)
		if owner_city.id == _mine.id:
			mine += 1
	assert_true(_view.model(village.id).visible, "the village itself is still drawn")
	# My own border is complete, also where it runs along the village's territory.
	var my_outer_edges: int = 0
	for hex: Vector2i in owners:
		if owners[hex] != _mine.id:
			continue
		for direction: int in HexMath.DIRECTION_COUNT:
			if owners.get(HexMath.neighbor(hex, direction), -1) != _mine.id:
				my_outer_edges += 1
	assert_eq(mine, my_outer_edges)
	# Once somebody takes the village, its border appears.
	village.owner_id = OTHER
	_view.sync(_state, ME)
	var taken: int = 0
	for edge: Vector3i in _view.border_edges():
		if owners[Vector2i(edge.x, edge.y)] == village.id:
			taken += 1
	assert_gt(taken, 0)


func test_borders_of_unexplored_territory_are_not_drawn() -> void:
	_view.sync(_state, ME)
	var before: int = _view.border_edges().size()
	FogOfWar.reveal_all(_state, ME)
	_view.sync(_state, ME)
	assert_eq(_view.border_edges().size(), before * 2)


func test_neighbouring_cities_each_draw_their_side() -> void:
	var near: City = _state.add_city(Vector2i(2, 0), OTHER, false)
	FogOfWar.reveal_all(_state, ME)
	_view.sync(_state, ME)
	var edges: Array[Vector3i] = _view.border_edges()
	var east: int = HexMath.direction_to(Vector2i(1, 0), Vector2i(2, 0))
	assert_has(edges, Vector3i(1, 0, east), "my side of the shared edge")
	assert_has(edges, Vector3i(2, 0, HexMath.opposite_direction(east)), "their side")
	assert_eq(Territory.city_by_hex(_state)[near.hex], near.id)


func test_borders_are_rebuilt_only_when_something_changed() -> void:
	_view.sync(_state, ME)
	_view.sync(_state, ME)
	assert_eq(_view.border_rebuild_count, 1)
	_mine.level = 3
	_view.sync(_state, ME)
	assert_eq(_view.border_rebuild_count, 2)
	_theirs.owner_id = ME
	_view.sync(_state, ME)
	assert_eq(_view.border_rebuild_count, 3)
