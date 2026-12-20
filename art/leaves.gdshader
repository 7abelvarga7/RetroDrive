shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform sampler2D foliage : source_color, filter_nearest_mipmap, repeat_disable;
uniform bool woody;
uniform float wind;
uniform vec3 eye;
uniform vec2 tile_size = vec2(1.0);
varying flat vec2 tile_origin;
varying flat float shade;
void vertex() {
	shade = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(0.73,1.97)))*829.47);
	if (shade>0.5) UV.x = 1.-UV.x;
	VERTEX.x *= 0.91+0.18*shade;
	tile_origin = tile_size.x < 1.0 ? INSTANCE_CUSTOM.xy : vec2(0.0);
	VERTEX.x += wind * 0.025 * pow(1.0-UV.y,2.0);
	if (eye.y > 0.5 && (woody || (tile_size.x < 1.0 && INSTANCE_CUSTOM.z > 0.5))) {
		VERTEX = vec3(0.0);
	} else if (eye.y > 0.5) {
		// Rotate around the planted root, including on sloping islands.
		vec3 root = MODEL_MATRIX[3].xyz - MODEL_MATRIX[1].xyz * 0.5;
		vec2 to_eye = eye.xz - root.xz;
		vec2 right = length(to_eye) > 0.001 ? normalize(vec2(to_eye.y,-to_eye.x)) : vec2(1.,0.);
		float width = length(MODEL_MATRIX[0].xyz);
		vec3 pos = root + vec3(right.x * VERTEX.x, VERTEX.y + 0.5, right.y * VERTEX.x) * width;
		VERTEX = (inverse(MODEL_MATRIX)*vec4(pos,1.)).xyz;
	}
}
void fragment() {
	vec2 dim = tile_size * vec2(textureSize(foliage,0));
	float footprint = max(1.0,max(length(dFdx(UV)*dim),length(dFdy(UV)*dim)));
	float lod = min(log2(footprint),3.0);
	vec2 margin = (0.51*exp2(ceil(lod)))/dim;
	vec2 coord = tile_origin + clamp(UV,margin,vec2(1.)-margin) * tile_size;
	vec4 sample_color = textureLod(foliage,coord,lod);
	ALPHA = sample_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = sample_color.rgb*mix(vec3(0.85,0.93,0.98),vec3(1.10,1.02,0.87),shade);
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(vec3(0.56,0.47,0.76),vec3(1.0),ATTENUATION)*LIGHT_COLOR/PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.48;
	}
}
