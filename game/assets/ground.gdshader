shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bend = 0.0;
uniform vec2 detours[8];
uniform vec2 hub = vec2(0.0);
uniform int deck_count = 0;
uniform float deck_rows[12];
uniform bool routed = false;
uniform bool winding = false;
uniform vec2 curves[16];
float trail(float axis, bool vertical) {
	float a = abs(axis);
	int i = min(7,int(a/50.0));
	float t = clamp(a/50.0-float(i),0.0,1.0);
	if (routed) {
		if (a<150.0 && length(hub)>0.) {
			float along = vertical ? hub.y : hub.x;
			float delta = axis-along;
			return (vertical ? hub.x : hub.y)*(1.-smoothstep(36.,150.-sign(delta)*along,abs(delta)));
		}
		if (a>=300.) {
			i = 6;
			t = clamp((a-300.)/100.,0.,1.);
		}
	}
	vec2 shift = curves[i+(axis>0.0 ? 8 : 0)];
	float skew = 0.9*(fract(abs(shift.x+shift.y))-0.5);
	float wave = sin(PI*(t+skew*t*(1.0-t)));
	float bend_offset = (vertical ? shift.x : shift.y)*(routed ? smoothstep(.02,.82,wave) : wave*wave);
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
#include "res://assets/brush.gdshaderinc"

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

// Hue in degrees, dune, marsh and slate weights, blended with the ground.
varying vec4 climate;
void vertex() {
	climate = CUSTOM0;
}

void fragment() {
	vec2 p = UV;
	// Align the brush grid to the orthographic view, anchored in metres.
	// Group adjacent cells into irregular 1x1, 2x1 and 2x2 strokes.
	vec2 brush = vec2(p.x+p.y,p.y-p.x)*vec2(4.,2.5);
	vec2 cell = stroke_center(brush);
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
	float fissure = abs(noise(detail,4.0) + 0.12*noise(detail,1.0) - 0.56);
	float seam = 1.0 - smoothstep(0.014,0.043,fissure);
	vec3 ember = mix(vec3(1.0,0.27,0.06),vec3(1.0,0.83,0.26),step(0.48,dapple));
	tone = mix(tone, vec3(0.65,0.23,0.17), lava * seam * 0.58);
	tone = mix(tone, vec3(0.84,0.97,1.0), ice * (0.12 + seam*0.8));
	// Long broken sand ripples, duckweed pools and splintered slate.
	if (climate.y>.0) {
		float crest = fract(detail.y*.58+.21*detail.x+patchwork*1.45);
		if (crest<.17 && dapple>.37) { tone *= 1.-.19*climate.y; }
		if (crest>.84 && dapple>.39) { tone += vec3(.108,.119,.068)*climate.y; }
	}
	if (climate.z>.0) {
		if (dapple<.41) { tone *= 1.-climate.z*vec3(.49,.34,.09); }
		if (seam>.43 && dapple<.49) { tone += vec3(.18,.22,.028)*climate.z; }
		if (speck>.86 && dapple>.57) { tone += vec3(.26,.16,.01)*climate.z; }
	}
	if (climate.w>.0) {
		float fault = fract(.39*detail.x-.24*detail.y+floor(dapple*6.)*.2);
		if (fault<.13 && dapple<.52) { tone *= 1.-.31*climate.w; }
		if (fault>.87 && dapple<.53) { tone += vec3(.114,.09,.165)*climate.w; }
	}
	if (ice>.0 && dapple>.51 && fract((detail.x+detail.y)*.29)<.23) { tone += vec3(.141,.091,.07)*ice; }
	vec2 joint = abs(fract(detail*0.53 + vec2(0.5*floor(detail.y*0.53),0.0))-0.5);
	if (max(joint.x,joint.y)>0.446 && dapple>0.29) { tone *= 1.0 - 0.5*ruins; }

	// Winding footpaths widen into a stone compass around each landmark.
	vec2 turn = bend * sin(p.yx * (TAU / 200.0)) * smoothstep(vec2(40.0),vec2(120.0),abs(p.yx));
	turn *= 1.0 - smoothstep(vec2(310.0),vec2(370.0),abs(p.yx));
	turn += sin(p.yx * (TAU / 100.0)) * vec2(4.0, -3.0);
	vec2 path = abs(p - vec2(pass_offset(p.y,turn.x,true),pass_offset(p.x,turn.y,false)));
	path /= vec2(pass_width(p.y,true),pass_width(p.x,false));
	float dist = min(path.x, path.y);
	vec2 street = p-hub;
	float r = length(street);
	// Water interrupts every trail until the player builds a deck.
	float river = abs(p.x - 19.0 - 4.0*sin(p.y*TAU/100.0) - 1.8*sin(p.y*TAU/40.0)) - 2.4;
	float pond = length((p + vec2(15,10)) / vec2(6.6,4.8));
	pond = min(pond, length((mod(p,100.0) - vec2(55,56)) / vec2(8,6)));
	// Keep the same grouped brush as the grass. Bound its offset so the
	// last wet stroke stays close to the exact collision and fishing line.
	vec2 shore = p + clamp(detail-p,vec2(-.18),vec2(.18));
	float stream = abs(shore.x - 19. - 4.*sin(shore.y*TAU/100.) - 1.8*sin(shore.y*TAU/40.)) - 2.4;
	float pool = min(length((shore+vec2(15,10))/vec2(6.6,4.8)),length((mod(shore,100.)-vec2(55,56))/vec2(8,6)));
	float bank = min(stream,(pool-1.)*5.);
	float lip_noise = noise(detail,1.)-.5;
	bank += .26*lip_noise + .13*(speck-.5);
	float boundary = min(river,(pond-1.)*5.);
	bank = clamp(bank,boundary-.24,boundary+.24);
	bool waterside = (r>=40. || length(hub)==0.) && bank<.72 && (lava<=.5 || river<=.70 || pond<=1.15);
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
	// Pools of ink interrupt the depth bands. Glints use whole brush cells,
	// never the unsnapped screen position or a continuously sliding wave.
	if (waterside) {
		float beat = floor(TIME*5.);
		float fleck = noise(detail,2.)-.5;
		float depth = -bank + fleck*.96 + lip_noise*.37;
		vec3 water = vec3(.035,.44,.72);
		if (depth>.54) { water = vec3(.035,.329,.666); }
		if (depth>1.31) { water = vec3(.061,.237,.578); }
		if (depth>2.08) { water = vec3(.083,.19,.479); }
		water += vec3(.0,.049,.075)*step(.52,dapple);
		vec2 ripple = vec2(cell.x/8.,cell.y);
		float seed = hash_cell(floor(ripple),200.);
		float tick = floor(mod(beat+seed*40.,18.));
		float glint = abs(fract(ripple.x)-(.29+tick*.023));
		if (seed>.841 && glint<.31) {
			water += vec3(.0,.10,.135);
			if (seed>.953 && glint<.22 && tick<13.) { water = vec3(.16,.77,.92); }
		}
		// A split cyan shelf, scattered white foam and a bank of cut stone.
		if (bank>-.49+fleck*.55) { water = vec3(.046,.573,.781); }
		if (bank>-.285+lip_noise*.30) { water = vec3(.084,.749,.823); }
		if (bank>-.122 && (speck>.19 || bank>-.049)) { water = vec3(.772,.974,.942); }
		if (bank<-.38 && bank>-.67 && speck>.864) { water = vec3(.39,.896,.921); }
		tone = mix(water,vec3(.5,.84,.97),ice*.58);
		tone = mix(tone,ember*(.66+depth*.04+dapple*.58),lava);
		tone = shift_ink(tone,climate.x);
		if (bank>0.) {
			float rim = bank + .25*fleck;
			tone = vec3(.116,.097,.258);
			if (rim>.163) { tone = vec3(.25,.185,.408); }
			if (rim>.281) { tone = vec3(.344,.272,.52)+.085*step(.52,speck); }
			if (rim<=.44) { tone = shift_ink(tone,climate.x); }
			if (rim>.44) { tone = COLOR.rgb*vec3(.76,.89,.91); }
			if (rim>.551) { tone = COLOR.rgb*vec3(1.08,1.16,1.11); }
			if (rim>.65) { tone = COLOR.rgb; }
		}
	}
	// The settlement track connects the doors back to the main paths.
	float lane = max(abs(street.y-6.4)-1.15,abs(street.x+14.)-18.);
	if (lots>=3) {
		lane = min(lane,max(abs(street.x+7.)-1.,abs(street.y-14.7)-8.7));
		lane = min(lane,max(abs(street.x+23.)-1.1,abs(street.y-13.)-7.));
		lane = min(lane,max(abs(street.x+15.3)-8.7,abs(street.y-18.4)-1.));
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
	if (waterside) {
		float deck = 99.;
		if (river<=.8) {
			for (int i=0; i<deck_count; i++) {
				deck = min(deck,abs(p.y-deck_rows[i]));
			}
		}
		edge = deck<=1.55 ? -.9 : 1.;
		dist = deck;
	}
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
		if (waterside) {
			float run = p.x*1.26;
			float plank = fract(run);
			float grade = hash_cell(vec2(floor(run),0.),200.);
			tone = mix(vec3(.67,.324,.351),vec3(.88,.513,.415),step(.37,grade));
			if (plank<.15) { tone = vec3(.277,.152,.31); }
			if (plank>.80) { tone = vec3(.978,.677,.489); }
			if (dist>1.18) { tone *= vec3(.63,.51,.64); }
			if (dist>1.04 && dist<1.23 && abs(plank-.48)<.13) { tone = vec3(1.,.817,.58); }
		}
		if (edge<=.138 || waterside) { tone = shift_ink(tone,climate.x); }
	}
	// Project hard-edged indigo shadows, quantized in the world plane.
	float shadow = shade_at(detail);
	tone = mix(tone, tone*vec3(.14,.17,.38)+vec3(.028,.04,.147),shadow*(1.-.54*lava));
	ALBEDO = OUTPUT_IS_SRGB ? tone : pow(tone, vec3(2.2));
}
