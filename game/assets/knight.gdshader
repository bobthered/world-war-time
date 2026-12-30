shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 armor_dye = vec3(0.0);
uniform float gloss = 1.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	if (n.z < 0.) { n = -n; }
	float key = dot(n,normalize(vec3(-.46,.68,.59)));
	vec3 base = max(1.055*pow(COLOR.rgb,vec3(1./2.4))-.055,vec3(0.));
	// Recolor the blue steel only. Keep skin, scarf, gold and silver trim.
	if (armor_dye.r>0.0 && distance(base,vec3(.427,.624,.80))<.055) {
		base = armor_dye;
	}
	vec3 tint = mix(vec3(.57,.47,.69),vec3(.84,.75,.83),step(-.23,key));
	tint = mix(tint,vec3(1.06,1.,.96),step(.29,key));
	float glint = step(.895,key)*(.055+.142*gloss);
	vec3 paint = base*tint+glint*vec3(1.,.94,.68)*step(.29,length(base));
	if (n.z<.139) { paint *= vec3(.55,.44,.62); }
	paint = floor(paint*31.+.5)/31.;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
