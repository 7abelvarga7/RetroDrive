shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

varying float glow;
void vertex() {
	glow = 1.0 - COLOR.a;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = ALBEDO * glow;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float d = dot(NORMAL, LIGHT);
		vec3 band = (d < -0.14 || ATTENUATION < 0.45) ? vec3(0.45,0.39,0.67)
			: (d < 0.57 ? vec3(0.84,0.78,0.89) : vec3(1.04,1.0,0.96));
		DIFFUSE_LIGHT += ALBEDO * band * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * max(dot(NORMAL,LIGHT),0.18);
	}
}
