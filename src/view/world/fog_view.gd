class_name FogView
extends MultiMeshInstance3D
## Clouds over every tile the viewing player has not explored yet (ADR 0007). One MultiMesh,
## rebuilt only when the explored area grew; asking again without news costs nothing.
##
## The cloud cover does not end at the map's edge in a straight line: a few rings of clouds
## lie beyond it, thinning out towards the open sea. Such a cloud stays as long as map tiles
## near it are unexplored, and goes once they all are.

## Per-tile height variation of the cloud tops, so the layer looks puffy instead of flat.
const PUFF_STEPS: int = 4
const PUFF_STEP_HEIGHT: float = 0.05
## Share of the places that hold a cloud, in percent, for the first ring beyond the map, the
## second, and so on: the cover frays out.
const FRINGE_PERCENTS: Array[int] = [85, 60, 35]

var _layout: HexLayout
var _height: float = 0.0
var _clouded: Array[Vector2i] = []
## Places beyond the map that hold a cloud right now.
var _fringe: Array[Vector2i] = []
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
	_fringe = _fringe_clouds(state, player_id)
	var all: Array[Vector2i] = _clouded + _fringe
	multimesh.instance_count = all.size()
	for i: int in all.size():
		var hex: Vector2i = all[i]
		var lift: float = _height + _puff(hex) * PUFF_STEP_HEIGHT
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _layout.to_world(hex) + Vector3(0, lift, 0)))


## The clouds beyond the map's edge. A place `ring` rings out belongs to the map tiles within
## `ring` + 1 tiles of it: while one of them is unexplored its cloud stays, so the cover
## shrinks back as the player uncovers the edge.
func _fringe_clouds(state: GameState, player_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for ring: int in range(1, FRINGE_PERCENTS.size() + 1):
		for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, state.map.radius + ring):
			if not has_fringe_cloud(hex, ring):
				continue
			for near: Vector2i in HexMath.within(hex, ring + 1):
				if state.map.contains(near) and not FogOfWar.is_explored(state, player_id, near):
					result.append(hex)
					break
	return result


## Whether the place `ring` rings beyond the map holds a cloud at all. Fixed per place from
## its coordinates: purely cosmetic, so not from GameRng.
static func has_fringe_cloud(hex: Vector2i, ring: int) -> bool:
	if ring < 1 or ring > FRINGE_PERCENTS.size():
		return false
	return posmod(hex.x * 73 + hex.y * 151 + hex.x * hex.y * 7, 100) < FRINGE_PERCENTS[ring - 1]


## A fixed step per tile from its coordinates. Purely cosmetic, so not from GameRng.
static func _puff(hex: Vector2i) -> int:
	return posmod(hex.x * 5 + hex.y * 11 + hex.x * hex.y, PUFF_STEPS)


## The tiles under clouds (readable without a renderer, for tests).
func clouded() -> Array[Vector2i]:
	return _clouded.duplicate()


## The places beyond the map that hold a cloud (for tests).
func fringe() -> Array[Vector2i]:
	return _fringe.duplicate()
