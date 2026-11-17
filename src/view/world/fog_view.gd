class_name FogView
extends MultiMeshInstance3D
## Clouds over every tile the viewing player has not explored yet (ADR 0007). One MultiMesh,
## rebuilt only when the explored area grew; asking again without news costs nothing.

## Per-tile height variation of the cloud tops, so the layer looks puffy instead of flat.
const PUFF_STEPS: int = 4
const PUFF_STEP_HEIGHT: float = 0.05

var _layout: HexLayout
var _height: float = 0.0
var _clouded: Array[Vector2i] = []
## What the clouds currently show, to skip rebuilding when nothing changed.
var _shown_player: int = -1
var _shown_explored: int = -1
## How often the clouds were rebuilt (for tests: unchanged fog must not be rebuilt).
var rebuild_count: int = 0


func setup(layout: HexLayout, visuals: TerrainVisualSet) -> void:
	_layout = layout
	_height = visuals.cloud_height()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = visuals.cloud_mesh()
	_shown_player = -1
	_shown_explored = -1


## Covers exactly the map tiles the player has not explored.
func show_for(state: GameState, player_id: int) -> void:
	var tiles: ExploredTiles = state.explored.get(player_id)
	var explored: int = tiles.explored_count() if tiles != null else 0
	if player_id == _shown_player and explored == _shown_explored:
		return
	_shown_player = player_id
	_shown_explored = explored
	rebuild_count += 1
	_clouded.clear()
	for hex: Vector2i in state.map.all_hexes():
		if not FogOfWar.is_explored(state, player_id, hex):
			_clouded.append(hex)
	multimesh.instance_count = _clouded.size()
	for i: int in _clouded.size():
		var hex: Vector2i = _clouded[i]
		var lift: float = _height + _puff(hex) * PUFF_STEP_HEIGHT
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _layout.to_world(hex) + Vector3(0, lift, 0)))


## A fixed step per tile from its coordinates. Purely cosmetic, so not from GameRng.
static func _puff(hex: Vector2i) -> int:
	return posmod(hex.x * 5 + hex.y * 11 + hex.x * hex.y, PUFF_STEPS)


## The tiles under clouds (readable without a renderer, for tests).
func clouded() -> Array[Vector2i]:
	return _clouded.duplicate()
