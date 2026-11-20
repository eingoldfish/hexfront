extends Node
## A match on screen: its world map, its dialogs and the turn loop. The app (src/main/app.gd)
## hands it the match to play through `session_to_play`. Started on its own, as tests do, it
## plays a fresh match with one human and two bots.

## The player wants to leave the match for the main menu.
signal menu_requested

## The one place where the active looks are chosen (ADR 0006).
@export var terrain_visuals: TerrainVisualSet
@export var army_visuals: ArmyVisualSet
@export var city_visuals: CityVisualSet
@export var map_size: MapSizePreset
@export var battle_scene: PackedScene

## How long the bots may think per frame. Their turns are spread over as many frames as they
## need, so the game keeps drawing (walking armies, camera) instead of freezing.
const BOT_FRAME_BUDGET_USEC: int = 4000

var session: GameSession
## Set before the scene enters the tree: the match to play instead of a fresh one.
var session_to_play: GameSession
var human_player_id: int = 0
var _bot_runner: BotRunner
var _slice_deadline_usec: int = 0
## While a bot slice runs, the view is refreshed once at its end, not after every order.
var _in_bot_slice: bool = false
var _view_stale: bool = false
var _roads_stale: bool = false
var _forest_stale: bool = false
## Debug view: clouds off and all armies shown. Changes what is drawn, never the game.
var _map_revealed: bool = false
## Debug aid: the human's stockpile is filled up again whenever it has dropped.
var _unlimited_resources: bool = false
## The bot army whose walk the player is watching; the bots wait until it has arrived, so
## their armies move one after another instead of all at once.
var _watched_walk_army_id: int = WorldInteraction.NO_ARMY
## The battle being played, or null. While it is on, the world map is hidden and idle.
var _battle_screen: BattleScreen

@onready var _world: WorldMapView = %WorldMap
@onready var _cities: CitiesView = %Cities
@onready var _buildings: BuildingsView = %Buildings
@onready var _armies: ArmiesView = %Armies
@onready var _highlight: HexHighlight = %Highlight
@onready var _fog: FogView = %Fog
@onready var _camera: WorldCamera = %WorldCamera
@onready var _input: WorldInput = %WorldInput
@onready var _interaction: WorldInteraction = %WorldInteraction
@onready var _hud: TurnHud = %TurnHud
@onready var _resource_bar: ResourceBar = %ResourceBar
@onready var _tile_panel: TilePanel = %TilePanel
@onready var _improvement_dialog: ImprovementDialog = %ImprovementDialog
@onready var _game_menu: GameMenu = %GameMenu
@onready var _camera_panel: CameraDebugPanel = %CameraDebugPanel
@onready var _forest_panel: ForestDebugPanel = %ForestDebugPanel
@onready var _atmosphere: WorldAtmosphere = %Atmosphere
@onready var _tech_dialog: TechDialog = %TechDialog
@onready var _battle_dialog: BattleDialog = %BattleDialog
@onready var _match_end_dialog: MatchEndDialog = %MatchEndDialog
@onready var _overlay: DebugOverlay = %DebugOverlay

const GRAPHICS_SHADOWS: StringName = &"shadows"
const GRAPHICS_ATMOSPHERE: StringName = &"atmosphere"
## Texts of the switches on the graphics page, by key.
const GRAPHICS_LABELS: Dictionary[StringName, String] = {
	GRAPHICS_SHADOWS: "Schatten",
	GRAPHICS_ATMOSPHERE: "Licht und Dunst",
	&"variation": "Feld-Abwechslung",
	&"decor": "Kleine Deko",
	&"water": "Wasserfläche",
	&"coast": "Sandstreifen",
	&"edge": "Kartenrand im Dunst",
	&"waterfall": "Wasserfall am Rand",
	&"wind": "Bäume im Wind",
}


func _ready() -> void:
	session = session_to_play if session_to_play != null else GameSession.start(_new_seed(), _placeholder_players(), map_size.map_radius())
	human_player_id = _first_human(session.state)
	_bot_runner = BotRunner.new(session)
	var map: HexMap = session.state.map
	# The set is shared between matches: start every one without gaps, as the switch shows.
	terrain_visuals.set_tile_gaps(false)
	terrain_visuals.set_forest_look(terrain_visuals.forest_tree_count(), 100)
	terrain_visuals.reset_effects()
	_world.show_map(map, terrain_visuals)
	_cities.setup(_world.layout, city_visuals)
	_buildings.setup(_world.layout, city_visuals)
	_armies.setup(_world.layout, army_visuals)
	_armies.sync(session.state, false)
	_highlight.setup(_world.layout, army_visuals.highlight_mesh())
	_fog.setup(_world.layout, terrain_visuals)
	_refresh_fog()
	_camera.configure(_world.world_radius(map))
	_atmosphere.follow(_camera)
	_focus_on_own_army()
	_input.setup(_camera, _world.layout, map)
	_interaction.setup(session, _highlight, army_visuals, human_player_id)
	_input.hex_tapped.connect(_interaction.on_hex_tapped)
	_hud.end_turn_pressed.connect(_on_end_turn_pressed)
	_hud.build_road_pressed.connect(_on_build_road_pressed)
	_hud.research_pressed.connect(func() -> void: _tech_dialog.show_for(session.state, human_player_id))
	_hud.subset_changed.connect(_interaction.set_subset)
	_hud.deselect_pressed.connect(_interaction.deselect)
	_hud.disband_chosen.connect(func(army_id: int, unit_indices: Array[int]) -> void:
		session.submit(DisbandUnitsCommand.create(human_player_id, army_id, unit_indices)))
	_hud.refill_pressed.connect(func() -> void:
		session.submit(RefillArmyCommand.create(human_player_id, _interaction.selected_army_id())))
	_tech_dialog.research_chosen.connect(func(tech_id: StringName) -> void:
		session.submit(StartResearchCommand.create(human_player_id, tech_id)))
	_interaction.selection_changed.connect(_on_selection_changed)
	_interaction.tile_tapped.connect(_on_tile_tapped)
	_tile_panel.build_chosen.connect(_on_build_chosen)
	_tile_panel.road_chosen.connect(func(hex: Vector2i) -> void:
		session.submit(BuildTileRoadCommand.create(human_player_id, hex)))
	_tile_panel.demolish_chosen.connect(func(hex: Vector2i) -> void:
		session.submit(DemolishBuildingCommand.create(human_player_id, hex)))
	_tile_panel.closed.connect(_on_tile_panel_closed)
	_tile_panel.upgrade_chosen.connect(_on_upgrade_chosen)
	_tile_panel.improvement_wanted.connect(_on_improvement_wanted)
	_tile_panel.building_upgrade_chosen.connect(func(hex: Vector2i) -> void:
		session.submit(UpgradeBuildingCommand.create(human_player_id, hex)))
	_tile_panel.train_chosen.connect(func(city_id: int, unit_type_id: StringName) -> void:
		session.submit(TrainUnitCommand.create(human_player_id, city_id, unit_type_id)))
	_tile_panel.training_cancelled.connect(func(city_id: int) -> void:
		session.submit(CancelTrainingCommand.create(human_player_id, city_id)))
	_tile_panel.repeat_chosen.connect(func(city_id: int, repeat: bool) -> void:
		session.submit(SetTrainingRepeatCommand.create(human_player_id, city_id, repeat)))
	_improvement_dialog.improvement_chosen.connect(_on_improvement_chosen)
	session.command_applied.connect(_on_command_applied)
	_battle_dialog.play_chosen.connect(_on_battle_play_chosen)
	_battle_dialog.compute_chosen.connect(_on_battle_compute_chosen)
	_battle_dialog.closed.connect(_on_battle_dialog_closed)
	_match_end_dialog.new_match_pressed.connect(_leave_match)
	_resource_bar.menu_pressed.connect(func() -> void: _game_menu.show_for(session.state))
	_game_menu.main_menu_pressed.connect(_leave_match)
	_game_menu.reveal_map_toggled.connect(_on_reveal_map_toggled)
	_game_menu.free_move_toggled.connect(_interaction.set_free_move)
	_game_menu.unlimited_resources_toggled.connect(_on_unlimited_resources_toggled)
	_game_menu.camera_sliders_toggled.connect(_camera_panel.set_shown)
	_game_menu.tile_gaps_toggled.connect(_on_tile_gaps_toggled)
	_game_menu.forest_sliders_toggled.connect(_forest_panel.set_shown)
	_forest_panel.setup(terrain_visuals.forest_tree_count())
	_forest_panel.forest_changed.connect(_on_forest_look_changed)
	_add_graphics_toggles()
	_camera_panel.setup(_camera.pitch_degrees, _camera.yaw_degrees)
	_camera_panel.angles_changed.connect(_camera.set_angles)
	_hud.show_state(session.state, human_player_id)
	_resource_bar.show_state(session.state, human_player_id)
	_refresh_bars()
	_connect_overlay()
	# Only runs while bots are at work.
	set_process(_bot_runner.has_work())


func _process(_delta: float) -> void:
	# The bots wait while the player reads about a battle.
	if _battle_dialog.is_open() or _battle_screen != null or _armies.is_walking(_watched_walk_army_id):
		return
	_watched_walk_army_id = WorldInteraction.NO_ARMY
	_run_bot_slice()


func _on_end_turn_pressed() -> void:
	session.submit(EndTurnCommand.create(human_player_id))


func _on_selection_changed(army_id: int) -> void:
	if army_id != WorldInteraction.NO_ARMY:
		_tile_panel.hide_panel()
	_refresh_bars()


## The player tapped a tile without giving an army an order: show what is there and what
## can be built there.
func _on_tile_tapped(hex: Vector2i) -> void:
	_tile_panel.show_tile(session.state, human_player_id, hex)
	if not _tile_panel.is_shown():
		_interaction.clear_marked_tile()
	_refresh_bars()


func _on_tile_panel_closed() -> void:
	_tile_panel.hide_panel()
	_interaction.deselect()
	_refresh_bars()


func _on_build_chosen(hex: Vector2i, building_id: StringName) -> void:
	session.submit(BuildOnTileCommand.create(human_player_id, hex, building_id))


func _on_upgrade_chosen(city_id: int) -> void:
	session.submit(UpgradeCityCommand.create(human_player_id, city_id))


func _on_improvement_wanted(city_id: int) -> void:
	var city: City = session.state.find_city(city_id)
	if city != null and city.owner_id == human_player_id:
		_improvement_dialog.show_for(session.state, city)


func _on_improvement_chosen(city_id: int, improvement_id: StringName) -> void:
	session.submit(ChooseImprovementCommand.create(human_player_id, city_id, improvement_id))


func _on_build_road_pressed() -> void:
	session.submit(BuildRoadCommand.create(human_player_id, _interaction.selected_army_id()))


## The human lets the open battle be computed. It ends with the same command a played battle
## will end with (ADR 0002).
func _on_battle_compute_chosen() -> void:
	if session.state.pending_battle != null:
		session.submit(AutoResolve.resolve(session.state))


## The human plays the open battle. The world map makes way for the battle screen, which
## hands back the result as the same command a computed battle ends with (ADR 0002).
func _on_battle_play_chosen() -> void:
	if session.state.pending_battle == null or _battle_screen != null:
		return
	# Battles at sea are only computed (ADR 0022); the dialog does not offer to play them.
	if SeaTravel.is_water(session.state, session.state.pending_battle.hex):
		return
	_battle_dialog.hide_for_battle()
	_set_world_shown(false)
	_battle_screen = battle_scene.instantiate()
	add_child(_battle_screen)
	_battle_screen.finished.connect(_on_battle_finished)
	_battle_screen.start(session.state, human_player_id)
	_atmosphere.follow(_battle_screen.camera())


func _on_battle_finished(command: BattleResolvedCommand) -> void:
	_battle_screen.queue_free()
	_battle_screen = null
	_atmosphere.follow(_camera)
	_set_world_shown(true)
	session.submit(command)


## Shows or hides everything that belongs to the world map, and its input with it.
func _set_world_shown(shown: bool) -> void:
	for node: Node3D in [_world, _cities, _buildings, _armies, _highlight, _fog]:
		node.visible = shown
	for control: Control in [_hud, _resource_bar, _tile_panel]:
		control.visible = shown
	_camera_panel.set_shown(shown and _game_menu.debug_toggle(GameMenu.CAMERA_TEXT).button_pressed)
	_forest_panel.set_shown(shown and _game_menu.debug_toggle(GameMenu.FOREST_TEXT).button_pressed)
	if not shown:
		_improvement_dialog.close()
		_game_menu.close()
		_tile_panel.close_menu()
		_tech_dialog.close()
	_camera.current = shown
	_input.set_process_unhandled_input(shown)


## Back to the main menu. Without an app around it (tests, the scene run on its own) there is
## no menu to go to, and a fresh match starts instead.
func _leave_match() -> void:
	if menu_requested.get_connections().is_empty():
		get_tree().reload_current_scene()
	else:
		menu_requested.emit()


func _on_battle_dialog_closed() -> void:
	set_process(_bot_runner.has_work())
	_show_match_end()


## Tells the player that the match is over, once nothing else is in front of it: the result
## of the deciding battle is read first.
func _show_match_end() -> void:
	if session.state.is_over and not _battle_dialog.is_open() and _battle_screen == null:
		_match_end_dialog.show_for(session.state, human_player_id)


func _on_command_applied(_command: Command, events: Array[GameEvent]) -> void:
	for event: GameEvent in events:
		_show_event(event)
	if _in_bot_slice:
		_view_stale = true
	else:
		_refresh_view()
		set_process(_bot_runner.has_work())
		_show_match_end()



## Starts whatever the view plays back for one event; everything else follows from the state.
func _show_event(event: GameEvent) -> void:
	if event is ArmyMovedEvent:
		# Walks start right away, so each army sets off with its own order.
		var moved: ArmyMovedEvent = event
		# Troops that split off are an army of their own from the moment they set out.
		var walker: Army = session.state.find_army(moved.army_id)
		if walker != null and _armies.figure(moved.army_id) == null and not moved.route.is_empty():
			_armies.appear(session.state, walker, moved.route[0])
		_armies.walk(moved.army_id, moved.route)
		# Also outside a bot slice: a bot that wins a battle advances when the human's dialog
		# hands in the result, and the other bots wait for that walk like for any other.
		if _is_bot_army(moved.army_id) and _player_can_watch(moved.route):
			_watched_walk_army_id = moved.army_id
	elif event is TroopsJoinedEvent:
		# Only what the player may see: their own troops, or everything in the debug view.
		var joined: TroopsJoinedEvent = event
		if joined.owner_id == human_player_id or _map_revealed:
			_armies.walk_joining(
				_player_index(joined.owner_id), joined.route, SeaTravel.is_water(session.state, joined.route[0])
			)
	elif event is RoadBuiltEvent:
		_roads_stale = true
	elif event is BuildingBuiltEvent:
		_forest_stale = _forest_stale or (event as BuildingBuiltEvent).forest_changed
	elif event is CityUpgradedEvent:
		# The human's upgrade is followed at once by the choice it earned.
		var upgraded: CityUpgradedEvent = event
		if upgraded.owner_id == human_player_id and upgraded.has_open_choice:
			_on_improvement_wanted(upgraded.city_id)
	elif event is BattleStartedEvent:
		# Battles among bots are computed by the bot runner and not shown.
		if session.state.pending_battle.involves_human(session.state):
			_battle_dialog.show_choice(session.state, human_player_id)
	elif event is BattleResolvedEvent:
		var resolved: BattleResolvedEvent = event
		if resolved.attacker_owner_id == human_player_id or resolved.defender_owner_id == human_player_id:
			_battle_dialog.show_result(resolved, human_player_id)


func _is_bot_army(army_id: int) -> bool:
	var army: Army = session.state.find_army(army_id)
	var owner: PlayerState = session.state.find_player(army.owner_id) if army != null else null
	return owner != null and owner.is_bot


## One frame's worth of bot orders, then one refresh of the view for all of them. Ends early
## when a bot army starts a walk the player can watch.
func _run_bot_slice() -> void:
	_slice_deadline_usec = Time.get_ticks_usec() + BOT_FRAME_BUDGET_USEC
	_in_bot_slice = true
	_bot_runner.run_slice(_bot_slice_is_over)
	_in_bot_slice = false
	if _view_stale:
		_refresh_view()
	set_process(_bot_runner.has_work())
	_show_match_end()


func _bot_slice_is_over() -> bool:
	return _watched_walk_army_id != WorldInteraction.NO_ARMY or Time.get_ticks_usec() >= _slice_deadline_usec


## True if any part of this walk lies in the human player's sight. Moves out of sight are not
## waited for, so far-away bots cost no time. The debug view of the whole map does not count
## as sight: it must not change how a bot turn plays out.
func _player_can_watch(route: Array[Vector2i]) -> bool:
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(session.state, human_player_id)
	for hex: Vector2i in route:
		if visible.has(hex):
			return true
	return false


## Brings everything on screen in line with the state.
func _refresh_view() -> void:
	_view_stale = false
	if _roads_stale:
		_roads_stale = false
		_world.refresh_roads(session.state.map, terrain_visuals)
	if _forest_stale:
		_forest_stale = false
		_world.refresh_forest(session.state.map, terrain_visuals)
	_armies.sync(session.state)
	_refresh_fog()
	_interaction.refresh()
	_hud.show_state(session.state, human_player_id)
	_resource_bar.show_state(session.state, human_player_id)
	if _tech_dialog.is_open():
		_tech_dialog.refresh(session.state, human_player_id)
	# What can be built on the shown tile may have changed: something was built, paid or taken.
	if _tile_panel.is_shown():
		_on_tile_tapped(_tile_panel.shown_hex())
	_refresh_bars()
	_keep_stockpile_filled()


## Decides what the bottom bar shows: the tile or city the player asked about, the selected
## own army, or "end turn" when nothing is selected.
func _refresh_bars() -> void:
	_hud.set_bar_shown(not _tile_panel.is_shown())
	var army_id: int = _interaction.selected_army_id()
	var army: Army = session.state.find_army(army_id)
	var is_own: bool = army != null and army.owner_id == human_player_id and session.state.current_player().id == human_player_id
	if not is_own:
		_hud.hide_army()
		return
	_hud.show_army(session.state, army, _interaction.subset())
	_hud.set_build_road_available(BuildRoadCommand.create(human_player_id, army_id).validate(session.state))
	if RefillArmyCommand.can_refill_here(session.state, army):
		var price: Dictionary[StringName, int] = RefillArmyCommand.cost(session.state, army)
		_hud.set_refill(true, TilePanel.amounts_text(price, session.state.rules.resources), session.state.stockpile_of(human_player_id).can_pay(price))
	else:
		_hud.set_refill(false)


## Redraws clouds, dimming, cities and enemy visibility from the human player's point of view.
func _refresh_fog() -> void:
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(session.state, human_player_id)
	# The debug view of the whole map shows every tile in full light, as if all were in sight.
	_world.apply_visibility(visible, 0.0 if _map_revealed else terrain_visuals.out_of_sight_dimming())
	_world.apply_exploration(session.state, human_player_id, _map_revealed)
	_fog.show_for(session.state, human_player_id)
	_fog.visible = not _map_revealed
	_armies.apply_visibility(session.state, human_player_id, visible, _map_revealed)
	_cities.sync(session.state, human_player_id, _map_revealed)
	_buildings.sync(session.state, human_player_id, _map_revealed)


func _on_unlimited_resources_toggled(enabled: bool) -> void:
	_unlimited_resources = enabled
	_keep_stockpile_filled()


## While "unlimited resources" is on: fills the human's stockpile again once it has dropped.
## It waits for the human's turn, like every order of the human.
func _keep_stockpile_filled() -> void:
	if not _unlimited_resources or not DebugFillStockpileCommand.is_needed(session.state, human_player_id):
		return
	var fill: DebugFillStockpileCommand = DebugFillStockpileCommand.create(human_player_id)
	if fill.validate(session.state):
		session.submit(fill)


## Debug: draws the tiles with or without the thin gap between them. The whole map is
## built again, which is fine for a switch pressed by hand.
func _on_tile_gaps_toggled(shown: bool) -> void:
	terrain_visuals.set_tile_gaps(shown)
	_world.show_map(session.state.map, terrain_visuals)
	_refresh_fog()


## Switches for the effects of the graphics trial, to compare with and without on the device.
func _add_graphics_toggles() -> void:
	_game_menu.add_graphics_toggle(GRAPHICS_SHADOWS, GRAPHICS_LABELS[GRAPHICS_SHADOWS], _atmosphere.shadows_on())
	_game_menu.add_graphics_toggle(GRAPHICS_ATMOSPHERE, GRAPHICS_LABELS[GRAPHICS_ATMOSPHERE], _atmosphere.look_on())
	for key: StringName in terrain_visuals.effect_keys():
		_game_menu.add_graphics_toggle(key, GRAPHICS_LABELS.get(key, String(key)), terrain_visuals.is_effect_on(key))
	_game_menu.graphics_toggled.connect(_on_graphics_toggled)


func _on_graphics_toggled(key: StringName, on: bool) -> void:
	match key:
		GRAPHICS_SHADOWS:
			_atmosphere.set_shadows(on)
		GRAPHICS_ATMOSPHERE:
			_atmosphere.set_look(on)
		_:
			# An effect of the terrain: the whole map is built again, which is fine for a
			# switch pressed by hand.
			terrain_visuals.set_effect(key, on)
			_world.show_map(session.state.map, terrain_visuals)
			_fog.setup(_world.layout, terrain_visuals)
			# Heights can change with an effect (the sea lies flat as one surface).
			_armies.sync(session.state, false)
			_refresh_fog()


## Debug: draws the forests with another number of trees or trees of another size.
func _on_forest_look_changed(tree_count: int, size_percent: int) -> void:
	terrain_visuals.set_forest_look(tree_count, size_percent)
	_world.refresh_forest(session.state.map, terrain_visuals)
	_refresh_fog()


func _on_reveal_map_toggled(revealed: bool) -> void:
	_map_revealed = revealed
	_refresh_fog()


func _focus_on_own_army() -> void:
	var own: Array[Army] = session.state.armies_of(human_player_id)
	if not own.is_empty():
		_camera.focus_on(_world.layout.to_world(own[0].hex))


func _connect_overlay() -> void:
	# The overlay removes itself in release builds.
	if is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
		_overlay.bind_session(session)
		_game_menu.status_toggled.connect(_overlay.set_status_shown)
		_input.hex_tapped.connect(_overlay.set_hovered_hex)
		_input.hex_hovered.connect(_overlay.set_hovered_hex)


func _player_index(player_id: int) -> int:
	for i: int in session.state.players.size():
		if session.state.players[i].id == player_id:
			return i
	return 0


static func _first_human(state: GameState) -> int:
	for player: PlayerState in state.players:
		if not player.is_bot:
			return player.id
	return state.players[0].id


## A fresh seed per start. Clock time is fine here: src/main is outside the simulation, and
## the seed is shown in the debug overlay so any map can be reproduced.
func _new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()


## One human and two bots until the new-game screen exists (Phase 3).
func _placeholder_players() -> Array[PlayerState]:
	return [
		PlayerState.create(1, "Spieler", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState]
