shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float sunset = 0.0;
uniform float night = 0.0;
uniform float time_of_day = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float rand_cell(vec2 p) {
	return fract(sin(dot(p,vec2(48.17,156.32))) * 17456.98);
}
void fragment() {
	vec2 p = vec2(world.x-world.z,world.x+world.z);
	vec2 tile = floor(p*vec2(1.2,5.)+vec2(time_of_day,0.0));
	float r = rand_cell(tile);
	float shimmer = step(0.975,r + 0.07*sin(time_of_day*2.0+tile.y));
	vec3 day = mix(vec3(0.105,0.54,0.63),vec3(0.22,0.75,0.70),smoothstep(110.0,94.0,abs(world.z)));
	vec3 dusk = mix(vec3(0.34,0.23,0.52),vec3(0.96,0.41,0.38),0.54+0.27*sin(p.y*0.12));
	float path = pow(0.5+0.5*cos(p.x*0.095+0.8*r),7.0);
	dusk += path * vec3(0.59,0.41,0.15) * (0.65+r);
	vec3 sea = mix(mix(day,dusk,sunset),vec3(0.035,0.16,0.28),night);
	ALBEDO = sea + shimmer * mix(vec3(0.26+sunset*0.36,0.26+sunset*0.31,0.2),vec3(0.04,0.12,0.16),night);
}
