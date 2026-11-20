extends GutTest
## Variation on the tiles of the world map: a slight tint per tile, forests turned and sized
## differently, and small decoration. All of it fixed per tile and for looks only.

const VISUAL_SET_PATH: String = "res://assets/visual_sets/terrain_kenney.tres"
const SEED: int = 20261120
const RADIUS: int = 12

var _visuals: KenneyTerrainVisualSet
var _map: HexMap
var _layout: HexLayout


func before_each() -> void:
	_visuals = (load(VISUAL_SET_PATH) as KenneyTerrainVisualSet).duplicate()
	_map = GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state.map
	_layout = HexLayout.new()
	_layout.heights = _visuals.tile_heights(_map)


func test_the_numbers_of_a_tile_are_fixed_and_spread_out() -> void:
	var low: int = 0
	for q: int in range(-20, 20):
		for r: int in range(-20, 20):
			var value: float = TileNoise.value(Vector2i(q, r), 3)
			assert_eq(value, TileNoise.value(Vector2i(q, r), 3), "the same tile, the same number")
			assert_between(value, 0.0, 0.99999)
			if value < 0.5:
				low += 1
	assert_between(low, 650, 950, "about half of 1600 tiles lie in the lower half")
	assert_ne(TileNoise.value(Vector2i(3, 4), 1), TileNoise.value(Vector2i(3, 4), 2), "another salt, another number")
	assert_between(TileNoise.between(Vector2i(1, 1), 5, 0.9, 1.1), 0.9, 1.1)


func test_every_tile_of_land_is_tinted_a_little_and_water_not_at_all() -> void:
	var tints: Dictionary[Color, bool] = {}
	for hex: Vector2i in _map.all_hexes():
		var climate: TerrainClimate = _map.get_climate(hex)
		var tint: Color = _visuals.tile_tint(climate, hex)
		assert_eq(tint, _visuals.tile_tint(climate, hex), "fixed per tile")
		if climate.is_water:
			assert_eq(tint, Color.WHITE, "the sea stays one colour")
			continue
		tints[tint] = true
		for channel: float in [tint.r, tint.g, tint.b]:
			assert_between(channel, 1.0 - _visuals.brightness_variation - _visuals.warmth_variation - 0.001, 1.0, "a slight tint, never brighter than the texture")
	assert_gt(tints.size(), 50, "tiles differ from each other")


func test_forests_are_turned_and_sized_differently() -> void:
	var sizes: Dictionary[int, bool] = {}
	for q: int in 12:
		var basis: Basis = _visuals.forest_variation(Vector2i(q, 3))
		var size: float = basis.get_scale().x
		assert_between(size, _visuals.forest_size_min - 0.001, _visuals.forest_size_max + 0.001)
		assert_almost_eq(basis.y.normalized(), Vector3.UP, Vector3.ONE * 0.0001, "trees stay upright")
		sizes[roundi(size * 1000.0)] = true
	assert_gt(sizes.size(), 6)


func test_decoration_lies_on_flat_land_of_its_climates() -> void:
	var layers: Array[TerrainVisualSet.DecorLayer] = _visuals.decor_layers(_map, _layout)
	assert_gt(layers.size(), 4, "several kinds of decoration on a generated map")
	var names: Dictionary[StringName, DecorRule] = {}
	for rule: DecorRule in _visuals.decor_rules:
		names[StringName(rule.model.resource_path.get_file().get_basename())] = rule
	var total: int = 0
	for layer: TerrainVisualSet.DecorLayer in layers:
		var rule: DecorRule = names[layer.name]
		assert_eq(layer.transforms.size(), layer.hexes.size())
		total += layer.transforms.size()
		for i: int in layer.hexes.size():
			var hex: Vector2i = layer.hexes[i]
			assert_true(rule.climates.has(_map.get_climate(hex).id), "%s on %s" % [layer.name, _map.get_climate(hex).id])
			assert_eq(_map.get_relief(hex).elevation_level, 0, "%s on a relief tile" % layer.name)
			assert_true(rule.in_forest or not _map.has_forest(hex), "%s in a forest" % layer.name)
			var piece: Transform3D = layer.transforms[i]
			var centre: Vector3 = _layout.to_world(hex)
			assert_almost_eq(piece.origin.y, centre.y, 0.0001, "on the height of its tile")
			var from_centre: float = Vector2(piece.origin.x - centre.x, piece.origin.z - centre.z).length()
			assert_between(from_centre, _visuals.decor_ring_min * _visuals.hex_size - 0.001, _visuals.decor_ring_max * _visuals.hex_size + 0.001, "clear of the centre, inside the tile")
			assert_lte(piece.basis.get_scale().x, rule.scale_max + 0.001)
			assert_gt(piece.basis.get_scale().x, 0.2)
			# Low enough to vanish under the clouds of unexplored tiles.
			assert_lt(layer.mesh.get_aabb().end.y * piece.basis.get_scale().y, _visuals.cloud_height())
	assert_gt(total, 100)
	# The same map, the same decoration.
	var again: Array[TerrainVisualSet.DecorLayer] = _visuals.decor_layers(_map, _layout)
	assert_eq(again.size(), layers.size())
	for i: int in layers.size():
		assert_eq(again[i].transforms, layers[i].transforms)


func test_decoration_wears_the_colours_of_the_map_not_the_kits_pastels() -> void:
	var stone: DecorRule = null
	for rule: DecorRule in _visuals.decor_rules:
		if rule.model.resource_path.ends_with("stone_smallA.glb"):
			stone = rule
	assert_not_null(stone)
	var mesh: Mesh = _visuals.decor_layers(_map, _layout)[0].mesh
	assert_same(mesh.surface_get_material(0), _visuals.material(), "all decoration shares the set's plain material")
	var layers: Array[TerrainVisualSet.DecorLayer] = _visuals.decor_layers(_map, _layout)
	for layer: TerrainVisualSet.DecorLayer in layers:
		if layer.name == &"stone_smallA":
			var colors: PackedColorArray = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			assert_gt(colors.size(), 0)
			assert_almost_eq(colors[0].r, _visuals.decor_colors[&"stone"].r, 0.01)
			assert_almost_eq(colors[0].b, _visuals.decor_colors[&"stone"].b, 0.01)


func test_both_effects_can_be_switched_off() -> void:
	assert_true(_visuals.effect_keys().has(KenneyTerrainVisualSet.EFFECT_VARIATION))
	assert_true(_visuals.effect_keys().has(KenneyTerrainVisualSet.EFFECT_DECOR))
	assert_true(_visuals.is_effect_on(KenneyTerrainVisualSet.EFFECT_DECOR))
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_DECOR, false)
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_VARIATION, false)
	assert_eq(_visuals.decor_layers(_map, _layout).size(), 0)
	for hex: Vector2i in _map.all_hexes():
		assert_eq(_visuals.tile_tint(_map.get_climate(hex), hex), Color.WHITE)
	assert_eq(_visuals.forest_variation(Vector2i(2, 2)), Basis.IDENTITY)
	_visuals.reset_effects()
	assert_true(_visuals.is_effect_on(KenneyTerrainVisualSet.EFFECT_DECOR), "back to how the set was saved")
	assert_gt(_visuals.decor_layers(_map, _layout).size(), 0)


func test_the_map_view_draws_tint_and_decoration() -> void:
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_map, _visuals)
	var decor_layers: int = 0
	for child: Node in view.get_children():
		if String(child.name).begins_with(String(WorldMapView.LAYER_DECOR)):
			decor_layers += 1
			assert_gt(view.layer_data(child.name).hexes.size(), 0)
	assert_gt(decor_layers, 4)
	var tinted: int = 0
	for child: Node in view.get_children():
		if String(child.name).begins_with(String(WorldMapView.LAYER_TILES)):
			for color: Color in view.layer_data(child.name).base_colors:
				if color != Color.WHITE:
					tinted += 1
	assert_gt(tinted, 100, "land tiles carry their tint as instance colour")
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_DECOR, false)
	view.show_map(_map, _visuals)
	for child: Node in view.get_children():
		assert_false(String(child.name).begins_with(String(WorldMapView.LAYER_DECOR)), "no decoration layers when switched off")
