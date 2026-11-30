extends GutTest
## What the battle view draws: the site, the figures, and the looks it asks for.

const ATTACKER: int = BattleFigure.ATTACKER

var _visuals: BattleVisualSet
var _site_view: BattleSiteView
var _figures_view: BattleFiguresView


func before_each() -> void:
	_visuals = load("res://assets/visual_sets/battle_procedural.tres")
	_site_view = BattleSiteView.new()
	add_child_autofree(_site_view)
	_figures_view = BattleFiguresView.new()
	add_child_autofree(_figures_view)


func _hill_forest_site() -> BattleSite:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.has_forest = true
	profile.height_steps = 1
	profile.shore_sides[3] = true
	return BattleSiteGenerator.generate(profile, BattleSiteRules.load_default(), GameRng.new(3))


func _first_cell(site: BattleSite, test: Callable) -> Vector2i:
	for row: int in site.rows:
		for column: int in site.columns:
			if site.is_inside(Vector2i(column, row)) and test.call(Vector2i(column, row)):
				return Vector2i(column, row)
	return Vector2i(-1, -1)


# --- Looks ---


func test_every_unit_type_of_the_game_has_a_figure() -> void:
	for unit_type: UnitType in UnitCatalog.load_default().unit_types:
		assert_not_null(_visuals.figure_mesh(unit_type.id), String(unit_type.id))


func test_unknown_keys_get_a_placeholder_instead_of_nothing() -> void:
	assert_not_null(_visuals.figure_mesh(&"never_heard_of"), "a new troop shows up as something")
	assert_not_null(_visuals.obstacle_mesh(&"never_heard_of"))
	assert_null(_visuals.ground_cover_mesh(&"never_heard_of"), "ground without cover is fine")
	assert_eq(_visuals.ground_drop(&"never_heard_of"), 0.0)
	assert_ne(_visuals.ground_color(&"never_heard_of", &"never_heard_of", false, false), Color.BLACK)


func test_kinds_of_troops_look_different() -> void:
	assert_ne(_visuals.figure_mesh(&"infantry"), _visuals.figure_mesh(&"cavalry"))
	assert_ne(_visuals.figure_mesh(&"cavalry"), _visuals.figure_mesh(&"artillery"))


func test_players_have_their_own_colours() -> void:
	assert_ne(_visuals.player_color(0), _visuals.player_color(1))


# --- The site ---


func test_site_is_drawn_with_a_handful_of_nodes() -> void:
	var site: BattleSite = _hill_forest_site()
	_site_view.show_site(site, _visuals)
	assert_lte(_site_view.get_child_count(), 6, "ground plus one MultiMesh per kind of thing")
	var ground: MeshInstance3D = _site_view.get_node(String(BattleSiteView.LAYER_GROUND))
	assert_gt(ground.mesh.get_surface_count(), 0)
	assert_almost_eq(_site_view.world_radius(), 80.0, 0.001)


func test_heights_follow_the_site() -> void:
	var site: BattleSite = _hill_forest_site()
	_site_view.show_site(site, _visuals)
	var step: float = _visuals.step_height()
	var open: StringName = site.rules.open_terrain_id
	var top: Vector2i = _first_cell(site, func(c: Vector2i) -> bool: return site.level_at(c) == 1 and not site.is_ramp(c))
	var ground: Vector2i = _first_cell(site, func(c: Vector2i) -> bool: return site.level_at(c) == 0 and not site.is_ramp(c) and site.terrain_at(c).id == open)
	var water: Vector2i = _first_cell(site, func(c: Vector2i) -> bool: return not site.terrain_at(c).passable)
	assert_almost_eq(_site_view.height_at(site.cell_center(top)), step, 0.001, "plateau")
	assert_almost_eq(_site_view.height_at(site.cell_center(ground)), 0.0, 0.001, "ground")
	assert_lt(_site_view.height_at(site.cell_center(water)), 0.0, "water lies lower")
	var lowest_ramp: float = step
	var highest_ramp: float = 0.0
	for row: int in site.rows:
		for column: int in site.columns:
			if site.is_ramp(Vector2i(column, row)):
				var height: float = _site_view.height_at(site.cell_center(Vector2i(column, row)))
				assert_between(height, 0.0, step)
				lowest_ramp = minf(lowest_ramp, height)
				highest_ramp = maxf(highest_ramp, height)
	assert_lt(lowest_ramp, step * 0.35, "a ramp starts near the ground")
	assert_gt(highest_ramp, step * 0.65, "and ends near the top")


func test_trees_and_obstacles_are_drawn_where_the_site_has_them() -> void:
	var site: BattleSite = _hill_forest_site()
	_site_view.show_site(site, _visuals)
	var forest_cells: int = 0
	for row: int in site.rows:
		for column: int in site.columns:
			var cell: Vector2i = Vector2i(column, row)
			if site.is_inside(cell) and site.terrain_at(cell).id == site.rules.forest_terrain_id:
				forest_cells += 1
	var trees: int = _site_view.layer_counts.get(&"Cover_forest", 0)
	assert_gt(trees, forest_cells / 3, "a forest looks like one")
	assert_lt(trees, forest_cells, "but figures stay visible between the trees")
	var obstacles: int = 0
	for layer: StringName in _site_view.layer_counts:
		if String(layer).begins_with("Obstacle_"):
			obstacles += _site_view.layer_counts[layer]
	assert_eq(obstacles, site.obstacle_kinds.size())


func test_showing_another_site_replaces_the_first() -> void:
	_site_view.show_site(_hill_forest_site(), _visuals)
	_site_view.show_site(BattleSimFixture.site(), _visuals)
	assert_eq(_site_view.get_child_count(), 1, "bare open land: only the ground")


func test_site_positions_map_to_the_world_like_on_the_map() -> void:
	assert_eq(BattleSiteView.to_world(Vector2i(2500, -400), 3.0), Vector3(25.0, 3.0, -4.0))


# --- Figures ---


func test_figures_are_grouped_by_kind_of_troop() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry", &"infantry", &"cavalry"], [&"infantry", &"artillery"])
	_site_view.show_site(battle.site, _visuals)
	_figures_view.setup(battle, _site_view, _visuals, [0, 1] as Array[int])
	assert_eq(_figures_view.figure_counts[&"infantry"], 24)
	assert_eq(_figures_view.figure_counts[&"cavalry"], 5)
	assert_eq(_figures_view.figure_counts[&"artillery"], 2)
	assert_eq(_figures_view.get_child_count(), 3 + 3, "one layer per kind, plus selection marks, puffs and target rings")


func test_selected_figures_are_marked() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry"], [&"infantry"])
	_site_view.show_site(battle.site, _visuals)
	_figures_view.setup(battle, _site_view, _visuals, [0, 1] as Array[int])
	assert_eq(_figures_view.marked_count(), 0)
	var picked: Dictionary[int, bool] = {0: true, 3: true, 4: true}
	_figures_view.draw(0.5, 0.016, picked)
	assert_eq(_figures_view.marked_count(), 3)
	battle.hurt(battle.figure(3), 9999)
	_figures_view.draw(0.5, 0.016, picked)
	assert_eq(_figures_view.marked_count(), 2, "the fallen are not marked")


func test_drawing_a_running_battle_with_effects_does_not_fail() -> void:
	var battle: BattleSim = BattleSimFixture.sim([&"infantry", &"cavalry", &"artillery"], [&"infantry", &"artillery"])
	_site_view.show_site(battle.site, _visuals)
	_figures_view.setup(battle, _site_view, _visuals, [0, 1] as Array[int])
	var effects_seen: int = 0
	for _step: int in 600:
		_figures_view.remember_positions()
		battle.step()
		effects_seen += battle.effects.size()
		_figures_view.show_effects(battle.effects)
		_figures_view.draw(0.5, 0.05, {})
	assert_gt(effects_seen, BattleFiguresView.MAX_PUFFS, "more effects than puffs: the oldest are reused")
