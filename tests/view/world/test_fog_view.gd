extends GutTest
## What the player sees of the fog: clouds, dimming and hidden foreign armies.

const RADIUS: int = 7
const ME: int = 1
const OTHER: int = 2

var _state: GameState
var _layout: HexLayout = HexLayout.new()
var _terrain_visuals: TerrainVisualSet
var _army_visuals: ArmyVisualSet
var _mine: Army
var _theirs: Army


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	_state.map.set_forest(Vector2i(1, 0), true)
	_mine = _state.add_army(ME, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	_theirs = _state.add_army(OTHER, Vector2i(5, 0), [&"infantry"] as Array[StringName])
	FogOfWar.reveal_visible(_state, ME)
	_terrain_visuals = load("res://assets/visual_sets/terrain_procedural.tres")
	_army_visuals = load("res://assets/visual_sets/armies_procedural.tres")


func test_clouds_cover_exactly_the_unexplored_tiles() -> void:
	var fog: FogView = FogView.new()
	add_child_autofree(fog)
	fog.setup(_layout, _terrain_visuals)
	fog.show_for(_state, ME)
	var clouded: Array[Vector2i] = fog.clouded()
	assert_eq(clouded.size(), _state.map.tile_count() - _state.explored[ME].explored_count())
	for hex: Vector2i in clouded:
		assert_false(FogOfWar.is_explored(_state, ME, hex))
	assert_eq(fog.multimesh.instance_count, clouded.size())


func test_clouds_are_above_the_highest_mountain() -> void:
	var high_mountain: Mesh = _terrain_visuals.relief_mesh(&"high_mountains")
	var top: float = high_mountain.get_aabb().end.y
	assert_gt(_terrain_visuals.cloud_height(), top, "peaks must not poke through the clouds")


func test_explored_tiles_out_of_sight_are_dimmed() -> void:
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(_state, ME)
	view.apply_visibility(visible, 0.5)
	var tiles: WorldMapView.LayerData = view.layer_data(WorldMapView.LAYER_TILES)
	for i: int in tiles.hexes.size():
		var expected: Color = tiles.base_colors[i] if visible.has(tiles.hexes[i]) else tiles.base_colors[i] * Color(0.5, 0.5, 0.5, 1)
		assert_eq(tiles.colors[i], expected, str(tiles.hexes[i]))
	var forest: WorldMapView.LayerData = view.layer_data(WorldMapView.LAYER_FOREST)
	assert_eq(forest.colors[0], forest.base_colors[0], "forest in sight keeps its colour")
	view.apply_visibility({} as Dictionary[Vector2i, bool], 0.5)
	assert_ne(forest.colors[0], forest.base_colors[0], "decorations dim with their tile")


func test_foreign_armies_only_show_in_sight() -> void:
	var armies: ArmiesView = ArmiesView.new()
	add_child_autofree(armies)
	armies.setup(_layout, _army_visuals)
	armies.sync(_state, false)
	armies.apply_visibility(_state, ME, FogOfWar.visible_hexes(_state, ME))
	assert_true(armies.figure(_mine.id).visible)
	assert_false(armies.figure(_theirs.id).visible, "enemy outside sight is hidden")
	_theirs.hex = Vector2i(1, 1)
	armies.sync(_state, false)
	armies.apply_visibility(_state, ME, FogOfWar.visible_hexes(_state, ME))
	assert_true(armies.figure(_theirs.id).visible, "enemy in sight is shown")
