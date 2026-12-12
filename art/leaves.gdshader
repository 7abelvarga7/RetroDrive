shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform sampler2D foliage : source_color, filter_nearest, repeat_disable;
uniform vec3 focus;
uniform float wind;
varying vec3 position_ws;
void vertex() {
	VERTEX.x += wind * 0.06 * pow(1.0-UV.y,2.0);
	position_ws = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec4 sample_color = texture(foliage, UV);
	// Open a small stippled window only where the billboard covers the player.
	vec3 to_focus = position_ws - focus;
	vec3 screen_delta = mat3(VIEW_MATRIX) * to_focus;
	if (screen_delta.z > 0.1 && length(screen_delta.xy) < 1.7 && mod(floor(FRAGCOORD.x)+floor(FRAGCOORD.y),2.0) < 1.0) {
		discard;
	}
	ALPHA = sample_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = sample_color.rgb;
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(vec3(0.56,0.47,0.76),vec3(1.0),ATTENUATION)*LIGHT_COLOR/PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.48;
	}
}
