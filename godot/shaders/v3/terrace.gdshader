shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 summit;
uniform float snow_time;
uniform float grid = 0.20;
uniform float winter = 1.0;
uniform bool summit_map = true;
uniform bool storm = false;
varying vec3 point;
varying float fly;
varying float top;
void vertex(){
	fly = 0.0;
	if(UV2.x>800.0) {
		float t = fract(snow_time*0.24+UV2.y);
		float gust = sin(snow_time*1.6 + UV2.y*37.0);
		VERTEX += vec3(1.7*t+gust*0.12, (1.0-t)*0.8 + gust*0.09, -1.2*t);
		fly = 0.01 + sin(t*3.14159);
	}
	point = VERTEX;
	top = NORMAL.y;
}
void fragment(){
	vec2 uv = point.xz;
	vec3 a = texture(grain,uv*0.125).rgb;
	vec3 b = texture(grain,vec2(uv.x+uv.y,uv.x-uv.y)*vec2(0.28,0.062)).rgb;
	vec3 al = COLOR.rgb;
	if(fly>0.0){
		if(fly < 0.24) discard;
		al = vec3(0.66,0.84,0.96)*fly;
		EMISSION = al*0.17;
	} else if(top>0.6 && point.y>=-0.001){
		float powder = smoothstep(0.24,0.78,a.r*0.58+b.r*0.42);
		float flint = (b.g-0.5)*smoothstep(0.61,0.81,a.r);
		vec3 snow = mix(vec3(0.47,0.56,0.66),vec3(0.73,0.78,0.81),powder);
		snow += (a.b-0.5)*0.105 + flint*0.13;
		snow += vec3(0.037,0.011,0.0)*clamp(point.y,0.0,1.3);
		if(summit_map){
			float trail = smoothstep(0.39,0.6,al.r);
			al = snow*mix(0.69,1.0,trail);
			if(top<0.95) al *= vec3(0.67,0.79,0.86);
			float glow = 1.0-smoothstep(0.0,1.38,distance(uv,summit));
			al += vec3(0.24,0.07,-0.02)*glow;
			EMISSION = vec3(0.16,0.062,0.008)*glow;
			if(storm) al *= vec3(0.86,0.92,0.99);
		} else {
			// Leave pits, fracture markings and bridge channels clear.
			float dust = smoothstep(0.31,0.83,a.r*0.69+b.r*0.31);
			if(point.y < 0.003 && al.r>0.13) al = mix(al,snow,dust*winter*0.84);
		}
		vec2 edge = abs(fract(uv+0.5)-0.5);
		vec2 line = 1.0-smoothstep(vec2(0.0),fwidth(uv)*0.84,edge);
		al *= 1.0-grid*max(line.x,line.y);
	} else if(summit_map && point.y>=0.0){
		al *= 0.8+0.35*b.g;
	}
	ALBEDO = al;
}
void light(){
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * 0.2;
}
