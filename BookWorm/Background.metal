#include <metal_stdlib>
#include <SwiftUI/SwiftUI.h>
using namespace metal;

// MARK: - Noise helpers

static float hash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash(i + float2(0.0, 0.0));
    float b = hash(i + float2(1.0, 0.0));
    float c = hash(i + float2(0.0, 1.0));
    float d = hash(i + float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static float fbm(float2 p) {
    float total = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 5; i++) {
        total += valueNoise(p) * amp;
        p *= 2.0;
        amp *= 0.5;
    }
    return total;
}

// MARK: - Light blue wash
//
// A slowly drifting, organic light-blue gradient. Layered fbm noise gives the
// surface a soft, watery marbling that eases between pale, sky, and deeper blues.

[[ stitchable ]]
half4 lightBrownWash(float2 position, half4 color, float2 size, float time) {
    // Normalize by height so the pattern keeps its aspect ratio across devices.
    float2 uv = position / size.y;
    float2 p = uv * 2.5;

    // Domain-warped flow that drifts gently over time.
    p += float2(time * 0.04, time * 0.025);
    float n = fbm(p + fbm(p + time * 0.03));

    half3 pale = half3(0.882, 0.933, 0.976);
    half3 sky  = half3(0.682, 0.820, 0.945);
    half3 deep = half3(0.470, 0.667, 0.878);

    half3 col = mix(sky, pale, half(smoothstep(0.35, 0.75, n)));
    col = mix(col, deep, half(smoothstep(0.55, 0.15, n)) * 0.5h);

    // Subtle lift toward the top of the screen.
    col += half(0.04 * (1.0 - uv.y));

    return half4(col, 1.0h);
}
