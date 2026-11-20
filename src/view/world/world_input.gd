class_name WorldInput
extends CameraGestures
## Input on the world map: the shared camera gestures, with taps and hovering turned into
## hexes. Everything else only sees the signals.

signal hex_tapped(hex: Vector2i)
signal hex_hovered(hex: Vector2i)

var _layout: HexLayout
var _map: HexMap
var _has_hovered: bool = false
var _last_hovered: Vector2i = Vector2i.ZERO


## How far around the tile found on the flat ground a tap looks for the tile really meant.
const PICK_RADIUS: int = 1


func setup(camera: WorldCamera, layout: HexLayout, map: HexMap) -> void:
	use_camera(camera)
	_layout = layout
	_map = map


## The hex under a screen position. Can lie off the map; check with HexMap.contains().
func hex_at(screen_point: Vector2) -> Vector2i:
	var flat: Vector2i = _layout.from_world(_camera.ground_point_at(screen_point))
	if _layout.heights.is_empty():
		return flat
	# Tiles are drawn at different heights, so the tile on the flat ground can be the one
	# behind the tile that was meant. Of the tiles around, the one whose top the tap really
	# lies on wins; the highest of them, as it is drawn in front.
	var hit: Vector2i = flat
	var hit_height: float = -INF
	for candidate: Vector2i in HexMath.within(flat, PICK_RADIUS):
		var height: float = _layout.height_of(candidate)
		if height > hit_height and _layout.from_world(_camera.ground_point_at(screen_point, height)) == candidate:
			hit = candidate
			hit_height = height
	return hit


func _tapped(screen_point: Vector2) -> void:
	var hex: Vector2i = hex_at(screen_point)
	if _map.contains(hex):
		hex_tapped.emit(hex)


func _hovered(screen_point: Vector2) -> void:
	var hex: Vector2i = hex_at(screen_point)
	if not _map.contains(hex):
		return
	if not _has_hovered or hex != _last_hovered:
		_has_hovered = true
		_last_hovered = hex
		hex_hovered.emit(hex)
