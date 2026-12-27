shader_type spatial;
// Astra G01: the Yard's ground with the approved B03 soil.
// Same contract as world.gdshader for the ground (vertex colours in sRGB, lit flat by sun_k, vertex alpha < 1 glows,
// the code-drawn tile grid on top), with the soil laid over it by a weight w:
//  - inside (the yard's own ground mesh): w = 1 where the vertex colour is one of the Yard's three plain ground colours
//    (main.gd _ground_col); grass discs, cracks and pits keep their own colour and the flat light exactly;
//  - outside (the scenery ground round the yard): w fades from 1 at the yard's edge to 0 at edge_fade tiles out, so
//    the cleared soil runs out under the trees into the old forest floor instead of stopping at the fence.
// The soil: a 4 x 4-tile patch in world space, the 16 x 16-tile yard mask (ruts, damp spots, boot scuffs, broad wear)
// placed at the layout's origin (the XL yard offsets it; a PvP yard has none), a wetness blend whose rain puddles are
// broken up by world-space noise (so they no longer repeat every 4 tiles) and catch a pale sky glint, trodden ground
// where boot scuffs cluster, and a small relief response to the sun. The grid is this code's, as before, darker over
// soil (soil_grid). The B03 blend darkens in linear light; the game lights in sRGB, so factors go in as pow(f, 1/2.2).
render_mode cull_disabled, specular_disabled;

uniform float sun_k = 0.5;
uniform float grid = 0.0;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_detail = false;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform bool contact_on = false;
uniform float grid_visibility = 1.0;
uniform float soil_grid = 0.3;          // the grid over the soil: 0.2 got lost in the texture, 0.5 was too apparent
uniform sampler2D soil_bc : filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_h : filter_linear_mipmap, repeat_enable;
uniform sampler2D yard_mask : filter_linear_mipmap, repeat_disable;
uniform bool outside = false;           // the scenery ground round the yard (fade out) instead of the yard's own ground
uniform bool river = false;
uniform float yard_n = 16.0;            // the map's size in tiles (16, or 24 for XL)
uniform float edge_fade = 2.5;          // tiles past the yard's edge over which the soil gives way to the forest floor
uniform float mask_on = 1.0;            // 0: no yard mask (a PvP layout)
uniform vec2 mask_origin = vec2(0.0);   // where the 16 x 16 layout (and its mask) starts on the map
uniform float patch_tiles = 4.0;
uniform float mask_res = 1024.0;
uniform float soil_gain = 0.78;         // the game's light and grade lift this soil ~1.29x: 0.78 puts its median on V4's
uniform float wetness = 0.0;            // 0 dry .. 1 full rain (the Yard's storm is dust: stays 0 in play)
uniform float puddle_cell = 2.7;        // tiles: the noise that breaks up rain puddles (not a divisor of the patch)
uniform vec3 sky_col = vec3(0.47, 0.49, 0.52);   // what standing water shows of the sky (before soil_gain's lift)
uniform float glint = 0.38;
uniform float scuff = 0.55;             // boot scuff darkening (B03 had 0.32: too faint from the game camera)
uniform float trodden = 0.26;           // darkening where scuffs cluster (the mask's scuffs averaged over ~1 tile)
uniform float relief = 0.6;             // how much the soil's normals answer the sun (0 = flat, like the old ground)
uniform float rut_depth = 0.00624;      // tiles per unit of mask height (B03's bump distance 0.012 m)
uniform vec3 ground_a = vec3(0.239216, 0.207843, 0.156863);   // #3d3528
uniform vec3 ground_b = vec3(0.207843, 0.180392, 0.137255);   // #352e23
uniform vec3 ground_c = vec3(0.184314, 0.160784, 0.121569);   // #2f291f

varying vec3 wpos;
varying float soil_f;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// the yard mask at game tile p: neutral (no rut, damp or scuff, wear 0.5) off the layout, faded in over its last tile
vec4 ymask(vec2 p, float lod) {
	vec2 q = (p - mask_origin) / 16.0;
	vec2 e = min(q, 1.0 - q) * 16.0;
	float k = mask_on * clamp(min(e.x, e.y), 0.0, 1.0);
	vec4 m = textureLod(yard_mask, vec2(q.x, 1.0 - q.y), lod);
	return mix(vec4(0.0, 0.0, 0.0, 0.5), m, k);
}

float mask_h(vec2 p) {
	vec4 m = ymask(p, 0.0);
	return -(m.r + 0.6 * m.b);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float w = 0.0;
	if (outside) {
		float dout = max(max(-wpos.x, wpos.x - yard_n), max(-wpos.z, wpos.z - yard_n));
		w = (dout > 0.0 && wpos.y > -0.1) ? 1.0 - smoothstep(0.0, edge_fade, dout) : 0.0;
	} else if (river) {
		w = step(-0.01, wpos.y);
	} else {
		float d = min(min(distance(c, ground_a), distance(c, ground_b)), distance(c, ground_c));
		w = d < 0.006 ? 1.0 : 0.0;
	}
	soil_f = w;
	if (w > 0.0) {
		vec2 p = wpos.xz;                                            // game tiles: x = i, z = j
		vec2 uv = vec2(p.x, -p.y) / patch_tiles;                     // Blender images run bottom-up with j
		vec3 bc = texture(soil_bc, uv).rgb;
		if (has_detail) {
			// Linear multipliers with 128 as neutral. Each layout has its own world-aligned bake.
			bc *= texture(detail_map, p / yard_n).rgb * (255.0 / 128.0);
		}
		if (contact_on && (has_detail || river)) {
			// Bilinear coverage around occupied cells approximates short-range occlusion.
			float cover = texture(contacts, p / yard_n).r;
			bc *= 1.0 - 0.47 * smoothstep(0.13, 0.62, cover);
		}
		vec2 hb = texture(soil_h, uv).rg;                            // R height rank, G basin
		vec4 m = ymask(p, 0.0);                                      // R rut, G damp, B scuff, A wear
		float tr = smoothstep(0.0015, 0.015, ymask(p, 6.5).b);       // scuff density over ~1.4 tiles (1-3% where trodden)
		float lows = 1.0 - smoothstep(0.45, 0.80, hb.r);
		float wsrc = max(m.g * 0.9, wetness);
		if (river) {
			// Moss on the high ground, grey silt and old water lines on T_LOW only.
			float bank = outside ? 0.0 : UV2.x;
			float grain = dot(bc, vec3(0.29, 0.58, 0.13));
			float moss = smoothstep(0.16, 0.85, vnoise(p * 0.56 + hb.r * 0.4));
			vec3 upland = mix(vec3(1.18, 0.98, 0.72), vec3(0.80, 0.92, 0.56), moss);
			float stripe = sin(p.x * 19.0 + 4.0 * sin(p.y * 2.6) + hb.r * 4.0);
			vec3 silt = vec3(1.12, 1.01, 0.83) * (1.0 + 0.055 * stripe);
			bc = grain * mix(upland, silt, bank);
			wsrc += bank * 0.55;
		}
		float wdark = wsrc * (0.22 + 0.14 * lows);
		float gate = smoothstep(0.3, 0.7, vnoise(p / puddle_cell + vec2(13.1, 7.7)));
		float pud_src = (river ? wsrc : wetness) * (hb.g + 0.55 * m.r) * (0.3 + gate) + m.g * (hb.g + 0.25);
		float pud = smoothstep(0.32, 0.6, pud_src * (0.5 + 0.5 * lows));
		float f = (1.0 - 0.42 * m.r) * (1.0 - scuff * m.b) * (1.0 - trodden * tr) * (0.9 + 0.2 * m.a) * (1.0 - wdark) * (1.0 - 0.45 * pud);
		vec3 s = bc * pow(max(f, 0.0), 1.0 / 2.2);
		s = mix(s, sky_col, glint * pud);
		c = mix(c, s * soil_gain, w);
		// soil normal (tangent x along +i, y along +j, z up) tilted by the ruts' and scuffs' slope from the mask
		vec3 tn = texture(soil_n, uv).rgb * 2.0 - 1.0;
		float du = 16.0 / mask_res;                                  // one mask texel, in tiles
		float h0 = mask_h(p);
		float k = rut_depth / du;
		float dx = (mask_h(p + vec2(du, 0.0)) - h0) * k;             // along +i
		float dz = (mask_h(p + vec2(0.0, du)) - h0) * k;             // along +j
		vec3 nw = normalize(vec3(tn.x / max(tn.z, 0.05) - dx, 1.0, tn.y / max(tn.z, 0.05) - dz));
		nw = normalize(mix(nw, vec3(0.0, 1.0, 0.0), clamp(pud + 0.5 * tr + (1.0 - w), 0.0, 1.0)));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	if (grid > 0.0 && grid_visibility > 0.0) {
		vec2 g = abs(fract(wpos.xz + 0.5) - 0.5);
		vec2 lw = fwidth(wpos.xz) * 0.9;
		float l = max(1.0 - smoothstep(0.0, lw.x, g.x), 1.0 - smoothstep(0.0, lw.y, g.y));
		c *= 1.0 - mix(grid, soil_grid, w) * l * grid_visibility;
	}
	ALBEDO = c;
	if (COLOR.a < 0.99) {
		EMISSION = c * (1.0 - COLOR.a) * 1.6;
	}
}

void light() {
	float k = 1.0;
	if (soil_f > 0.0) {
		vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float flat_l = max(dot(up, LIGHT), 0.2);
		k = mix(1.0, clamp(1.0 + relief * (dot(NORMAL, LIGHT) - flat_l) / flat_l, 0.0, 2.0), soil_f);
	}
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * sun_k * k;
}
