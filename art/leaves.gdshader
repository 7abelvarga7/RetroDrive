shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform sampler2D foliage : source_color, filter_nearest, repeat_disable;
uniform float wind;
uniform vec2 tile_size = vec2(1.0);
varying flat vec2 tile_origin;
void vertex() {
	tile_origin = tile_size.x < 1.0 ? INSTANCE_CUSTOM.xy : vec2(0.0);
	VERTEX.x += wind * 0.06 * pow(1.0-UV.y,2.0);
}
void fragment() {
	vec2 coord = tile_origin + clamp(UV, vec2(0.0), vec2(0.99999)) * tile_size;
	vec4 sample_color = texture(foliage, coord);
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
