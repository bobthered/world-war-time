shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bend = 0.0;
uniform int lots = 3;
uniform vec3 meadow_low = vec3(0.11,0.26,0.28);
uniform vec3 meadow_high = vec3(0.38,0.66,0.37);
uniform vec3 forest_low = vec3(0.07,0.09,0.22);
uniform vec3 forest_high = vec3(0.06,0.38,0.38);
uniform vec3 heath_low = vec3(0.24,0.14,0.32);
uniform vec3 heath_high = vec3(0.75,0.38,0.58);
uniform vec3 fen_low = vec3(0.05,0.17,0.28);
uniform vec3 fen_high = vec3(0.19,0.61,0.62);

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
	vec3 meadow = mix(meadow_low, meadow_high, bands);
	vec3 forest = mix(forest_low, forest_high, bands);
	vec3 heath = mix(heath_low, heath_high, bands);
	vec3 fen = mix(fen_low, fen_high, bands);
	vec4 weights = COLOR * COLOR;
	vec3 tone = (meadow * weights.r + forest * weights.g + heath * weights.b + fen * weights.a)
		/ max(0.01, dot(weights, vec4(1.0)));

	// Winding footpaths widen into a stone compass around each landmark.
	vec2 turn = bend * sin(p.yx * (TAU / 200.0)) * smoothstep(vec2(40.0),vec2(120.0),abs(p.yx));
	turn *= 1.0 - smoothstep(vec2(310.0),vec2(370.0),abs(p.yx));
	vec2 path = abs(p - sin(p.yx * (TAU / 100.0)) * vec2(4.0, -3.0) - turn);
	float dist = min(path.x, path.y);
	float r = length(p);
	// A shallow stream, irregular pools and stepping stones at trail crossings.
	float river = abs(p.x - 19.0 - 4.0*sin(p.y*TAU/100.0) - 1.8*sin(p.y*TAU/40.0)) - 2.4;
	float pond = length((p + vec2(15,10)) / vec2(6.6,4.8));
	pond = min(pond, length((mod(p,100.0) - vec2(55,56)) / vec2(8,6)));
	float bank = min(river, (pond - 1.0) * 5.0);
	// Dapple the shallows without moving the collision boundary.
	bank += (dapple - 0.5) * min(1.8, abs(bank) * 1.6);
	if (bank < 0.63) {
		float ripple = noise(floor(p * vec2(3,10)) / vec2(3,10) + vec2(0.0, floor(TIME*4.0)*0.25), 1.0);
		tone = mix(vec3(0.05,0.21,0.37),vec3(0.11,0.63,0.69),floor(5.0*ripple)/6.0);
		if (ripple > 0.86) { tone = vec3(0.53,0.94,0.89); }
		if (bank > -0.43) { tone = vec3(0.17,0.67,0.72); }
		if (bank > -0.15) { tone = vec3(0.59,0.86,0.74); }
		if (bank > 0.0) { tone = mix(vec3(0.31,0.29,0.37),vec3(0.71,0.61,0.45),bands); }
	}
	// The settlement track connects the doors back to the main paths.
	float extra = lots == 3 ? 0.0 : 4.0;
	float lane = max(abs(p.y-6.4)-1.0,abs(p.x+6.0+extra)-10.0-extra);
	if (lots != 2) {
		float fork = lots == 4 ? 18.8 : 10.5;
		lane = min(lane, max(abs(p.x+fork)-0.9,abs(p.y-11.0)-5.0));
		lane = min(lane, max(abs(p.y-15.3)-0.85,abs(p.x+fork+1.5)-3.0));
	}
	if (lots > 0 && lane + dapple * 0.55 < 0.4) { tone = mix(vec3(0.22,0.21,0.30),vec3(0.59,0.46,0.37), bands); }
	float edge = min(dist - 1.55, r - 5.6) + (dapple - 0.5) * 2.8;
	if (bank < 0.63) { edge = dist <= 1.55 ? -1.0 : 1.0; }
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
