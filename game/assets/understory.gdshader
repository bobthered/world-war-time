shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
	float wind = sin(floor(TIME*7.)*.4 + VERTEX.x*.65 - VERTEX.z*.33);
	VERTEX.x += wind*.054;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
}
