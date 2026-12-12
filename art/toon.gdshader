shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform float night = 0.0;
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
varying vec3 screen_delta;
varying float world_height;
varying float glow;
void vertex() {
	glow = 1.0 - COLOR.a;
	vec3 world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_height = world_pos.y;
	screen_delta = mat3(VIEW_MATRIX)*(world_pos - focus);
}

void fragment() {
	// Only street geometry receives focus. Preserve the pavement and vehicle below it.
	if (world_height > 0.42 && screen_delta.z > 0.8 && dot(screen_delta.xy,screen_delta.xy) < 6.25 &&
			mod(floor(FRAGCOORD.x)+floor(FRAGCOORD.y),2.) < 1.) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	EMISSION = ALBEDO * glow * (0.37 + night * 1.64);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float d = dot(NORMAL, LIGHT);
		vec3 band = (d < -0.14 || ATTENUATION < 0.45) ? vec3(0.48,0.41,0.76)
			: (d < 0.57 ? vec3(0.84,0.78,0.89) : vec3(1.04,1.0,0.96));
		DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL,LIGHT),0.18);
	}
}
