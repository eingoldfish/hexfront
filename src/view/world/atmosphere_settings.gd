class_name AtmosphereSettings
extends Resource
## How light and air of the 3D views look: sun, ambient light, tone mapping, haze in the
## distance and shadows. Looks only; a WorldAtmosphere applies it to a sun and an environment.

## Whether the sun casts shadows. Off for weak devices.
@export var shadows: bool = true
## Whether the look below is used at all. Off leaves sun and environment as the scene has them.
@export var enabled: bool = true

@export_group("Sun")
@export var sun_color: Color = Color(1.0, 0.94, 0.82)
@export var sun_energy: float = 1.1

@export_group("Ambient light")
@export var ambient_color: Color = Color(0.74, 0.83, 1.0)
@export var ambient_energy: float = 0.6

@export_group("Tone mapping")
@export var tonemap_mode: Environment.ToneMapper = Environment.TONE_MAPPER_ACES
@export var tonemap_exposure: float = 1.0
@export var tonemap_white: float = 6.0

@export_group("Haze")
@export var haze: bool = true
@export var haze_color: Color = Color(0.72, 0.8, 0.9)
## How much of the haze colour the furthest things take on (0 to 1).
@export_range(0.0, 1.0) var haze_strength: float = 0.5
## Where the haze begins and where it is full, behind the point the camera looks at, as
## shares of the camera's distance. Zoomed in, nothing reaches that far and nothing is hazy.
@export var haze_begin: float = 0.1
@export var haze_end: float = 0.6

@export_group("Backdrop")
## Behind everything a gradient from one colour at the top of the screen to another at the
## bottom, instead of one flat colour. Seen where no sea or ground fills the picture.
@export var backdrop: bool = true
@export var backdrop_top: Color = Color(0.62, 0.74, 0.9)
@export var backdrop_bottom: Color = Color(0.07, 0.11, 0.22)

@export_group("Shadows")
@export var shadow_bias: float = 0.03
@export var shadow_normal_bias: float = 0.6
@export_range(0.0, 1.0) var shadow_opacity: float = 0.85
## Shadows are drawn this far beyond the furthest ground in the picture, in world units.
@export var shadow_margin: float = 8.0
