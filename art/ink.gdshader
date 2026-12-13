shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D z_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform float range_z = 179.9;
uniform float pixel_world = 0.0666667;
uniform float dive = 0.0;
uniform bool monochrome = false;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}
// Orthographic depth is linear. Compare the foreground pixel only to avoid double rims.
// Reconstruct local normal changes with opposing finite differences (also works on GL).
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float z = textureLod(z_buffer,uv,0.).r;
	vec4 gap = (z - vec4(
		textureLod(z_buffer,uv+vec2(px.x,0.),0.).r,
		textureLod(z_buffer,uv-vec2(px.x,0.),0.).r,
		textureLod(z_buffer,uv+vec2(0.,px.y),0.).r,
		textureLod(z_buffer,uv-vec2(0.,px.y),0.).r)) * range_z;
	float edge = max(max(gap.x, gap.y),max(gap.z, gap.w));
	vec2 normal_change = gap.xz + gap.yw;
	float crease = smoothstep(1.74*pixel_world,2.35*pixel_world,max(normal_change.x,normal_change.y));
	vec3 color = textureLod(frame,uv,0.).rgb;
	color = mix(color,vec3(0.085,0.065,0.153),max(0.92*step(max(0.38,1.73*pixel_world),edge),0.62*crease));
	if (monochrome) {
		color = vec3(dot(color, vec3(0.26,0.62,0.12)));
	}
	ALBEDO = mix(color,color*vec3(0.24,0.75,0.93)+vec3(0.0,0.08,0.15),dive);
}
