shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color;
uniform float thickness;
uniform bool is_plane;

void fragment() {
    // BoxMesh uses a 3 by 2 UV atlas. A plane owns the whole UV square.
    vec2 p = UV * (is_plane ? vec2(1.0) : vec2(3.0, 2.0));
    vec2 d = abs(fract(p + 0.5) - 0.5) / max(fwidth(p), vec2(0.00001));
    float edge = 1.0 - smoothstep(thickness - 0.6, thickness + 0.6, min(d.x, d.y));
    ALBEDO = tint.rgb;
    ALPHA = mix(tint.a, 0.95, edge);
}
