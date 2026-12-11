#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The compass's glass, drawn per pixel. Both shaders take positions in points
// with the origin at the top left and y down. Vectors called "device space" use
// Core Motion's axes (x right, y toward the top of the screen, z out of the
// glass), so a point's device position is (p.x, -p.y). The values come from
// Instrument.Pose in BinnacleCore.

/// The crystal: a spherical dome of glass over the bowl. It reflects the sky
/// above the horizon and the dark below it, more strongly toward its rim
/// (Fresnel), and shows the key light as a highlight where the dome faces
/// halfway between the light and the eye.
///
/// Composited normally over the bowl: what it returns is reflected light,
/// with alpha the share of light the glass turns away. That gives
/// reflection + (1 − reflectance) × what's underneath.
[[ stitchable ]] half4 crystal(
    float2 position,
    half4 color,
    float2 center,      // centre of the glass, points
    float radius,       // the glass's radius, points
    float curvature,    // glass radius over the dome's radius of curvature
    float3 light,       // toward the key light, device space, unit
    float3 eye,         // toward the eye, device space, unit
    float3 up,          // world up, device space, unit
    half4 keyColor,
    float keyIntensity,
    float softness,     // 0 a point like the sun, 1 the whole sky
    half4 sky,          // what the glass reflects above the horizon
    half4 ground,       // and below it
    float clarity       // 1 normally; lower under Reduce Transparency
) {
    float2 q = (position - center) / radius;
    float2 d = float2(q.x, -q.y);
    float r2 = dot(d, d);
    if (r2 >= 1.0) {
        return half4(0.0h);
    }
    float rho = sqrt(r2);

    // The dome's surface normal at this point.
    float k = curvature;
    float3 n = normalize(float3(d * k, sqrt(max(1.0 - r2 * k * k, 1e-4))));
    float3 v = normalize(eye);
    float nv = max(dot(n, v), 0.0);

    // Schlick's Fresnel for glass (n ≈ 1.5).
    float fresnel = 0.04 + 0.96 * pow(1.0 - nv, 5.0);

    // The reflected world: sky above a soft horizon, dark ground below.
    float3 r = reflect(-v, n);
    float upness = dot(r, normalize(up));
    float horizon = smoothstep(-0.05, 0.05, upness);
    float3 skyRGB = float3(sky.rgb) * (0.8 + 0.2 * smoothstep(0.0, 0.7, upness));
    float3 env = mix(float3(ground.rgb), skyRGB, float3(horizon));

    // The key light's highlight: tight and bright for the sun, broad for the sky.
    float3 l = normalize(light);
    float3 h = normalize(l + v);
    float s = clamp(softness, 0.0, 1.0);
    float shininess = mix(1600.0, 40.0, s);
    float lit = keyIntensity * smoothstep(-0.05, 0.15, l.z);
    float highlight = pow(max(dot(n, h), 0.0), shininess) * lit * mix(5.0, 0.5, s);

    float3 reflected = env * fresnel * clarity + float3(keyColor.rgb) * highlight;

    // The glass thickens toward the bezel: a little darker there, with a thin
    // bright line where its edge catches light.
    float thick = pow(smoothstep(0.78, 1.0, rho), 3.0) * 0.20 * clarity;
    float edge = smoothstep(0.955, 0.982, rho) * (1.0 - smoothstep(0.982, 1.0, rho));
    reflected += float3(sky.rgb) * edge * 0.35 * clarity;

    float alpha = clamp(fresnel * clarity + thick, 0.0, 1.0);
    return half4(half3(reflected), half(alpha));
}

/// Looking through the dome's thick edge: the card near the rim is magnified
/// a little and its colours part slightly, blue bent more than red.
[[ stitchable ]] half4 lens(
    float2 position,
    SwiftUI::Layer layer,
    float2 center,      // centre of the glass, points
    float radius,       // the glass's radius, points
    float strength,     // magnification at the rim, as a fraction (0.06 is 6 %)
    float dispersion    // how far the colours part, as a fraction of the magnification
) {
    float2 p = position - center;
    float rho = length(p) / radius;
    if (rho >= 1.0 || strength <= 0.0) {
        return layer.sample(position);
    }
    float m = strength * pow(smoothstep(0.45, 1.0, rho), 2.0);
    float2 base = center + p * (1.0 - m);
    float2 spread = p * (m * dispersion);
    half4 c = layer.sample(base);
    half red = layer.sample(base + spread).r;
    half blue = layer.sample(base - spread).b;
    return half4(red, c.g, blue, c.a);
}
