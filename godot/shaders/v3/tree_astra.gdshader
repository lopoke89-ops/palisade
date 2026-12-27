shader_type spatial;
// Astra Y03: the approved B02 trees (pine, snag, fern) drawn as
// MultiMesh instances. Same light contract as the world shader (lit by sun_k in sRGB, ambient from the environment),
// plus a gentle response to the real sun on the crowns' normals, alpha-cut needle cards, and the world shader's
// see-through rule for front trees: INSTANCE_CUSTOM.xy is the tree's foot (the anchor), .z = 1 marks a front tree.
render_mode cull_disabled, specular_disabled;

uniform sampler2D albedo_tex : filter_linear_mipmap, repeat_enable;
uniform bool cutout = false;
uniform float tree_gain = 0.78;   // the game's light and grade lift textures ~1.29x (as for the soil)
uniform float sun_k = 0.2;
uniform float relief = 0.5;       // how much the crown's normals answer the sun (0 = flat like the old cones)
uniform int who_n = 0;
uniform vec4 who[24];
uniform vec2 fade = vec2(5.5, 1.6);
uniform float keep = 0.32;

varying vec3 anc;
varying float grade;
varying float height;

float bayer4(ivec2 q) {
	int i = (q.x & 3) + (q.y & 3) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void vertex() {
	anc = INSTANCE_CUSTOM.xyz;
	grade = INSTANCE_CUSTOM.w;
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2)) * tree_gain;   // tint is linear (glTF)
	if (grade > 1.25) {
		float wet = 1.0 - smoothstep(0.18, 0.76, height + 0.07 * sin(31.0 * UV.x));
		ALBEDO *= mix(vec3(0.93, 1.23, 1.32), vec3(0.53, 0.68, 0.74), wet);
	} else if (grade > 0.75) {
		// A cool understory stays visible between the sunlit needle cards.
		ALBEDO = ALBEDO * vec3(1.08, 1.26, 1.48) + vec3(0.008, 0.028, 0.045);
	} else if (grade > 0.25) {
		ALBEDO *= vec3(0.74, 0.68, 0.65);
	}
	if (cutout) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	if (anc.z > 0.5) {
		bool f = false;
		for (int i = 0; i < who_n; i++) {
			float dd = anc.x + anc.y - (who[i].x + who[i].y);
			float lat = (anc.x - anc.y) - (who[i].x - who[i].y);
			if (dd > 0.0 && dd < fade.x && abs(lat) < fade.y) {
				f = true;
				break;
			}
		}
		if (f && bayer4(ivec2(FRAGCOORD.xy)) >= keep) {
			discard;
		}
	}
}

void light() {
	float k = clamp(1.0 + relief * (max(dot(NORMAL, LIGHT), 0.0) * 2.0 - 1.0), 0.2, 1.6);
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * sun_k * k;
}
