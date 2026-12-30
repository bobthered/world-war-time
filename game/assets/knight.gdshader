shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float gloss = 1.0;

// The camera is fixed in elevation. Keep the bright steel edge on the
// upper left of the screen as the player changes direction.
void fragment() {
	vec3 n = normalize(NORMAL);
	if (n.z < 0.) { n = -n; }
	float key = dot(n,normalize(vec3(-0.58,0.78,0.46)));
	float band = smoothstep(-0.1,0.04,key);
	float shine = smoothstep(0.52,0.66,key);
	vec3 tint = mix(vec3(0.16,0.19,0.29),vec3(0.54,0.58,0.68),band);
	tint = mix(tint,vec3(1.13,1.05,0.97),shine);
	float glint = pow(max(dot(n,normalize(vec3(-0.34,0.5,0.79))),0.),38.);
	float rim = (1.-smoothstep(0.0,0.23,n.z))*smoothstep(0.1,0.6,n.x+0.4*n.y);
	vec3 paint = COLOR.rgb*tint + (gloss*0.89*glint+0.33*rim)*sqrt(COLOR.rgb);
	if (OUTPUT_IS_SRGB) {
		paint = max(1.055*pow(paint,vec3(1./2.4))-0.055,vec3(0.));
	}
	ALBEDO = paint;
}
