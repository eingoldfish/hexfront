class_name FogView
extends MultiMeshInstance3D
## Clouds over every tile the viewing player has not explored yet (ADR 0007). One MultiMesh,
## rebuilt only when the explored area grew; asking again without news costs nothing.
##
## The cloud cover does not end at the map's edge. Its rim follows the map's hexagon at a
## distance, straight along the sides and gently rounded at the corners instead of ending in
## points. That distance changes around the map, so the rim bulges out here and draws back
## there, slightly ragged and with a few loose puffs beyond it.
## A cloud out there belongs to the stretch of the map's edge nearest to
## it: it stays while tiles there are unexplored and goes once they all are.

## Per-tile height variation of the cloud tops, so the layer looks puffy instead of flat.
const PUFF_STEPS: int = 4
const PUFF_STEP_HEIGHT: float = 0.05
## How far beyond the map's edge the cloud cover reaches, as the crow flies and in tiles
## (see crow_point): at least, and at most where it bulges out furthest.
const FRINGE_MIN_REACH: float = 1.5
const FRINGE_MAX_REACH: float = 4.5
## The corners of the rim are rounded as if the map's corners were cut off by this many
## tiles: the bigger, the rounder. 0 would leave only the rounding the reach itself gives.
const FRINGE_CORNER_ROUNDING: float = 4.0
## The cover never bulges out at a corner of the map: there it reaches at most this far, and
## the bulges fade in towards the middle of the sides. A bulge on a corner would be a spike.
const FRINGE_CORNER_REACH: float = 2.0
## The bulges: waves around the map as (how many around the whole map, share of the depth).
## A few long ones for the big shapes, shorter ones for detail. The shares add up to 1.
const FRINGE_WAVES: Array[Vector2] = [Vector2(3, 0.4), Vector2(5, 0.25), Vector2(9, 0.2), Vector2(17, 0.15)]
## The rim is slightly ragged: single places sit up to this many tiles inside or outside it.
const FRINGE_RIM_JITTER: float = 0.5
## Loose puffs drift up to this many tiles beyond the rim, on this share of the places.
const FRINGE_PUFF_REACH: float = 2.0
const FRINGE_PUFF_PERCENT: int = 6
## A hexagon's sides lie this share of its corner distance from its centre (sqrt(3)/2).
const APOTHEM: float = 0.8660254
## A cloud beyond the map goes once the map tiles this close to its nearest edge tile are
## all explored.
const FRINGE_ANCHOR_RADIUS: int = 2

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
	# The clouds stand for what is not known: they cast no shadow on what is.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


## The clouds beyond the map's edge that still have unexplored map tiles near them.
func _fringe_clouds(state: GameState, player_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var radius: int = state.map.radius
	var seed_value: int = state.rng.get_seed() if state.rng != null else 0
	for ring: int in range(1, fringe_ring_limit(radius) + 1):
		for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, radius + ring):
			if not has_fringe_cloud(hex, radius, seed_value):
				continue
			for near: Vector2i in anchor_tiles(hex, radius):
				if state.map.contains(near) and not FogOfWar.is_explored(state, player_id, near):
					result.append(hex)
					break
	return result


## No cloud lies more rings beyond a map than this. Straight off a side one ring is the
## shortest step outwards, hence the division.
static func fringe_ring_limit(_radius: int) -> int:
	return ceili((FRINGE_MAX_REACH + FRINGE_PUFF_REACH + FRINGE_RIM_JITTER) / APOTHEM)


## Where `hex` lies as the crow flies, in tiles along the direction of a corner of the map:
## the corner tile of a map of radius 10 lies at (10, 0), the middle of a side about 8.7 away.
static func crow_point(hex: Vector2i) -> Vector2:
	return Vector2(hex.x + hex.y * 0.5, hex.y * 1.5 / HexLayout.SQRT3)


## How far `hex` lies beyond the edge of a map of `radius`, as the crow flies: straight off a
## side it is the distance to that side; around a corner the distance is taken to a rounded
## corner, so places at the same distance form a hexagon with soft corners, not with points.
static func beyond_edge(hex: Vector2i, radius: int) -> float:
	# The distance to a smaller hexagon inside the map, less what that one lies inside.
	var inner_apothem: float = maxf(radius - FRINGE_CORNER_ROUNDING, 0.0) * APOTHEM
	var inset: float = radius * APOTHEM - inner_apothem
	return _distance_to_hexagon(crow_point(hex), inner_apothem) - inset


## Distance from `point` to a regular hexagon around the origin with corners on the x axis
## and sides `apothem` away; negative inside. (After Inigo Quilez' hexagon distance.)
static func _distance_to_hexagon(point: Vector2, apothem: float) -> float:
	var p: Vector2 = point.abs()
	var k: Vector2 = Vector2(-APOTHEM, 0.5)
	p -= 2.0 * minf(k.dot(p), 0.0) * k
	var half_side: float = apothem / HexLayout.SQRT3
	p -= Vector2(clampf(p.x, -half_side, half_side), apothem)
	return p.length() * signf(p.y)


## Whether the place `hex` beyond a map of `radius` holds a cloud at all. The shape is fixed
## per match from its seed and the coordinates: purely cosmetic, so not from GameRng.
static func has_fringe_cloud(hex: Vector2i, radius: int, seed_value: int) -> bool:
	var ring: int = HexMath.distance(HexMap.ORIGIN, hex) - radius
	if ring < 1 or ring > fringe_ring_limit(radius):
		return false
	var reach: float = fringe_reach(hex, seed_value)
	var distance: float = beyond_edge(hex, radius)
	# Slightly ragged: each place sits a little inside or outside the smooth line.
	var jitter: float = (_hash_percent(hex, 73, 151) / 100.0 * 2.0 - 1.0) * FRINGE_RIM_JITTER
	if distance + jitter <= reach:
		return true
	return distance <= reach + FRINGE_PUFF_REACH and _hash_percent(hex, 31, 197) < FRINGE_PUFF_PERCENT


## How many tiles beyond the map's edge the cloud cover reaches in the direction of `hex`: a smooth curve around the map made of a few waves, so it bulges out here and draws
## back there.
static func fringe_reach(hex: Vector2i, seed_value: int) -> float:
	# The direction as seen on screen: axial coordinates laid out like the tiles.
	var angle: float = atan2(hex.y * 1.5, hex.x * HexLayout.SQRT3 + hex.y * HexLayout.SQRT3 * 0.5)
	var depth: float = 0.0
	for i: int in FRINGE_WAVES.size():
		# Each wave starts somewhere else, and elsewhere in every match.
		var phase: float = float(posmod(seed_value * (7919 + i * 104729) + i * 977, 6283)) / 1000.0
		depth += (0.5 + 0.5 * sin(angle * FRINGE_WAVES[i].x + phase)) * FRINGE_WAVES[i].y
	var reach: float = lerpf(FRINGE_MIN_REACH, FRINGE_MAX_REACH, depth)
	# How close the direction is to a corner of the map: 1 straight through a corner, 0
	# through the middle of a side. Squared twice, so only the corners themselves are held.
	var corner: float = pow(cos(angle * 3.0), 4.0)
	return lerpf(reach, minf(reach, FRINGE_CORNER_REACH), corner)


## The map tiles a cloud beyond the edge belongs to: those around the edge tile nearest to it.
static func anchor_tiles(hex: Vector2i, radius: int) -> Array[Vector2i]:
	return HexMath.within(_nearest_edge_tile(hex, radius), FRINGE_ANCHOR_RADIUS)


## The tile on the map's outermost ring in the direction of `hex`.
static func _nearest_edge_tile(hex: Vector2i, radius: int) -> Vector2i:
	var distance: int = HexMath.distance(HexMap.ORIGIN, hex)
	if distance <= radius or distance == 0:
		return hex
	# Scale the cube coordinates down to the edge and round to the nearest hex.
	var scale: float = float(radius) / float(distance)
	var q: float = hex.x * scale
	var r: float = hex.y * scale
	var s_axis: float = -q - r
	var rq: float = roundf(q)
	var rr: float = roundf(r)
	var rs: float = roundf(s_axis)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - s_axis):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - s_axis):
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


## A fixed number from 0 to 99 per place.
static func _hash_percent(hex: Vector2i, a: int, b: int) -> int:
	return posmod(hex.x * a + hex.y * b + hex.x * hex.y * 7 + (hex.x * hex.x) * 3, 100)


## A fixed step per tile from its coordinates. Purely cosmetic, so not from GameRng.
static func _puff(hex: Vector2i) -> int:
	return posmod(hex.x * 5 + hex.y * 11 + hex.x * hex.y, PUFF_STEPS)


## The tiles under clouds (readable without a renderer, for tests).
func clouded() -> Array[Vector2i]:
	return _clouded.duplicate()


## The places beyond the map that hold a cloud (for tests).
func fringe() -> Array[Vector2i]:
	return _fringe.duplicate()
