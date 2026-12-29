shader_type spatial;
render_mode unshaded;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform float sun = 0.0;
uniform bool lite;
uniform vec4 flare;
uniform vec3 fire_color;
uniform vec4 shore;
varying vec2 coord;
float hash21(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float cloud(vec2 p) {
	vec2 f = fract(p);
	f *= f*(3.-2.*f);
	vec2 i = floor(p);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
		mix(hash21(i+vec2(0,1)),hash21(i+1.),f.x),f.y);
}
void vertex() {
	coord = VERTEX.xz;
}
void fragment() {
	vec2 p = coord;
	float nx = cloud(p*.47);
	float m = cloud(p*.15+1.77);
	float grain = lite ? hash21(floor(p*4.)) : cloud(p*4.);
	float broad = lite ? .5+.36*sin(p.x*.23+p.y*.16+TIME*.085) : cloud(p*.064+TIME*.011);
	vec2 q = p+vec2(nx,m)*1.25;
	vec3 a = texture(soil,q/19.).rgb;
	vec3 b = texture(soil,vec2(-q.y,q.x)/13.2).rgb;
	vec3 pigment = mix(a,b,smoothstep(.25,.72,m));
	// A worn road through a clearing. Break the edges at three different scales.
	float worn = abs(p.x+sin(.33*p.y)*2.6+p.y*.28+nx*1.5-.7);
	float mask = 1.-smoothstep(.41,2.7,worn+grain*.54-m*1.15);
	float meadow = 1.-smoothstep(5.,12.,length(p*vec2(1.,.9))+nx*2.4+grain);
	float moon = smoothstep(.21,.7,nx*.24+m*.28+broad*.48);
	vec3 root = vec3(.42,.77,.94);
	vec3 trail = vec3(1.39,1.02,1.24);
	vec3 tint = mix(root,vec3(.92,.94,1.34),meadow);
	tint = mix(tint,trail,mask*.76);
	vec3 c = pigment*tint*(.67+.39*moon+.32*meadow+.2*grain);
	c += vec3(.089,.036,.087)*mask;
	c += vec3(.009,.003,.06)*meadow;
	c = mix(c,c*vec3(1.39,1.51,1.09)+vec3(.08,.115,.012)*moon,sun);
	float water = length((p-shore.xy)/shore.zw)+(nx-.52)*.099+(grain-.5)*.028;
	float wave = sin(water*74.-TIME*2.+nx*3.);
	if (water<1.) {
		float ripples = cloud(p*vec2(1.8,9.)+TIME*.44);
		float glint = smoothstep(.71,.84,ripples);
		c = mix(vec3(.014,.062,.155),vec3(.024,.43,.48),water*water*.83+.13*sin(p.x*1.8+nx+TIME*.82));
		c *= .77+sun*.4+nx*.35;
		c += vec3(.18,.65,.63)*(glint*.78+smoothstep(.945,1.,water)*.5+step(.942,wave)*smoothstep(.57,1.,water)*.48);
		c += pigment*.15;
	} else {
		c *= .63+.37*smoothstep(1.,1.26,water);
	}
	// Two lamplight pools and the meridian's reflection.
	float f = min(length(p-vec2(-7.,-.8)),length(p-vec2(7.6,-6.1)));
	c += vec3(.62,.21,.07)*exp(-f*f*.27)*(.96+.045*sin(TIME*4.));
	vec2 v = p-vec2(-1.8,-5.5);
	c += vec3(.01,.32,.37)*exp(-dot(v,v)*.151);
	vec2 offset = p-flare.xy;
	c += fire_color*flare.z*exp(-dot(offset,offset)*.28);
	float radius = length(p);
	float edge = 1.-smoothstep(.0,.072,abs(radius-12.55));
	float glyph = edge>0. ? step(.72,sin(atan(p.y,p.x)*48.)) : 0.;
	c += vec3(.26,.78,.78)*edge*(.24+.35*glyph);
	c *= 1.-smoothstep(12.55,21.,radius)*.85;
	ALBEDO = c;
}
