shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bend = 0.0;
uniform vec2 detours[8];
uniform bool winding = false;
uniform vec2 curves[16];
float trail(float axis, bool vertical) {
	float a = abs(axis);
	int i = min(7,int(a/50.0));
	float t = clamp(a/50.0-float(i),0.0,1.0);
	vec2 shift = curves[i+(axis>0.0 ? 8 : 0)];
	float skew = 0.9*(fract(abs(shift.x+shift.y))-0.5);
	float wave = sin(PI*(t+skew*t*(1.0-t)));
	float bend_offset = (vertical ? shift.x : shift.y)*wave*wave;
	float old = (vertical ? 4.0 : -3.0)*sin(axis*TAU/100.0);
	return bend_offset + old*(1.0-smoothstep(32.,50.,a)+smoothstep(365.,400.,a));
}
float pass_offset(float axis, float old, bool vertical) {
	if (winding) { return trail(axis,vertical); }
	float a = abs(axis);
	int i = a<125.0 ? 0 : (a<225.0 ? 1 : (a<313.0 ? 2 : 3));
	float d = abs(a - vec4(72.,177.,276.,350.)[i]);
	vec2 shift = detours[i+(axis>0.0 ? 4 : 0)];
	float landing = smoothstep(2.,6.,min(abs(a-150.),abs(a-250.)));
	return mix(vertical ? shift.x : shift.y, old*landing, smoothstep(4.,21.,d));
}
float pass_width(float axis, bool vertical) {
	if (winding) {
		float slope = trail(axis+0.5,vertical)-trail(axis-0.5,vertical);
		return sqrt(1.0+slope*slope);
	}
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
	// Broad color fields, with a few stepped patches instead of fine grain.
	float green = smoothstep(.0,.2,tone.g-max(tone.r,tone.b));
	tone += green*vec3(.019,.119,.012);
	tone *= .956+.045*step(.36,dapple)+.034*step(.61,dapple);
	vec2 detail = floor(p*8.)/8.;
	float speck = hash_cell(detail*8.,6400.);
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
	path /= vec2(pass_width(p.y,true),pass_width(p.x,false));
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
	// Water colors use distance to the same physical bank as movement.
	// Broken horizontal reflections drift in discrete steps.
	if (bank < .55) {
		float deep = -bank + (noise(p,2.)-.5)*.56;
		float beat = floor(TIME*5.);
		vec2 uv = vec2(p.x+p.y,p.y-p.x);
		float foam = hash_cell(vec2(floor(uv.x+beat/8.),floor(uv.y*6.)),800.);
		float ripple = fract(uv.x+beat/8.);
		tone = mix(vec3(.085,.639,.83),vec3(.125,.443,.826),step(.73,deep));
		tone = mix(tone,vec3(.156,.328,.71),step(1.82,deep));
		if (foam>.946 && ripple<.82) { tone += vec3(.102,.161,.113); }
		if (foam>.986 && ripple<.67) { tone = vec3(.685,.964,1.); }
		if (bank>-.31) { tone = vec3(.291,.849,.929); }
		if (bank>-.11+.055*sin(uv.x*5.+beat*.48)) { tone = vec3(.823,1.,.88); }
		tone = mix(tone,vec3(.48,.81,.95),ice*.6);
		tone = mix(tone,ember*(.73+dapple*.63),lava);
		if (bank>0.) {
			tone = vec3(.399,.214,.221);
			if (bank>.107) { tone = vec3(.78,.438,.234); }
			if (bank>.247) { tone = vec3(1.,.753,.403); }
			if (bank>.419) { tone = COLOR.rgb*vec3(.59,.69,.73); }
		}
	}
	// The settlement track connects the doors back to the main paths.
	float extra = lots == 3 ? 0.0 : 4.0;
	float lane = max(abs(p.y-6.4)-1.0,abs(p.x+6.0+extra)-10.0-extra);
	if (lots != 2) {
		float fork = lots == 4 ? 18.8 : 10.5;
		lane = min(lane, max(abs(p.x+fork)-0.9,abs(p.y-11.0)-5.0));
		lane = min(lane, max(abs(p.y-15.3)-0.85,abs(p.x+fork+1.5)-3.0));
	}
	float edge = min(dist - 1.47, r - 5.2);
	if (lots>0) { edge = min(edge,lane-.12); }
	edge += (noise(detail,1.)-.5)*.68+(speck-.5)*.095;
	if (bank < .55) { edge = dist<=1.55 ? -.9 : 1.; }
	if (edge<.18) {
		vec3 sand = mix(vec3(.948,.725,.411),vec3(1.,.828,.503),step(.348,dapple));
		if (speck>.982) { sand *= .804; }
		if (edge>-.16) { sand = vec3(.851,.568,.332); }
		if (edge>.012) { sand = mix(COLOR.rgb*.765,sand,.23); }
		tone = sand;
		// Staggered cut sandstone around the lantern and occasional
		// stepping stones on the paths. Timber marks a ford.
		vec2 tile = p*vec2(.84,1.12);
		tile.x += .5*mod(floor(tile.y),2.);
		float seed = hash_cell(floor(tile),32.);
		vec2 c = fract(tile)-.5;
		float bevel = max(max(abs(c.x),abs(c.y)),.563*(abs(c.x)+abs(c.y)));
		if (r<4.29 || (edge<-.46 && seed>.862)) {
			if (bevel<.465) {
				tone = mix(vec3(.946,.7,.446),vec3(1.,.888,.598),step(.333,seed));
				if (c.y>.316 || c.x<-.348) { tone += vec3(.052,.077,.118); }
				if (c.y<-.338 || c.x>.39) { tone *= vec3(.892,.801,.735); }
			}
		}
		if (abs(r-4.33)<.14) { tone = vec3(.81,.435,.245); }
		if (abs(r-4.55)<.06) { tone = vec3(1.,.88,.55); }
		if (r<3.8 && r>1.2) {
			float a = mod(atan(p.y,p.x)+PI/8.,PI/4.)-PI/8.;
			if (abs(a)*r<(3.8-r)*.176) {
				tone = a<0. ? vec3(.947,.557,.262) : vec3(1.,.947,.67);
			}
		}
		if (bank<.55) {
			float plank = fract(p.x*1.6);
			tone = mix(vec3(.698,.316,.208),vec3(.964,.596,.282),step(.12,plank));
			if (plank>.827) { tone = vec3(1.,.757,.382); }
			if (dist>1.266) { tone *= vec3(.64,.52,.57); }
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? tone : pow(tone, vec3(2.2));
}
