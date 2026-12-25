shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
uniform vec4 tint : source_color;
uniform float thickness;

void vertex() {
    vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
    vec2 offset = (MODELVIEW_MATRIX * vec4(VERTEX,0.0)).xy;
    p.xy += offset / max(length(offset),0.001) * thickness * 2.0 * p.w / VIEWPORT_SIZE;
    POSITION = p;
}

void fragment() {
    ALBEDO = tint.rgb;
}
