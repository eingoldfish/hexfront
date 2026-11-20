// Trees swaying in the wind. The higher a point on the tree, the further it moves; every
// tree has its own phase from where it stands, so a forest does not sway as one. It all
// happens in the vertex shader, so the shadows sway along and nothing is computed per frame.
//
// For forests merged into one mesh, UV2 holds where each tree stands within the mesh; a
// tree that is a mesh of its own leaves UV2 empty and takes its phase from its instance.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear, repeat_disable;
// Without a texture the colour comes from the vertices alone.
uniform bool use_texture = true;
// How far a point one unit above the ground moves; it grows with the square of the height.
uniform float strength = 0.09;
uniform float speed = 1.4;

void vertex() {
	// All in the mesh's own space, where a tree stands on y = 0: no world-space vertices
	// and no inverse matrices, only what every device's renderer does anyway.
	float height = max(VERTEX.y, 0.0);
	vec3 tree = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xyz;
	float phase = tree.x * 1.3 + tree.z * 1.7;
	float sway = sin(TIME * speed + phase) + 0.5 * sin(TIME * speed * 2.3 + phase * 1.9);
	float bend = strength * height * height * sway;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.6;
}

void fragment() {
	vec3 color = use_texture ? texture(albedo_texture, UV).rgb : vec3(1.0);
	// Vertex and instance colours are given like every other layer's: in sRGB.
	ALBEDO = color * pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
}
