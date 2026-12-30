shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://assets/brush.gdshaderinc"

uniform vec3 stone;
uniform bool arena = true;
varying vec2 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}

void fragment() {
	vec2 cell = stroke_center(vec2(pos.x-pos.y,-pos.y-pos.x)*vec2(4.,2.5));
	vec2 p = cell/vec2(4.,2.5);
	float ink = hash_cell(cell,200.);
	float wash = noise(p,4.)+.066*ink;
	float light = floor(wash*6.)/6.;
	vec3 tone = stone*vec3(.65,.67,.81)+vec3(.115,.094,.147)*light;
	vec2 floor_uv = p*vec2(.52,.62);
	floor_uv.x += .5*mod(floor(floor_uv.y),2.);
	float tile = hash_cell(floor(floor_uv),200.);
	vec2 bevel = abs(fract(floor_uv)-.5);
	float edge = max(max(bevel.x,bevel.y),.61*(bevel.x+bevel.y));
	if (arena) {
		float radius = length(p)*.70710678;
		float turn = atan(p.y,p.x);
		float arc = abs(mod(turn+PI/8.,PI/4.)-PI/8.);
		if (edge>.451 && tile>.31) { tone *= .80; }
		if (tile>.73) { tone += vec3(.038,.032,.065); }
		if (radius>11.46) { tone *= .68; }
		if (abs(radius-11.46)<.17 || abs(radius-5.)<.2) { tone += vec3(.24,.194,.169); }
		if (abs(radius-13.32)<.22 || (abs(radius-12.45)<.54 && arc<.037)) {
			tone = mix(vec3(.73,.32,.28),vec3(1.,.763,.388),step(.45,ink));
		}
		if (radius<4.4 && arc*radius<(4.6-radius)*.181) { tone += vec3(.19,.12,.16); }
		if (radius<1.21 || radius>13.75) { tone *= .61; }
	} else {
		if (min(abs(pos.x),abs(pos.y))<1.79+.47*(wash-.5)) {
			tone = vec3(.78,.473,.55)+vec3(.179,.162,.125)*light;
			if (edge>.439 && tile>.56) { tone *= .86; }
		} else if (ink>.96) { tone += vec3(.019,.095,.064); }
	}
	ALBEDO = OUTPUT_IS_SRGB ? tone : pow(tone,vec3(2.2));
}
