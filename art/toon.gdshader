shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform sampler2D paint_map : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool textured = false;
uniform vec4 dye : source_color = vec4(1.0);
uniform float night = 0.0;
uniform float clock;
uniform float storm;
uniform float sunset;
varying vec2 grid;
varying float world_height;
varying float emissive;
varying flat float ortho;
// UV.xy and UV2.x hold the local axle pivot on wheel vertices.
// UV2.y is rolling radius. Unmarked body and textured surfaces stay rigid.
uniform bool rolling = false;
uniform bool suspension = false;
uniform bool braking = false;
uniform vec4 spin_angles;
uniform vec4 compression;
uniform vec4 locks;
uniform vec2 travel_steer;
mat2 axle_rotation(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex() {
	if (rolling && UV2.y > 0.01) {
		vec3 hub = vec3(UV,UV2.x);
		vec3 offset = VERTEX - hub;
		int wheel = (hub.z > 0.0 ? 0 : 2) + (hub.x > 0.0 ? 1 : 0);
		if (suspension) hub.y += clamp(compression[wheel],-0.145,0.145);
		mat2 roll = axle_rotation(suspension ? spin_angles[wheel] : travel_steer.x / UV2.y);
		offset.yz = roll * offset.yz;
		NORMAL.yz = roll * NORMAL.yz;
		if (hub.z > 0.0) {
			mat2 turn = axle_rotation(suspension ? locks[wheel] : travel_steer.y);
			offset.xz = turn * offset.xz;
			NORMAL.xz = turn * NORMAL.xz;
		}
		VERTEX = hub + offset;
	}
	ortho = PROJECTION_MATRIX[3].w;
	emissive = 1.0 - COLOR.a;
	if (braking && VERTEX.z < -0.8 && COLOR.r > 0.8 && COLOR.g < 0.37) emissive += 0.92;
	vec3 world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_height = world_pos.y;
	grid = world_pos.xz;
}

void fragment() {
	// A reserved alpha code on wet race pavement carries the rain
	// layer up mountain passes without wetting the roof or tunnel walls.
	bool wet_road = abs(emissive-8.0/255.0)<0.001;
	float glow = wet_road ? 0.0 : emissive;
	ALBEDO = COLOR.rgb * dye.rgb;
	if (textured) {
		vec4 texel = texture(paint_map, UV);
		if (texel.a < 0.42) discard;
		ALBEDO *= texel.rgb;
	}
	if (glow>0.385 && glow<0.396) {
		ALBEDO = mix(ALBEDO,vec3(1.,0.68,0.33),night*0.74);
		glow *= night;
	} else if (grid.x > 312.0 && glow>0.3 && glow<0.5) {
		glow = 0.03 + 0.48 * night;
		ALBEDO *= 0.42+0.52*night;
	}
	if (grid.x>312.0 && glow>0.8) glow *= 0.74;
	// Keep the rain glaze continuous. Only tiny patches catch a brighter reflection.
	float sheen = 0.0;
	if (storm>0.02 && (wet_road || (world_height>0.025 && world_height<0.14 && COLOR.r<0.65)) && NORMAL.y>0.2) {
		vec2 tile = grid*vec2(3.,6.);
		if (ortho>0.5) tile = floor(tile);
		vec2 patch_uv = tile*vec2(0.055,0.026);
		float wet = smoothstep(0.15,2.5,sin(patch_uv.x)+cos(patch_uv.y)+sin(dot(patch_uv,vec2(-0.78,1.38))));
		vec3 sky = mix(vec3(0.40,0.54,0.70),vec3(1.,0.54,0.34),sunset);
		sky = mix(sky,vec3(0.32,0.37,0.62),night);
		float bead = smoothstep(0.85,1.,sin(dot(tile,vec2(0.46,0.29))+clock*1.8));
		ALBEDO = mix(ALBEDO,sky,storm*(0.07+wet*0.16));
		sheen = storm*wet*(0.016+bead*0.023);
	}
	EMISSION = ALBEDO * glow * (0.37 + night * 1.64) + vec3(0.58,0.74,1.)*sheen;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float d = dot(NORMAL, LIGHT);
		vec3 lit = mix(vec3(0.84,0.78,0.89),vec3(1.04,1.0,0.96),smoothstep(0.53,0.61,d));
		float exposure = smoothstep(-0.18,-0.1,d)*smoothstep(0.03,0.97,ATTENUATION);
		if (ortho>0.5 && world_height<0.20 && NORMAL.y>0.75 && ATTENUATION<0.99) {
			vec2 cell = floor(grid*10.);
			float grain = mod(cell.x+cell.y,2.)-0.5;
			exposure = clamp(exposure+grain*0.044,0.,1.);
		}
		vec3 band = mix(vec3(0.48,0.41,0.76),lit,exposure);
		DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
	} else {
		float bounce = (world_height<0.16 && NORMAL.y>0.65) ? storm*0.16 : 0.;
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(NORMAL,LIGHT),0.18)+bounce);
	}
}
