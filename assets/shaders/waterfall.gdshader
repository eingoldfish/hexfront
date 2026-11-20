// The edge of the world as an endless waterfall: a wall of water hanging down from the rim
// of the sea, with streaks falling, foam at the top, and fading out towards the bottom.
// UV.x runs along the wall in world units, UV.y from 0 at the rim to 1 at the bottom.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;

uniform vec3 water_color : source_color = vec3(0.12, 0.31, 0.54);
uniform vec3 foam_color : source_color = vec3(1.0);
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float speed = 0.45;
// Lightens what the mesh's own colour darkened, like the sea above it.
instance uniform float lighten = 1.0;

void fragment() {
	float streaks = texture(noise, vec2(UV.x * 0.35, UV.y * 1.4 - TIME * speed)).r;
	vec3 color = mix(water_color, foam_color, smoothstep(0.55, 0.8, streaks) * 0.65);
	// Spray where the water goes over the rim.
	float spray = smoothstep(0.1, 0.0, UV.y + (streaks - 0.5) * 0.08);
	color = mix(color, foam_color, spray);
	ALBEDO = color * pow(min(COLOR.rgb * lighten, vec3(1.0)), vec3(2.2));
	ALPHA = 1.0 - smoothstep(0.3, 1.0, UV.y);
}
