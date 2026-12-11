#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The compass's glass, drawn per pixel. Both shaders take positions in points
// with the origin at the top left and y down. Vectors called "device space" use
// Core Motion's axes (x right, y toward the top of the screen, z out of the
// glass), so a point's device position is (p.x, -p.y). The values come from
// Instrument.Pose in BinnacleCore, and CompassView passes them in this order.
//
// Literals carry their f suffix so every call resolves to the float overload.

/// The crystal: a spherical dome of glass over the bowl. It reflects the sky
/// above the horizon and the dark below it, more strongly toward its rim
/// (Fresnel), and shows the key light as a highlight where the dome faces
/// halfway between the light and the eye.
///
/// Composited normally over the bowl: what it returns is reflected light,
/// premultiplied, with alpha the share of light the glass turns away. That
/// gives reflection + (1 − reflectance) × what's underneath. The glint is laid
/// over that in the key light's colour, covering only its own centre.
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
    float clarity       // 1 normally; lower under Reduce Transparency or Increase Contrast
) {
    if (radius <= 0.0f) {
        return half4(0.0h);
    }
    float2 q = (position - center) / radius;
    float2 d = float2(q.x, -q.y);
    float r2 = dot(d, d);
    if (r2 >= 1.0f) {
        return half4(0.0h);
    }
    float rho = sqrt(r2);

    // The dome's surface normal at this point.
    float k = curvature;
    float3 n = normalize(float3(d * k, sqrt(max(1.0f - r2 * k * k, 1e-4f))));
    float3 v = normalize(eye);
    // Held to 1 as well as 0: n·v can round a hair above 1 where the dome
    // faces the eye, and pow of a negative base is undefined under fast math.
    float nv = saturate(dot(n, v));

    // Schlick's Fresnel for glass (n ≈ 1.5).
    float fresnel = 0.04f + 0.96f * pow(1.0f - nv, 5.0f);

    // The reflected world: sky above a soft horizon, dark ground below.
    float3 r = reflect(-v, n);
    float upness = dot(r, normalize(up));
    float horizon = smoothstep(-0.05f, 0.05f, upness);
    float3 skyRGB = float3(sky.rgb) * (0.8f + 0.2f * smoothstep(0.0f, 0.7f, upness));
    float3 env = mix(float3(ground.rgb), skyRGB, float3(horizon));

    // The key light's reflection: the sun or moon itself as a tight, very
    // bright core, plus a faint broad halo that grows with a softer sky.
    // Tone-mapped (1 - e^-x), so it hides what's under it only at its centre.
    float3 l = normalize(light);
    float3 h = normalize(l + v);
    float s = clamp(softness, 0.0f, 1.0f);
    float nh = max(dot(n, h), 0.0f);
    float lit = keyIntensity * smoothstep(-0.05f, 0.15f, l.z);
    float core = pow(nh, mix(4000.0f, 300.0f, smoothstep(0.0f, 0.9f, s))) * lit * mix(4.0f, 0.8f, s);
    float halo = pow(nh, 60.0f) * lit * 0.08f * (0.3f + 0.7f * s);
    float glint = (1.0f - exp(-(core + halo))) * mix(0.5f, 1.0f, clarity);

    float3 reflected = env * fresnel * clarity;

    // The glass thickens toward the bezel: a little darker there, with a thin
    // bright line where its edge catches light.
    float thick = pow(smoothstep(0.78f, 1.0f, rho), 3.0f) * 0.20f * clarity;
    float edge = smoothstep(0.955f, 0.982f, rho) * (1.0f - smoothstep(0.982f, 1.0f, rho));
    reflected += float3(sky.rgb) * (edge * 0.35f * clarity);

    float alpha = clamp(fresnel * clarity + thick, 0.0f, 1.0f);
    // Laid over the glass in the key light's colour with coverage `glint`
    // (premultiplied), so the card shows through all but its centre.
    float3 rgb = float3(keyColor.rgb) * glint + reflected * (1.0f - glint);
    return half4(half3(rgb), half(alpha + glint * (1.0f - alpha)));
}

/// Looking through the dome's thick edge: only the outer rim of the glass,
/// around the card's edge, magnifies a little and parts the colours very
/// slightly, blue bent more than red. The card's face is left alone.
[[ stitchable ]] half4 lens(
    float2 position,
    SwiftUI::Layer layer,
    float2 center,      // centre of the glass, points
    float radius,       // the glass's radius, points
    float strength,     // magnification at the rim, as a fraction (0.018 is 1.8 %)
    float dispersion    // how far the colours part, as a fraction of the magnification
) {
    if (radius <= 0.0f || strength <= 0.0f) {
        return layer.sample(position);
    }
    float2 p = position - center;
    float rho = length(p) / radius;
    if (rho >= 1.0f) {
        return layer.sample(position);
    }
    float m = strength * pow(smoothstep(0.86f, 1.0f, rho), 2.0f);
    float2 base = center + p * (1.0f - m);
    float2 spread = p * (m * dispersion);
    half4 c = layer.sample(base);
    half red = layer.sample(base + spread).r;
    half blue = layer.sample(base - spread).b;
    return half4(red, c.g, blue, c.a);
}
