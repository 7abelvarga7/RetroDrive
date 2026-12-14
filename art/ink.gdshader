shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D z_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform float range_z = 179.9;
uniform float pixel_world = 0.0666667;
uniform float dive = 0.0;
uniform bool monochrome = false;
uniform bool perspective = false;
uniform vec3 haze;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}
// Orthographic depth is linear. Compare the foreground pixel only to avoid double rims.
// Reconstruct local normal changes with opposing finite differences (also works on GL).
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float z = textureLod(z_buffer,uv,0.).r;
	vec4 samples = vec4(
		textureLod(z_buffer,uv+vec2(px.x,0.),0.).r,
		textureLod(z_buffer,uv-vec2(px.x,0.),0.).r,
		textureLod(z_buffer,uv+vec2(0.,px.y),0.).r,
		textureLod(z_buffer,uv-vec2(0.,px.y),0.).r);
	vec4 gap = (z-samples)*range_z;
	float meters = 0.0;
	float unit = pixel_world;
	if (perspective) {
		// Reconstruct view-space depth from reverse-Z in the driving camera.
		meters = 10.24/(0.08+127.92*z);
		gap = 10.24/(vec4(0.08)+127.92*samples)-meters;
		unit = max(0.002,meters*0.00368);
	}
	float edge = max(max(gap.x, gap.y),max(gap.z, gap.w));
	vec2 normal_change = gap.xz + gap.yw;
	float crease = smoothstep(1.74*unit,2.35*unit,max(normal_change.x,normal_change.y));
	vec3 color = textureLod(frame,uv,0.).rgb;
	float rim = step(max(0.38,1.73*unit),edge);
	if (perspective) {
		// Ignore the continuous depth gradient on roads leading to the horizon.
		float fold = max(normal_change.x,normal_change.y);
		rim = smoothstep(unit*3.0,unit*6.0,min(edge,fold));
		crease *= 1.0-smoothstep(22.0,54.0,meters);
	}
	color = mix(color,vec3(0.085,0.065,0.153),max(0.92*rim,0.62*crease));
	if (perspective) {
		vec3 mist = mix(vec3(0.66,0.81,0.90),vec3(1.,0.59,0.51),haze.y);
		mist = mix(mist,vec3(0.10,0.09,0.22),haze.x);
		mist = mix(mist,vec3(0.47,0.51,0.61)*(1.0-haze.x*0.70),haze.z*0.7);
		float density = smoothstep(27.0-haze.z*12.,119.0-haze.z*28.,meters);
		if (z < 0.000001) {
			float horizon = abs((INV_VIEW_MATRIX*vec4(normalize((INV_PROJECTION_MATRIX*vec4(uv*2.0-1.0,1.0,1.0)).xyz),0.0)).y);
			density = 1.0-smoothstep(0.015,0.34,horizon);
		}
		color = mix(color,mist,density);
	}
	if (monochrome) {
		color = vec3(dot(color, vec3(0.26,0.62,0.12)));
	}
	ALBEDO = mix(color,color*vec3(0.24,0.75,0.93)+vec3(0.0,0.08,0.15),dive);
}
