shader_type canvas_item;
uniform mat3 camera_basis;
uniform vec3 up_direction;
uniform float tangent_half_fov;
uniform float aspect;
uniform float horizon_sine;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    vec3 ray = normalize(camera_basis * vec3(p.x * aspect * tangent_half_fov, -p.y * tangent_half_fov, -1.0));
    float altitude_sine = dot(ray, up_direction);
    float ground = step(altitude_sine, horizon_sine);
    float shade = 0.035 + 0.035 * clamp(-altitude_sine, 0.0, 1.0);
    COLOR = vec4(vec3(shade), ground);
}
