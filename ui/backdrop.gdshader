shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool home;
uniform bool blur = true;
uniform vec2 center;
uniform float radius;
void fragment() {
    vec2 uv = SCREEN_UV;
    float level = clamp(log2(1.0 / (720.0 * SCREEN_PIXEL_SIZE.y)), -0.6, 1.4);
    vec3 room = textureLod(scene, uv, blur ? (home ? 1.05 : 3.1) + level : 0.0).rgb;
    vec3 col = room * vec3(0.34,0.50,0.66);
    if (home) {
        vec2 p = (uv-center) / SCREEN_PIXEL_SIZE / max(radius,1.0);
        float r = length(p);
        col += vec3(0.0,0.10,0.20)*exp(-r*0.44);
        col *= 1.0-0.58*smoothstep(0.20,0.56,abs(uv.y-0.45));
        vec3 ball = textureLod(scene,uv,0.0).rgb;
        ball *= vec3(1.15,1.3,1.35);
        ball += vec3(0.4,0.24,0.12)*exp(-5.0*dot(p+vec2(0.26,0.40),p+vec2(0.26,0.40)));
        col = mix(col,ball,1.0-smoothstep(0.94,1.02,r));
        // A thin tracking ring with four open sight marks, in the menu only.
        float px = 1.0 / max(radius,1.0);
        float axis = min(abs(p.x),abs(p.y));
        float ring = (1.0-smoothstep(0.0,1.4*px,abs(r-1.78))) * smoothstep(0.12,0.18,axis);
        float ticks = (1.0-smoothstep(0.0,1.65*px,axis))*smoothstep(1.48,1.54,r)*(1.0-smoothstep(2.0,2.06,r));
        col = mix(col,vec3(0.61,0.91,1.0),ring*0.53+ticks*0.93);
        col = mix(vec3(0.026,0.062,0.113), col, smoothstep(0.08,0.79,uv.x));
    }
    COLOR = vec4(col,1.0);
}


