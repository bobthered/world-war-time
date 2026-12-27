shader_type spatial;
render_mode unshaded, cull_disabled;

// glTF stores linear vertex colors. Compatibility renders to an sRGB target.
varying vec3 world_position;
uniform vec3 traveler;
uniform vec2 lamps[4];
uniform bool is_player = false;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	vec3 relative = world_position - traveler;
	vec3 view_offset = mat3(VIEW_MATRIX) * relative;
	float radius = length(view_offset.xy);
	if (!is_player && world_position.y > 0.2 && view_offset.z > 0.0) {
		// Open a wider window beneath the canopy so the path ahead stays visible.
		float opening = mix(1.5, 4.0, smoothstep(2.0, 5.0, world_position.y));
		if (radius < opening || (radius < opening * 1.2 &&
				mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 1.0)) {
			discard;
		}
	}

	// Keep light bands locked to the scenery as the camera tracks.
	float warmth = 0.0;
	for (int i = 0; i < 4; i++) {
		float d = length(vec3(world_position.xz - lamps[i], (world_position.y - 2.1) * 0.5));
		warmth += max(0.0, 1.0 - d * 0.28);
	}
	warmth = floor(warmth * 9.0) / 9.0;
	paint += (paint + 0.045) * vec3(2.7, 1.1, 0.18) * warmth * warmth;
	if (OUTPUT_IS_SRGB) {
		paint = max(1.055 * pow(paint, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	}
	ALBEDO = paint;
}
