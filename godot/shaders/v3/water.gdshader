shader_type spatial;
// Riverbend's water (drawTerrainLive): the tile colours, glints drifting downstream, a slow ripple. (flood.gdshader: the same over the
// flooded banks, with an alpha).
render_mode cull_disabled, specular_disabled;

uniform float t = 0.0;
uniform bool river = false;
uniform float flood = 0.0;
uniform float sun_k = 0.5;
varying vec3 wpos;

// the Compatibility renderer lights in sRGB space: the 2D colours go in as they are
vec3 lin(vec3 c) {
	return c;
}

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	if (river) {
		VERTEX.y = -0.008;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Four shoreline flags from V3World.shore_edges, in -X, +X, -Z, +Z order.
float bank_distance(float flags, vec2 f) {
	vec4 bank = mod(floor((flags + 0.5) / vec4(1.0, 2.0, 4.0, 8.0)), 2.0);
	vec4 d = vec4(f.x, 1.0-f.x, f.y, 1.0-f.y) + (1.0-bank);
	return min(min(d.x, d.y), min(d.z, d.w));
}

void fragment() {
	vec3 c = lin(COLOR.rgb);
	vec2 tile = floor(wpos.xz);
	vec2 f = wpos.xz - tile;
	float h = h2(tile + vec2(31.0, 7.0));
	float y = fract(t * 0.35 + h);
	float g = (1.0 - smoothstep(0.0, 0.03, abs(f.y - y))) * step(0.25 + h * 0.4, f.x) * step(f.x, 0.45 + h * 0.4);
	float h3 = h2(tile + vec2(5.0, 19.0));
	float y2 = fract(t * 0.35 + h3 + 0.5);
	g = max(g, (1.0 - smoothstep(0.0, 0.03, abs(f.y - y2))) * step(0.5 + h3 * 0.3, f.x) * step(f.x, 0.62 + h3 * 0.3) * 0.7);
	c = mix(c, lin(vec3(0.588, 0.784, 0.863)), g * 0.3);
	c *= 0.94 + 0.06 * sin(wpos.x * 3.1 + wpos.z * 1.7 + t * 1.3);
	if (river) {
		vec2 p = wpos.xz;
		vec2 origin = floor((UV2+0.5)/16.0);
		vec2 flags = UV2 - origin * 16.0;
		vec2 local = clamp(p - origin, vec2(0.0), vec2(1.0));
		float d = bank_distance(flags.x, local);
		float current = sin(7.0 * p.x + 3.0 * p.y - t * 1.6);
		float chop = sin(p.x * 13.7 - p.y * 7.9 + t * 1.6) * sin(p.y * 8.7 - t);
		float ripple = sin(24.0 * p.y - 3.0 * t + current * 1.9 + chop * 1.5);
		float sky = smoothstep(-1.4, 1.5, sin(p.x * 3.6 + p.y + 0.24 * ripple + chop) + current * 0.36);
		vec3 channel = mix(vec3(0.09,0.225,0.26), vec3(0.17,0.32,0.37), sky);
		channel += vec3(0.12,0.14,0.15) * smoothstep(0.76, 1.0, ripple) * sky * max(chop, 0.0);
		channel *= 0.78 + 0.22 * smoothstep(0.0, 0.38, d);
		float wet = bank_distance(flags.y, local);
		float froth = 0.03 + 0.017 * ripple + 0.009 * current;
		float edge = mix(smoothstep(0.0, froth, d), smoothstep(0.0, froth, wet), flood);
		c = mix(channel, vec3(0.61, 0.78, 0.73), 0.7 * (1.0-edge) + g * 0.36);
	}
	ALBEDO = c;
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * sun_k;
}
