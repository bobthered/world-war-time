shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float sun;
uniform float glow = 1.;
uniform bool lite;
uniform float hurt;
uniform vec2 drift;
vec3 shine(vec2 p) {
	vec3 c = texture(screen,p).rgb;
	return c*smoothstep(.77,1.,max(c.r,max(c.g,c.b)));
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen,uv).rgb;
	vec3 side = texture(screen,uv+vec2(d.x,0.)).rgb;
	vec3 low = texture(screen,uv+vec2(0.,d.y)).rgb;
	float edge = max(length(side),length(low))-length(c);
	c = mix(c,vec3(.022,.013,.083),.69*smoothstep(.23,.56,edge));
	vec3 halo = vec3(0.);
	if (glow>0.) {
		if (lite) {
			vec2 o = d*vec2(2.3,1.7);
			halo = (shine(uv+o)+shine(uv-o)+shine(uv+vec2(o.x,-o.y))+shine(uv+vec2(-o.x,o.y)))*.21;
		} else {
			for(int i=0;i<6;i++) {
				float t = float(i)*1.04719755;
				vec2 v = vec2(cos(t),sin(t))*d;
				halo += shine(uv+v*2.)*.11+shine(uv+v*4.4)*.052;
			}
		}
	}
	vec2 q = (uv-.5)*2.;
	float dark = smoothstep(.36,1.58,dot(q,q));
	float beam = uv.x+uv.y*.3+drift.x+drift.y*.3;
	float ray = sin(beam*26.+TIME*.14)*.5+.5;
	ray = pow(ray,8.)*.76+pow(.5+.5*sin(beam*78.+TIME*.23),5.)*.22;
	c += mix(vec3(.057,.089,.19),vec3(.35,.29,.129),sun)*ray*(1.-uv.y);
	c += halo*glow*.31;
	c = mix(c,vec3(.006,.008,.063),dark*.51)+hurt*vec3(.68,.03,.11)*dark;
	COLOR = vec4(c,1.);
}
