shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 armor_dye = vec3(0.0);
uniform float gloss = 1.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	if (n.z < 0.) { n = -n; }
	float key = dot(n,normalize(vec3(.49,.71,.49)));
	vec3 base = max(1.055*pow(COLOR.rgb,vec3(1./2.4))-.055,vec3(0.));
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
	paint = floor(paint*31.+.5)/31.;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
