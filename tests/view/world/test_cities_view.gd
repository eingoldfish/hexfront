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


# --- Unrest (ADR 0027, H) ---


func test_an_own_city_in_unrest_carries_a_warning_sign() -> void:
	_state.stockpile_of(ME).add({&"food": 5} as Dictionary[StringName, int])
	_view.sync(_state, ME)
	assert_false(_view.shows_unrest(_mine.id), "a capital with food needs no troops")
	_mine.morale = 40
	_view.sync(_state, ME)
	assert_true(_view.shows_unrest(_mine.id))
	_state.add_army(ME, _mine.hex, [&"infantry", &"infantry"] as Array[StringName])
	_view.sync(_state, ME)
	assert_false(_view.shows_unrest(_mine.id), "two troops are enough at 40")


func test_other_players_unrest_stays_hidden() -> void:
	_theirs.morale = 10
	_view.sync(_state, ME)
	assert_false(_view.shows_unrest(_theirs.id))
