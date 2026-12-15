shader_type spatial;
render_mode unshaded;
uniform vec4 body_color : source_color = vec4(0.2, 0.5, 0.9, 1.0);
uniform vec3 sun_direction = vec3(1.0, 0.0, 0.0);
uniform bool luminous = false;
varying vec3 world_normal;
void vertex() {
    world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform bool mapped = false;
uniform bool earth = false;
uniform bool oriented = false;
uniform float meridian = 0.0;
uniform mat3 axes;
void fragment() {
    vec3 n = normalize(world_normal);
    float mu = dot(n, sun_direction);
    float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    vec3 local = earth ? n.zxy : transpose(axes) * n;
    vec2 uv = vec2(0.5 + (atan(local.y,local.x)-meridian)/6.2831853,
                   0.5 - asin(clamp(local.z,-1.0,1.0))/3.14159265);
    vec3 base = body_color.rgb;
    if (mapped && (earth || oriented)) {
        base = texture(atlas,uv).rgb;
    }
    float daylight = sqrt(max(mu,0.0));
    vec3 color = base * (0.045 + 1.1 * daylight);
    if (earth) {
        float rim = 1.0-facing;
        color += vec3(0.13,0.42,0.8)*rim*rim*rim*smoothstep(-0.16,0.35,mu);
    }
    ALBEDO = luminous ? body_color.rgb * (0.8+0.2*facing) : color;
}
