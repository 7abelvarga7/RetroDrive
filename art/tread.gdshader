shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
varying vec2 mark;
void vertex() {
	mark = INSTANCE_CUSTOM.xy;
}
void fragment() {
	float edge = smoothstep(0.0,0.12,min(UV.x,1.0-UV.x));
	float age = smoothstep(2.2,6.0,clock-mark.x);
	ALBEDO = vec3(0.054,0.043,0.093);
	ALPHA = mark.y*edge*(1.0-age);
}
