class_name DebugOverlay
extends CanvasLayer
## On-screen debug info for playtests on the phone: FPS, seed, turn, hovered hex and the
## device setup (renderer, resolution). Only in debug builds; release builds remove it.
##
## The "free move" button lets a tap put the selected army, own or bot, on any free tile it
## could stand on (DebugMoveArmyCommand).
##
## The "reveal map" button lifts the fog on screen only, to watch what the bots do. The game
## itself does not change: nothing is explored, and moves follow the normal rules.
##
## Reads the GameSession, never changes it (CLAUDE.md rule 2). Refreshes a few times per
## second instead of every frame, so _process allocates nothing on most frames.

const UPDATE_INTERVAL_SEC: float = 0.5
const TOGGLE_ACTION: StringName = &"toggle_debug_overlay"
const NO_VALUE: String = "–"

## The tester switched the debug view of the whole map on or off.
signal reveal_map_toggled(revealed: bool)
## The tester switched "move own armies anywhere" on or off.
signal free_move_toggled(enabled: bool)

var _session: GameSession = null
var _has_hovered_hex: bool = false
var _hovered_hex: Vector2i = Vector2i.ZERO
var _build_info: String = ""
var _since_refresh: float = 0.0

@onready var _label: Label = %InfoLabel
@onready var _reveal_button: Button = %RevealMapButton
@onready var _free_move_button: Button = %FreeMoveButton


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	_build_info = build_info_line(
		String(ProjectSettings.get_setting("application/config/version", "")),
		Engine.get_version_info(),
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name()
	)
	_reveal_button.toggled.connect(func(pressed: bool) -> void: reveal_map_toggled.emit(pressed))
	_free_move_button.toggled.connect(func(pressed: bool) -> void: free_move_toggled.emit(pressed))
	refresh()


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= UPDATE_INTERVAL_SEC:
		_since_refresh = 0.0
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(TOGGLE_ACTION):
		visible = not visible
		refresh()
		get_viewport().set_input_as_handled()


## Shows this session's seed, turn and current player. Pass null to unbind.
func bind_session(session: GameSession) -> void:
	if _session != null and _session.command_applied.is_connected(_on_command_applied):
		_session.command_applied.disconnect(_on_command_applied)
	_session = session
	if _session != null:
		_session.command_applied.connect(_on_command_applied)
	refresh()


func is_map_revealed() -> bool:
	return _reveal_button != null and _reveal_button.button_pressed


## Called by the world map (Phase 1) with the hex under the pointer or last touch.
func set_hovered_hex(hex: Vector2i) -> void:
	_has_hovered_hex = true
	_hovered_hex = hex


func clear_hovered_hex() -> void:
	_has_hovered_hex = false


func refresh() -> void:
	if not visible or _label == null:
		return
	_label.text = build_text(
		roundi(Engine.get_frames_per_second()),
		_session,
		_has_hovered_hex,
		_hovered_hex,
		DisplayServer.window_get_size(),
		_build_info
	)


func _on_command_applied(_command: Command, _events: Array[GameEvent]) -> void:
	refresh()


## Pure text building, separated from the node so it is unit-testable.
static func build_text(
	fps: int,
	session: GameSession,
	has_hex: bool,
	hex: Vector2i,
	screen_size: Vector2i,
	build_info: String
) -> String:
	# Few, short lines: the overlay must not cover the map on a phone.
	var lines: PackedStringArray = []
	var match_text: String = "Seed %s · Turn %s" % [NO_VALUE, NO_VALUE]
	if session != null:
		var state: GameState = session.state
		var player_text: String = NO_VALUE
		if not state.players.is_empty():
			var player: PlayerState = state.current_player()
			player_text = "%d %s%s" % [player.id, player.display_name, " (bot)" if player.is_bot else ""]
		match_text = "Seed %d · Turn %d · Player %s" % [state.rng.get_seed(), state.turn, player_text]
	lines.append("FPS %d · %dx%d · %s" % [fps, screen_size.x, screen_size.y, match_text])
	var hex_text: String = "q=%d r=%d" % [hex.x, hex.y] if has_hex else NO_VALUE
	if has_hex and session != null:
		hex_text += terrain_text(session.state, hex) + city_text(session.state, hex)
	lines.append("Hex %s" % hex_text)
	lines.append(build_info)
	return "\n".join(lines)


## The terrain of the tile: climate, relief, and forest or road if it has them. A debug
## aid, so it also tells about tiles the player has not explored.
static func terrain_text(state: GameState, hex: Vector2i) -> String:
	if state.map == null or not state.map.contains(hex):
		return ""
	var parts: PackedStringArray = [state.map.get_climate(hex).display_name, state.map.get_relief(hex).display_name]
	if state.map.has_forest(hex):
		parts.append("Forest")
	if state.map.has_road(hex):
		parts.append("Road")
	return " · " + ", ".join(parts)


## What the tile has to do with a city: the city standing on it, or whose territory it is.
## A debug aid, so it also tells about tiles the player has not explored.
static func city_text(state: GameState, hex: Vector2i) -> String:
	if state.map == null:
		return ""
	var city: City = state.city_at(hex)
	if city != null:
		var owner_text: String = "neutral" if city.is_neutral() else "player %d" % city.owner_id
		return " · %s %d (%s, level %d)" % ["Capital" if city.is_capital else "City", city.id, owner_text, city.level]
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	return " · territory of city %d" % owners[hex] if owners.has(hex) else ""


static func build_info_line(
	game_version: String, engine_version: Dictionary, rendering_method: String, driver: String
) -> String:
	return "Hexfront %s · Godot %d.%d.%d · %s/%s" % [
		game_version,
		int(engine_version.get("major", 0)),
		int(engine_version.get("minor", 0)),
		int(engine_version.get("patch", 0)),
		rendering_method,
		driver,
	]
