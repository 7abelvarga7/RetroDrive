shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform vec4 skin : source_color;
uniform vec4 shirt : source_color;
uniform vec4 arms : source_color;
uniform vec4 pants : source_color;
uniform vec4 shoes : source_color;
uniform vec4 hair : source_color;
void fragment() {
	vec4 mask = texture(sheet,UV);
	ALPHA = mask.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = mask.rgb;
	if (mask.r > 0.9 && mask.g < 0.1) {
		c = mask.b > 0.9 ? hair.rgb : skin.rgb;
	} else if (mask.g > 0.9) {
		c = mask.r > 0.9 ? pants.rgb : (mask.b > 0.9 ? shoes.rgb : shirt.rgb);
	} else if (mask.b > 0.9) {
		c = arms.rgb;
	}
	ALBEDO = c;
}
void light() {
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ?
		mix(vec3(0.6,0.52,0.78),vec3(1.0),ATTENUATION)/PI : vec3(ATTENUATION));
}
