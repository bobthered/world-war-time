shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 lights[8];
uniform bool outdoors;
uniform vec2 pan;
uniform vec2 hero_anchor;
uniform int count;
uniform float hour;
uniform float hurt;
uniform sampler2D silhouettes : filter_nearest, repeat_disable;

float outline(vec2 uv) {
	vec2 px = 1.0/vec2(textureSize(silhouettes,0));
	vec2 self = texture(silhouettes,uv).rg;
	if (max(self.r,self.g) > 0.5) { return 0.0; }
	vec2 near_ring = vec2(0.0);
	float far_ring = 0.0;
	for (int i=0; i<4; i++) {
		vec2 a = vec2(float(i==0)-float(i==2),float(i==1)-float(i==3));
		vec2 b = vec2(-a.y,a.x);
		near_ring = max(near_ring,texture(silhouettes,uv+px*a).rg);
		far_ring = max(far_ring,texture(silhouettes,uv+px*a*2.).r);
		near_ring = max(near_ring,texture(silhouettes,uv+px*(a+b)).rg);
		far_ring = max(far_ring,texture(silhouettes,uv+px*a*4.0).r);
		far_ring = max(far_ring,texture(silhouettes,uv+px*(a*3.0+b*2.0)).r);
		far_ring = max(far_ring,texture(silhouettes,uv+px*(a*3.0-b*2.0)).r);
	}
	return step(.5,max(near_ring.r,far_ring))-step(.5,near_ring.g)*(1.-step(.5,near_ring.r));
}

// One wind cell carries a leaf, a cold mote or a rising ember. Wrap at
// the same 2048-pixel period as the projected world origin.
vec3 wind(vec2 p, vec3 color, float day) {
	float t = floor(TIME*9.)/9.;
	vec2 drift = vec2(9.,4.)*t;
	vec2 cell = floor((p-drift)/128.);
	vec2 offset = mod(p-drift,128.);
	float n = fract(dot(mod(cell,16.),vec2(.738,.309))+.27);
	float phase = n*TAU+t*1.7;
	vec2 at = vec2(30.+n*69.+sin(phase)*7.,64.+sin(n*18.)*44.+cos(phase)*5.);
	vec2 d = floor(offset-at);
	if (n>.69 && abs(d.x)<2. && abs(d.y+.5*sign(d.x))<1.) {
		return mix(color,vec3(1.,.239,.454),.76);
	}
	if (n<.43) {
		float shine = max(0.,sin(phase));
		float radius = length(d);
		color += vec3(1.,.81,.37)*(.93-.34*day)*shine*(step(radius,1.)+.19*max(0.,1.-radius/6.));
	}
	return color;
}

void fragment() {
	vec2 pixel = SCREEN_UV/SCREEN_PIXEL_SIZE;
	vec2 p = floor(pixel+pan);
	// Screen pixels have half-integer centers. Keep each pair on one side
	// of a shared integer boundary, even at fractional camera zoom.
	vec2 uv = SCREEN_UV;
	vec3 mask = texture(silhouettes,uv).rgb;
	bool hero = mask.b>.5 && max(mask.r,mask.g)<.5;
	// Static props, terrain and creatures share the resident grid. Keep the
	// traveler on the separate foot anchor, including along silhouette edges.
	vec2 anchor = floor((hero ? hero_anchor : -pan)+.5);
	vec2 at = (anchor+floor((pixel-anchor)*.5)*2.+.5)*SCREEN_PIXEL_SIZE;
	vec3 peer = texture(silhouettes,at).rgb;
	bool peer_hero = peer.b>.5 && max(peer.r,peer.g)<.5;
	if (hero==peer_hero) { uv = at; }
	vec3 base = texture(frame, uv).rgb;
	float altitude = sin((hour-6.0)*TAU/24.0);
	float day = smoothstep(-0.26,0.56,altitude);
	vec3 shade = base*mix(vec3(.43,.49,.72),vec3(1.),day);
	shade += vec3(.02,.024,.071)*(1.-day);
	if (outdoors) {
		// Broad indigo masses and a few broken shafts from the upper right.
		float x = mod(p.x+p.y*.5+170.+floor(12.*sin(TIME*.094)),512.);
		float fade = 1.-smoothstep(.05,.78,SCREEN_UV.y);
		float beam = step(425.,x)*step(x,476.)+.38*step(394.,x)*step(x,410.);
		float cloud = smoothstep(.16,.87,sin(x*TAU/512.));
		float shadow = clamp(cloud*fade*.58+smoothstep(.6,1.,fade)*.18,0.,.72);
		shade = mix(shade,shade*vec3(.27,.43,.69)+vec3(.025,.037,.109),shadow);
		shade += vec3(.39,.34,.148)*beam*fade*day*.68;
	}
	for (int i=0;i<count;i++) {
		float magic = lights[i].z;
		vec2 d = pixel-lights[i].xy;
		float power = max(0.,1.-length(d)/mix(82.,49.,magic));
		float flicker = .94+.06*sin(float(i)+floor(TIME*7.)*.42);
		vec3 fire = (.22+base)*vec3(1.56,.77,.29)*(1.17-day);
		vec3 glow = vec3(.014,.55,.56)*(1.45-.58*day);
		shade += mix(fire,glow,magic)*floor(power*power*32.)/32.*flicker;
	}
	// Emissive window and crystal highlights stay readable at night.
	float amber = step(.86,base.r)*step(.61,base.g)*step(base.b,.55);
	float crystal = step(.89,base.g)*step(.85,base.b);
	shade = mix(shade,max(shade,base),max(amber,crystal)*.88);
	float rim = smoothstep(.31,.715,length(SCREEN_UV-.5));
	shade = mix(shade,shade*vec3(.54,.63,.76)+vec3(.015,.014,.073),rim);
	if (outdoors) { shade = wind(p,shade,day); }
	float stroke = hero ? 0. : outline(uv);
	shade = mix(shade,stroke>0. ? vec3(.82,1.,.939) : vec3(.09,.073,.18),abs(stroke));
	COLOR = vec4(shade+vec3(.55,.025,.08)*hurt*rim,1.);
}
