shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float sun;
uniform float wind;
uniform float flash;
uniform float dissolve;
uniform bool actor;
uniform bool enemy;
uniform bool frost;
uniform vec3 traveler;
uniform vec4 rivals[4];
varying vec3 location;
varying vec3 normal;
varying vec3 paint;
varying float h;
void vertex() {
	location = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	h = VERTEX.y;
	float bend = wind*clamp(h*.8,0.,1.);
	VERTEX.x += bend*(sin(TIME*1.9+location.x*.96+location.z*.71)+.37*sin(TIME*3.4+location.x*2.));
	normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	paint = max(1.055*pow(max(COLOR.rgb,vec3(0.)),vec3(.41667))-.055,0.);
}
float behind_actor(vec3 offset,float radius) {
	vec3 cam = vec3(dot(offset,vec3(.7071,0.,-.7071)),dot(offset,vec3(-.40825,.8165,-.40825)),dot(offset,vec3(.57735)));
	return cam.z>.2 ? 1.-smoothstep(radius*.64,radius,length(cam.xy)) : 0.;
}
void fragment() {
	float speck = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if (dissolve>speck) discard;
	if (enemy && behind_actor(location-traveler,1.42)*.88>speck) discard;
	if (!actor && location.y>.4) {
		float fade = behind_actor(location-traveler,2.45);
		for(int k=0;k<4;k++){
			fade = max(fade,behind_actor(location-rivals[k].xyz,rivals[k].w+.001));
		}
		if (fade*.97>speck) discard;
	}
	vec3 n = normalize(normal);
	float light = dot(n,normalize(vec3(-.68,.67,.32)));
	float rim = pow(1.-abs(dot(n,vec3(.57735))),4.);
	float cut = .47+.29*step(-.31,light)+.24*step(.13,light)+.16*step(.72,light);
	vec3 shade = mix(vec3(.68,.7,1.09),vec3(1.19,1.24,.98),sun);
	if (actor) shade = mix(shade,vec3(1.),.77);
	vec3 c = paint*cut*shade+vec3(.035,.009,.063);
	c += vec3(.08,.22,.24)*rim*step(.1,light);
	c *= actor ? .97 : .79+.25*smoothstep(.0,.74,h);
	if (max(paint.r,paint.g)>.79) c = mix(c,paint*.92,.39);
	// Short diagonal pen strokes in the shadow band.
	float hatch = step(.78,fract(dot(location,vec3(7.5,5.5,-7.5))));
	if (light<-.24) c = mix(c,c*vec3(.57,.45,.75),.54*hatch);
	if (frost) c = c*vec3(.6,.9,1.)+vec3(.06,.28,.33);
	if (dissolve>0. && speck<dissolve+.13) c = vec3(1.,.42,.18);
	ALBEDO = mix(c,vec3(1.,.92,.88),flash);
}
