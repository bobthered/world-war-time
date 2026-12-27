shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 lights[8];
uniform int count;
uniform float hour;
uniform float hurt;

void fragment() {
	vec3 base = texture(frame, SCREEN_UV).rgb;
	float altitude = sin((hour-6.0)*TAU/24.0);
	float day = smoothstep(-0.26,0.56,altitude);
	float twilight = 1.0 - smoothstep(0.0,0.45,abs(altitude));
	vec3 tint = mix(vec3(0.39,0.48,0.79),vec3(1.04,1.02,0.98),day);
	tint += vec3(0.36,0.06,0.0)*twilight;
	float light = 0.0;
	for (int i=0;i<count;i++) {
		vec2 delta = SCREEN_UV*vec2(640,480) - lights[i];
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
}
