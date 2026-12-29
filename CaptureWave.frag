#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float progress;
} ubuf;

vec3 rainbow(float h) {
    vec3 p = abs(fract(h + vec3(0.0, 0.6666667, 0.3333333)) * 6.0 - 3.0);
    return clamp(p - 1.0, 0.0, 1.0);
}

void main() {
    vec2 size = max(ubuf.resolution, vec2(1.0));
    vec2 pos = (qt_TexCoord0 - vec2(0.5, 1.0)) * size;
    float reach = length(vec2(size.x * 0.5, size.y));
    float band = min(size.x, size.y) * 0.225;
    float radius = ubuf.progress * (reach + band * 1.5);
    float d = (length(pos) - radius) / band;
    float edge = 1.0 - smoothstep(1.0, 1.5, abs(d));
    float glow = (0.26 * exp(-3.0 * d * d) + 0.055 * exp(-1.5 * d * d)) * edge;
    float fade = smoothstep(0.0, 0.06, ubuf.progress)
               * (1.0 - smoothstep(0.96, 1.0, ubuf.progress));
    float angle = atan(pos.y, pos.x);
    float hue = clamp((angle + 3.14159265) / 3.14159265, 0.0, 1.0) * 0.82;
    vec3 rgb = mix(vec3(1.0), rainbow(hue), 0.82);
    float alpha = glow * fade * ubuf.qt_Opacity;
    fragColor = vec4(rgb * alpha, alpha);
}
