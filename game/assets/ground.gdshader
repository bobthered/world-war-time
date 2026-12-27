shader_type spatial;
render_mode unshaded, cull_disabled;

// Periodic cell noise keeps the dapple and paving continuous at sector edges.
float hash_cell(vec2 p, float period) {
	vec3 v = fract(mod(p, period).xyx * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p, float scale) {
	vec2 cell = floor(p / scale);
	vec2 f = fract(p / scale);
	f = f * f * (3.0 - 2.0 * f);
	float n = 800.0 / scale;
	return mix(mix(hash_cell(cell, n), hash_cell(cell + vec2(1,0), n), f.x),
		mix(hash_cell(cell + vec2(0,1), n), hash_cell(cell + vec2(1,1), n), f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float dapple = noise(p, 4.0) * 0.56 + noise(p, 1.0) * 0.31 + noise(p, 0.25) * 0.13;
	float bands = floor(6.0 * dapple) / 6.0;
	vec3 meadow = mix(vec3(0.09,0.22,0.29), vec3(0.22,0.58,0.44), bands);
	vec3 forest = mix(vec3(0.075,0.10,0.22), vec3(0.09,0.36,0.38), bands);
	vec3 heath = mix(vec3(0.18,0.13,0.30), vec3(0.57,0.32,0.48), bands);
	vec3 tone = (meadow * COLOR.r + forest * COLOR.g + heath * COLOR.b)
		/ max(0.01, COLOR.r + COLOR.g + COLOR.b);

	// Winding footpaths widen into a stone compass around each landmark.
	vec2 path = abs(p - sin(p.yx * (TAU / 100.0)) * vec2(4.0, -3.0));
	float dist = min(path.x, path.y);
	float r = length(p);
	float edge = min(dist - 1.55, r - 5.6) + (dapple - 0.5) * 2.8;
	if (edge < 0.25) {
		vec2 tile = p * vec2(0.80, 1.0);
		tile.x += 0.5 * mod(floor(tile.y), 2.0);
		float variation = hash_cell(floor(tile), 32.0);
		vec2 corner = abs(fract(tile) - 0.5);
		bool crack = max(corner.x, corner.y) > 0.471 || corner.x + corner.y > 0.865;
		vec3 stone = mix(vec3(0.25,0.29,0.43), vec3(0.44,0.55,0.65), variation);
		if (edge < -0.25 || variation > 0.55) {
			tone = crack ? vec3(0.12,0.16,0.26) : stone;
			if (!crack && (abs(r - 4.28) < 0.10 || abs(r - 3.95) < 0.07)) {
				tone = vec3(0.76,0.71,0.52);
			}
			float angle = abs(mod(atan(p.y, p.x) + PI / 8.0, PI / 4.0) - PI / 8.0);
			if (!crack && r < 3.85 && r > 1.6 && angle * r < (3.85 - r) * 0.22) {
				tone = vec3(0.79,0.73,0.59);
			}
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? tone : pow(tone, vec3(2.2));
}
