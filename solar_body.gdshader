shader_type spatial;
render_mode unshaded;
uniform vec4 body_color : source_color = vec4(0.2, 0.5, 0.9, 1.0);
uniform vec3 sun_direction = vec3(1.0, 0.0, 0.0);
uniform bool luminous = false;
varying vec3 world_normal;
void vertex() {
    world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
    float light = luminous ? 1.0 : max(dot(normalize(world_normal), sun_direction), 0.0);
    ALBEDO = body_color.rgb * light;
}
