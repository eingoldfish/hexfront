// The sea of the world map: one surface over all water tiles and the open sea beyond.
// Everything is computed from the world position, so the tiles do not show. Lighter towards
// the coast, slowly drifting patches of colour, small waves, glitter, and foam along the
// edges to land. Cheap on purpose: four texture reads, no screen or depth reads.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform vec3 deep_color : source_color = vec3(0.12, 0.31, 0.54);
uniform vec3 shallow_color : source_color = vec3(0.25, 0.58, 0.8);
uniform vec3 foam_color : source_color = vec3(1.0);
// One texel per tile. R: how near the coast (1 on land, falling off over a few tiles).
// G: which of the six neighbours are land, as a bit mask / 255.
uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float hex_size = 1.0;
// Radius of the map in tiles.
uniform float map_radius = 1.0;
// Unit vectors from a tile's centre towards its six neighbours, in the map's direction order.
uniform vec2 edge_dirs[6];
uniform bool use_foam = true;
// The foam begins this far from the edge to land (the width of the beach) and is this wide.
uniform float foam_offset = 0.0;
uniform float foam_width = 0.2;
uniform float foam_strength = 0.85;
uniform float patch_strength = 0.1;
uniform float wave_strength = 0.07;
uniform float glitter = 0.5;
// Far from the middle of the map the sea fades into this colour (the haze at the horizon).
uniform bool use_fade = false;
uniform vec3 fade_color : source_color = vec3(0.72, 0.8, 0.9);
uniform float fade_begin = 1000.0;
uniform float fade_end = 2000.0;
// Lightens what the mesh's own colour darkened: the open sea, when the whole map is shown
// in full light.
instance uniform float lighten = 1.0;

varying vec3 world_position;
varying vec2 local_xz;
varying flat float land_mask;

// Fractional axial hex coordinates of a point on the ground.
vec2 axial(vec2 xz) {
	return vec2((0.57735027 * xz.x - xz.y / 3.0) / hex_size, (2.0 / 3.0 * xz.y) / hex_size);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_xz = VERTEX.xz;
	land_mask = 0.0;
	if (use_foam) {
		ivec2 texel = ivec2(round(axial(MODEL_MATRIX[3].xz) + map_radius));
		land_mask = round(texelFetch(shore_map, texel, 0).g * 255.0);
	}
}

void fragment() {
	vec2 hex = axial(world_position.xz);
	float shore = texture(shore_map, (hex + map_radius + 0.5) / (2.0 * map_radius + 1.0)).r;
	vec3 color = mix(deep_color, shallow_color, smoothstep(0.15, 0.85, shore));

	// Patches of slightly other colour, drifting slowly.
	float patches = texture(noise, world_position.xz * 0.013 + vec2(TIME * 0.004, TIME * 0.0025)).r;
	color *= 1.0 + patch_strength * (patches - 0.5) * 2.0;

	// Two layers of noise moving against each other: small waves and, where both are
	// high, glitter.
	float wave_a = texture(noise, world_position.xz * 0.11 + vec2(TIME * 0.021, TIME * 0.013)).r;
	float wave_b = texture(noise, world_position.xz * 0.17 + vec2(-TIME * 0.017, TIME * 0.011)).r;
	float ripple = wave_a * wave_b;
	// Seen from far away the waves are smaller than a pixel and would only flicker: they
	// fade out with the size of a pixel on the water.
	float detail = smoothstep(0.06, 0.02, fwidth(world_position.x));
	color += wave_strength * (ripple - 0.25) * 4.0 * detail;
	color = mix(color, vec3(1.0), smoothstep(0.6, 0.66, ripple) * glitter * detail);

	if (use_foam && land_mask > 0.5) {
		float foam = 0.0;
		float mask = land_mask;
		float half_width = hex_size * 0.8660254;
		for (int i = 0; i < 6; i++) {
			float is_land = mod(mask, 2.0);
			mask = floor(mask / 2.0);
			if (is_land > 0.5) {
				// Distance from the start of the foam, wobbling a little.
				float from_shore = half_width - dot(local_xz, edge_dirs[i]) - foam_offset + (wave_a - 0.5) * 0.1;
				float band = smoothstep(foam_width, 0.0, from_shore) * step(0.0, from_shore + 0.05);
				// Lines of foam running in towards the shore.
				float lines = 0.55 + 0.45 * sin(from_shore * 34.0 + TIME * 1.6);
				foam = max(foam, band * lines);
			}
		}
		color = mix(color, foam_color, clamp(foam, 0.0, 1.0) * foam_strength);
	}

	// The instance colour darkens water out of sight, like every other layer.
	color *= pow(min(COLOR.rgb * lighten, vec3(1.0)), vec3(2.2));
	if (use_fade) {
		color = mix(color, fade_color, smoothstep(fade_begin, fade_end, length(world_position.xz)));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
