extends Node
## Entry point: starts a new match, shows its world map and runs the turn loop.
## Main menu, map size choice and loading saves follow in Phase 3; until then every start is a
## fresh match with one human and placeholder bots.

## The one place where the active looks are chosen (ADR 0006).
@export var terrain_visuals: TerrainVisualSet
@export var army_visuals: ArmyVisualSet
@export var battle_visuals: BattleVisualSet
@export var map_size: MapSizePreset

## How long the bots may think per frame. Their turns are spread over as many frames as they
## need, so the game keeps drawing (walking armies, camera) instead of freezing.
const BOT_FRAME_BUDGET_USEC: int = 4000

var session: GameSession
var human_player_id: int = 0
var _bot_runner: BotRunner
var _slice_deadline_usec: int = 0
## While a bot slice runs, the view is refreshed once at its end, not after every order.
var _in_bot_slice: bool = false
var _view_stale: bool = false
var _roads_stale: bool = false
## Debug view: clouds off and all armies shown. Changes what is drawn, never the game.
var _map_revealed: bool = false
## The bot army whose walk the player is watching; the bots wait until it has arrived, so
## their armies move one after another instead of all at once.
var _watched_walk_army_id: int = WorldInteraction.NO_ARMY

@onready var _world: WorldMapView = %WorldMap
@onready var _armies: ArmiesView = %Armies
@onready var _highlight: HexHighlight = %Highlight
@onready var _fog: FogView = %Fog
@onready var _camera: WorldCamera = %WorldCamera
@onready var _input: WorldInput = %WorldInput
@onready var _interaction: WorldInteraction = %WorldInteraction
@onready var _hud: TurnHud = %TurnHud
@onready var _overlay: DebugOverlay = %DebugOverlay
@onready var _choice: BattleChoice = %BattleChoice

## The battle the player is fighting right now, or null.
var _battle_screen: BattleScreen = null
var _battle_setup: BattleSetup = null


func _ready() -> void:
	session = GameSession.start(_new_seed(), _placeholder_players(), map_size.radius)
	human_player_id = _first_human(session.state)
	_bot_runner = BotRunner.new(session)
	var map: HexMap = session.state.map
	_world.show_map(map, terrain_visuals)
	_armies.setup(_world.layout, army_visuals)
	_armies.sync(session.state, false)
	_highlight.setup(_world.layout, army_visuals.highlight_mesh())
	_fog.setup(_world.layout, terrain_visuals)
	_refresh_fog()
	_camera.configure(_world.world_radius(map))
	_focus_on_own_army()
	_input.setup(_camera, _world.layout, map)
	_interaction.setup(session, _highlight, army_visuals, human_player_id)
	_input.hex_tapped.connect(_interaction.on_hex_tapped)
	_hud.end_turn_pressed.connect(_on_end_turn_pressed)
	_hud.build_road_pressed.connect(_on_build_road_pressed)
	_choice.play_chosen.connect(_play_battle)
	_choice.compute_chosen.connect(_compute_battle)
	_interaction.selection_changed.connect(func(_army_id: int) -> void: _refresh_build_road())
	session.command_applied.connect(_on_command_applied)
	_hud.show_state(session.state, human_player_id)
	_connect_overlay()
	# Only runs while bots are at work.
	set_process(_bot_runner.has_work())


func _process(_delta: float) -> void:
	if _armies.is_walking(_watched_walk_army_id):
		return
	_watched_walk_army_id = WorldInteraction.NO_ARMY
	_run_bot_slice()


func _on_end_turn_pressed() -> void:
	session.submit(EndTurnCommand.create(human_player_id))


func _on_build_road_pressed() -> void:
	session.submit(BuildRoadCommand.create(human_player_id, _interaction.selected_army_id()))


func _on_command_applied(_command: Command, events: Array[GameEvent]) -> void:
	for event: GameEvent in events:
		_show_event(event)
	if _in_bot_slice:
		_view_stale = true
	else:
		_refresh_view()
		set_process(_bot_runner.has_work())


## What the view does about a single event, beyond the general refresh.
func _show_event(event: GameEvent) -> void:
	if event is ArmyMovedEvent:
		# Walks start right away, so each army sets off with its own order.
		var moved: ArmyMovedEvent = event
		_armies.walk(moved.army_id, moved.route)
		if _in_bot_slice and _player_can_watch(moved.route):
			_watched_walk_army_id = moved.army_id
	elif event is RoadBuiltEvent:
		_roads_stale = true
	elif event is BattleStartedEvent:
		# Deferred: the battle's result is a command of its own, and this one is still being
		# announced.
		var started: BattleStartedEvent = event
		if started.attacker_owner_id == human_player_id or started.defender_owner_id == human_player_id:
			_ask_about_battle.call_deferred(started.attacker_owner_id == human_player_id)
		else:
			_resolve_battle.call_deferred()
	elif event is BattleResolvedEvent:
		_hud.show_battle_report(event, human_player_id)


## Ends the open battle by computing it (auto-resolve, ADR 0010).
func _resolve_battle() -> void:
	if session.state.pending_battle != null:
		session.submit(BattleSetup.auto_resolve(session.state))


## The player is part of the open battle: fight it or have it computed (concept decision 3).
func _ask_about_battle(attacking: bool) -> void:
	_set_world_active(false)
	_choice.ask(attacking)


func _compute_battle() -> void:
	_set_world_active(true)
	_resolve_battle()


## Opens the battle view over the world map. The match waits for its result.
func _play_battle() -> void:
	var state: GameState = session.state
	var attacker: Army = state.find_army(state.pending_battle.attacker_army_id)
	var defender: Army = state.find_army(state.pending_battle.defender_army_id)
	var human_side: int = BattleSim.ATTACKER if attacker.owner_id == human_player_id else BattleSim.DEFENDER
	_battle_setup = BattleSetup.create(state)
	_battle_screen = BattleScreen.new()
	_battle_screen.name = "BattleScreen"
	add_child(_battle_screen)
	_set_world_visible(false)
	_battle_screen.start(
		_battle_setup, human_side, battle_visuals,
		[_player_index(attacker.owner_id), _player_index(defender.owner_id)] as Array[int]
	)
	_battle_screen.closed.connect(_on_battle_closed)


## The player has seen the result: write it back and return to the world map.
func _on_battle_closed() -> void:
	var result: BattleResolvedCommand = _battle_setup.result_command(session.state)
	remove_child(_battle_screen)
	_battle_screen.queue_free()
	_battle_screen = null
	_battle_setup = null
	_set_world_visible(true)
	_camera.current = true
	_set_world_active(true)
	session.submit(result)


## Switches the world map's input and buttons on or off (off while a battle is decided).
func _set_world_active(active: bool) -> void:
	_input.set_process_unhandled_input(active)
	_hud.visible = active


func _set_world_visible(shown: bool) -> void:
	_world.visible = shown
	_armies.visible = shown
	_highlight.visible = shown
	_fog.visible = shown and not _map_revealed


func _player_index(player_id: int) -> int:
	for i: int in session.state.players.size():
		if session.state.players[i].id == player_id:
			return i
	return 0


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
	_armies.sync(session.state)
	_refresh_fog()
	_interaction.refresh()
	_hud.show_state(session.state, human_player_id)
	_refresh_build_road()


func _refresh_build_road() -> void:
	var army_id: int = _interaction.selected_army_id()
	var possible: bool = army_id != WorldInteraction.NO_ARMY and BuildRoadCommand.create(human_player_id, army_id).validate(session.state)
	_hud.set_build_road_available(possible)


## Redraws clouds, dimming and enemy visibility from the human player's point of view.
func _refresh_fog() -> void:
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(session.state, human_player_id)
	_world.apply_visibility(visible, terrain_visuals.out_of_sight_dimming())
	_fog.show_for(session.state, human_player_id)
	_fog.visible = not _map_revealed
	_armies.apply_visibility(session.state, human_player_id, visible, _map_revealed)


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
		_overlay.reveal_map_toggled.connect(_on_reveal_map_toggled)
		_overlay.free_move_toggled.connect(_interaction.set_free_move)
		_input.hex_tapped.connect(_overlay.set_hovered_hex)
		_input.hex_hovered.connect(_overlay.set_hovered_hex)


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
