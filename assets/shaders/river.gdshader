// The water of a river piece: streaks of lighter water running the way the river flows.
// The instance colour's alpha says which way that is along the piece (1: towards +X, 0.5:
// towards -X); its rgb darkens water out of sight.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform vec3 water_color : source_color = vec3(0.55, 0.83, 0.96);
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float speed = 0.35;
uniform float streak_strength = 0.22;

varying float along;
varying float across;
varying float flow;

void vertex() {
	flow = COLOR.a > 0.75 ? 1.0 : -1.0;
	// Measured in the world along the piece's own direction, so the streaks of two pieces
	// in a row run on into each other.
	vec3 direction = normalize(MODEL_MATRIX[0].xyz);
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = dot(world_position, direction);
	across = VERTEX.z;
}

void fragment() {
	float streaks = texture(noise, vec2((along - TIME * speed * flow) * 0.55, across * 2.5)).r;
	vec3 color = water_color * (1.0 + streak_strength * (streaks - 0.5) * 2.0);
	ALBEDO = color * pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
}
