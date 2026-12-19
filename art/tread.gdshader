shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
varying vec3 mark;
void vertex() {
	mark = INSTANCE_CUSTOM.xyz;
}
void fragment() {
	float edge = smoothstep(0.0,0.12,min(UV.x,1.0-UV.x));
	float age = smoothstep(2.2,6.0,clock-mark.x);
	ALBEDO = vec3(0.054,0.043,0.093);
	if (mark.z>0.25) {
		ALBEDO = mark.z>0.75 ? vec3(0.19,0.28,0.46) : vec3(0.081,0.039,0.025);
		edge *= 0.78+0.22*step(0.39,abs(UV.x-0.5));
	}
	ALPHA = mark.y*edge*(1.0-age);
}
