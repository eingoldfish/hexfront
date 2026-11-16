extends Node
## Entry point: starts a new match and shows its world map. Main menu, map size choice and
## loading saves follow in Phase 3; until then every start is a fresh match.

## The one place where the active terrain look is chosen (ADR 0006).
@export var terrain_visuals: TerrainVisualSet
@export var map_size: MapSizePreset

var session: GameSession

@onready var _world: WorldMapView = %WorldMap
@onready var _camera: WorldCamera = %WorldCamera
@onready var _input: WorldInput = %WorldInput
@onready var _overlay: DebugOverlay = %DebugOverlay


func _ready() -> void:
	session = GameSession.start(_new_seed(), _placeholder_players(), map_size.radius)
	var map: HexMap = session.state.map
	_world.show_map(map, terrain_visuals)
	_camera.configure(_world.world_radius(map))
	_input.setup(_camera, _world.layout, map)
	# The overlay removes itself in release builds.
	if is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
		_overlay.bind_session(session)
		_input.hex_tapped.connect(_overlay.set_hovered_hex)
		_input.hex_hovered.connect(_overlay.set_hovered_hex)


## A fresh seed per start. Clock time is fine here: src/main is outside the simulation, and
## the seed is shown in the debug overlay so any map can be reproduced.
func _new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()


## One human and two bots until the new-game screen exists (Phase 3).
func _placeholder_players() -> Array[PlayerState]:
	return [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState]
