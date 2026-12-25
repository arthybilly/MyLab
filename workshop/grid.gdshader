shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform bool dark_surface;
varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lines(vec2 p, vec2 pixel, float spacing) {
    vec2 dist = abs(fract(p / spacing + 0.5) - 0.5) * spacing;
    vec2 intensity = (1.0 - smoothstep(vec2(0.0), pixel, dist)) *
                     (1.0 - smoothstep(vec2(0.15),vec2(0.6),pixel / spacing));
    return max(intensity.x, intensity.y);
}

void fragment() {
    vec2 p = world_pos.xz;
    vec2 px = max(fwidth(p), vec2(0.0001));
    float thin = lines(p, px, 1.0);
    float thick = lines(p, px * 1.5, 10.0);
    vec2 axis = 1.0 - smoothstep(vec2(0.0), px * 1.9, abs(p));
    vec3 base = mix(vec3(0.06,0.17,0.26), vec3(0.85,0.94,1.0), float(dark_surface));
    base = mix(base, vec3(0.055,0.8,0.27), axis.x);
    ALBEDO = mix(base, vec3(1.0,0.08,0.06), axis.y);
    ALPHA = max(max(thin*0.33,thick*0.65),max(axis.x,axis.y)) *
            (1.0 - smoothstep(35.0,160.0,distance(world_pos,CAMERA_POSITION_WORLD)));
}
