extends GutTest
## Light and air of the 3D views: the look of the settings, the scene's plain light, and
## shadows and haze fitted to what the camera sees.

var _settings: AtmosphereSettings
var _sun: DirectionalLight3D
var _environment: WorldEnvironment
var _atmosphere: WorldAtmosphere
var _camera: WorldCamera


func before_each() -> void:
	_settings = (load("res://assets/visual_sets/atmosphere.tres") as AtmosphereSettings).duplicate()
	_sun = DirectionalLight3D.new()
	_sun.light_energy = 0.9
	add_child_autofree(_sun)
	_environment = WorldEnvironment.new()
	_environment.environment = Environment.new()
	_environment.environment.ambient_light_color = Color.WHITE
	_environment.environment.ambient_light_energy = 0.55
	add_child_autofree(_environment)
	_camera = WorldCamera.new()
	add_child_autofree(_camera)
	_camera.configure(40.0)
	_atmosphere = WorldAtmosphere.new()
	_atmosphere.settings = _settings
	_atmosphere.sun = _sun
	_atmosphere.world_environment = _environment
	add_child_autofree(_atmosphere)
	_atmosphere.follow(_camera)


func test_the_look_is_a_warm_sun_in_cool_air_with_tone_mapping_and_haze() -> void:
	var environment: Environment = _environment.environment
	assert_true(_atmosphere.look_on())
	assert_gt(_sun.light_color.r, _sun.light_color.b, "warm sunlight")
	assert_gt(environment.ambient_light_color.b, environment.ambient_light_color.r, "cool ambient light")
	assert_ne(environment.tonemap_mode, Environment.TONE_MAPPER_LINEAR)
	assert_true(environment.fog_enabled, "haze in the distance")
	assert_eq(environment.fog_mode, Environment.FOG_MODE_DEPTH, "by distance from the camera, cheap on mobile")
	assert_false(environment.ssao_enabled or environment.ssr_enabled or environment.glow_enabled, "no screen-space effects")


func test_the_look_can_be_switched_back_to_the_scenes_plain_light() -> void:
	var environment: Environment = _environment.environment
	_atmosphere.set_look(false)
	assert_eq(_sun.light_color, Color.WHITE)
	assert_almost_eq(_sun.light_energy, 0.9, 0.0001)
	assert_eq(environment.ambient_light_color, Color.WHITE)
	assert_almost_eq(environment.ambient_light_energy, 0.55, 0.0001)
	assert_eq(environment.tonemap_mode, Environment.TONE_MAPPER_LINEAR)
	assert_false(environment.fog_enabled)
	_atmosphere.set_look(true)
	assert_eq(_sun.light_color, _settings.sun_color)
	assert_true(environment.fog_enabled)


func test_shadows_have_their_own_switch() -> void:
	assert_true(_sun.shadow_enabled)
	_atmosphere.set_shadows(false)
	assert_false(_sun.shadow_enabled)
	assert_false(_atmosphere.shadows_on())
	assert_eq(_sun.light_color, _settings.sun_color, "the look stays")
	_atmosphere.set_look(false)
	_atmosphere.set_shadows(true)
	assert_true(_sun.shadow_enabled, "shadows also without the look")


func test_shadows_reach_just_past_the_ground_in_the_picture() -> void:
	_camera.set_view_size(10.0)
	var zoomed_in: float = _sun.directional_shadow_max_distance
	assert_almost_eq(zoomed_in, _camera.distance + _camera.ground_depth_reach() + _settings.shadow_margin, 0.001)
	_camera.set_view_size(60.0)
	var zoomed_out: float = _sun.directional_shadow_max_distance
	assert_gt(zoomed_out, zoomed_in, "further when more ground is seen")
	# The furthest ground in the picture, the top edge of the screen, is still in shadow range.
	var top: Vector3 = _camera.ground_point_at(Vector2(_camera.get_viewport().get_visible_rect().size.x * 0.5, 0.0))
	var depth: float = -(_camera.global_transform.affine_inverse() * top).z
	assert_lt(depth, zoomed_out)
	assert_gt(depth, zoomed_out - _settings.shadow_margin - 0.5, "and not much is wasted behind it")


func test_the_haze_begins_behind_the_focus_so_a_close_view_stays_clear() -> void:
	var environment: Environment = _environment.environment
	_camera.set_view_size(10.0)
	assert_gt(environment.fog_depth_begin, _camera.distance + _camera.ground_depth_reach(), "nothing in a close view is hazy")
	assert_gt(environment.fog_depth_end, environment.fog_depth_begin)


func test_it_follows_another_camera_when_told() -> void:
	var battle: WorldCamera = WorldCamera.new()
	battle.distance = 260.0
	add_child_autofree(battle)
	battle.configure(100.0)
	_atmosphere.follow(battle)
	assert_gt(_sun.directional_shadow_max_distance, 260.0, "shadows reach the battle's ground")
	var before: float = _sun.directional_shadow_max_distance
	_camera.set_view_size(60.0)
	assert_eq(_sun.directional_shadow_max_distance, before, "the old camera is no longer followed")
	battle.set_view_size(30.0)
	assert_ne(_sun.directional_shadow_max_distance, before)


func test_the_backdrop_is_a_gradient_behind_everything() -> void:
	var environment: Environment = _environment.environment
	var backdrop: CanvasLayer = _atmosphere.get_node("Backdrop")
	assert_eq(environment.background_mode, Environment.BG_CANVAS)
	assert_eq(environment.background_canvas_max_layer, WorldAtmosphere.BACKDROP_LAYER)
	assert_true(backdrop.visible)
	assert_lt(backdrop.layer, 0, "below the game's own 2D layers")
	var picture: TextureRect = backdrop.get_child(0)
	var gradient: GradientTexture2D = picture.texture
	assert_eq(gradient.gradient.get_color(0), _settings.backdrop_top)
	assert_eq(gradient.gradient.get_color(1), _settings.backdrop_bottom)
	assert_eq(picture.mouse_filter, Control.MOUSE_FILTER_IGNORE, "taps go through to the map")
	_atmosphere.set_look(false)
	assert_false(backdrop.visible)
	assert_ne(environment.background_mode, Environment.BG_CANVAS, "the scene's plain background again")
