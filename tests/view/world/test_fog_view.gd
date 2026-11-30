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
	assert_eq(fog.shown_count(), clouded.size() + fog.fringe().size(), "the map's clouds and those beyond its edge")


## Philipp, 2026-11-19: with a flat view, high clouds hid explored tiles behind them. The
## clouds lie low now, and what would poke through them is not drawn until it is explored.
func test_clouds_lie_low_and_cover_every_tile_top() -> void:
	assert_gt(_terrain_visuals.cloud_height(), 0.0, "above the tile tops")
	var hill_top: float = _terrain_visuals.relief_mesh(&"hills").get_aabb().end.y
	assert_lte(_terrain_visuals.cloud_height(), hill_top, "no higher than a hill")


func test_nothing_pokes_through_the_clouds() -> void:
	var far: Vector2i = Vector2i(-6, 0)
	var near: Vector2i = Vector2i(0, 1)
	assert_false(FogOfWar.is_explored(_state, ME, far), "test setup")
	assert_true(FogOfWar.is_explored(_state, ME, near), "test setup")
	_state.map.set_relief(far, &"high_mountains")
	_state.map.set_relief(Vector2i(-6, 1), &"mountains")
	_state.map.set_forest(Vector2i(-5, 0), true)
	_state.map.set_relief(near, &"mountains")
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	view.apply_exploration(_state, ME)
	assert_eq(view.hidden_count(&"high_mountains"), 1, "the unexplored peak is not drawn")
	assert_eq(view.hidden_count(&"mountains"), 1, "the explored mountain is, the unexplored one is not")
	assert_eq(view.hidden_count(WorldMapView.LAYER_FOREST), 1, "the explored forest is drawn")
	# Exploring the land brings it up.
	FogOfWar.reveal_all(_state, ME)
	view.apply_exploration(_state, ME)
	for layer_name: StringName in [&"high_mountains", &"mountains", WorldMapView.LAYER_FOREST]:
		assert_eq(view.hidden_count(layer_name), 0, String(layer_name))


func test_the_debug_view_of_the_whole_map_draws_everything() -> void:
	_state.map.set_relief(Vector2i(-6, 0), &"high_mountains")
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	view.apply_exploration(_state, ME)
	assert_eq(view.hidden_count(&"high_mountains"), 1)
	view.apply_exploration(_state, ME, true)
	assert_eq(view.hidden_count(&"high_mountains"), 0)
	view.apply_exploration(_state, ME)
	assert_eq(view.hidden_count(&"high_mountains"), 1, "and hides it again when switched off")


func test_a_replanted_forest_layer_is_hidden_under_clouds_again() -> void:
	_state.map.set_forest(Vector2i(-5, 0), true)
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	view.apply_exploration(_state, ME)
	assert_eq(view.hidden_count(WorldMapView.LAYER_FOREST), 1)
	# The forest layer is rebuilt after clearing or planting; nothing else changed.
	view.refresh_forest(_state.map, _terrain_visuals)
	view.apply_exploration(_state, ME)
	assert_eq(view.hidden_count(WorldMapView.LAYER_FOREST), 1)
	var data: WorldMapView.LayerData = view.layer_data(WorldMapView.LAYER_FOREST)
	assert_eq(data.hexes.size(), 2, "both forests are still in the layer")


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


func test_clouds_are_only_rebuilt_when_something_new_was_explored() -> void:
	var fog: FogView = FogView.new()
	add_child_autofree(fog)
	fog.setup(_layout, _terrain_visuals)
	fog.show_for(_state, ME)
	fog.show_for(_state, ME)
	assert_eq(fog.rebuild_count, 1, "nothing new: no rebuild")
	var clouded_before: int = fog.clouded().size()
	FogOfWar.reveal_around(_state, ME, Vector2i(-5, 0), 1)
	fog.show_for(_state, ME)
	assert_eq(fog.rebuild_count, 2)
	assert_lt(fog.clouded().size(), clouded_before, "newly explored tiles lose their clouds")
	fog.show_for(_state, OTHER)
	assert_eq(fog.clouded().size(), _state.map.tile_count(), "another viewer gets their own fog")


func test_dimming_is_skipped_while_sight_is_unchanged_but_covers_new_layers() -> void:
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	var nothing: Dictionary[Vector2i, bool] = {}
	view.apply_visibility(nothing, 0.5)
	view.apply_visibility({} as Dictionary[Vector2i, bool], 0.5)
	assert_eq(view.visibility_pass_count, 1, "same sight: no second pass")
	view.apply_visibility(FogOfWar.visible_hexes(_state, ME), 0.5)
	assert_eq(view.visibility_pass_count, 2, "changed sight is applied")
	# Rebuilt road layers start undimmed, so the same sight has to be applied again.
	_state.map.set_road(Vector2i(6, 0), true)
	view.refresh_roads(_state.map, _terrain_visuals)
	view.apply_visibility(FogOfWar.visible_hexes(_state, ME), 0.5)
	var hubs: WorldMapView.LayerData = view.layer_data(WorldMapView.LAYER_ROAD_HUBS)
	assert_eq(hubs.hexes, [Vector2i(6, 0)] as Array[Vector2i])
	assert_ne(hubs.colors[0], hubs.base_colors[0], "the new road out of sight is dimmed")


func test_debug_reveal_shows_every_army() -> void:
	var armies: ArmiesView = ArmiesView.new()
	add_child_autofree(armies)
	armies.setup(_layout, _army_visuals)
	armies.sync(_state, false)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(_state, ME)
	armies.apply_visibility(_state, ME, visible, true)
	assert_true(armies.figure(_theirs.id).visible, "revealed for debugging")
	armies.apply_visibility(_state, ME, visible)
	assert_false(armies.figure(_theirs.id).visible, "hidden again without the debug view")


# --- Clouds fraying out beyond the map's edge (Philipp, 2026-11-19) ---


func _fog() -> FogView:
	var fog: FogView = FogView.new()
	add_child_autofree(fog)
	fog.setup(_layout, _terrain_visuals)
	fog.show_for(_state, ME)
	return fog


func _ring_of(hex: Vector2i) -> int:
	return HexMath.distance(HexMap.ORIGIN, hex) - RADIUS


func test_clouds_reach_far_beyond_the_map_and_thin_out() -> void:
	var fog: FogView = _fog()
	var limit: int = FogView.fringe_ring_limit(RADIUS)
	var per_ring: Dictionary[int, int] = {}
	for hex: Vector2i in fog.fringe():
		assert_false(_state.map.contains(hex), "a fringe cloud lies outside the map")
		assert_between(_ring_of(hex), 1, limit, "at %s" % hex)
		per_ring[_ring_of(hex)] = per_ring.get(_ring_of(hex), 0) + 1
	# The cover is closed right at the map and gets thinner the further out: the share of
	# places with a cloud drops ring by ring, taken two rings at a time.
	var share: Array[int] = []
	for ring: int in [1, 3, 5, 7]:
		var clouds: int = per_ring.get(ring, 0) + per_ring.get(ring + 1, 0)
		share.append(clouds * 100 / (6 * (RADIUS + ring) + 6 * (RADIUS + ring + 1)))
	assert_gt(share[0], 80, "nearly closed next to the map")
	assert_gt(share[0], share[1])
	assert_gt(share[1], share[2])
	assert_gt(share[2], share[3])
	assert_gt(per_ring.get(5, 0), 0, "it reaches well beyond three rings")


## Philipp, 2026-11-19: the rim should follow the map's hexagon, but without sharp points:
## straight along the sides, gently rounded at the corners.
func test_the_rim_follows_the_hexagon_with_rounded_corners() -> void:
	var radius: int = 24
	var rounding: float = FogView.FRINGE_CORNER_ROUNDING
	for direction: int in HexMath.DIRECTION_COUNT:
		var corner_step: Vector2i = HexMath.DIRECTIONS[direction]
		var side_step: Vector2i = corner_step + HexMath.DIRECTIONS[(direction + 1) % HexMath.DIRECTION_COUNT]
		# Straight off the middle of a side: the plain distance to that side, tile by tile.
		for k: int in range(13, 18):
			var off_side: float = FogView.beyond_edge(side_step * k, radius)
			assert_almost_eq(off_side, k * HexLayout.SQRT3 - radius * FogView.APOTHEM, 0.01, "off side %d" % direction)
		# Along a side the rim runs parallel to it: the same distance all along its middle.
		var along: Vector2i = HexMath.DIRECTIONS[(direction + 2) % HexMath.DIRECTION_COUNT]
		var middle: float = FogView.beyond_edge(side_step * 14, radius)
		for shift: int in [-4, -2, 2, 4]:
			assert_almost_eq(FogView.beyond_edge(side_step * 14 + along * shift, radius), middle, 0.01, "parallel to side %d" % direction)
		# Straight out through a corner the same distance is reached sooner than a pointed
		# corner would allow: the point is cut off and rounded.
		for k: int in range(radius + 1, radius + 8):
			var out: float = FogView.beyond_edge(corner_step * k, radius)
			var pointed: float = (k - radius) * FogView.APOTHEM
			assert_gt(out, pointed + 0.3, "corner %d is not rounded at %d" % [direction, k])
			assert_almost_eq(out, k - radius + rounding * (1.0 - FogView.APOTHEM), 0.01, "corner %d" % direction)
	# Only a little rounder: the rim is no circle. A corner still reaches further from the
	# centre than the middle of a side does.
	var corner_tile: Vector2i = Vector2i(radius + 4, 0)
	var corner_far: float = FogView.crow_point(corner_tile).length()
	var same_off_side: float = radius * FogView.APOTHEM + FogView.beyond_edge(corner_tile, radius)
	assert_gt(corner_far, same_off_side + 2.0, "the rim is a hexagon, not a circle")


## Philipp, 2026-11-19, seed 1795098310474: a bulge of the cover sat right on the left corner
## of the map and made a sharp spike. Bulges belong to the sides; at a corner the cover
## stays close to the map and is never further out than a little to either side of it.
func test_the_cover_never_bulges_out_at_a_corner() -> void:
	var seeds: Array[int] = [1795098310474]
	for seed_value: int in 60:
		seeds.append(seed_value * 7919 + 13)
	for seed_value: int in seeds:
		for direction: int in HexMath.DIRECTION_COUNT:
			var step: Vector2i = HexMath.DIRECTIONS[direction]
			var at_corner: float = FogView.fringe_reach(step * 40, seed_value)
			assert_lte(at_corner, FogView.FRINGE_CORNER_REACH + 0.01, "seed %d corner %d" % [seed_value, direction])
			# About ten degrees to either side of the corner.
			for beside: int in [1, 5]:
				var off: Vector2i = step * 40 + HexMath.DIRECTIONS[(direction + beside) % HexMath.DIRECTION_COUNT] * 9
				# Never more than half a tile further out than beside it: no spike.
				assert_lte(at_corner, FogView.fringe_reach(off, seed_value) + 0.51, "seed %d: a spike at corner %d" % [seed_value, direction])


func test_the_corner_of_the_reported_seed_has_no_spike() -> void:
	var radius: int = 24
	var seed_value: int = 1795098310474
	# The left corner of the map, as on Philipp's screenshot: how far out the closed cover
	# reaches straight through the corner.
	var reach_rings: int = 0
	for k: int in range(1, FogView.fringe_ring_limit(radius) + 1):
		if FogView.has_fringe_cloud(Vector2i(-radius - k, 0), radius, seed_value) and reach_rings == k - 1:
			reach_rings = k
	assert_lte(reach_rings, 3, "the cover stays close to the corner")
	# Bulges are still there, off the sides.
	var deepest: float = 0.0
	for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, radius + 1):
		deepest = maxf(deepest, FogView.fringe_reach(hex, seed_value))
	assert_gt(deepest, FogView.FRINGE_CORNER_REACH + 1.0, "deeper off the sides than at the corners")


func test_nothing_inside_the_map_counts_as_beyond_its_edge() -> void:
	for hex: Vector2i in HexMath.within(HexMap.ORIGIN, 24):
		if HexMath.distance(HexMap.ORIGIN, hex) <= 24 - 2:
			assert_lt(FogView.beyond_edge(hex, 24), 0.0, "inside at %s" % hex)


## Natural means bulges and bays, not a sprinkle: nearly every cloud out there touches the
## cover, and the cover reaches out further in some directions than in others.
func test_the_fringe_is_made_of_bulges_not_of_speckles() -> void:
	var fog: FogView = _fog()
	var fringe: Array[Vector2i] = fog.fringe()
	var lookup: Dictionary[Vector2i, bool] = {}
	for hex: Vector2i in fringe:
		lookup[hex] = true
	var touching: int = 0
	for hex: Vector2i in fringe:
		if HexMath.neighbors(hex).any(func(n: Vector2i) -> bool: return lookup.has(n) or _state.map.contains(n)):
			touching += 1
	assert_gt(touching * 100, fringe.size() * 85, "most clouds are part of the cover")
	assert_lt(touching, fringe.size(), "and a few loose puffs drift beyond it")
	var seed_value: int = _state.rng.get_seed() if _state.rng != null else 0
	var reaches: Array[float] = []
	# Measured around a map of the medium size: the waves are made for real maps.
	for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, 25):
		reaches.append(FogView.fringe_reach(hex, seed_value))
	assert_gt(reaches.max() - reaches.min(), 1.5, "deep in places, shallow in others")
	# Smooth: neighbouring directions differ little, so the rim has no steps.
	for i: int in reaches.size():
		assert_lt(absf(reaches[i] - reaches[(i + 1) % reaches.size()]), 1.0, "a step in the rim at %d" % i)
	for reach: float in reaches:
		assert_between(reach, FogView.FRINGE_MIN_REACH, FogView.FRINGE_MAX_REACH)


func test_fringe_clouds_go_when_the_edge_near_them_is_explored() -> void:
	var fog: FogView = _fog()
	var before: Array[Vector2i] = fog.fringe()
	# Uncover one corner of the map and what lies around it.
	var corner: Vector2i = Vector2i(RADIUS, 0)
	FogOfWar.reveal_around(_state, ME, corner, 5)
	fog.show_for(_state, ME)
	var after: Array[Vector2i] = fog.fringe()
	assert_lt(after.size(), before.size())
	for hex: Vector2i in before:
		var near_unexplored: bool = FogView.anchor_tiles(hex, RADIUS).any(
			func(n: Vector2i) -> bool: return _state.map.contains(n) and not FogOfWar.is_explored(_state, ME, n)
		)
		assert_eq(after.has(hex), near_unexplored, "cloud at %s" % hex)
	for ring: int in range(1, FogView.fringe_ring_limit(RADIUS) + 1):
		assert_false(after.has(Vector2i(RADIUS + ring, 0)), "straight out from the uncovered corner, %d rings" % ring)


func test_a_cloud_beyond_the_edge_belongs_to_the_nearest_stretch_of_edge() -> void:
	for hex: Vector2i in [Vector2i(RADIUS + 4, 0), Vector2i(0, RADIUS + 6), Vector2i(-RADIUS - 3, 5), Vector2i(4, -RADIUS - 5)]:
		var anchors: Array[Vector2i] = FogView.anchor_tiles(hex, RADIUS)
		var on_map: Array[Vector2i] = anchors.filter(func(n: Vector2i) -> bool: return _state.map.contains(n))
		assert_gt(on_map.size(), 5, "tiles of the map near %s" % hex)
		for near: Vector2i in on_map:
			assert_lte(HexMath.distance(near, hex), _ring_of(hex) + 2 * FogView.FRINGE_ANCHOR_RADIUS + 1, "%s is far from %s" % [near, hex])


func test_a_fully_explored_map_has_no_clouds_left_at_all() -> void:
	FogOfWar.reveal_all(_state, ME)
	var fog: FogView = _fog()
	assert_eq(fog.clouded().size(), 0)
	assert_eq(fog.fringe().size(), 0)
	assert_eq(fog.shown_count(), 0, "no cloud is drawn")


func test_the_fringe_is_the_same_every_time_and_differs_between_matches() -> void:
	assert_eq(_fog().fringe(), _fog().fringe())
	assert_false(FogView.has_fringe_cloud(Vector2i(RADIUS + FogView.fringe_ring_limit(RADIUS) + 1, 0), RADIUS, 0), "nothing beyond the last ring")
	assert_false(FogView.has_fringe_cloud(Vector2i(RADIUS, 0), RADIUS, 0), "nothing on the map itself")
	var differing: int = 0
	for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, RADIUS + 4):
		if FogView.has_fringe_cloud(hex, RADIUS, 1) != FogView.has_fringe_cloud(hex, RADIUS, 2):
			differing += 1
	assert_gt(differing, 0, "another seed, another shape")


## Big maps (ADR 0025): after a step only the new tiles lose their clouds and only the tiles
## that came into or left sight are dimmed anew. The result must be what a full pass gives.
func test_step_by_step_updates_match_a_full_pass() -> void:
	var fog: FogView = _fog()
	var view: WorldMapView = WorldMapView.new()
	add_child_autofree(view)
	view.show_map(_state.map, _terrain_visuals)
	view.apply_visibility(FogOfWar.visible_hexes(_state, ME), 0.5)
	view.apply_exploration(_state, ME)
	for target: Vector2i in [Vector2i(-5, 0), Vector2i(6, -3), Vector2i(0, 6)]:
		FogOfWar.reveal_around(_state, ME, target, 2)
		fog.show_for(_state, ME)
		view.apply_visibility(FogOfWar.visible_hexes(_state, ME), 0.5)
		view.apply_exploration(_state, ME)
	var fresh_fog: FogView = _fog()
	assert_eq(fog.clouded(), fresh_fog.clouded())
	assert_eq(fog.fringe(), fresh_fog.fringe())
	var fresh: WorldMapView = WorldMapView.new()
	add_child_autofree(fresh)
	fresh.show_map(_state.map, _terrain_visuals)
	fresh.apply_visibility(FogOfWar.visible_hexes(_state, ME), 0.5)
	fresh.apply_exploration(_state, ME)
	for layer_name: StringName in [WorldMapView.LAYER_TILES, WorldMapView.LAYER_FOREST, &"hills"]:
		if fresh.layer_data(layer_name) != null:
			assert_eq(view.layer_data(layer_name).colors, fresh.layer_data(layer_name).colors, String(layer_name))
			assert_eq(view.hidden_count(layer_name), fresh.hidden_count(layer_name), String(layer_name))
