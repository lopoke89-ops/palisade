shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float region;
uniform bool wall;
varying vec2 coord;
varying float row;
varying float shade;
varying float strength;

void vertex() {
    vec3 pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    if (wall) {
        vec3 p = VERTEX+0.5;
        bool cap = NORMAL.y>0.5;
        coord = cap ? p.xz : vec2(abs(NORMAL.x)>0.5 ? p.z : p.x,1.0-p.y);
        row = cap ? 2.0 : 1.0;
        float seed = fract(dot(floor(MODEL_MATRIX[3].xz),vec2(.379,.793)));
        if (seed>.5) {coord.x=1.0-coord.x;}
        shade = (.94+.12*seed)*(cap ? 1.0 : .69+.35*p.y);
        strength = INSTANCE_CUSTOM.x;
    } else {
        coord = (pos.xz-UV2)*.5;
        row = 0.0;
        shade = 1.0;
        strength = UV2.x < 0.0 ? 0.0 : 1.0;
    }
}
void fragment() {
    vec2 uv=(vec2(region,row)+(1.0+30.0*clamp(coord,vec2(0.0),vec2(1.0)))/32.0)/3.0;
    vec3 finish = texture(finishes,uv).rgb;
    ALBEDO=mix(COLOR.rgb,finish*shade,strength);
    if (wall && strength < 0.5) {
        // Shutters retain their gate colour and retract with the existing wall instance.
        float rim = min(coord.x,1.0-coord.x);
        float rib = smoothstep(0.01,0.19,abs(fract(coord.y*6.0)-0.5));
        ALBEDO *= mix(0.46,1.13,rib);
        if (rim < 0.09) ALBEDO = vec3(.2,.23,.24)*(0.7+0.5*rib);
        if (abs(coord.y-0.5)<0.065 && rim>0.09) {
            ALBEDO = mix(vec3(.11,.12,.12),vec3(.83,.55,.14),step(.5,fract((coord.x+coord.y)*5.0)));
        }
    }
    ROUGHNESS=.92;
}
