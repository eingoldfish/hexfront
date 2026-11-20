class_name WorldAtmosphere
extends Node
## Light and air of the 3D views (world map and battle share one sun and one environment):
## applies AtmosphereSettings to them and keeps shadows and haze fitted to what the camera
## sees. Both the look and the shadows can be switched off again; the scene's own plain
## light is then back.
##
## Looks only. Nothing here runs per frame: the fit follows the camera's view_changed.

## The canvas layer of the backdrop: below everything else that is drawn in 2D.
const BACKDROP_LAYER: int = -100

@export var settings: AtmosphereSettings
@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment

var _shadows_on: bool = true
var _look_on: bool = true
var _camera: WorldCamera
## The scene's own light, as it was before any settings were applied.
var _plain_sun_color: Color
var _plain_sun_energy: float
var _plain_ambient_color: Color
var _plain_ambient_energy: float
var _plain_tonemap: Environment.ToneMapper
var _plain_background: Environment.BGMode
## The gradient behind everything, on a canvas layer below all others.
var _backdrop: CanvasLayer


func _ready() -> void:
	var environment: Environment = world_environment.environment
	_plain_sun_color = sun.light_color
	_plain_sun_energy = sun.light_energy
	_plain_ambient_color = environment.ambient_light_color
	_plain_ambient_energy = environment.ambient_light_energy
	_plain_tonemap = environment.tonemap_mode
	_plain_background = environment.background_mode
	_build_backdrop()
	_shadows_on = settings.shadows
	_look_on = settings.enabled
	_apply()


func shadows_on() -> bool:
	return _shadows_on


func look_on() -> bool:
	return _look_on


func set_shadows(on: bool) -> void:
	_shadows_on = on
	_apply()


## Switches between the look of the settings and the scene's own plain light.
func set_look(on: bool) -> void:
	_look_on = on
	_apply()


## Fits shadows and haze to this camera from now on, e.g. when the battle view takes over.
func follow(camera: WorldCamera) -> void:
	if _camera != null and is_instance_valid(_camera) and _camera.view_changed.is_connected(_fit):
		_camera.view_changed.disconnect(_fit)
	_camera = camera
	if camera != null:
		camera.view_changed.connect(_fit)
	_fit()


func _build_backdrop() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, settings.backdrop_top)
	gradient.set_color(1, settings.backdrop_bottom)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	texture.width = 4
	texture.height = 128
	var picture: TextureRect = TextureRect.new()
	picture.texture = texture
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = CanvasLayer.new()
	_backdrop.name = "Backdrop"
	_backdrop.layer = BACKDROP_LAYER
	_backdrop.add_child(picture)
	add_child(_backdrop)


func _apply() -> void:
	var environment: Environment = world_environment.environment
	sun.shadow_enabled = _shadows_on
	sun.shadow_bias = settings.shadow_bias
	sun.shadow_normal_bias = settings.shadow_normal_bias
	sun.shadow_opacity = settings.shadow_opacity
	# The camera is orthographic: one shadow map over what it sees is the sharpest and
	# the cheapest.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_color = settings.sun_color if _look_on else _plain_sun_color
	sun.light_energy = settings.sun_energy if _look_on else _plain_sun_energy
	environment.ambient_light_color = settings.ambient_color if _look_on else _plain_ambient_color
	environment.ambient_light_energy = settings.ambient_energy if _look_on else _plain_ambient_energy
	environment.tonemap_mode = settings.tonemap_mode if _look_on else _plain_tonemap
	environment.tonemap_exposure = settings.tonemap_exposure if _look_on else 1.0
	environment.tonemap_white = settings.tonemap_white if _look_on else 1.0
	environment.fog_enabled = _look_on and settings.haze
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = settings.haze_color
	environment.fog_density = settings.haze_strength
	environment.fog_sun_scatter = 0.0
	var with_backdrop: bool = _look_on and settings.backdrop
	_backdrop.visible = with_backdrop
	environment.background_mode = Environment.BG_CANVAS if with_backdrop else _plain_background
	environment.background_canvas_max_layer = BACKDROP_LAYER
	_fit()


## Shadows reach just past the furthest ground in the picture, so the shadow map is spent
## on what is seen. The haze begins behind the point the camera looks at.
func _fit() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var environment: Environment = world_environment.environment
	sun.directional_shadow_max_distance = _camera.distance + _camera.ground_depth_reach() + settings.shadow_margin
	environment.fog_depth_begin = _camera.distance * (1.0 + settings.haze_begin)
	environment.fog_depth_end = _camera.distance * (1.0 + settings.haze_end)
