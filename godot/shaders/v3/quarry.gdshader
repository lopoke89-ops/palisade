shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Seamless powder, stone chips and grit. The same texture spans the rim and pit floor.
uniform sampler2D basalt : repeat_enable, filter_linear_mipmap;
uniform float grid = 0.18;
uniform float sun_k = 0.2;
uniform float map_size;
uniform vec3 gates;
uniform float clock_s;
varying vec3 pos;
varying float flake;

void vertex() {
	flake = step(800.0, UV2.x);
	if (flake > 0.5) {
		float p = fract(clock_s * 0.158 + UV2.y);
		VERTEX.y += 1.8 * (1.0 - p);
		VERTEX.x += 0.52 * p + 0.11 * sin(5.0 * p + UV2.y * 53.0);
		VERTEX.z += 0.23 * p;
		flake = 0.01 + sin(p * 3.14159);
	}
	pos = VERTEX;
}

float tread(vec2 p) {
	float lane = abs(abs(p.x) - 0.52);
	float track = 1.0 - smoothstep(0.08,0.16,lane);
	return track * (1.0 - smoothstep(1.1,5.6,abs(p.y))) * (0.6+0.4*step(0.36,fract((p.y+lane*0.43)*5.1)));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	vec2 uv = pos.xz;
	vec3 rock = texture(basalt, uv * 0.152).rgb;
	vec3 detail = texture(basalt, uv * 0.386).rgb;
	float powder = smoothstep(0.31,0.77,rock.r);
	float track = max(tread(uv-vec2(gates.x,0.0)),max(tread(uv.yx-vec2(gates.y,map_size)),tread(uv.yx-vec2(gates.z,map_size))));
	float chips = (rock.g-0.5)*smoothstep(0.42,0.73,detail.r);
	float grit = (rock.b-0.5)*0.34 + (detail.g-0.5)*0.13;
	bool floor_face = pos.y >= -0.0001 && pos.y < 0.0035;
	if (floor_face) {
		tint *= vec3(0.78,0.81,0.89) + (powder*0.24 + chips*0.31 + grit*0.79) * vec3(1.1,0.94,0.84);
		tint += vec3(0.047,0.031,0.012) * smoothstep(0.56,0.8,detail.r);
		tint *= 1.0 - track * 0.32;
		tint += vec3(0.11,0.09,0.07) * step(0.914,rock.g) * smoothstep(0.48,0.74,rock.r);
		vec2 edge = abs(fract(uv + 0.5) - 0.5);
		vec2 l = 1.0 - smoothstep(vec2(0.0),fwidth(uv)*0.9,edge);
		tint *= 1.0-grid*max(l.x,l.y);
		// Warm pools are baked into the surface lighting only beside the service lamps.
		vec2 along = abs(mod(uv - vec2(1.5)+3.0,6.0)-3.0);
		float dist = min(length(vec2(along.x,uv.y+0.29)),length(vec2(uv.x+0.29,along.y)));
		float warm = 1.0-smoothstep(0.0,1.85,dist);
		if (uv.y < 0.9 && abs(uv.x-gates.x)<1.6) warm *= smoothstep(1.0,1.6,abs(uv.x-gates.x));
		if (max(uv.x,uv.y)>map_size || min(uv.x,uv.y)<-2.1) warm = 0.0;
		float entry = min(length(vec2(abs(uv.x-gates.x)-1.1,uv.y)),length(vec2(min(abs(abs(uv.y-gates.y)-1.1),abs(abs(uv.y-gates.z)-1.1)),uv.x-map_size)));
		warm = max(warm,0.89*(1.0-smoothstep(0.0,1.41,entry)));
		tint += vec3(0.46,0.22,0.068)*warm*warm;
		EMISSION = tint * warm * 0.43;
	}
	if (flake>0.0) {
		if (flake<0.21) discard;
		tint *= flake;
		EMISSION = tint * 0.24;
	}
	ALBEDO = tint;
}
void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * sun_k;
}
