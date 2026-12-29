shader_type spatial;
render_mode unshaded;
uniform sampler2D painting : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 density;
uniform vec2 centre;
uniform float sun;
uniform vec4 flare;
uniform vec3 fire_color;
varying vec2 coord;
void vertex() {
	coord = VERTEX.xz;
}
float lamp(vec2 p) {
	return exp(-dot(p,p)*.00025);
}
void fragment() {
	vec2 p = coord*density+centre;
	vec2 uv = p/vec2(1536.,1024.);
	// Beyond the edges use the outer branches as a shaded canopy for ultrawide.
	vec2 edge = max(-uv,uv-1.);
	float outside = smoothstep(-.046,.093,max(edge.x,edge.y));
	uv = 1.-abs(mod(uv,2.)-1.);
	vec3 paint = texture(painting,uv).rgb;
	float pool = smoothstep(.15,.39,paint.g-paint.r)*step(1030.,p.x)*step(695.,p.y);
	float ripple = sin(p.y*.52+sin(p.x*.07+TIME*1.6)+TIME*2.);
	float cloud = .5+.5*sin(coord.x*.34+sin(coord.y*.3)+TIME*.18);
	float moon = exp(-dot(coord,coord)*.003);
	vec3 dusk = vec3(.59,.68,.93)+moon*vec3(.105,.032,.04)+.1*cloud;
	float cool = .5+.5*sin(p.x*.008+p.y*.003+cloud*.73);
	dusk *= mix(vec3(.58,1.08,.9),vec3(1.25,.77,.96),cool);
	vec3 c = paint*mix(dusk,vec3(1.21,1.14,.98)+.11*cloud,sun);
	c += vec3(.018,.008,.048)*moon;
	c += vec3(.14,.59,.48)*smoothstep(.55,1.,ripple)*pool;
	float glow = lamp(p-vec2(501.,158.))+lamp(p-vec2(868.,70.))+lamp(p-vec2(964.,133.));
	c += glow*vec3(.75,.37,.093)*(.83+.085*sin(TIME*5.));
	vec2 d = coord-flare.xy;
	c += fire_color*flare.z*exp(-dot(d,d)*.28);
	ALBEDO = mix(c,c*.22+vec3(.008,.004,.037),outside);
}
