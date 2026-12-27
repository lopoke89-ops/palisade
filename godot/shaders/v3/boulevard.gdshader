shader_type spatial;
render_mode cull_disabled, specular_disabled;
// UV2.x selects asphalt, flags or civic stone. UV2.y carries the binding course at plaza edges.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float sun_k = 0.2;
varying vec3 p;
varying vec2 tile;
void vertex(){
	p=VERTEX;
	tile=UV2;
}
float joint(vec2 q){
	vec2 d=abs(fract(q+0.5)-0.5)/max(fwidth(q),vec2(0.001));
	return 1.0-smoothstep(0.18,1.05,min(d.x,d.y));
}
void fragment(){
	vec3 c=COLOR.rgb;
	vec2 uv=p.xz;
	vec3 a=texture(grain,uv*0.165).rgb;
	vec3 b=texture(grain,vec2(uv.x+uv.y,uv.x-uv.y)*vec2(0.57,0.12)).rgb;
	float fleck=(b.b-0.5)*0.065+(a.g-0.5)*0.032;
	if(p.y<0.002){
		if(tile.x==1.0){
			float wet=smoothstep(0.52,0.69,a.r*0.72+b.r*0.28);
			c=c*vec3(0.93,1.13,1.29)+fleck+wet*vec3(0.024,0.036,0.050);
			c*=1.0-0.13*joint(uv);
		}else if(tile.x==2.0){
			c=vec3(0.265,0.285,0.30)+fleck+(a.r-0.5)*0.13;
			c*=1.0-0.42*joint(uv*2.0);
		}else if(tile.x==3.0){
			vec2 r=abs(fract(uv)-0.5);
			float edge=max(r.x,r.y);
			float pin=1.0-smoothstep(0.035,0.052,length(r-0.425));
			c=c*vec3(0.96,1.12,1.2)+fleck+(a.r-0.5)*0.11;
			c+=vec3(0.04,0.05,0.07)*smoothstep(0.43,0.48,edge);
			c*=1.0-0.46*joint(uv)-0.35*pin;
			c+=tile.y*vec3(0.035,0.045,0.05);
		}else{c+=fleck;}
	}else if(p.y<0.014){
		c*=0.67+0.55*b.r;
	}
	ALBEDO=max(c,vec3(0.028));
}
void light(){
	DIFFUSE_LIGHT+=ATTENUATION*LIGHT_COLOR*sun_k;
}
