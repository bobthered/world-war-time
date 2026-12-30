shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 lights[8];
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

void fragment() {
	vec3 base = texture(frame, SCREEN_UV).rgb;
	float altitude = sin((hour-6.0)*TAU/24.0);
	float day = smoothstep(-0.26,0.56,altitude);
	// Change brightness with the clock while preserving each region's hue.
	float tint = mix(0.49,1.0,day);
	float light = 0.0;
	for (int i=0;i<count;i++) {
		vec2 delta = SCREEN_UV/SCREEN_PIXEL_SIZE - lights[i];
		float power = max(0.0,1.0-length(delta)/74.0);
		light += power*power;
	}
	light = floor(light*16.0)/16.0;
	vec3 shade = base*tint + (0.22+base)*vec3(1.85,0.89,0.25)*light*(1.10-day);
	// Keep the traveler's gold and the lit cottage windows bright at night.
	float amber = step(0.86,base.r)*step(0.61,base.g)*step(base.b,0.55);
	shade = mix(shade,max(shade,base),amber*0.88);
	float rim = smoothstep(0.32,0.68,length(SCREEN_UV-0.5));
	COLOR = vec4(shade*(1.0-rim*0.15)+vec3(0.55,0.025,0.08)*hurt*rim,1.0);
	float stroke = outline(SCREEN_UV);
	COLOR.rgb = mix(COLOR.rgb,stroke>0. ? vec3(1.) : vec3(.121,.078,.185),abs(stroke));
}
