shader_type spatial;

uniform float half_span = 15.0;
uniform float ceiling = 12.0;
varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Anti-aliased grid in metres.
float grid(vec2 p, float spacing, float width) {
    vec2 dist = abs(fract(p / spacing + 0.5) - 0.5) * spacing;
    vec2 pixel = max(fwidth(p), vec2(0.0001));
    vec2 line = 1.0 - smoothstep(vec2(0.0), pixel, dist - width);
    return max(line.x, line.y);
}

void fragment() {
    vec3 p = world_pos;
    vec2 edge = half_span - abs(p.xz);
    float nearest = min(edge.x, edge.y);
    vec3 base;
    if (p.y < 0.001) {
        base = vec3(0.102, 0.127, 0.153);
        base += vec3(0.068) * grid(p.xz, 2.0, 0.006);
        base *= 0.55 + 0.45 * smoothstep(0.0, 1.8, nearest);
    } else if (p.y > ceiling - 0.001) {
        base = vec3(0.62, 0.655, 0.69);
        base -= vec3(0.06) * grid(p.xz, half_span == 30.0 ? 3.0 : half_span / 5.0, 0.01);
        float strip = abs(abs(p.x) - half_span * 0.6);
        EMISSION = vec3(0.7) * (1.0 - smoothstep(0.22, 0.26, strip));
    } else {
        float along = edge.x < edge.y ? p.z : p.x;
        float corner = max(edge.x, edge.y);
        base = vec3(0.485, 0.53, 0.575);
        base *= 1.0 - 0.13 * exp(-corner * 1.6) - 0.22 * exp(-p.y * 1.8);
        base += vec3(0.12) * exp((p.y - ceiling) * 0.8);
        base -= vec3(0.038) * grid(vec2(along + 3.0, p.y + 1.5), 6.0, 0.004);
        if (p.y < 0.28) {
            base = vec3(0.085, 0.112, 0.14);
        }
        if (p.y > ceiling - 0.48) {
            base = vec3(0.19, 0.23, 0.27);
            EMISSION = vec3(0.81, 0.88, 0.93) * smoothstep(ceiling - 0.34, ceiling - 0.28, p.y);
        }
    }
    ALBEDO = base;
    ROUGHNESS = 1.0;
}
