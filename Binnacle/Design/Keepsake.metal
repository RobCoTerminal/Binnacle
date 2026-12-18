#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The generated keepsakes (design/art/): pins, the insignia bases and the seal, relit per pixel by
// the room light from their normal maps. Applied with colorEffect to the piece's own image, drawn at
// its frame (the form's span / 0.86), so `color` is the approved piece and `position / size` is the
// same point in its normal map. design/art/README.md ("Into the app") has the model and where each
// constant comes from; docs/instrument.md ("Keepsakes") the rules.
//
// The pieces were painted under one light: azimuth 346° clockwise from up, taken at the studio
// light's own height, 44° (fitted on the masters at 346° and 40°, SD 6.6°). Swift turns every light
// about the face's normal by the fixed 26° that takes the studio light's azimuth (320°) onto that
// one, each light keeping its height, so under the studio light every term below is exactly neutral
// and the piece comes back as approved: R = 1, T = 1, E = 0, tint = 1. Away from it:
//   R  the shape: how much more or less each facet faces the room's light than the painted one;
//   X  the painted highlight on the gilt, found as what stands above the gilt's diffuse fit inside
//      the painted light's lobe; T keeps the part of it the room's light also puts there;
//   E  a new highlight where the room's lobe is stronger than the painted one;
//   tint  the room's brass level against the studio's (Relief.tint's rule), never above 1.
// Under Increase Contrast a dark line follows the edge where enamel meets metal, read from the
// enamel's weight (from the normal map's material channel, B) at ±1 texel, as the code-drawn pins
// outline their emblem.
//
// `lit`, 23 floats (KeepsakeRelight.pack in BinnacleCore):
//   0-2  room light, in the art's frame     3-5  studio light, in the art's frame (346°, 44°)
//   6    room softness                      7    studio softness
//   8-10 room key over studio key, per channel (intensity × colour)
//   11   the shadow rule's ratio, (0.35 + 0.65 ss_room) / (0.35 + 0.65 ss_studio)
//   12-14 room tint over studio tint, at most 1
//   15   Increase Contrast: how dark the line where enamel meets metal goes (0 off; KeepsakeArt.contrastWalls)
//   16-21 the gilt's diffuse fit a.rgb, b.rgb (linear)
//   22   1: the seal (its third material is wax)
//
// The normal map's texel (1, 1) is always the flat (128, 128, 255) of the clear surround (catalog.py
// checks it), so the shader reads it to tell how the map arrived: R at 0.50 as stored, about 0.22 if
// SwiftUI decoded it to linear, and then it encodes it back. The probe records which one CI got.

namespace keepsakeLight {

struct Material {
    float k;            // how much of the facet's light comes from the key (the rest is ambient)
    float p;            // the highlight's exponent, before softness widens it
    float ks;           // the new highlight's strength
    float lo, hi;       // the shape ratio's floor and ceiling: brass never goes matte
    float delight;      // 1: the painted highlight is found and moved (gilt only)
    float colouredKey;  // 1: the highlight takes the key's colour (metal); 0: grey (enamel, wax)
    float3 spec;        // the highlight's own colour, linear
};

// Tuned on the masters at the demo's day, night and dusk lights (the art study, 17 December 2026).
// The enamel's exponent is Claude's default from stage 2 (18 December 2026), the owner's to change:
// 384, so the enamel's slight dome (catalog.py) reflects a light near the face's normal as a soft
// spot toward it, about as wide as the code-drawn gloss (Strike.gloss). At 48 such a light lit
// every flat pixel at once, an even milky veil out to the ring (CI run 50196529024, the probe's
// light 80° up). Under the demo's and the probe's other lights the change stays under ΔE 0.6 (mean).
constant Material ENAMEL = { 0.45f, 384.0f, 0.05f, 0.70f, 1.5f, 0.0f, 0.0f, float3(1.0f, 1.0f, 1.0f) };
constant Material OXIDE  = { 0.60f, 10.0f, 0.06f, 0.60f, 1.8f, 0.0f, 1.0f, float3(0.91f, 0.78f, 0.47f) };
constant Material GILT   = { 0.85f, 24.0f, 0.32f, 0.55f, 2.2f, 1.0f, 1.0f, float3(0.91f, 0.78f, 0.47f) };
constant Material WAX    = { 0.80f, 32.0f, 0.16f, 0.50f, 2.0f, 0.0f, 0.0f, float3(1.0f, 1.0f, 1.0f) };

inline Material mixed(Material a, Material b, Material c, float wa, float wb, float wc) {
    Material m;
    m.k = wa * a.k + wb * b.k + wc * c.k;
    // The exponent mixes in log space. B runs from enamel through oxidised brass to gilt, so a
    // texel with any enamel in it mixes the enamel's 384 with the oxide's 10, never the gilt's:
    // half enamel (B 64), it takes 62, where a linear mix gave 197 (stage 1, the enamel at 48:
    // 29); texels with gilt in them carry no enamel and barely move (17 to 15.5). Mixed
    // linearly, those enamel-side edge texels took a lobe nearly as narrow as the enamel's, so
    // under the day light their new highlight went out and they read as 1 px dark lines along
    // the edges (CI run 50236439048). Claude's default.
    m.p = exp2(wa * log2(a.p) + wb * log2(b.p) + wc * log2(c.p));
    m.ks = wa * a.ks + wb * b.ks + wc * c.ks;
    m.lo = wa * a.lo + wb * b.lo + wc * c.lo;
    m.hi = wa * a.hi + wb * b.hi + wc * c.hi;
    m.delight = wa * a.delight + wb * b.delight + wc * c.delight;
    m.colouredKey = wa * a.colouredKey + wb * b.colouredKey + wc * c.colouredKey;
    m.spec = wa * a.spec + wb * b.spec + wc * c.spec;
    return m;
}

inline float3 toLinear(float3 c) {
    return select(pow((c + 0.055f) / 1.055f, float3(2.4f)), c / 12.92f, c <= float3(0.04045f));
}

inline float3 toSRGB(float3 c) {
    c = saturate(c);
    return select(1.055f * pow(c, float3(1.0f / 2.4f)) - 0.055f, 12.92f * c, c <= float3(0.0031308f));
}

/// How brightly a facet takes the light, a flat face 1.
inline float shape(float3 n, float3 l, float k) {
    return (1.0f - k) + k * max(0.0f, dot(n, l)) / max(l.z, 0.25f);
}

/// The light's highlight, seen from straight in front; a softer light widens it.
inline float lobe(float3 n, float3 l, float p, float softness) {
    float3 h = normalize(l + float3(0.0f, 0.0f, 1.0f));
    return pow(max(0.0f, dot(n, h)), p / (1.0f + 3.0f * softness));
}

/// The enamel's weight at `uv`, wE = saturate(1 - 2B) as `keepsake` mixes the materials, from the
/// normal map's material channel (B) as stored, whatever SwiftUI did to it: 1 on enamel, 0 on any metal.
inline float enamelWeight(texture2d<half> normals, sampler s, float2 uv, bool decoded) {
    float3 t = float3(normals.sample(s, uv).rgb);
    return saturate(1.0f - 2.0f * (decoded ? toSRGB(t).b : t.b));
}

} // namespace keepsakeLight

[[ stitchable ]] half4 keepsake(float2 position, half4 color, float2 size, texture2d<half> normals,
                                device const float *lit, int count) {
    using namespace keepsakeLight;
    float a = float(color.a);
    if (count < 23 || a < 1.0f / 255.0f || size.x <= 0.0f) return color;
    float3 I = toLinear(float3(color.rgb) / a);                       // straight, linear

    constexpr sampler linearClamp(address::clamp_to_edge, filter::linear);
    constexpr sampler nearestClamp(address::clamp_to_edge, filter::nearest);
    float2 corner = float2(1.5f / float(normals.get_width()), 1.5f / float(normals.get_height()));
    bool decoded = normals.sample(nearestClamp, corner).r < 0.35h;   // the flat texel: 0.50 stored, 0.22 decoded
    float2 uv = position / size;
    float3 t = float3(normals.sample(linearClamp, uv).rgb);
    if (decoded) t = toSRGB(t);                                       // as stored, whatever SwiftUI did
    float nx = 1.0f - 2.0f * t.r, ny = 2.0f * t.g - 1.0f;            // R = (1 - nx)/2, G = (1 + ny)/2
    float3 n = normalize(float3(nx, ny, sqrt(max(0.0f, 1.0f - nx * nx - ny * ny))));
    // B: 0 enamel, 0.5 oxidised brass, 1 gilt (the seal: wax). Filtered edges mix their neighbours.
    float wE = saturate(1.0f - 2.0f * t.b), wM = saturate(2.0f * t.b - 1.0f), wO = 1.0f - wE - wM;
    Material m = mixed(ENAMEL, OXIDE, lit[22] > 0.5f ? WAX : GILT, wE, wO, wM);

    float3 Lr = float3(lit[0], lit[1], lit[2]), Ls = float3(lit[3], lit[4], lit[5]);
    float3 kf = float3(lit[8], lit[9], lit[10]);
    float3 tint = float3(lit[12], lit[13], lit[14]);
    float3 fitA = float3(lit[16], lit[17], lit[18]), fitB = float3(lit[19], lit[20], lit[21]);

    float kr = min(m.k * lit[11], 0.95f);
    float R = clamp(max(shape(n, Lr, kr), 0.25f) / max(shape(n, Ls, m.k), 0.25f), m.lo, m.hi);
    float lr = lobe(n, Lr, m.p, lit[6]);
    float lb = lobe(n, Ls, m.p, lit[7]);
    float3 X = max(float3(0.0f), I - (fitA + fitB * max(0.0f, dot(n, Ls)))) * (smoothstep(0.15f, 0.6f, lb) * m.delight);
    float3 T = min(float3(saturate(lr / max(lb, 1e-3f))), kf);
    float grey = (kf.r + kf.g + kf.b) / 3.0f;
    float3 key = mix(float3(grey), kf, m.colouredKey);
    float3 E = m.ks * m.spec * max(float3(0.0f), lr * key - lb);

    float3 lin = ((I - X) * R + X * T + E) * tint;
    if (lit[15] > 0.0f) {
        // Increase Contrast: a dark line where enamel meets metal, where the enamel's weight steps
        // between its neighbours one texel either side. A readout of the piece's materials, not
        // painted light. wE is 0 on oxidised brass and gilt alike, so the line skips the steps
        // between them: the oxidised faces the mask leaves on the gilt (the shaded face of each of
        // Boxing the Compass's outer rays) and an oxidised edge against the clear surround, where
        // raw B drew lines. The seal has no enamel, so it is left as it is. How dark (lit[15],
        // KeepsakeArt.contrastWalls, 0.7) and the ramp (0.1 to 0.5) are Claude's defaults.
        float2 dx = float2(1.0f / float(normals.get_width()), 0.0f);
        float2 dy = float2(0.0f, 1.0f / float(normals.get_height()));
        float gx = enamelWeight(normals, linearClamp, uv + dx, decoded) - enamelWeight(normals, linearClamp, uv - dx, decoded);
        float gy = enamelWeight(normals, linearClamp, uv + dy, decoded) - enamelWeight(normals, linearClamp, uv - dy, decoded);
        lin *= 1.0f - lit[15] * smoothstep(0.1f, 0.5f, sqrt(gx * gx + gy * gy));
    }
    return half4(half3(toSRGB(lin) * a), half(a));
}

/// The CI probe (`-screen art-probe`, demo only; KeepsakeProbe.swift), each mode a grey swatch.
/// Mode 5: a constant 0.5, the reference: 128 on the screenshot if the destination is gamma-encoded,
/// as `keepsake` and Brass.metal assume; 188 if it's linear (then `color`'s decode is wrong, and the
/// other swatches read shifted). Modes 0-2: the normal map's texel (1, 1), always the flat
/// (128, 128, 255) of the clear surround, its R, G or B as it reaches the shader: 128 / 128 / 255 as
/// stored, 55 / 55 / 255 decoded to linear (`keepsake` handles both); B below 255 (247, say) means a
/// gamut conversion. Modes 3 and 4: the texture's width and height over 4096.
[[ stitchable ]] half4 keepsakeProbe(float2 position, half4 color, texture2d<half> normals, float mode) {
    if (mode > 4.5f) return half4(0.5h, 0.5h, 0.5h, 1.0h);
    float w = float(normals.get_width()), h = float(normals.get_height());
    if (mode > 3.5f) return half4(half3(half(h / 4096.0f)), 1.0h);
    if (mode > 2.5f) return half4(half3(half(w / 4096.0f)), 1.0h);
    constexpr sampler nearest(address::clamp_to_edge, filter::nearest);
    half4 t = normals.sample(nearest, float2(1.5f / w, 1.5f / h));
    half v = mode < 0.5f ? t.r : (mode < 1.5f ? t.g : t.b);
    return half4(half3(v), 1.0h);
}
