shader_type canvas_item;
uniform bool grid_enabled;
uniform vec3 east_direction;
uniform vec3 north_direction;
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
    if (grid_enabled) {
        vec2 local = vec2(dot(ray, north_direction), dot(ray, east_direction));
        float az = length(local) > 0.00001 ? atan(local.y, local.x) : 0.0;
        float alt = asin(clamp(altitude_sine, -1.0, 1.0));
        vec2 lines = sin(12.0 * vec2(az, alt));
        vec2 width = max(fwidth(lines), vec2(0.00001));
        vec2 ink = 1.0 - smoothstep(vec2(0.2), vec2(1.1), abs(lines) / width);
        float intensity = max(ink.x * smoothstep(0.02, 0.10, length(local)), ink.y);
        if (ground < 0.5) { COLOR = vec4(0.38, 0.72, 0.95, intensity * 0.42); }
    }
}
