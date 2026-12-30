shader_type spatial;
render_mode unshaded, cull_disabled;

// glTF stores linear vertex colors. Compatibility renders to an sRGB target.
#include "res://assets/brush.gdshaderinc"
varying vec3 world_position;
varying vec3 relief;
uniform bool cliff = false;
uniform bool silhouette = false;
uniform vec3 traveler;
uniform vec2 lamps[4];
uniform int lamp_count;
uniform bool is_player = false;
uniform vec4 cloth = vec4(0.0);
uniform vec4 resource_tint = vec4(0.0);
uniform float hue_degrees = 0.;
uniform bool pigment = false;
uniform bool foliage = false;
uniform vec4 impact = vec4(0.0);
uniform bool frost = false;

void vertex() {
	if (foliage) {
		float phase = floor(TIME*6.)*.34+MODEL_MATRIX[3].x*.37;
		VERTEX.x += sin(phase)*.097*smoothstep(2.4,5.5,VERTEX.y);
	}
	relief = VERTEX*length(MODEL_MATRIX[0].xyz);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 paint = pigment ? pow((shift_ink(COLOR.rgb,hue_degrees)+.055)/1.055,vec3(2.4)) : COLOR.rgb;
	if (cloth.a > 0.5 && paint.b > paint.r * 0.55) { paint = cloth.rgb * max(0.12, length(paint)); }
	if (resource_tint.a > 0.5) { paint = resource_tint.rgb * (0.41 + length(paint)); }
	if (frost) { paint = vec3(0.04, 0.39, 0.85) * (0.15 + 1.6 * max(paint.r, paint.b)); }
	if (cliff) {
		// Break up large rock walls and turf caps at a fixed metre scale.
		vec2 cell = stroke_center(vec2(relief.x,relief.z*.58-relief.y*.82)*5.5);
		float mark = hash_cell(cell,200.);
		float wash = noise(cell,16.)*.73+noise(cell,4.)*.27+.09*(mark-.5);
		paint *= .69+floor(wash*6.)*.105;
		if (wash<.31) { paint = mix(paint,vec3(.021,.019,.122),.34); }
		if (mark>.982) { paint += vec3(.067,.079,.04); }
	}
	vec3 relative = world_position - traveler;
	vec3 view_offset = mat3(VIEW_MATRIX) * relative;
	float radius = length(view_offset.xy);
	float height = relative.y + 0.93;
	if (!is_player && height > 0.2 && view_offset.z > 0.0 &&
			(mat3(VIEW_MATRIX)*vec3(relative.x,0.,relative.z)).z > .05) {
		// Open a wider window beneath the canopy so the path ahead stays visible.
		float ppm = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * .5;
		float opening = max(48.0 / ppm, mix(2.35, 3.2, smoothstep(2.0, 5.0, height)));
		if (radius < opening || (radius < opening * 1.12 &&
				mod(floor(view_offset.x*ppm*.5) + floor(view_offset.y*ppm*.5), 2.0) < 1.0)) {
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
	if (is_player) {
		// Lift the shadow faces of the inhabitants and wildlife.
		paint = paint*1.23+vec3(.009,.002,.016);
	}
	paint = mix(paint,impact.rgb,impact.a);
	if (OUTPUT_IS_SRGB) {
		paint = max(1.055 * pow(paint, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	}
	ALBEDO = silhouette ? vec3(1.,0.,0.) : floor(paint*31.+.5)/31.;
}
