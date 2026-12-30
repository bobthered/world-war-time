shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;

uniform float floor_y;

void vertex() {
	float h = max(0., VERTEX.y - floor_y);
	VERTEX.xz += vec2(-0.36, 0.11) * h;
	VERTEX.y = floor_y + 0.024;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? vec3(0.093,0.089,0.203) : vec3(0.0075,0.0065,0.018);
}
