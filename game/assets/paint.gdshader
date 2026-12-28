shader_type spatial;
render_mode unshaded, cull_disabled;

// glTF stores linear vertex colors. Compatibility renders to an sRGB target.
varying vec3 world_position;
varying float foliage;
uniform vec3 traveler;
uniform vec2 lamps[4];
uniform int lamp_count;
uniform bool is_player = false;
uniform vec4 cloth = vec4(0.0);
uniform vec4 land_tint = vec4(0.0);
uniform vec4 resource_tint = vec4(0.0);
uniform bool frost = false;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Select a stable autumn palette from the tree's orientation and size.
	// Only canopy vertices reach five metres in model space.
	foliage = VERTEX.y > 5.0 ? fract(abs(MODEL_MATRIX[0].x) * 12.43) : 0.0;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (cloth.a > 0.5 && paint.b > paint.r * 0.55) { paint = cloth.rgb * max(0.12, length(paint)); }
	if (resource_tint.a > 0.5) { paint = resource_tint.rgb * (0.41 + length(paint)); }
	if (frost) { paint = vec3(0.04, 0.39, 0.85) * (0.15 + 1.6 * max(paint.r, paint.b)); }
	if (foliage > 0.0 && paint.r > 0.12) {
		if (foliage > 0.82) {
			paint = vec3(paint.r * 0.61, paint.g * 0.55, paint.b + paint.r * 0.19);
		} else if (foliage > 0.60) {
			paint = vec3(paint.r * 1.06, paint.g * 1.2 + paint.r * 0.28, paint.b * 0.55);
		}
	}
	if (land_tint.a > 0.5) {
		float lightness = max(paint.r,max(paint.g,paint.b));
		paint = mix(paint, (land_tint.rgb + vec3(0.08))*lightness*1.8, 0.45);
	}
	vec3 relative = world_position - traveler;
	vec3 view_offset = mat3(VIEW_MATRIX) * relative;
	float radius = length(view_offset.xy);
	float height = relative.y + 0.93;
	if (!is_player && height > 0.2 && view_offset.z > 0.0) {
		// Open a wider window beneath the canopy so the path ahead stays visible.
		float opening = mix(1.5, 4.0, smoothstep(2.0, 5.0, height));
		if (radius < opening || (radius < opening * 1.2 &&
				mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 1.0)) {
			discard;
		}
	}

	// Keep light bands locked to the scenery as the camera tracks.
	float warmth = 0.0;
	for (int i = 0; i < lamp_count; i++) {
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
