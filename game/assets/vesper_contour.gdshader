shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform float far_plane;
void vertex(){
	POSITION = vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 d = 1./VIEWPORT_SIZE;
	// Reverse Z is linear in this orthographic view. Only ink the far side
	// of a depth break so narrow sword tips and fingers retain their color.
	float z = texture(depth_map,uv).r;
	float front = max(max(texture(depth_map,uv+vec2(d.x,0.)).r,texture(depth_map,uv-vec2(d.x,0.)).r),
		max(texture(depth_map,uv+vec2(0.,d.y)).r,texture(depth_map,uv-vec2(0.,d.y)).r));
	ALBEDO = vec3(.026,.01,.065);
	ALPHA = .95*smoothstep(.14,.46,(front-z)*far_plane);
}
