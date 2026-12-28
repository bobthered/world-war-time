shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bend = 0.0;
uniform vec2 detours[8];
float pass_offset(float axis, float old, bool vertical) {
	float a = abs(axis);
	int i = a<125.0 ? 0 : (a<225.0 ? 1 : (a<313.0 ? 2 : 3));
	float d = abs(a - vec4(72.,177.,276.,350.)[i]);
	vec2 shift = detours[i+(axis>0.0 ? 4 : 0)];
	float landing = smoothstep(2.,6.,min(abs(a-150.),abs(a-250.)));
	return mix(vertical ? shift.x : shift.y, old*landing, smoothstep(4.,21.,d));
}
float pass_width(float axis) {
	float a = abs(axis);
	int i = a<125.0 ? 0 : (a<225.0 ? 1 : (a<313.0 ? 2 : 3));
	float d = abs(a-vec4(72.,177.,276.,350.)[i]);
	return 1.0+1.9*smoothstep(4.,11.,d)*(1.0-smoothstep(14.,22.,d));
}
uniform int lots = 3;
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
	vec3 tone = COLOR.rgb;
	float lava = COLOR.a;
	float ice = UV2.x;
	float ruins = UV2.y;
	tone *= 0.80 + bands * 0.42;
	float fissure = abs(noise(p,4.0) + 0.12*noise(p,1.0) - 0.56);
	float seam = 1.0 - smoothstep(0.014,0.043,fissure);
	vec3 ember = mix(vec3(1.0,0.27,0.06),vec3(1.0,0.83,0.26),step(0.48,dapple));
	tone = mix(tone, vec3(0.65,0.23,0.17), lava * seam * 0.58);
	tone = mix(tone, vec3(0.84,0.97,1.0), ice * (0.12 + seam*0.8));
	vec2 joint = abs(fract(p*0.53 + vec2(0.5*floor(p.y*0.53),0.0))-0.5);
	if (max(joint.x,joint.y)>0.46 && dapple>0.34) { tone *= 1.0 - 0.5*ruins; }

	// Winding footpaths widen into a stone compass around each landmark.
	vec2 turn = bend * sin(p.yx * (TAU / 200.0)) * smoothstep(vec2(40.0),vec2(120.0),abs(p.yx));
	turn *= 1.0 - smoothstep(vec2(310.0),vec2(370.0),abs(p.yx));
	turn += sin(p.yx * (TAU / 100.0)) * vec2(4.0, -3.0);
	vec2 path = abs(p - vec2(pass_offset(p.y,turn.x,true),pass_offset(p.x,turn.y,false)));
	path /= vec2(pass_width(p.y),pass_width(p.x));
	float dist = min(path.x, path.y);
	float r = length(p);
	// A shallow stream, irregular pools and stepping stones at trail crossings.
	float river = abs(p.x - 19.0 - 4.0*sin(p.y*TAU/100.0) - 1.8*sin(p.y*TAU/40.0)) - 2.4;
	float pond = length((p + vec2(15,10)) / vec2(6.6,4.8));
	pond = min(pond, length((mod(p,100.0) - vec2(55,56)) / vec2(8,6)));
	float bank = min(river, (pond - 1.0) * 5.0);
	// Match WorldChunk.heat in sector metres. Only glowing ground burns.
	if (lava>0.50 && river>0.70 && pond>1.15) {
		float waves = sin((p.x+p.y)*TAU/25.0)+cos((p.x-2.0*p.y)*TAU/40.0);
		waves += 0.54*sin((2.0*p.x+p.y)*TAU/16.0)+0.32*cos((p.x-3.0*p.y)*TAU/10.0);
		float heat = min(waves-0.67,min((lava-0.62)*3.0,min(dist-3.5,r-36.0)));
		tone = mix(tone,vec3(0.23,0.08,0.14),smoothstep(-0.40,0.0,heat)*0.85);
		if (heat>=0.0) {
			float pulse = sin(floor(TIME*6.0)*0.38+p.x*0.9+p.y*0.7);
			vec3 crust = mix(vec3(0.69,0.10,0.08),vec3(1.0,0.37,0.08),bands+0.09*pulse);
			tone = mix(crust,vec3(1.0,0.85,0.29),max(seam,1.0-smoothstep(0.04,0.15,heat)));
		}
	}
	// Dapple the shallows without moving the collision boundary.
	bank += (dapple - 0.5) * min(1.8, abs(bank) * 1.6);
	if (bank < 0.63) {
		float ripple = noise(floor(p * vec2(3,10)) / vec2(3,10) + vec2(0.0, floor(TIME*4.0)*0.25), 1.0);
		tone = mix(vec3(0.05,0.21,0.37),vec3(0.11,0.63,0.69),floor(5.0*ripple)/6.0);
		if (ripple > 0.86) { tone = vec3(0.53,0.94,0.89); }
		if (bank > -0.43) { tone = vec3(0.17,0.67,0.72); }
		if (bank > -0.15) { tone = vec3(0.59,0.86,0.74); }
		tone = mix(tone,vec3(0.48,0.81,0.95),ice*0.6);
		tone = mix(tone,ember * (0.6+ripple*0.62),lava);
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
