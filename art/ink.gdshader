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
// The city has a fixed driving frustum and its own weather. Orbit has
// separate atmospheric fog and a much longer line of sight in space.
uniform vec2 orbit_clip = vec2(0.0);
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
		float front = orbit_clip.x>0.0 ? orbit_clip.x : 0.08;
		float back = orbit_clip.x>0.0 ? orbit_clip.y : 128.0;
		meters = front*back/(front+(back-front)*z);
		gap = front*back/(vec4(front)+(back-front)*samples)-meters;
		unit = max(0.002,meters*1.33/VIEWPORT_SIZE.y);
	}
	float edge = max(max(gap.x, gap.y),max(gap.z, gap.w));
	vec2 normal_change = gap.xz + gap.yw;
	float crease = smoothstep(1.50*unit,2.80*unit,max(normal_change.x,normal_change.y));
	vec3 color = textureLod(frame,uv,0.).rgb;
	float limit = max(0.38,1.73*unit);
	float rim = smoothstep(limit*0.76,limit*1.24,edge);
	// Resolve isolated high-contrast samples before drawing the ink edge.
	// Keep the HUD and letters outside this pass.
	vec3 a = textureLod(frame,uv+vec2(px.x,0.),0.).rgb;
	vec3 b = textureLod(frame,uv-vec2(px.x,0.),0.).rgb;
	vec3 c = textureLod(frame,uv+vec2(0.,px.y),0.).rgb;
	vec3 d = textureLod(frame,uv-vec2(0.,px.y),0.).rgb;
	vec3 avg = (a+b+c+d)*0.25;
	float contrast = smoothstep(0.055,0.32,length(color-avg));
	float isolated = 1.0-smoothstep(0.12,0.7,length(a-b)+length(c-d));
	color = mix(color,avg,contrast*(0.10+0.32*isolated));
	// Avoid drawing an opaque black contour on isolated depth noise.
	float surround = min(min(gap.x,gap.y),min(gap.z,gap.w));
	float isolated_depth = smoothstep(1.25*unit,4.0*unit,surround);
	rim *= 1.0-isolated_depth*0.76;
	crease *= 1.0-isolated_depth*0.75;
	if (perspective) {
		// Ignore the continuous depth gradient on roads leading to the horizon.
		float fold = max(normal_change.x,normal_change.y);
		rim = smoothstep(unit*2.7,unit*6.4,min(edge,fold));
		rim *= (1.0-isolated_depth*0.85)*0.55*(1.0-smoothstep(5.0,33.0,meters));
		crease *= 0.31*(1.0-smoothstep(4.0,23.0,meters));
		color = mix(color,avg,0.22+0.42*smoothstep(8.,42.,meters));
	}
	color = mix(color,vec3(0.085,0.065,0.153),max(0.92*rim,0.62*crease));
	if (perspective && orbit_clip.x==0.0) {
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
