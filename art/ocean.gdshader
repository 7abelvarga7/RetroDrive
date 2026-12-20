shader_type spatial;
uniform sampler2D horizon : filter_nearest, repeat_enable;
render_mode unshaded, cull_disabled;
uniform float storm;
uniform sampler2D coastmap : filter_linear, repeat_disable;
uniform float depth_offset = 0.0;
uniform float sunset = 0.0;
uniform float night = 0.0;
uniform float time_of_day = 0.0;
varying vec3 world;
void vertex() {
	VERTEX.y -= depth_offset;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float rand_cell(vec2 p) {
	vec3 h = fract(vec3(mod(p,1021.).xyx)*vec3(0.1031,0.1137,0.0973));
	h += dot(h,h.yzx+31.32);
	return fract((h.x+h.y)*h.z);
}
void fragment() {
	vec2 p = vec2(world.x-world.z,world.x+world.z);
	vec2 tile = floor(p*vec2(1.2,5.));
	float footprint = length(fwidth(p));
	float detail = PROJECTION_MATRIX[3].w>0.5 ? 0.88*(1.-smoothstep(0.23,0.64,footprint)) : 0.38*(1.-smoothstep(0.035,0.28,footprint));
	float r = mix(0.55,rand_cell(tile),detail);
	float shimmer = smoothstep(0.85,1.12,r + 0.04*sin(time_of_day*0.9+tile.y));
	float swell = sin(world.x*0.017)+sin(world.z*0.026+world.x*0.014);
	vec3 day = mix(vec3(0.055,0.36,0.52),vec3(0.14,0.60,0.66),0.5+0.24*swell);
	float bay = (1.-smoothstep(220.,320.,abs(world.x)))*(1.-smoothstep(132.,210.,abs(world.z)));
	day = mix(day,vec3(0.22,0.75,0.70),0.71*bay);
	vec3 dusk = mix(vec3(0.30,0.15,0.53),vec3(0.96,0.41,0.38),0.42+0.31*sin(p.y*0.12));
	float path = pow(0.5+0.5*cos(p.x*0.095+0.39*r),6.0);
	dusk += path * vec3(0.93,0.59,0.18) * (0.87+0.45*r);
	vec3 sea = mix(mix(day,dusk,sunset),vec3(0.035,0.16,0.28),night);
	// Strips of light below each pier head, broken into ripples on the pixel grid.
	vec2 pier = vec2(mod(world.x+18.,36.)-18.+1.75,world.z+125.);
	float halo = max(0.0,1.0-length(pier*vec2(0.16,0.085)));
	sea += night*halo*halo*vec3(0.24,0.86,0.65)*(0.62+r)*(1.-smoothstep(149.,164.,abs(world.x)));
	float chop = detail*smoothstep(0.85,1.04,rand_cell(floor(p*vec2(0.38,2.6)))+0.03*sin(p.y+time_of_day));
	sea += vec3(0.09,0.12,0.09)*chop*(1.0-night*0.7);
	float coast = 110.+4.*sin(world.x*0.055)+2.*cos(world.x*0.11)-max(0.,abs(world.x)-157.)*1.86;
	if (world.z > 0.) {
		float dx = (world.x-64.)/25.;
		coast = max(coast+9.*sin(world.x*0.043)+4.*sin(world.x*0.128)+13.*exp(-dx*dx),104.-2.*max(0.,abs(world.x)-155.));
	}
	float d = abs(world.z)-coast;
	float shoal = texture(coastmap,(world.xz+vec2(4098.,3074.))/vec2(8192.,6144.)).r;
	float outer = smoothstep(0.0,1.0,max((abs(world.x)-199.)/12.,(abs(world.z)-129.)/16.));
	d = mix(d,(0.5-shoal)*19.,outer);
	sea = mix(sea,vec3(0.18,0.88,0.73),outer*smoothstep(0.015,0.44,shoal)*0.8*(1.-night)*(1.-sunset));
	float marsh = smoothstep(243.,356.,-world.x)*(1.-smoothstep(2500.,2750.,-world.x))*(1.-smoothstep(271.,416.,abs(world.z)));
	sea = mix(sea,vec3(0.13,0.32,0.21),marsh*0.56*(1.-0.74*night));
	float foam = (1.-smoothstep(0.35,1.4,abs(d-0.86-0.5*sin(p.x+time_of_day*2.))))*smoothstep(0.05,0.7,r);
	sea += vec3(0.42,0.54,0.5)*foam*(1.-0.65*night);
	float rain = sin(time_of_day*5.+r*120.)*r;
	sea *= 1.-storm*0.12;
	sea += vec3(0.04,0.10,0.12)*(storm*smoothstep(0.89,1.,rain)+night*smoothstep(0.,0.52,shoal)*0.62);
	sea = mix(sea,vec3(0.1,0.38,0.41)+vec3(0.06)*r,smoothstep(0.,4.,depth_offset));
	// The overhead camera sees sky mostly as broken reflections on the sea.
	vec3 reflection = texture(horizon,vec2(p.x*0.001+0.003*r,0.36+0.06*sin(p.y*0.02)+0.01*r)).rgb;
	reflection = min(reflection,vec3(1.))*mix(vec3(1.),vec3(1.,0.54,0.39),sunset);
	sea = mix(sea,reflection,0.115*(1.-night)*(1.-storm*0.75));
	ALBEDO = sea + shimmer * mix(vec3(0.26+sunset*0.36,0.26+sunset*0.31,0.2),vec3(0.04,0.12,0.16),night);
}
