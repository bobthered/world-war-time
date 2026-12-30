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

// In metres so cast silhouettes drape across relief and chunk boundaries.
// xy = root, z = radius, w = projected length away from the light.
uniform int cast_count;
uniform vec4 casts[32];

float shade_at(vec2 p) {
	float shadow = 0.;
	for (int i=0; i<cast_count; i++) {
		vec4 c = casts[i];
		vec2 d = p-c.xy;
		float foot = dot(d,d);
		d += vec2(.94,.28)*c.w;
		d.x *= .86;
		float ratio = dot(d,d)/(c.z*c.z);
		if (ratio < 1.) { shadow = max(shadow,.66+.085*step(ratio,.65)); }
		if (foot < c.z*c.z*.21) { shadow = .88; }
	}
	return shadow;
}

void fragment() {
	vec2 p = UV;
	// Align the brush grid to the orthographic view, anchored in metres.
	// Group adjacent cells into irregular 1x1, 2x1 and 2x2 strokes.
	vec2 brush = vec2(p.x+p.y,p.y-p.x)*vec2(4.,2.5);
	vec2 cluster = floor(brush*.5);
	float split = hash_cell(cluster,200.);
	vec2 span = 1.+step(vec2(.32,.6),vec2(split));
	vec2 cell = (floor(brush/span)+.5)*span;
	vec2 sample_uv = cell/vec2(4.,2.5);
	vec2 detail = vec2(sample_uv.x-sample_uv.y,sample_uv.x+sample_uv.y)*.5;
	float speck = hash_cell(cell,200.);
	float patchwork = noise(detail, 8.)*.71 + noise(detail,2.)*.29;
	float dapple = patchwork + .078*(speck-.5);
	float bands = floor(6.0 * dapple) / 6.0;
	vec3 tone = COLOR.rgb;
	float lava = COLOR.a;
	float ice = UV2.x;
	float ruins = UV2.y;
	// Broad washes with abrupt clusters of bright turf on the sunlit side.
	float sun = floor(smoothstep(.23,.79,patchwork)*7.)/7.;
	tone *= vec3(.81,.87,.94) + sun*vec3(.22,.14,.09);
	if (dapple<.29) { tone = mix(tone,vec3(.033,.161,.34),.22); }
	if (dapple>.69) { tone += vec3(.045,.058,.022); }
	if (speck>.977) { tone += vec3(.046,.068,.029); }
	if (dapple>.629 && dapple<.687) { tone += vec3(.013,.061,.047); }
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
	// Narrower cells at the shoreline keep the pale lip close to the
	// physical bank. Use the same distance for every layer of the ledge.
	vec2 shore_uv = (floor(brush*2.)+.5)/vec2(8.,5.);
	vec2 shore = vec2(shore_uv.x-shore_uv.y,shore_uv.x+shore_uv.y)*.5;
	float stream = abs(shore.x - 19. - 4.*sin(shore.y*TAU/100.) - 1.8*sin(shore.y*TAU/40.)) - 2.4;
	float pool = min(length((shore+vec2(15,10))/vec2(6.6,4.8)),length((mod(shore,100.)-vec2(55,56))/vec2(8,6)));
	float bank = min(stream,(pool-1.)*5.);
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
		float beat = floor(TIME*6.);
		vec2 uv = vec2(p.x+p.y,p.y-p.x);
		float deep = -bank + (noise(detail,2.)-.5)*.48;
		vec2 wave = vec2(uv.x*.7+beat/14.,uv.y*5.);
		float foam = hash_cell(floor(wave),800.);
		tone = mix(vec3(.032,.41,.69),vec3(.019,.312,.626),step(.53,deep));
		tone = mix(tone,vec3(.032,.218,.516),step(1.63,deep));
		tone += vec3(0.,.063,.085)*step(.57,dapple);
		if (foam>.934 && fract(wave.x)<.76) { tone += vec3(.02,.118,.147); }
		if (foam>.985 && fract(wave.x)<.67) { tone = vec3(.082,.73,.87); }
		float crest = .044*sin(shore_uv.x*3.+beat*.32)+.023*sin(shore_uv.y*4.+beat*.53);
		if (bank>-.32+crest) { tone = vec3(.089,.678,.80); }
		if (bank>-.094+crest*.52) { tone = vec3(.76,.976,.95); }
		tone = mix(tone,vec3(.48,.81,.95),ice*.6);
		tone = mix(tone,ember*(.73+dapple*.63),lava);
		if (bank>0.) {
			tone = vec3(.145,.106,.283);
			if (bank>.09) { tone = vec3(.286,.233,.459); }
			if (bank>.24) { tone = vec3(.42,.348,.54); }
			if (bank>.36) { tone = COLOR.rgb*vec3(.72,.93,.86); }
			if (bank>.48) { tone = COLOR.rgb*1.13; }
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
	float edge = min(dist - 1.85, r - 5.2);
	if (lots>0) { edge = min(edge,lane-.12); }
	// Evaluate the visual path at the brush centre. Leave the physical
	// path and heat calculation above in continuous world coordinates.
	if (abs(edge)<1.3 && r>5.65 && (lots==0 || lane>.45)) {
		vec2 turns = vec2(pass_offset(detail.y,turn.x,true),pass_offset(detail.x,turn.y,false));
		vec2 stroke = abs(detail-turns)/vec2(pass_width(detail.y,true),pass_width(detail.x,false));
		edge = min(stroke.x,stroke.y)-1.85;
	}
	edge += (noise(detail,1.)-.5)*.51+(speck-.5)*.16;
	if (bank < .55) { edge = dist<=1.55 ? -.9 : 1.; }
	if (edge<.32) {
		// A slim soil lip beneath the turf. Darkest on the lee side.
		float lip = step(.0, path.x<path.y ? p.x-pass_offset(p.y,turn.x,true) : p.y-pass_offset(p.x,turn.y,false));
		tone = mix(vec3(.688,.395,.496),vec3(.904,.636,.615),sun);
		tone += vec3(.046,.042,.032)*step(.54,dapple);
		if (speck>.977) { tone *= .886; }
		if (edge>-.41) { tone *= 1.-.145*lip; }
		if (edge>-.10-lip*.20) { tone = mix(vec3(.523,.294,.43),vec3(.307,.18,.347),lip); }
		if (edge>.046) { tone = mix(vec3(.405,.235,.421),vec3(.215,.165,.345),lip); }
		if (edge>.138) { tone = COLOR.rgb*vec3(.62,.76,.82); }
		if (edge>.232) { tone = COLOR.rgb*1.107; }
		// Offset blocks and chipped paired pavers. The compass is inlaid
		// only at the shrine, leaving quiet negative space along the trail.
		vec2 tile = (r<5.2 ? p : detail)*vec2(.94,1.12);
		tile.x += .5*mod(floor(tile.y),2.);
		float seed = hash_cell(floor(tile),800.);
		vec2 c = fract(tile)-.5;
		float bevel = max(max(abs(c.x),abs(c.y)),.595*(abs(c.x)+abs(c.y)));
		bool pair = hash_cell(floor(detail*.5),400.)>.84;
		if ((r<4.29 || (edge<-.35 && pair && seed>.44)) && bevel<.464) {
			tone = mix(vec3(.83,.563,.582),vec3(.943,.739,.685),step(.46,seed));
			if (c.y>.366 || c.x>.392) { tone += vec3(.072,.087,.075); }
			if (c.y<-.351 || c.x<-.422) { tone *= vec3(.781,.683,.80); }
			if (seed>.78 && abs(c.x)<.03 && c.y>.02) { tone *= .82; }
		}
		if (abs(r-4.33)<.12) { tone = vec3(.53,.32,.441); }
		if (abs(r-4.54)<.055) { tone = vec3(1.,.821,.691); }
		if (r<3.8 && r>1.2) {
			float a = mod(atan(p.y,p.x)+PI/8.,PI/4.)-PI/8.;
			if (abs(a)*r<(3.8-r)*.176) {
				tone = a<0. ? vec3(.739,.357,.485) : vec3(1.,.884,.705);
			}
		}
		if (bank<.55) {
			float plank = fract(p.x*1.6);
			tone = mix(vec3(.26,.16,.29),vec3(.655,.355,.363),step(.12,plank));
			if (plank>.827) { tone = vec3(.863,.541,.465); }
			if (dist>1.266) { tone *= vec3(.64,.52,.57); }
		}
	}
	// Project hard-edged indigo shadows, quantized in the world plane.
	float shadow = shade_at(detail);
	tone = mix(tone, tone*vec3(.14,.17,.38)+vec3(.028,.04,.147),shadow*(1.-.54*lava));
	ALBEDO = OUTPUT_IS_SRGB ? tone : pow(tone, vec3(2.2));
}
