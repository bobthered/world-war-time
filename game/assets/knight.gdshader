shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 armor_dye = vec3(0.0);
uniform bool fallen = false;
uniform float gloss = 1.0;

// The two black panels from character_parts.face are the only eye marks.
// Make both bars cover the same whole number of 2x2 samples. Their depth
// still comes from the head so hair, hats and a turned cheek can hide them.
uniform vec3 eye_anchor = vec3(.18,1.49,.486);
void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	if (max(max(COLOR.r,COLOR.g),COLOR.b) < .001) {
		float side = sign(VERTEX.x);
		vec3 center = eye_anchor*vec3(side,1.,1.);
		vec2 corner = sign(VERTEX.xy-center.xy);
		float ppm = VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])*.5;
		float half_width = max(1.,floor(.055*ppm+.5));
		vec4 eye = MODELVIEW_MATRIX*vec4(center,1.);
		vec2 mid = (MODELVIEW_MATRIX*vec4(0.,center.yz,1.)).xy;
		// Round separation once for the pair while the shoulders sway.
		eye.xy = mid + (floor((eye.xy-mid)*ppm+.5) + corner*vec2(half_width,2.*half_width))/ppm;
		view = eye;
	}
	POSITION = PROJECTION_MATRIX*view;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (n.z < 0.) { n = -n; }
	float key = dot(n,normalize(vec3(.49,.71,.49)));
	vec3 base = max(1.055*pow(COLOR.rgb,vec3(1./2.4))-.055,vec3(0.));
	if (max(max(COLOR.r,COLOR.g),COLOR.b) < .001) { base = vec3(.13,.10,.23); }
	// Recolor the blue steel only. Keep skin, scarf, gold and silver trim.
	if (armor_dye.r>0.0) {
		if (distance(base,vec3(.427,.624,.80))<.055) { base = armor_dye; }
		else if (distance(base,vec3(.098,.224,.376))<.055) { base = armor_dye*.57; }
	}
	// Broad shadow masses and a single restrained steel highlight.
	// Leave both cheeks one warm tone, even under the brim.
	float shade = 1.0-step(-.08,key);
	if (base.r>.93 && base.g>.66 && base.b<.74) { shade = 0.; }
	vec3 paint = base*mix(vec3(1.),vec3(.67,.61,.81),shade);
	paint += vec3(.119,.122,.115)*gloss*step(.84,key)*step(.6,base.b);
	if (fallen) {
		float light = dot(paint,vec3(.3,.55,.15));
		paint = mix(vec3(.085,.025,.17),vec3(.74,.45,1.),light);
		if ((base.r>.65 && base.g<base.r*.43 && base.b<.46) || max(max(COLOR.r,COLOR.g),COLOR.b)<.001) { paint = vec3(1.,.18,.36); }
	}
	paint = floor(paint*31.+.5)/31.;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
