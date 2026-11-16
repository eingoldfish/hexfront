extends Node
## Entry point: starts a new match, shows its world map and runs the turn loop.
## Main menu, map size choice and loading saves follow in Phase 3; until then every start is a
## fresh match with one human and placeholder bots.

## The one place where the active looks are chosen (ADR 0006).
@export var terrain_visuals: TerrainVisualSet
@export var army_visuals: ArmyVisualSet
@export var map_size: MapSizePreset

## Bots never need more than one pass per player; this only guards against an endless loop.
const MAX_BOT_COMMANDS_PER_ROUND: int = 1000

var session: GameSession
var human_player_id: int = 0
var _bots: Dictionary[int, ExplorerBot] = {}

@onready var _world: WorldMapView = %WorldMap
@onready var _armies: ArmiesView = %Armies
@onready var _highlight: HexHighlight = %Highlight
@onready var _fog: FogView = %Fog
@onready var _camera: WorldCamera = %WorldCamera
@onready var _input: WorldInput = %WorldInput
@onready var _interaction: WorldInteraction = %WorldInteraction
@onready var _hud: TurnHud = %TurnHud
@onready var _overlay: DebugOverlay = %DebugOverlay


func _ready() -> void:
	session = GameSession.start(_new_seed(), _placeholder_players(), map_size.radius)
	human_player_id = _first_human(session.state)
	for player: PlayerState in session.state.players:
		if player.is_bot:
			_bots[player.id] = ExplorerBot.new(player.id)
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
	_interaction.selection_changed.connect(func(_army_id: int) -> void: _refresh_build_road())
	session.command_applied.connect(_on_command_applied)
	_hud.show_state(session.state, human_player_id)
	_connect_overlay()


func _on_end_turn_pressed() -> void:
	session.submit(EndTurnCommand.create(human_player_id))


func _on_build_road_pressed() -> void:
	session.submit(BuildRoadCommand.create(human_player_id, _interaction.selected_army_id()))


func _on_command_applied(command: Command) -> void:
	if command is MoveArmyCommand:
		var move: MoveArmyCommand = command
		_armies.walk(move.army_id, move.route)
	if command is BuildRoadCommand:
		_world.refresh_roads(session.state.map, terrain_visuals)
	_armies.sync(session.state)
	_refresh_fog()
	_interaction.refresh()
	_hud.show_state(session.state, human_player_id)
	_refresh_build_road()
	if session.state.current_player().is_bot:
		# Deferred: let this command's signal finish before the bot submits the next one.
		_run_bots.call_deferred()


## Lets every bot in a row take its turn, one command at a time, until a human is next.
func _run_bots() -> void:
	var budget: int = MAX_BOT_COMMANDS_PER_ROUND
	while session.state.current_player().is_bot and budget > 0:
		var bot: ExplorerBot = _bots[session.state.current_player().id]
		var command: Command = bot.next_command(session.state)
		if command == null:
			push_error("Bot %d produced no command; stopping the bot loop." % bot.player_id)
			return
		session.submit(command)
		budget -= 1


func _refresh_build_road() -> void:
	var army_id: int = _interaction.selected_army_id()
	var possible: bool = army_id != WorldInteraction.NO_ARMY and BuildRoadCommand.create(human_player_id, army_id).validate(session.state)
	_hud.set_build_road_available(possible)


## Redraws clouds, dimming and enemy visibility from the human player's point of view.
func _refresh_fog() -> void:
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(session.state, human_player_id)
	_world.apply_visibility(visible, terrain_visuals.out_of_sight_dimming())
	_fog.show_for(session.state, human_player_id)
	_armies.apply_visibility(session.state, human_player_id, visible)


func _focus_on_own_army() -> void:
	var own: Array[Army] = session.state.armies_of(human_player_id)
	if not own.is_empty():
		_camera.focus_on(_world.layout.to_world(own[0].hex))


func _connect_overlay() -> void:
	# The overlay removes itself in release builds.
	if is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
		_overlay.bind_session(session)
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
