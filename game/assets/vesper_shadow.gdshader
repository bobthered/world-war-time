shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
void fragment(){
	float dist = length((UV-.5)*2.);
	ALBEDO = vec3(.026,.008,.077);
	ALPHA = .81*(1.-smoothstep(.34,1.,dist));
}
