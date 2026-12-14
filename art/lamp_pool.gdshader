shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float night;
uniform vec2 focus;
uniform bool road_beam = false;
varying flat vec3 axis;
varying flat float span;
varying flat vec3 origin;
varying flat vec3 tint;
varying flat float radius;

void vertex() {
	origin = MODEL_MATRIX[3].xyz;
	radius = length(MODEL_MATRIX[0].xyz)*0.5;
	tint = COLOR.rgb;
	axis = normalize(MODEL_MATRIX[2].xyz);
	span = length(MODEL_MATRIX[2].xyz);
}

void fragment() {
	// Project onto the actual pavement and kerbs, including ramps. Compatibility
	// uses OpenGL clip coordinates for both camera projections.
	float d = textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 view_pos = INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,d)*2.0-1.0,1.0);
	vec3 world = (INV_VIEW_MATRIX*vec4(view_pos.xyz/view_pos.w,1.)).xyz;
	vec3 delta = world-origin;
	float r = length(delta.xz)/radius;
	float pool = (1.-smoothstep(0.0,1.0,r))*(1.-smoothstep(0.12,1.65,abs(delta.y)));
	float fade = 1.-smoothstep(51.,71.,distance(focus,origin.xz));
	if (road_beam) {
		// The local Z axis runs from the bumper to the diffuse edge.
		float t = dot(delta,axis)/span+0.5;
		float side = abs(dot(delta.xz,vec2(-axis.z,axis.x)));
		float width = mix(radius*0.32,radius,clamp(t,0.,1.));
		float feather = 1.-smoothstep(width*0.24,width,side);
		float falloff = 1.-smoothstep(0.19,1.0,t);
		float above = abs(delta.y-dot(delta,axis)*axis.y);
		pool = feather*falloff*smoothstep(0.,0.12,t)*(1.-smoothstep(0.14,0.96,above));
		fade = 1.-smoothstep(30.,41.,distance(focus,origin.xz));
	}
	ALBEDO = tint;
	ALPHA = 0.31*night*pool*fade;
}
