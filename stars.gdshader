shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 observer_pc = vec3(0.0);
uniform float limiting_magnitude = 6.5;
varying float brightness;
void vertex() {
    vec3 relative = VERTEX;
    float magnitude = UV.x;
    if (UV.y > 0.5) {
        relative -= observer_pc;
        magnitude += 5.0 * log(max(length(relative), 0.000001) / max(length(VERTEX), 0.000001)) / log(10.0);
    }
    VERTEX = normalize(relative) * 100.0;
    brightness = magnitude <= limiting_magnitude ? clamp(pow(10.0, -0.4 * (magnitude - 2.0)), 0.06, 3.0) : 0.0;
    POINT_SIZE = clamp(5.0 - magnitude * 0.45, 1.2, 8.0);
}
void fragment() {
    float radius = length(POINT_COORD - vec2(0.5)) * 2.0;
    ALBEDO = COLOR.rgb * brightness;
    ALPHA = (1.0 - smoothstep(0.1, 1.0, radius)) * min(brightness, 1.0);
}
