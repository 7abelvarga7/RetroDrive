shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform float night = 0.0;
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
uniform float clock;
uniform float storm;
uniform float sunset;
varying vec2 grid;
varying vec3 screen_delta;
varying float world_height;
varying float emissive;
void vertex() {
	emissive = 1.0 - COLOR.a;
	vec3 world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_height = world_pos.y;
	grid = world_pos.xz;
	screen_delta = mat3(VIEW_MATRIX)*(world_pos - focus);
}

void fragment() {
	// Only street geometry receives focus. Preserve the pavement and vehicle below it.
	if (grid.x>630. && grid.x<680. && abs(grid.y)<8. && world_height>4. && screen_delta.z>0. && length(screen_delta.xy)<6.) discard;
	if (world_height > 0.42 && screen_delta.z > 0.8 && dot(screen_delta.xy,screen_delta.xy) < 6.25 &&
			mod(floor(FRAGCOORD.x)+floor(FRAGCOORD.y),2.) < 1.) {
		discard;
	}
	float glow = emissive;
	ALBEDO = COLOR.rgb;
	if (grid.x > 312.0 && glow>0.3 && glow<0.5) {
		glow = 0.04 + 0.75 * night;
		ALBEDO *= 0.35+night;
	}
	if (grid.x>312.0 && glow>0.8) glow *= 0.8+0.2*sin(clock*4.0+floor(grid.y));
	if (storm>0.02 && world_height>0.025 && world_height<0.051 && COLOR.r<0.65) {
		vec2 tile = floor(grid*vec2(4.,8.));
		float wet = step(0.3, sin(tile.x*0.11)+cos(tile.y*0.16)+sin((tile.y-tile.x)*0.08));
		vec3 reflection = mix(vec3(0.31,0.42,0.62), vec3(1.,0.45,0.3), sunset);
		reflection = mix(reflection,vec3(0.19,0.11,0.38),night);
		reflection += vec3(0.62,0.4,0.21)*step(0.93,sin(tile.x*0.5+sin(tile.y*0.4+clock)))*night;
		ALBEDO = mix(ALBEDO,reflection,storm*wet*0.74);
	}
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
