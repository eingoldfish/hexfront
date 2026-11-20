extends GutTest
## The ground tiles from the Kenney Hexagon Kit: every terrain of the game has a tile, and the
## tiles fit the hex grid of the map.

const VISUAL_SET_PATH: String = "res://assets/visual_sets/terrain_kenney.tres"
const SEED: int = 20261120
const RADIUS: int = 10

var _visuals: KenneyTerrainVisualSet
var _catalog: TerrainCatalog


func before_each() -> void:
	# A fresh copy, so the meshes one test built are not handed to the next.
	_visuals = (load(VISUAL_SET_PATH) as KenneyTerrainVisualSet).duplicate()
	# These tests look at the tiles as the kit's textured models. The sea as one moving
	# surface has tests of its own (test_water_surface.gd).
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WATER, false)
	# Likewise the forests as plain textured trees; the wind has tests of its own.
	_visuals.set_effect(KenneyTerrainVisualSet.EFFECT_WIND, false)
	_catalog = TerrainCatalog.load_default()


func _relief(relief_id: StringName) -> TerrainRelief:
	return _catalog.reliefs[_catalog.relief_index(relief_id)]


func _climate(climate_id: StringName) -> TerrainClimate:
	return _catalog.climates[_catalog.climate_index(climate_id)]


func _key(climate: TerrainClimate, relief: TerrainRelief) -> StringName:
	return _visuals.tile_key(climate, relief, Vector2i(3, -2))


func test_every_terrain_of_the_game_has_a_textured_tile() -> void:
	for climate: TerrainClimate in _catalog.climates:
		for relief: TerrainRelief in _catalog.reliefs:
			var mesh: Mesh = _visuals.tile_mesh(_key(climate, relief))
			assert_not_null(mesh, "no tile for %s / %s" % [climate.id, relief.id])
			var material: StandardMaterial3D = mesh.surface_get_material(0) as StandardMaterial3D
			assert_not_null(material, "tile %s / %s has no material" % [climate.id, relief.id])
			assert_not_null(material.albedo_texture, "tile %s / %s has no palette texture" % [climate.id, relief.id])
			assert_true(material.vertex_color_use_as_albedo, "fog dims tiles through instance colours")


func test_tiles_fit_the_hex_grid_with_their_ground_at_zero() -> void:
	var layout: HexLayout = HexLayout.new(_visuals.hex_size)
	var flat: TerrainRelief = _relief(&"flat")
	for climate: TerrainClimate in _catalog.climates:
		var bounds: AABB = _visuals.tile_mesh(_key(climate, flat)).get_aabb()
		assert_almost_eq(bounds.size.x, layout.hex_width() * _visuals.tile_scale, 0.01, "width of %s" % climate.id)
		assert_almost_eq(bounds.size.z, 2.0 * _visuals.hex_size * _visuals.tile_scale, 0.01, "length of %s" % climate.id)
		assert_lt(bounds.end.y, 0.15, "flat %s tile: nothing but small decoration above the ground" % climate.id)
		assert_gt(bounds.end.y, -0.001, "flat %s tile reaches the ground level" % climate.id)
		assert_lt(bounds.position.y, -0.1, "%s tile has a body below the ground" % climate.id)


func test_without_gaps_tiles_fill_their_hex() -> void:
	var grassland: TerrainClimate = _climate(&"grassland")
	var with_gap: Mesh = _visuals.tile_mesh(_key(grassland, _relief(&"flat")))
	_visuals.set_tile_gaps(false)
	var filled: Mesh = _visuals.tile_mesh(_key(grassland, _relief(&"flat")))
	assert_ne(filled, with_gap, "the tile is built again")
	assert_almost_eq(filled.get_aabb().size.x, HexLayout.new(_visuals.hex_size).hex_width(), 0.001)
	assert_almost_eq(filled.get_aabb().size.y, with_gap.get_aabb().size.y, 0.001, "only the width changes")


func test_reliefs_stand_up_on_land_and_never_on_water() -> void:
	var grassland: TerrainClimate = _climate(&"grassland")
	var ocean: TerrainClimate = _climate(&"deep_ocean")
	var flat_key: StringName = _key(grassland, _relief(&"flat"))
	assert_false(_visuals.tile_is_tall(flat_key))
	var last_top: float = 0.0
	for relief_id: StringName in [&"hills", &"mountains", &"high_mountains"]:
		var relief: TerrainRelief = _relief(relief_id)
		var key: StringName = _key(grassland, relief)
		assert_true(_visuals.tile_is_tall(key), "%s is modelled into its tile" % relief_id)
		var top: float = _visuals.tile_mesh(key).get_aabb().end.y
		assert_gt(top, last_top, "%s is higher than the relief below it" % relief_id)
		last_top = top
		assert_null(_visuals.relief_mesh(relief_id), "nothing is set on top of the tile")
		assert_eq(_key(ocean, relief), _key(ocean, _relief(&"flat")), "water stays flat")


func test_climates_differ_by_their_palette_texture() -> void:
	var textures: Dictionary[Texture2D, StringName] = {}
	for climate: TerrainClimate in _catalog.climates:
		assert_eq(_visuals.tile_color(climate.id), Color.WHITE, "the texture carries the colour")
		var texture: Texture2D = _texture_of(climate)
		assert_false(textures.has(texture), "%s shares its texture with %s" % [climate.id, textures.get(texture)])
		textures[texture] = climate.id


## Snow wears the kit's white palette, ground and trees alike. The taiga wears the kit's
## autumn palette (toned down) on the ground, but its trees stay green.
func test_the_cold_climates_wear_the_kits_own_palettes() -> void:
	var palettes: Dictionary[StringName, String] = {&"ice": "variation-a.png", &"tundra": "taiga.png"}
	for climate_id: StringName in palettes:
		var ground: Texture2D = _texture_of(_climate(climate_id))
		assert_string_ends_with(ground.resource_path, palettes[climate_id], "ground of %s" % climate_id)
	var snow_trees: StandardMaterial3D = _visuals.forest_mesh(_visuals.forest_key(&"ice")).surface_get_material(0)
	assert_string_ends_with(snow_trees.albedo_texture.resource_path, "forest_snow.png", "trees in the snow are white")
	assert_ne(_visuals.forest_mesh(&"ice"), _visuals.forest_mesh(), "another mesh, as the material differs")
	for climate_id: StringName in [&"tundra", &"grassland"]:
		assert_eq(_visuals.forest_key(climate_id), &"", "the usual green trees in %s" % climate_id)


## The trees modelled into the taiga's hill tile are green, not ochre like its ground.
func test_trees_on_the_hills_of_the_taiga_are_green() -> void:
	var hills: TerrainRelief = _relief(&"hills")
	var taiga: Dictionary[Vector2i, int] = _vertices_per_cell(_visuals.tile_mesh(_key(_climate(&"tundra"), hills)))
	var grassland: Dictionary[Vector2i, int] = _vertices_per_cell(_visuals.tile_mesh(_key(_climate(&"grassland"), hills)))
	var ground: Vector2i = _visuals.ground_cell
	var plants: Vector2i = _visuals.plant_cells[&"tundra"]
	assert_false(grassland.has(plants), "elsewhere the plants keep the cell of the ground")
	assert_gt(taiga.get(plants, 0), 0, "the taiga's plants moved to their own cell")
	assert_gt(taiga.get(ground, 0), 0, "its ground stayed")
	assert_eq(taiga.get(plants, 0) + taiga.get(ground, 0), grassland[ground], "nothing else changed colour")
	# The cell the plants moved to holds the green of the forests in the taiga's texture.
	var image: Image = _texture_of(_climate(&"tundra")).get_image()
	var cell: Vector2i = Vector2i(image.get_width() / _visuals.palette_columns, image.get_height() / _visuals.palette_rows)
	var green: Color = image.get_pixel(plants.x * cell.x + cell.x / 2, plants.y * cell.y + 2)
	assert_gt(green.g, green.r + 0.15, "green")
	assert_gt(green.g, green.b + 0.15, "green")
	# The flat taiga tile has no plants and is untouched.
	assert_false(_vertices_per_cell(_visuals.tile_mesh(_key(_climate(&"tundra"), _relief(&"flat")))).has(plants))


func _vertices_per_cell(mesh: Mesh) -> Dictionary[Vector2i, int]:
	var counts: Dictionary[Vector2i, int] = {}
	var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for uv: Vector2 in uvs:
		var cell: Vector2i = Vector2i(int(uv.x * _visuals.palette_columns), int(uv.y * _visuals.palette_rows))
		counts[cell] = counts.get(cell, 0) + 1
	return counts


## Forests are a mix of the two trees of the Mini Forest kit.
func test_a_forest_mixes_low_and_high_trees() -> void:
	assert_eq(_visuals.tree_models.size(), 2)
	var per_model: Dictionary[int, int] = {}
	var longest_run: int = 0
	var run: int = 0
	var last: int = -1
	for spot: int in _visuals.tree_spots.size():
		var model: int = _visuals.tree_model_at(spot)
		per_model[model] = per_model.get(model, 0) + 1
		run = run + 1 if model == last else 1
		longest_run = maxi(longest_run, run)
		last = model
	assert_eq(per_model.size(), 2, "both kinds of tree stand in a forest")
	for model: int in per_model:
		assert_gte(per_model[model], _visuals.tree_spots.size() / 4, "a real mix, not one odd tree")
	assert_lte(longest_run, 4)
	# The mesh holds all of them: as many vertices as its trees have together.
	var expected: int = 0
	for spot: int in _visuals.tree_spots.size():
		var scene: PackedScene = _visuals.tree_models[_visuals.tree_model_at(spot)]
		var root: Node = scene.instantiate()
		expected += ((root.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		root.free()
	var drawn: PackedVector3Array = _visuals.forest_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_eq(drawn.size(), expected)
	# The high tree is clearly higher than a tile is thick, but no tower.
	var top: float = _visuals.forest_mesh().get_aabb().end.y
	assert_between(top, 0.4 * _visuals.hex_size, 0.9 * _visuals.hex_size)


func _tree_vertices(spots: int) -> int:
	var total: int = 0
	for spot: int in spots:
		var root: Node = _visuals.tree_models[_visuals.tree_model_at(spot)].instantiate()
		total += ((root.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		root.free()
	return total


## The debug sliders: another number of trees, trees of another size.
func test_the_forest_can_be_drawn_with_more_or_fewer_and_bigger_or_smaller_trees() -> void:
	var own: Mesh = _visuals.forest_mesh()
	var own_count: int = _visuals.forest_tree_count()
	assert_eq(own_count, _visuals.tree_spots.size())
	var half_width: float = HexLayout.new(_visuals.hex_size).hex_width() * 0.5

	_visuals.set_forest_look(40, 100)
	var many: Mesh = _visuals.forest_mesh()
	assert_ne(many, own, "the forest is built again")
	assert_eq(_visuals.forest_spots().size(), 40)
	assert_eq((many.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), _tree_vertices(40))
	assert_almost_eq(many.get_aabb().end.y, own.get_aabb().end.y, 0.05, "the same size of tree")
	for spot: Vector2 in _visuals.forest_spots():
		assert_lt(spot.length() * _visuals.hex_size, half_width, "every tree stands on the tile")
	# No two trees on the same spot.
	var spots: PackedVector2Array = _visuals.forest_spots()
	for i: int in spots.size():
		for j: int in range(i + 1, spots.size()):
			assert_gt(spots[i].distance_to(spots[j]), 0.05)

	_visuals.set_forest_look(40, 50)
	var small: Mesh = _visuals.forest_mesh()
	assert_almost_eq(small.get_aabb().end.y, many.get_aabb().end.y * 0.5, 0.01, "half as high")
	assert_eq(_visuals.forest_mesh(&"ice").get_aabb().end.y, small.get_aabb().end.y, "forests in the snow follow")

	_visuals.set_forest_look(1, 100)
	assert_eq(_visuals.forest_spots().size(), 1)
	var lone_tree: float = _visuals.forest_mesh().get_aabb().end.y
	_visuals.set_forest_look(1, 200)
	assert_almost_eq(_visuals.forest_mesh().get_aabb().end.y, lone_tree * 2.0, 0.01, "twice as high")

	# The set's own count and size bring back its own, hand-placed forest.
	_visuals.set_forest_look(own_count, 100)
	assert_eq(_visuals.forest_spots(), _visuals.tree_spots)
	assert_eq(_visuals.forest_mesh().get_aabb(), own.get_aabb())


func test_forests_in_the_snow_get_a_layer_of_their_own() -> void:
	var map: HexMap = HexMap.create(3, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"grassland")
	var forests: Dictionary[Vector2i, StringName] = {Vector2i(0, 0): &"grassland", Vector2i(1, 0): &"ice", Vector2i(-1, 0): &"ice", Vector2i(0, 1): &"tundra"}
	for hex: Vector2i in forests:
		map.set_climate(hex, forests[hex])
		map.set_forest(hex, true)
	var view: WorldMapView = _map_view()
	view.show_map(map, _visuals)
	assert_eq(view.layer_data(WorldMapView.LAYER_FOREST).hexes.size(), 2, "grassland and taiga share the green trees")
	assert_eq(view.layer_data(WorldMapView.forest_layer_name(&"ice")).hexes.size(), 2)
	# Clearing the forests in the snow redraws that layer too.
	map.set_forest(Vector2i(1, 0), false)
	view.refresh_forest(map, _visuals)
	assert_eq(view.layer_data(WorldMapView.forest_layer_name(&"ice")).hexes.size(), 1)
	map.set_forest(Vector2i(-1, 0), false)
	view.refresh_forest(map, _visuals)
	assert_null(view.layer(WorldMapView.forest_layer_name(&"ice")), "no forest left there, no layer")
	assert_eq(view.layer_data(WorldMapView.LAYER_FOREST).hexes.size(), 2)


func test_the_desert_has_cactus_tiles_with_green_cacti() -> void:
	var desert: TerrainClimate = _climate(&"desert")
	var flat: TerrainRelief = _relief(&"flat")
	var plain_texture: Texture2D = _texture_of(desert)
	var kinds: Dictionary[StringName, bool] = {}
	var decorated: int = 0
	for q: int in 40:
		for r: int in 40:
			var key: StringName = _visuals.tile_key(desert, flat, Vector2i(q, r))
			kinds[key] = true
			if String(key).contains(KenneyTerrainVisualSet.KIND_DETAIL):
				decorated += 1
				var material: StandardMaterial3D = _visuals.tile_mesh(key).surface_get_material(0)
				assert_ne(material.albedo_texture, plain_texture, "decorated tiles keep the green for the cactus")
				assert_false(_visuals.tile_is_tall(key))
	assert_eq(kinds.size(), 3, "plain sand, sand with rocks and sand with cacti")
	assert_between(decorated, 1600 * 15 / 100, 1600 * 45 / 100, "a good share of the desert, not all of it")


func _texture_of(climate: TerrainClimate) -> Texture2D:
	var material: StandardMaterial3D = _visuals.tile_mesh(_key(climate, _relief(&"flat"))).surface_get_material(0)
	return material.albedo_texture


func test_tiles_are_built_once() -> void:
	var climate: TerrainClimate = _climate(&"plains")
	var relief: TerrainRelief = _relief(&"hills")
	assert_same(_visuals.tile_mesh(_key(climate, relief)), _visuals.tile_mesh(_key(climate, relief)))
	assert_same(_visuals.forest_mesh(), _visuals.forest_mesh())


func test_forest_is_a_group_of_trees_inside_the_tile() -> void:
	var bounds: AABB = _visuals.forest_mesh().get_aabb()
	assert_gte(_visuals.tree_spots.size(), 20, "many small trees make a tile look big")
	assert_gt(bounds.size.y, 0.3)
	assert_lt(maxf(absf(bounds.position.x), absf(bounds.end.x)), HexLayout.new(_visuals.hex_size).hex_width() * 0.5)
	assert_almost_eq(bounds.position.y, 0.0, 0.01, "trees stand on the ground")


func test_the_open_sea_keeps_the_colour_of_the_deep_water() -> void:
	var arrays: Array = _visuals.open_sea_mesh(10.0, &"deep_ocean").surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var deep: Color = _visuals.climate_colors[&"deep_ocean"]
	assert_almost_eq(colors[0].b, deep.b * (1.0 - _visuals.dimming), 0.01, "not the white of the untinted tiles")


## A river is a channel of water between two banks, lying beside its edge.
func test_a_river_is_water_between_two_banks() -> void:
	var mesh: Mesh = _visuals.river_mesh()
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bank: float = _visuals.river_bank_width * _visuals.hex_size
	var water: float = _visuals.river_water_width * _visuals.hex_size
	var bounds: AABB = mesh.get_aabb()
	assert_almost_eq(bounds.position.z, 0.0, 0.001, "it starts at the edge")
	assert_almost_eq(bounds.end.z, bank * 2.0 + water, 0.001, "bank, water, bank")
	assert_almost_eq(bounds.size.x, _visuals.hex_size, 0.001, "as long as a tile edge")
	assert_gt(water, bank, "mostly water")
	var blue: int = 0
	for i: int in vertices.size():
		var in_water: bool = vertices[i].z > bank + 0.001 and vertices[i].z < bank + water - 0.001
		var is_blue: bool = colors[i].b > colors[i].r + 0.1
		if is_blue:
			blue += 1
			assert_between(vertices[i].z, bank - 0.001, bank + water + 0.001, "water only in the middle")
			assert_lt(vertices[i].y, _visuals.river_bank_height, "the water lies lower than its banks")
		assert_false(in_water and not is_blue)
		# Cut off at 60 degrees: further into the tile the band is shorter.
		assert_almost_eq(absf(vertices[i].x), _visuals.hex_size * 0.5 - vertices[i].z * LowPolyMeshes.MITRE, 0.001)
	assert_gt(blue, 0)
	assert_same(_visuals.river_mesh(), mesh, "built once")
	assert_true(_visuals.river_lies_on_lower_tile())


func test_rivers_lie_on_the_lower_tile_at_the_foot_of_the_step() -> void:
	var state: GameState = GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state
	var view: WorldMapView = _map_view()
	view.show_map(state.map, _visuals)
	var pieces: Array[Transform3D] = []
	for variant: int in 4:
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.river_layer_name(variant))
		if data != null:
			pieces.append_array(data.transforms)
	assert_gt(pieces.size(), 0, "the map has rivers")
	var half_width: float = view.layout.hex_width() * 0.5
	for piece: Transform3D in pieces:
		# The middle of the band, a little into the tile it lies on.
		var inside: Vector3 = piece * Vector3(0, 0, 0.1)
		var own: Vector2i = view.layout.from_world(inside)
		var beyond: Vector2i = view.layout.from_world(piece * Vector3(0, 0, -0.1))
		assert_true(state.map.has_river(own, beyond), "the piece lies on a river edge between %s and %s" % [own, beyond])
		assert_almost_eq(piece.origin.y, view.layout.height_of(own), 0.0001, "at the height of its own tile")
		assert_lt(view.layout.height_of(own), view.layout.height_of(beyond), "which is the lower of the two")
		assert_almost_eq(piece.basis.y, Vector3.UP, Vector3.ONE * 0.0001, "flat")
		var centre: Vector3 = view.layout.to_world(own)
		assert_almost_eq(Vector2(piece.origin.x - centre.x, piece.origin.z - centre.z).length(), half_width, 0.001, "starting at the edge")


# --- On the map ---


func _map_view() -> WorldMapView:
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	return view


func test_the_map_draws_every_tile_once_in_one_layer_per_tile_mesh() -> void:
	var state: GameState = GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state
	var view: WorldMapView = _map_view()
	view.show_map(state.map, _visuals)
	assert_null(view.layer(WorldMapView.LAYER_TILES), "no single tile layer with this set")
	var drawn: Dictionary[Vector2i, bool] = {}
	var layers: int = 0
	for hex: Vector2i in state.map.all_hexes():
		var key: StringName = _visuals.tile_key(state.map.get_climate(hex), state.map.get_relief(hex), hex)
		var data: WorldMapView.LayerData = view.layer_data(WorldMapView.tile_layer_name(key))
		assert_not_null(data, "no layer for tile %s" % key)
		if data == null:
			return
		if not drawn.has(hex):
			assert_true(data.hexes.has(hex), "tile %s is missing in its layer" % hex)
		drawn[hex] = true
	for child: Node in view.get_children():
		if String(child.name).begins_with(String(WorldMapView.LAYER_TILES)):
			layers += 1
			assert_same((child as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0).get_class(), "StandardMaterial3D")
	assert_gt(layers, 3, "several kinds of tiles on a generated map")
	assert_lt(layers, 40, "still a handful of draw calls")
	for relief: TerrainRelief in state.map.catalog.reliefs:
		assert_null(view.layer(relief.id), "reliefs are part of the tiles")


func test_relief_tiles_are_not_drawn_under_the_clouds() -> void:
	var state: GameState = GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state
	var view: WorldMapView = _map_view()
	view.show_map(state.map, _visuals)
	view.apply_exploration(state, 1)
	var hidden: int = 0
	var unexplored_reliefs: int = 0
	for hex: Vector2i in state.map.all_hexes():
		var key: StringName = _visuals.tile_key(state.map.get_climate(hex), state.map.get_relief(hex), hex)
		if _visuals.tile_is_tall(key) and not FogOfWar.is_explored(state, 1, hex):
			unexplored_reliefs += 1
	for child: Node in view.get_children():
		hidden += view.hidden_count(child.name)
	assert_gt(unexplored_reliefs, 0, "the map has hills or mountains out of the start area")
	assert_eq(hidden, unexplored_reliefs + _unexplored_forests(state), "exactly the reliefs and forests under clouds are hidden")
	view.apply_exploration(state, 1, true)
	hidden = 0
	for child: Node in view.get_children():
		hidden += view.hidden_count(child.name)
	assert_eq(hidden, 0, "the revealed map shows them all")


func _unexplored_forests(state: GameState) -> int:
	var count: int = 0
	for hex: Vector2i in state.map.all_hexes():
		if state.map.has_forest(hex) and not FogOfWar.is_explored(state, 1, hex):
			count += 1
	return count
