extends GutTest
## Selection, highlights, moves and figures on a hand-made grassland map.

const RADIUS: int = 6
const HUMAN: int = 1
const BOT: int = 2

var _session: GameSession
var _visuals: ArmyVisualSet
var _layout: HexLayout = HexLayout.new()
var _highlight: HexHighlight
var _interaction: WorldInteraction
var _armies_view: ArmiesView
var _mine: Army
var _theirs: Army


func before_each() -> void:
	var state: GameState = GameState.new()
	state.players = [PlayerState.create(HUMAN, "Player", false), PlayerState.create(BOT, "Bot", true)] as Array[PlayerState]
	state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in state.map.all_hexes():
		state.map.set_climate(hex, &"grassland")
	# These tests are about selection and moves, not fog: both players know the whole map.
	FogOfWar.reveal_all(state, HUMAN)
	FogOfWar.reveal_all(state, BOT)
	_mine = state.add_army(HUMAN, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	_theirs = state.add_army(BOT, Vector2i(-5, 0), [&"infantry"] as Array[StringName])
	_session = GameSession.from_state(state)
	_visuals = load("res://assets/visual_sets/armies_procedural.tres")
	_highlight = HexHighlight.new()
	add_child_autofree(_highlight)
	_highlight.setup(_layout, _visuals.highlight_mesh())
	_interaction = WorldInteraction.new()
	add_child_autofree(_interaction)
	_interaction.setup(_session, _highlight, _visuals, HUMAN)
	_armies_view = ArmiesView.new()
	add_child_autofree(_armies_view)
	_armies_view.setup(_layout, _visuals)
	_armies_view.sync(_session.state, false)


func test_tapping_own_army_selects_it_and_lights_reachable_tiles() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_interaction.selected_army_id(), _mine.id)
	var shown: Dictionary[Vector2i, Color] = _highlight.shown()
	var reachable: Dictionary[Vector2i, int] = ArmyMovement.reachable(_session.state, _mine)
	assert_eq(shown.size(), reachable.size() + 1, "reachable tiles plus the army's own tile")
	assert_eq(shown[_mine.hex], _visuals.selected_color())
	for hex: Vector2i in reachable:
		assert_eq(shown[hex], _visuals.reachable_color())


func test_tapping_a_lit_tile_moves_via_command() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	var target: Vector2i = Vector2i(2, 0)
	_interaction.on_hex_tapped(target)
	assert_eq(_mine.hex, target)
	assert_eq(_session.get_history().size(), 1)
	assert_true(_session.get_history()[0] is MoveArmyCommand, "the view changes the game only by command")


func test_tapping_an_unreachable_tile_deselects_without_moving() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(Vector2i(5, 0))
	assert_eq(_mine.hex, Vector2i.ZERO)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)
	# The army's highlights are gone; only the tapped tile is marked, for the tile panel.
	assert_eq(_highlight.shown().keys(), [Vector2i(5, 0)])


func test_enemy_armies_cannot_be_selected() -> void:
	_interaction.on_hex_tapped(_theirs.hex)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)


func test_nothing_happens_outside_the_humans_turn() -> void:
	_session.submit(EndTurnCommand.create(HUMAN))
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)
	assert_eq(_highlight.shown().size(), 0)


func test_highlights_shrink_after_moving() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	var before: int = _highlight.shown().size()
	_interaction.on_hex_tapped(Vector2i(1, 0))
	_interaction.refresh()
	assert_lt(_highlight.shown().size(), before, "fewer movement points left")


func test_figures_follow_the_state() -> void:
	assert_eq(_armies_view.figure(_mine.id).position, _layout.to_world(_mine.hex))
	_session.submit(MoveArmyCommand.create(HUMAN, _mine.id, Vector2i(1, 0)))
	_armies_view.sync(_session.state, false)
	assert_eq(_armies_view.figure(_mine.id).position, _layout.to_world(Vector2i(1, 0)))
	_session.state.armies.erase(_theirs)
	_armies_view.sync(_session.state, false)
	await wait_frames(1)
	assert_null(_armies_view.figure(_theirs.id), "removed armies lose their figure")


func test_players_get_different_army_colours() -> void:
	var red: StandardMaterial3D = _visuals.army_material(0)
	var blue: StandardMaterial3D = _visuals.army_material(1)
	assert_ne(red.albedo_color, blue.albedo_color)
	assert_same(_visuals.army_material(0), red, "materials are cached per player")


func test_army_and_highlight_meshes_face_outward_for_godot() -> void:
	for mesh: Mesh in [_visuals.army_mesh(), _visuals.highlight_mesh()]:
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in range(0, vertices.size(), 3):
			var winding: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i])
			assert_true(winding.dot(normals[i]) <= 0.0, "triangle %d wound the wrong way" % (i / 3))


## Submits a move and returns the route its ArmyMovedEvent reports.
func _walked_route(target: Vector2i) -> Array[Vector2i]:
	var routes: Array[Array] = []
	var remember: Callable = func(_command: Command, events: Array[GameEvent]) -> void:
		for event: GameEvent in events:
			if event is ArmyMovedEvent:
				routes.append((event as ArmyMovedEvent).route)
	_session.command_applied.connect(remember)
	assert_true(_session.submit(MoveArmyCommand.create(HUMAN, _mine.id, target)))
	_session.command_applied.disconnect(remember)
	assert_eq(routes.size(), 1, "one move, one ArmyMovedEvent")
	var route: Array[Vector2i] = []
	if not routes.is_empty():
		route.assign(routes[0])
	return route


func test_move_reports_its_route_tile_by_tile() -> void:
	var route: Array[Vector2i] = _walked_route(Vector2i(0, -2))
	assert_eq(route.front(), Vector2i.ZERO)
	assert_eq(route.back(), Vector2i(0, -2))
	for i: int in range(1, route.size()):
		assert_eq(HexMath.distance(route[i - 1], route[i]), 1, "route skips a tile")


func test_figure_walks_its_route_instead_of_jumping() -> void:
	var route: Array[Vector2i] = _walked_route(Vector2i(0, -2))
	_armies_view.walk(_mine.id, route)
	_armies_view.sync(_session.state)
	assert_true(_armies_view.is_walking(_mine.id))
	assert_ne(_armies_view.figure(_mine.id).position, _layout.to_world(Vector2i(0, -2)), "sync must not cut the walk short")
	await wait_seconds(ArmiesView.walk_duration(route.size() - 1) + 0.2)
	assert_false(_armies_view.is_walking(_mine.id))
	assert_almost_eq(_armies_view.figure(_mine.id).position, _layout.to_world(Vector2i(0, -2)), Vector3.ONE * 0.001)



func test_walk_time_grows_with_distance_then_caps() -> void:
	assert_almost_eq(ArmiesView.walk_duration(1), ArmiesView.STEP_SECONDS, 0.0001)
	assert_almost_eq(ArmiesView.walk_duration(2), 2 * ArmiesView.STEP_SECONDS, 0.0001)
	for steps: int in [3, 5, 8, 20]:
		assert_almost_eq(ArmiesView.walk_duration(steps), ArmiesView.MAX_WALK_SECONDS, 0.0001, "%d steps" % steps)
	assert_lt(ArmiesView.walk_duration(2), ArmiesView.walk_duration(3), "the cap only kicks in after two tiles")


func test_long_walk_finishes_within_the_cap() -> void:
	var command: MoveArmyCommand = MoveArmyCommand.create(HUMAN, _mine.id, Vector2i(0, -2))
	_session.submit(command)
	var started: int = Time.get_ticks_msec()
	_armies_view.walk(_mine.id, [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)] as Array[Vector2i])
	while _armies_view.is_walking(_mine.id) and Time.get_ticks_msec() - started < 3000:
		await wait_frames(1)
	assert_false(_armies_view.is_walking(_mine.id))
	assert_lt(Time.get_ticks_msec() - started, int(ArmiesView.MAX_WALK_SECONDS * 1000) + 300, "5 tiles take the capped time")


func test_free_move_puts_the_selected_army_anywhere_it_could_stand() -> void:
	var far: Vector2i = Vector2i(RADIUS, 0)
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(far)
	assert_eq(_mine.hex, Vector2i.ZERO, "out of reach without the debug tool")
	_interaction.set_free_move(true)
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(far)
	assert_eq(_mine.hex, far)
	assert_eq(_interaction.selected_army_id(), _mine.id, "stays selected for the next jump")
	_interaction.on_hex_tapped(_theirs.hex)
	assert_eq(_mine.hex, far, "occupied tiles stay off limits")
	_interaction.set_free_move(false)
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(Vector2i.ZERO)
	assert_eq(_mine.hex, far, "normal rules again")


func test_free_move_also_selects_and_moves_bot_armies() -> void:
	_interaction.on_hex_tapped(_theirs.hex)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY, "not without the debug tool")
	_interaction.set_free_move(true)
	_interaction.on_hex_tapped(_theirs.hex)
	assert_eq(_interaction.selected_army_id(), _theirs.id)
	var next_to_me: Vector2i = Vector2i(1, 0)
	_interaction.on_hex_tapped(next_to_me)
	assert_eq(_theirs.hex, next_to_me)
	assert_eq(_session.state.current_player().id, HUMAN, "still the human's turn")
	_interaction.set_free_move(false)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY, "a bot army cannot stay selected")
	_interaction.on_hex_tapped(_theirs.hex)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)


# --- Attacking (ADR 0012) ---


func _put_enemy_next_to_me() -> void:
	_session.submit(DebugMoveArmyCommand.create(HUMAN, _theirs.id, Vector2i(1, 0)))


func test_attackable_army_is_marked_in_its_own_colour() -> void:
	_put_enemy_next_to_me()
	_interaction.on_hex_tapped(_mine.hex)
	var shown: Dictionary[Vector2i, Color] = _highlight.shown()
	assert_eq(shown[Vector2i(1, 0)], _visuals.attack_color())
	assert_ne(_visuals.attack_color(), _visuals.reachable_color(), "an attack must not look like a move")


func test_army_out_of_reach_is_not_marked() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	assert_false(_highlight.shown().has(_theirs.hex))


func test_tapping_a_marked_army_attacks_via_command() -> void:
	_put_enemy_next_to_me()
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(Vector2i(1, 0))
	assert_not_null(_session.state.pending_battle)
	assert_true(_session.get_history().back() is AttackArmyCommand, "the view changes the game only by command")
	assert_eq(_highlight.shown().size(), 0, "no highlights while the battle is open")


func test_tapping_an_army_out_of_reach_only_deselects() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(_theirs.hex)
	assert_null(_session.state.pending_battle)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)


func test_taps_do_nothing_while_a_battle_is_open() -> void:
	_put_enemy_next_to_me()
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(Vector2i(1, 0))
	var orders: int = _session.get_history().size()
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(Vector2i(0, 1))
	assert_eq(_session.get_history().size(), orders)
	assert_eq(_mine.hex, Vector2i.ZERO)


## Bug: tapping a marked city did nothing when no army stood in it, because the tap only
## looked for an army on the tile.
func test_tapping_a_marked_empty_city_attacks_it() -> void:
	_session.state.add_city(Vector2i(1, 0), City.NO_OWNER, false)
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_highlight.shown()[Vector2i(1, 0)], _visuals.attack_color())
	_interaction.on_hex_tapped(Vector2i(1, 0))
	assert_not_null(_session.state.pending_battle, "the tap opens the battle against the militia")
	assert_eq(_session.state.pending_battle.hex, Vector2i(1, 0))
	assert_eq(_mine.hex, Vector2i.ZERO)


func test_a_tap_that_is_no_order_asks_about_the_tile() -> void:
	watch_signals(_interaction)
	_interaction.on_hex_tapped(Vector2i(4, -4))
	assert_signal_emitted_with_parameters(_interaction, "tile_tapped", [Vector2i(4, -4)])
	assert_eq(_highlight.shown(), {Vector2i(4, -4): _visuals.selected_color()} as Dictionary[Vector2i, Color])
	_interaction.clear_marked_tile()
	assert_eq(_highlight.shown().size(), 0)


func test_selecting_an_army_takes_the_mark_off_the_tile() -> void:
	_interaction.on_hex_tapped(Vector2i(4, -4))
	_interaction.on_hex_tapped(_mine.hex)
	assert_false(_highlight.shown().has(Vector2i(4, -4)))


func test_an_order_does_not_ask_about_the_tile() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	watch_signals(_interaction)
	_interaction.on_hex_tapped(Vector2i(1, 0))
	assert_signal_not_emitted(_interaction, "tile_tapped")


## The own army starts in the capital: without this the city under it could never be tapped.
func test_a_second_tap_on_the_selected_army_asks_about_its_tile() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	watch_signals(_interaction)
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)
	assert_signal_emitted_with_parameters(_interaction, "tile_tapped", [_mine.hex])
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_interaction.selected_army_id(), _mine.id, "a third tap selects the army again")


# --- Merging and splitting (ADR 0020) ---


func _add_units(army: Army, type_ids: Array) -> void:
	for type_id: StringName in type_ids:
		army.units.append(Unit.create_full(_session.state.rules.units.find(type_id)))


func test_an_own_army_with_room_is_marked_for_joining() -> void:
	var friend: Army = _session.state.add_army(HUMAN, Vector2i(1, 0), [&"infantry"] as Array[StringName])
	_interaction.on_hex_tapped(_mine.hex)
	assert_eq(_highlight.shown()[friend.hex], _visuals.join_color())
	assert_ne(_visuals.join_color(), _visuals.attack_color())
	assert_ne(_visuals.join_color(), _visuals.reachable_color())


func test_tapping_a_marked_own_army_merges_the_two() -> void:
	var friend: Army = _session.state.add_army(HUMAN, Vector2i(1, 0), [&"infantry"] as Array[StringName])
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.on_hex_tapped(friend.hex)
	assert_null(_session.state.find_army(_mine.id))
	assert_eq(friend.units.size(), 2)
	assert_true(_session.get_history().back() is MoveUnitsCommand, "the view changes the game only by command")
	assert_eq(_interaction.selected_army_id(), WorldInteraction.NO_ARMY)


func test_a_full_own_army_is_selected_instead() -> void:
	var friend: Army = _session.state.add_army(HUMAN, Vector2i(1, 0), [&"infantry", &"infantry", &"infantry", &"infantry"] as Array[StringName])
	_interaction.on_hex_tapped(_mine.hex)
	assert_false(_highlight.shown().get(friend.hex, Color.BLACK) == _visuals.join_color())
	_interaction.on_hex_tapped(friend.hex)
	assert_eq(_interaction.selected_army_id(), friend.id)
	assert_eq(_session.state.armies.size(), 3)


func test_chosen_troops_light_their_own_tiles_and_split_off_on_a_tap() -> void:
	_add_units(_mine, [&"cavalry"])
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.set_subset([1] as Array[int])
	var far: Vector2i = Vector2i(3, 0)
	assert_eq(_highlight.shown().get(far, Color.BLACK), _visuals.reachable_color(), "riders reach farther than the army")
	_interaction.on_hex_tapped(far)
	assert_eq(_mine.units.size(), 1)
	assert_eq(_mine.hex, Vector2i.ZERO)
	assert_eq(_session.state.army_at(far).units[0].type_id, &"cavalry")
	assert_eq(_interaction.subset().size(), 0, "the choice is used up")
	assert_eq(_interaction.selected_army_id(), _mine.id, "the rest of the army stays selected")


func test_chosen_troops_change_over_to_another_army() -> void:
	_add_units(_mine, [&"cavalry"])
	var friend: Army = _session.state.add_army(HUMAN, Vector2i(1, 0), [&"infantry", &"infantry", &"infantry"] as Array[StringName])
	_interaction.on_hex_tapped(_mine.hex)
	assert_ne(_highlight.shown().get(friend.hex, Color.BLACK), _visuals.join_color(), "two do not fit")
	_interaction.set_subset([1] as Array[int])
	assert_eq(_highlight.shown()[friend.hex], _visuals.join_color(), "one does")
	_interaction.on_hex_tapped(friend.hex)
	assert_eq(friend.units.size(), 4)
	assert_eq(_mine.units.size(), 1)


func test_a_tap_elsewhere_ends_the_choice_of_troops() -> void:
	_add_units(_mine, [&"cavalry"])
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.set_subset([1] as Array[int])
	_interaction.on_hex_tapped(Vector2i(6, -6))
	assert_eq(_interaction.subset().size(), 0)
	assert_eq(_mine.units.size(), 2, "nothing moved")


func test_selecting_another_army_ends_the_choice_of_troops() -> void:
	_add_units(_mine, [&"cavalry"])
	# Too far to join even for the riders, so the tap selects it.
	var friend: Army = _session.state.add_army(HUMAN, Vector2i(6, -6), [&"infantry"] as Array[StringName])
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.set_subset([1] as Array[int])
	_interaction.on_hex_tapped(friend.hex)
	assert_eq(_interaction.selected_army_id(), friend.id)
	assert_eq(_interaction.subset().size(), 0)


# --- Ranged strikes (ADR 0028) ---


func _guns_and_target() -> Array[Army]:
	_session.state.rng = GameRng.new(3)
	var guns: Army = _session.state.add_army(HUMAN, Vector2i(0, 3), [&"artillery", &"artillery"] as Array[StringName])
	var target: Army = _session.state.add_army(BOT, Vector2i(2, 3), [&"infantry", &"infantry"] as Array[StringName])
	_armies_view.sync(_session.state, false)
	return [guns, target]


func test_aiming_marks_only_the_targets_and_a_tap_fires_via_command() -> void:
	var pair: Array[Army] = _guns_and_target()
	_interaction.on_hex_tapped(pair[0].hex)
	_interaction.set_aiming(true)
	assert_true(_interaction.is_aiming())
	var shown: Dictionary[Vector2i, Color] = _highlight.shown()
	assert_eq(shown.size(), 2, "the target and the army itself, no tiles to move to")
	assert_eq(shown[pair[1].hex], _visuals.strike_color())
	var before: int = pair[1].figure_count()
	_interaction.on_hex_tapped(pair[1].hex)
	assert_false(_interaction.is_aiming())
	assert_is(_session.get_history().back(), RangedStrikeCommand)
	assert_lte(pair[1].figure_count(), before)
	assert_eq(pair[0].fired_in_round, _session.state.turn)
	_armies_view.sync(_session.state, false)
	assert_true(_armies_view.shows_fired(pair[0].id), "a puff of smoke over guns that fired")
	assert_false(_armies_view.shows_fired(pair[1].id))


func test_aiming_needs_a_target_and_a_tap_elsewhere_stops_it() -> void:
	_interaction.on_hex_tapped(_mine.hex)
	_interaction.set_aiming(true)
	assert_false(_interaction.is_aiming(), "infantry has no guns")
	_interaction.deselect()
	var pair: Array[Army] = _guns_and_target()
	_interaction.on_hex_tapped(pair[0].hex)
	_interaction.set_aiming(true)
	_interaction.on_hex_tapped(Vector2i(-2, 0))
	assert_false(_interaction.is_aiming())
	assert_eq(_session.get_history().size(), 0, "no order")
	assert_eq(_interaction.selected_army_id(), pair[0].id, "the army stays selected")


func test_the_fired_mark_goes_with_the_next_round() -> void:
	var pair: Array[Army] = _guns_and_target()
	pair[0].fired_in_round = _session.state.turn
	_armies_view.sync(_session.state, false)
	assert_true(_armies_view.shows_fired(pair[0].id))
	_session.state.turn += 1
	_armies_view.sync(_session.state, false)
	assert_false(_armies_view.shows_fired(pair[0].id))
