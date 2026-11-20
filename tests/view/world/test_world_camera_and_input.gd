extends GutTest

const WORLD_RADIUS: float = 20.0

var _camera: WorldCamera
var _input: WorldInput
var _map: HexMap
var _layout: HexLayout = HexLayout.new()


func before_each() -> void:
	_camera = WorldCamera.new()
	add_child_autofree(_camera)
	_camera.current = true
	_camera.configure(WORLD_RADIUS)
	_map = HexMap.create(10, TerrainCatalog.load_default())
	_input = WorldInput.new()
	add_child_autofree(_input)
	_input.setup(_camera, _layout, _map)


func _screen_center() -> Vector2:
	return _camera.get_viewport().get_visible_rect().size * 0.5


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _drag(index: int, position: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	return event


func test_camera_is_orthographic_and_tilted() -> void:
	assert_eq(_camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
	assert_almost_eq(_camera.rotation_degrees.x, -_camera.pitch_degrees, 0.01)
	assert_almost_eq(_camera.rotation_degrees.y, 0.0, 0.01)


func test_screen_centre_looks_at_focus() -> void:
	assert_almost_eq(_camera.ground_point_at(_screen_center()), _camera.focus, Vector3.ONE * 0.01)


func test_zoom_is_clamped() -> void:
	_camera.zoom_at(0.0001, _screen_center())
	assert_almost_eq(_camera.size, _camera.min_view_size, 0.001)
	_camera.zoom_at(10000.0, _screen_center())
	assert_almost_eq(_camera.size, _camera.max_view_size(), 0.001)


func test_zoom_keeps_point_under_finger() -> void:
	var finger: Vector2 = _screen_center() + Vector2(120, -60)
	var before: Vector3 = _camera.ground_point_at(finger)
	_camera.zoom_at(0.7, finger)
	assert_almost_eq(_camera.ground_point_at(finger), before, Vector3.ONE * 0.01)


func test_pan_moves_ground_with_finger_and_stays_on_map() -> void:
	var finger: Vector2 = _screen_center()
	var under_finger: Vector3 = _camera.ground_point_at(finger)
	_camera.pan_pixels(Vector2(50, 30))
	# The ground point that was under the finger is now under the moved finger.
	assert_almost_eq(_camera.ground_point_at(finger + Vector2(50, 30)), under_finger, Vector3.ONE * 0.01)
	_camera.pan_pixels(Vector2(-1000000, 0))
	assert_true(Vector2(_camera.focus.x, _camera.focus.z).length() <= WORLD_RADIUS + 0.001)


func test_touch_tap_selects_hex_under_finger() -> void:
	watch_signals(_input)
	var point: Vector2 = _screen_center()
	var expected: Vector2i = _layout.from_world(_camera.ground_point_at(point))
	_input._unhandled_input(_touch(0, point, true))
	_input._unhandled_input(_touch(0, point, false))
	assert_signal_emitted_with_parameters(_input, "hex_tapped", [expected])


func test_touch_drag_pans_and_is_no_tap() -> void:
	watch_signals(_input)
	var start: Vector2 = _screen_center()
	var focus_before: Vector3 = _camera.focus
	_input._unhandled_input(_touch(0, start, true))
	_input._unhandled_input(_drag(0, start + Vector2(80, 0), Vector2(80, 0)))
	_input._unhandled_input(_touch(0, start + Vector2(80, 0), false))
	assert_lt(_camera.focus.x, focus_before.x, "dragging right moves the view left over the map")
	assert_signal_not_emitted(_input, "hex_tapped")


func test_pinch_zooms() -> void:
	var center: Vector2 = _screen_center()
	var size_before: float = _camera.size
	_input._unhandled_input(_touch(0, center - Vector2(50, 0), true))
	_input._unhandled_input(_touch(1, center + Vector2(50, 0), true))
	_input._unhandled_input(_drag(1, center + Vector2(150, 0), Vector2(100, 0)))
	assert_lt(_camera.size, size_before, "spreading two fingers zooms in")


func test_emulated_mouse_from_touch_is_ignored() -> void:
	var size_before: float = _camera.size
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = _screen_center()
	wheel.device = InputEvent.DEVICE_ID_EMULATION
	_input._unhandled_input(wheel)
	assert_eq(_camera.size, size_before)
	wheel.device = 0
	_input._unhandled_input(wheel)
	assert_lt(_camera.size, size_before, "a real mouse wheel zooms")


func test_taps_off_the_map_are_ignored() -> void:
	watch_signals(_input)
	_camera.zoom_at(10000.0, _screen_center())
	_input._unhandled_input(_touch(0, Vector2(2, 2), true))
	_input._unhandled_input(_touch(0, Vector2(2, 2), false))
	var hex: Vector2i = _input.hex_at(Vector2(2, 2))
	if _map.contains(hex):
		assert_signal_emitted(_input, "hex_tapped")
	else:
		assert_signal_not_emitted(_input, "hex_tapped")


# --- Debug: tilt and turn of the view ---


func test_tilting_and_turning_keeps_the_focus_in_the_middle_of_the_screen() -> void:
	_camera.focus_on(Vector3(3, 0, -2))
	for angles: Vector2 in [Vector2(50, 0), Vector2(30, 70), Vector2(90, -120), Vector2(65, 180)]:
		_camera.set_angles(angles.x, angles.y)
		var seen: Vector3 = _camera.ground_point_at(_screen_center())
		assert_almost_eq(seen.x, 3.0, 0.01, "pitch %d, yaw %d" % [angles.x, angles.y])
		assert_almost_eq(seen.z, -2.0, 0.01, "pitch %d, yaw %d" % [angles.x, angles.y])
		assert_almost_eq(seen.y, 0.0, 0.01)


func test_the_ground_follows_the_finger_at_any_angle() -> void:
	for angles: Vector2 in [Vector2(50, 0), Vector2(30, 70), Vector2(80, -135)]:
		_camera.set_angles(angles.x, angles.y)
		_camera.focus_on(Vector3.ZERO)
		var finger: Vector2 = _screen_center()
		var grabbed: Vector3 = _camera.ground_point_at(finger)
		var moved: Vector2 = Vector2(60, -35)
		_camera.pan_pixels(moved)
		var under_finger: Vector3 = _camera.ground_point_at(finger + moved)
		assert_almost_eq(under_finger.x, grabbed.x, 0.02, "pitch %d, yaw %d" % [angles.x, angles.y])
		assert_almost_eq(under_finger.z, grabbed.z, 0.02, "pitch %d, yaw %d" % [angles.x, angles.y])


func test_the_view_never_tilts_down_to_the_horizon() -> void:
	_camera.set_angles(0, 0)
	assert_eq(_camera.pitch_degrees, WorldCamera.MIN_PITCH_DEGREES)
	_camera.set_angles(140, 0)
	assert_eq(_camera.pitch_degrees, 90.0)


func test_taps_hit_the_right_hex_in_a_turned_view() -> void:
	_camera.set_angles(35, 110)
	var hex: Vector2i = Vector2i(2, -1)
	var point: Vector2 = _camera.unproject_position(_layout.to_world(hex))
	assert_eq(_input.hex_at(point), hex)


func test_the_game_looks_at_the_map_at_forty_degrees() -> void:
	var camera: WorldCamera = WorldCamera.new()
	add_child_autofree(camera)
	assert_eq(camera.pitch_degrees, 40.0, "Philipp, 2026-11-19")
	assert_eq(camera.yaw_degrees, 0.0)
	assert_almost_eq(camera.rotation_degrees.x, -40.0, 0.01)



func test_a_tap_on_the_top_of_a_raised_tile_means_that_tile() -> void:
	var hex: Vector2i = Vector2i(1, 1)
	_camera.focus_on(_layout.to_world(hex))
	_layout.heights = {hex: 0.6}
	# A point on the tile's top, near its far edge: on the flat ground the tile behind it.
	var top_on_screen: Vector2 = _camera.unproject_position(_layout.to_world(hex) + Vector3(0, 0, -0.6))
	assert_ne(_layout.from_world(_camera.ground_point_at(top_on_screen)), hex, "on the flat ground this is another tile")
	assert_eq(_input.hex_at(top_on_screen), hex)
	_layout.heights = {}
	assert_ne(_input.hex_at(top_on_screen), hex, "and without heights it is the other tile again")


func test_the_near_plane_stays_just_in_front_of_the_ground_in_the_picture() -> void:
	watch_signals(_camera)
	_camera.set_view_size(10.0)
	assert_signal_emitted(_camera, "view_changed")
	var close: float = _camera.near
	assert_almost_eq(close, _camera.distance - _camera.ground_depth_reach() - WorldCamera.NEAR_CLEARANCE, 0.001)
	# The ground at the bottom edge of the screen, the nearest in the picture, is not cut off.
	var size: Vector2 = _camera.get_viewport().get_visible_rect().size
	var bottom: Vector3 = _camera.ground_point_at(Vector2(size.x * 0.5, size.y))
	assert_gt(-(_camera.global_transform.affine_inverse() * bottom).z, close + 1.0)
	_camera.set_view_size(_camera.max_view_size())
	assert_lt(_camera.near, close, "more ground in the picture: the near plane moves towards the lens")
	_camera.set_angles(WorldCamera.MIN_PITCH_DEGREES, 0.0)
	assert_gt(_camera.near, 0.0, "never behind the lens, however flat the view")
