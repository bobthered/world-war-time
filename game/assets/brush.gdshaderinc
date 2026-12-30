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

vec2 stroke_center(vec2 brush) {
	vec2 cluster = floor(brush*.5);
	float split = hash_cell(cluster,200.);
	vec2 span = 1.+step(vec2(.32,.6),vec2(split));
	return (floor(brush/span)+.5)*span;
}

// Match Regions.shifted for display-space inks. Keep lightness and contrast.
vec3 shift_ink(vec3 c, float degrees) {
	float lo = min(min(c.r,c.g),c.b);
	float hi = max(max(c.r,c.g),c.b);
	float d = hi - lo;
	if (abs(degrees)<.01 || d<.001) { return c; }
	float h = c.r==hi ? (c.g-c.b)/d : (c.g==hi ? 2.+(c.b-c.r)/d : 4.+(c.r-c.g)/d);
	vec3 rgb = clamp(abs(mod(h+degrees/60.+vec3(0.,4.,2.),6.)-3.)-1.,0.,1.);
	return vec3(lo) + rgb*d;
}
