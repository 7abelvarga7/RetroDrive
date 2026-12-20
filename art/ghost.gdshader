shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform float opacity = 0.6;
uniform vec2 wheel_state;

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

void vertex() {
	if (UV2.y > 0.01) {
		vec3 hub = vec3(UV,UV2.x);
		vec3 local = VERTEX - hub;
		mat2 spin = turn(wheel_state.x/UV2.y);
		local.yz = spin*local.yz;
		NORMAL.yz = spin*NORMAL.yz;
		if (hub.z > 0.) {
			mat2 steer = turn(wheel_state.y);
			local.xz = steer*local.xz;
			NORMAL.xz = steer*NORMAL.xz;
		}
		VERTEX = hub+local;
	}
}

void fragment() {
	float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);
	float light = dot(COLOR.rgb,vec3(0.23,0.68,0.09));
	ALBEDO = mix(vec3(0.013,0.20,0.32),vec3(0.17,0.97,0.84),clamp(0.24+light*0.52+rim,0.0,1.0));
	ALPHA = opacity*(0.43+rim*0.54);
}
