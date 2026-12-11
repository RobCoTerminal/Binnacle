#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Turned brass for the compass: the bezel, the crown over the pivot, and flat
// facets (the pointer's blade and eye, the lubber mark). A line-for-line port
// of the prototype's GLSL; docs/metal-spec.md is the reference for both.
//
// Lengths are in R, the glass's radius. Vectors are device space (x right,
// y toward the top of the screen, z out of the glass). Every light comes
// from `lit`, a packed copy of the pose (see BrassLight in CompassView).
// Literals carry their f suffix; vector/scalar mixes are written out
// (mix(a, b, float3(t))) so every call resolves to one overload.

namespace brass {

constant float PI = 3.14159265f;
constant float3 F0_AIR    = float3(0.910f, 0.778f, 0.423f);
constant float3 F0_LIQ    = float3(0.888f, 0.728f, 0.329f);
constant float3 AGE_1     = float3(0.879f, 0.771f, 0.662f);
constant float3 AGE_2     = float3(0.659f, 0.540f, 0.473f);
constant float3 AGE_3     = float3(0.280f, 0.210f, 0.180f);
constant float3 ALB_TARN  = float3(0.040f, 0.025f, 0.012f);
constant float3 ALB_VERD  = float3(0.180f, 0.420f, 0.330f);
constant float3 ALB_PUTTY = float3(0.045f, 0.025f, 0.016f);
constant float3 ALB_WAX   = float3(0.012f, 0.011f, 0.010f);
constant float3 COAT_TINT = float3(0.95f, 0.88f, 0.70f);
constant float COAT_F0    = 0.04f;
constant float COAT_A     = 0.03f;
constant float3 NAVY      = float3(0.0056f, 0.0116f, 0.0273f);
constant float3 GARNET    = float3(0.188f, 0.003f, 0.0097f);
constant float3 LAMP_DIR  = float3(-0.5499f, 0.6198f, 0.5599f);
constant float3 LAMP_COL  = float3(1.0f, 0.71f, 0.42f);
constant float LAMP_DIST  = 2.4f;
constant float LAMP_TH    = 0.09f;
constant float N_LIQ      = 1.40f;
constant float SNELL_Z    = 0.69985f;
constant float VIEW_COS   = 0.9285f;
constant float RIM        = 1.16279f;
constant float CARD_Z     = -0.05f;

struct Lit { float3 L, V, U, K, A; float lamp, soft, expo; float3 card; float patina, seed, px; };

inline Lit unpack(device const float *v) {
    Lit k;
    k.L = normalize(float3(v[0], v[1], v[2]));
    k.V = normalize(float3(v[3], v[4], v[5]));
    k.U = normalize(float3(v[6], v[7], v[8]));
    k.K = float3(v[9], v[10], v[11]);
    k.A = float3(v[12], v[13], v[14]);
    k.lamp = v[15]; k.soft = saturate(v[16]); k.expo = v[17];
    k.card = float3(v[18], v[19], v[20]);
    k.patina = v[21]; k.seed = v[22]; k.px = v[23];
    return k;
}

// ---------- small helpers ----------
inline float hash11(float p) { p = fract(p * 0.1031f); p *= p + 33.33f; p *= p + p; return fract(p); }
inline float hash12(float2 p) { float3 p3 = fract(float3(p.x, p.y, p.x) * 0.1031f); p3 += dot(p3, p3.yzx + 33.33f); return fract((p3.x + p3.y) * p3.z); }
inline float vnoise(float2 x) {
    float2 i = floor(x), f = x - i, u = f * f * (3.0f - 2.0f * f);
    float a = hash12(i), b = hash12(i + float2(1.0f, 0.0f)), c = hash12(i + float2(0.0f, 1.0f)), d = hash12(i + float2(1.0f, 1.0f));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
inline float vnoiseP(float2 x, float per) {                       // value noise, periodic in y with an integer period per (round a ring)
    float2 i = floor(x), f = x - i, u = f * f * (3.0f - 2.0f * f);
    float y0 = i.y - per * floor(i.y / per), y1 = (i.y + 1.0f) - per * floor((i.y + 1.0f) / per);   // GLSL's mod, not fmod
    float a = hash12(float2(i.x, y0)), b = hash12(float2(i.x + 1.0f, y0)), c = hash12(float2(i.x, y1)), d = hash12(float2(i.x + 1.0f, y1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
inline float edge(float x, float w) { w = max(w, 1e-4f); return 0.8f * smoothstep(-w, w, x) + 0.2f * smoothstep(-4.0f * w, 4.0f * w, x); }   // edge0 < edge1 always
inline float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) - smoothstep(b - w, b + w, x); }
inline float3 refrIn(float3 d) { float2 s = d.xy / N_LIQ; return float3(s, sqrt(max(1.0f - dot(s, s), 0.0f))); }
inline float3 mix3(float3 a, float3 b, float t) { return mix(a, b, float3(t)); }
inline float3 ageK(float a) {
    float x = saturate(a) * 3.0f;
    return x < 1.0f ? mix3(float3(1.0f), AGE_1, x) : x < 2.0f ? mix3(AGE_1, AGE_2, x - 1.0f) : mix3(AGE_2, AGE_3, x - 2.0f);
}

inline float lobeWidth(float3 n, float3 t, float3 b, float3 v, float3 u, float at, float ab) {
    float nv = dot(n, v), nu = dot(n, u);
    float gt = dot(t, v) * nu + nv * dot(t, u), gb = dot(b, v) * nu + nv * dot(b, u);
    return max(2.0f * length(float2(at * gt, ab * gb)), 0.003f);
}

// ---------- the environment: only pose values ----------
inline float3 skyGround(float3 r, Lit k, float wU) {
    float mu = dot(r, k.U), m = max(mu, 0.0f);
    float g = mix(0.6f * (3.0f - 2.0f * m), 0.428571f * (1.0f + 2.0f * m), k.soft);
    float3 sky = k.A * g;
    float3 eg = k.A + k.K * max(dot(k.L, k.U), 0.0f);
    float3 gnd = 0.12f * eg * mix(0.5f, 1.0f, smoothstep(0.0f, 0.5f, -mu));
    return mix3(gnd, sky, edge(mu, wU));
}
inline float3 skyView(float3 r, Lit k, float wU, float wV) {
    float3 e = skyGround(r, k, wU);
    float3 viewer = 0.08f * (k.A + 0.25f * k.K);
    return mix3(e, viewer, edge(dot(r, k.V) - VIEW_COS, wV));
}
inline float3 envAir(float3 r, Lit k, float wU, float wZ, float wV, float3 near) {
    return mix3(near, skyView(r, k, wU, wV), edge(r.z, wZ));
}
inline float3 envLiquid(float3 r, Lit k, float wU, float wZ, float wV, float3 near) {
    float s2 = dot(r.xy, r.xy) * N_LIQ * N_LIQ, s2c = min(s2, 0.9999f);
    float3 ro = float3(r.xy * (N_LIQ * sqrt(s2c / max(s2, 1e-8f))), sqrt(1.0f - s2c));
    float mag = N_LIQ * max(r.z, 0.0f) / max(ro.z, 0.05f);
    float c = 1.0f - ro.z, c5 = c * c * c * c * c;
    float3 seen = skyView(ro, k, wU * mag, wV * mag) * (0.95f * (1.0f - c5));
    float wT = max(0.05f, wZ);                                    // the step is no sharper than the lobe
    float3 tir = k.card * mix(0.06f, 0.8f, smoothstep(0.53f - wT, 0.53f + wT, r.z));   // total reflection: steep rays see the lit card, flat ones the wall
    float3 e = mix3(tir, seen, edge(r.z - SNELL_Z, wZ));
    return mix3(near, e, edge(r.z, wZ));
}

// ---------- BRDF (float throughout: a2*a2 underflows half) ----------
inline float3 ggx(float3 n, float3 t, float3 b, float3 l, float3 v, float at, float ab, float3 F0) {
    float NoL = dot(n, l);
    if (NoL <= 0.0f) return float3(0.0f);
    float NoV = max(dot(n, v), 1e-4f);
    float3 h = l + v; float hh = dot(h, h);
    if (hh < 1e-8f) return float3(0.0f);
    h *= rsqrt(hh);
    float a2 = at * ab;
    float3 d = float3(ab * dot(t, h), at * dot(b, h), a2 * max(dot(n, h), 0.0f));
    float w2 = a2 / dot(d, d);
    float D = a2 * w2 * w2 / PI;
    float lv = NoL * length(float3(at * dot(t, v), ab * dot(b, v), NoV));
    float ll = NoV * length(float3(at * dot(t, l), ab * dot(b, l), NoL));
    float c = 1.0f - saturate(dot(v, h)), c2 = c * c;
    return D * (0.5f / (lv + ll)) * (F0 + (1.0f - F0) * (c2 * c2 * c)) * NoL;
}
inline float3 envBRDF(float3 F0, float rough, float NoV) {
    float4 r = rough * float4(-1.0f, -0.0275f, -0.572f, 0.022f) + float4(1.0f, 0.0425f, 1.04f, -0.04f);
    float a004 = min(r.x * r.x, exp2(-9.28f * NoV)) * r.x + r.y;
    float2 AB = float2(-1.04f, 1.04f) * a004 + r.zw;
    return F0 * AB.x + AB.y;
}

inline float3 repPoint(float3 r, float3 Lc, float sinT) {        // Karis 2013: the point of a sphere light nearest the reflected ray
    float3 c2r = dot(Lc, r) * r - Lc; float cl = length(c2r);
    return normalize(Lc + c2r * saturate(sinT / max(cl, 1e-5f)));
}

struct Surf {
    float3 P, n, n0;
    float3 ne;       // the normal the environment is mirrored in: n without the engraving's sub-pixel walls
    float crisp;     // 1 polished: sphere lights by representative point; 0 turned: widened alpha
    float3 t, er;
    float at, ab, cav, tarn, verd, coat, metal;
    float3 alb;
};

inline float3 shade(Surf s, Lit k, float liquid, float3 nearIn, float3 nearOut) {
    float3 V = liquid > 0.5f ? refrIn(k.V) : k.V;
    float3 Lk = liquid > 0.5f ? refrIn(k.L) : k.L;
    float vis = smoothstep(-0.05f, 0.15f, k.L.z);
    float3 F0 = liquid > 0.5f ? F0_LIQ : F0_AIR;
    F0 *= ageK(s.tarn);
    float rough = 0.10f * s.tarn * s.tarn * s.tarn * s.tarn;      // a thin film stays specular; only heavy oxide hazes
    float at = min(sqrt(s.at * s.at + rough * rough), 1.0f), ab = min(sqrt(s.ab * s.ab + rough * rough), 1.0f);   // slopes add in variance
    float3 n = s.n, t = s.t, b = cross(n, t);
    float NoV = max(dot(n, V), 1e-4f);
    float3 ne = s.ne, te = normalize(t - dot(t, ne) * ne), be = cross(ne, te);
    float3 r = reflect(-V, ne), rn = reflect(-V, n);
    float3 near = mix3(nearIn, nearOut, smoothstep(-0.3f, 0.3f, dot(r.xy, s.er.xy)));
    float wU = lobeWidth(ne, te, be, V, k.U, at, ab), wZ = lobeWidth(ne, te, be, V, float3(0.0f, 0.0f, 1.0f), at, ab), wV = lobeWidth(ne, te, be, V, k.V, at, ab);
    float3 Le = liquid > 0.5f ? envLiquid(r, k, wU, wZ, wV, near) : envAir(r, k, wU, wZ, wV, near);
    Le *= (1.0f - 0.6f * s.cav) * mix(float3(1.0f), F0, float3(s.cav));
    float3 spec = Le * envBRDF(F0, sqrt(sqrt(at * ab)), NoV);
    float sh = 1.0f - 0.5f * s.cav;
    float th = 0.005f + 0.667f * max(k.soft - 0.1f, 0.0f);       // key's angular radius: a clear sun is a small disc
    float akt = min(at + th / 3.0f, 1.0f), akb = min(ab + th / 3.0f, 1.0f);   // crisp 0: alpha widened (Karis eq. 10); 1: the disc by its representative point
    float3 lk = normalize(mix3(Lk, repPoint(rn, Lk, sin(th)), s.crisp));
    spec += PI * k.K * vis * sh * mix(1.0f, at * ab / (akt * akb), s.crisp) * ggx(n, t, b, lk, V, mix(akt, at, s.crisp), mix(akb, ab, s.crisp), F0);
    float3 Lp = LAMP_DIR * LAMP_DIST, ld = Lp - s.P; float dd = dot(ld, ld); ld *= rsqrt(dd);
    float3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dd);
    float3 lm = liquid > 0.5f ? refrIn(ld) : ld;
    float alt = min(at + LAMP_TH / 3.0f, 1.0f), alb = min(ab + LAMP_TH / 3.0f, 1.0f);
    float3 lq = normalize(mix3(lm, repPoint(rn, lm, sin(LAMP_TH)), s.crisp));
    spec += PI * El * sh * mix(1.0f, at * ab / (alt * alb), s.crisp) * ggx(n, t, b, lq, V, mix(alt, at, s.crisp), mix(alb, ab, s.crisp), F0);
    float3 Ed = (k.A * (0.5f + 0.5f * n.z) + k.K * vis * max(dot(n, Lk), 0.0f) + El * max(dot(n, lm), 0.0f)) * (1.0f - 0.6f * s.cav);
    float3 col = s.metal * (1.0f - s.verd) * spec + Ed * (s.alb + s.metal * s.tarn * ALB_TARN);
    col = mix3(col, Ed * ALB_VERD + 0.04f * k.A, s.verd);
    if (s.coat > 0.0f) {
        float3 n0 = s.n0, t0 = normalize(s.t - dot(s.t, n0) * n0), b0 = cross(n0, t0);
        float NoV0 = max(dot(n0, V), 1e-4f), c = 1.0f - NoV0, c5 = c * c * c * c * c;
        float Fc = COAT_F0 + (1.0f - COAT_F0) * c5;
        float3 r0 = reflect(-V, n0);
        float w0U = lobeWidth(n0, t0, b0, V, k.U, COAT_A, COAT_A), w0Z = lobeWidth(n0, t0, b0, V, float3(0.0f, 0.0f, 1.0f), COAT_A, COAT_A), w0V = lobeWidth(n0, t0, b0, V, k.V, COAT_A, COAT_A);
        float3 near0 = mix3(nearIn, nearOut, smoothstep(-0.3f, 0.3f, dot(r0.xy, s.er.xy)));
        float3 L0 = liquid > 0.5f ? envLiquid(r0, k, w0U, w0Z, w0V, near0) : envAir(r0, k, w0U, w0Z, w0V, near0);
        float3 cs = L0 * (1.0f - 0.6f * s.cav) * envBRDF(float3(COAT_F0), 0.173f, NoV0);
        cs += PI * k.K * vis * sh * ggx(n0, t0, b0, Lk, V, min(COAT_A + th / 3.0f, 1.0f), min(COAT_A + th / 3.0f, 1.0f), float3(COAT_F0));
        cs += PI * El * sh * ggx(n0, t0, b0, lm, V, COAT_A + LAMP_TH / 3.0f, COAT_A + LAMP_TH / 3.0f, float3(COAT_F0));
        col = col * mix(float3(1.0f), COAT_TINT * (1.0f - Fc) * (1.0f - Fc), float3(s.coat)) + s.coat * cs;
    }
    return col;
}

inline float3 toneMap(float3 c) {
    float m = max(max(c.r, c.g), c.b);
    if (m <= 1e-6f) return float3(0.0f);
    float mt = m < 0.7f ? m : 0.7f + 0.3f * (1.0f - exp(-(m - 0.7f) / 0.3f));
    return mix3(c * (mt / m), float3(mt), 0.5f * smoothstep(1.0f, 6.0f, m));
}
inline float3 srgbEncode(float3 x) {
    x = saturate(x);
    return select(1.055f * powr(x, float3(1.0f / 2.4f)) - 0.055f, 12.92f * x, x < float3(0.0031308f));
}
inline half4 finish(float3 lin, float alpha, Lit k) {
    return half4(half3(srgbEncode(toneMap(lin * k.expo)) * alpha), half(alpha));
}

// ---------- the bezel ----------
inline float bezelH(float rho) {
    float x = clamp(rho, 1.0f, RIM);
    float c = 0.8214f * max(x - 1.006f, 0.0f);
    float f = 0.026f - 0.0658f * (x - 1.040f);
    float kk = 0.003f, hh = max(kk - abs(c - f), 0.0f) / kk;
    float h = min(c, f) - hh * hh * kk * 0.25f;
    float y = min(x - 1.131f, 0.0318f);
    float roll = -0.002f + sqrt(max(0.001024f - y * y, 0.0f));
    return x < 1.131f ? h : roll;
}

inline half4 bezel(float2 p, float mask, float2 grad, Lit k) {
    float d = length(p), px = k.px;
    float alpha = saturate((RIM - d) / px + 0.5f) * saturate((d - 1.0f) / px + 0.5f);
    if (alpha <= 0.0f) return half4(0.0f);
    float3 er = float3(p / max(d, 1e-5f), 0.0f), et = float3(-er.y, er.x, 0.0f);
    float fp = px * (abs(er.x) + abs(er.y));
    float hm = bezelH(d - fp), hq = bezelH(d - 0.5f * fp), h0 = bezelH(d), hr = bezelH(d + 0.5f * fp), hp = bezelH(d + fp);
    float s = 0.5f * (hp - hm) / fp;                               // the 2-px box slope; its variance from four half-pixel slopes
    float q0 = 2.0f * (hq - hm) / fp - s, q1 = 2.0f * (h0 - hq) / fp - s, q2 = 2.0f * (hr - h0) / fp - s, q3 = 2.0f * (hp - hr) / fp - s;
    float varP = 0.25f * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
    float3 n0 = normalize(float3(-s * er.xy, 1.0f));
    float3 bt = normalize(float3(er.xy, s));
    float w = fp;
    float zSeam = 1.0f - smoothstep(1.006f - w, 1.006f + w, d);
    float zThroat = band(d, 1.006f, 1.034f, w), zCrest = band(d, 1.034f, 1.042f, w), zFace = band(d, 1.042f, 1.131f, w);
    float zRoll = smoothstep(1.131f - w, 1.131f + w, d);
    const float P = 0.0075f, AMP = 0.045f;
    float u = d / P, gi = floor(u), fu = fp / P;
    float kf = (fu < 1e-3f ? 1.0f : saturate(sin(PI * fu) / (PI * fu))) * (1.0f - smoothstep(0.3f, 0.6f, fu));
    float fj = u - gi, jit = mix(hash11(gi + 71.37f), hash11(gi + 72.37f), fj * fj * (3.0f - 2.0f * fj));   // tool tilt, continuous across grooves
    float gs = AMP * (0.45f + 0.55f * hash11(gi)) * sin(2.0f * PI * fj) + 0.015f * (2.0f * jit - 1.0f);
    float varG = zFace * (1.0f - kf * kf) * (0.3f * AMP * AMP + 0.0003f);
    float3 n = normalize(n0 - zFace * kf * gs * bt);
    float3 nEnv = n;                                              // the environment is mirrored without the letters' walls
    float rw = max(0.0025f, fp), rule = (0.0025f / rw) * (max(1.0f - abs(d - 1.118f) / rw, 0.0f) + max(1.0f - abs(d - 1.125f) / rw, 0.0f));   // area kept when widened to a pixel
    varP += 0.5f * rule;                                          // the rule lines' 45-degree walls, as slope variance only
    float gl = length(grad);
    float wall = zFace * smoothstep(0.04f, 0.25f, gl) * (1.0f - smoothstep(0.3f, 0.55f, mask)) * (1.0f - smoothstep(0.0033f, 0.0038f, px));
    float2 gd = grad / max(gl, 1e-5f);
    n = normalize(n + wall * 0.577f * float3(gd, 0.0f));
    float floorE = zFace * smoothstep(0.3f, 0.6f, mask);
    float3 t = normalize(et - dot(et, n) * n);
    float at = zThroat * 0.03f + zCrest * 0.03f + zFace * 0.015f + zRoll * 0.03f + zSeam * 0.5f;
    float ab = zThroat * 0.08f + zCrest * 0.06f + zFace * 0.16f + zRoll * 0.06f + zSeam * 0.5f;
    at = mix(at, 0.2f, wall); ab = mix(ab, 0.2f, wall);
    ab = sqrt(ab * ab + 2.0f * (varP + varG));
    float recess = max(max(zSeam, zThroat * (1.0f - smoothstep(1.006f, 1.018f, d))), max(rule, max(floorE, 0.6f * band(d, 1.127f, 1.131f, w))));
    recess = max(recess, 0.5f * wall);
    float high = max(zCrest, zRoll * (1.0f - smoothstep(1.131f, 1.145f, d)));
    float cav = 0.7f * recess;
    // wiping follows the turning: the film's unevenness is long round the ring and short across it (noise periodic in angle)
    float ang = atan2(abs(p.y), p.x) * (p.y < 0.0f ? -1.0f : 1.0f) / (2.0f * PI) + 0.5f;   // atan2(p.y, p.x), safe at p.y = -0
    float nz = 0.65f * mix(0.5f, vnoiseP(float2(d * 70.0f + k.seed, ang * 40.0f), 40.0f), 1.0f - smoothstep(0.2f, 0.45f, 70.0f * px))
             + 0.35f * mix(0.5f, vnoiseP(float2(d * 160.0f + 3.1f * k.seed, ang * 96.0f + 7.0f), 96.0f), 1.0f - smoothstep(0.2f, 0.45f, 160.0f * px));
    float damp = 0.8f + 0.4f * (1.0f - smoothstep(-0.5f, 0.5f, er.y));
    float tarn = saturate(k.patina * ((1.0f - 0.8f * high) * (0.8f + 0.4f * nz) + 0.9f * recess) * damp);
    float site = smoothstep(0.55f, 0.8f, damp * vnoise(p * 5.0f + 11.0f + k.seed));   // a few wet places, mostly low
    float grain = vnoise(p * 120.0f + 5.3f * k.seed); grain = mix(0.5f, grain, 1.0f - smoothstep(0.25f, 0.5f, 120.0f * px));   // 4-px clumps at 3x
    // where water stands: the seam, the throat's foot, and the meniscus in the step's corner, about as wide as the step is tall (0.010 R)
    float wet = max(max(zSeam, zThroat * (1.0f - smoothstep(1.006f, 1.018f, d))), 0.6f * smoothstep(1.121f, 1.131f, d) * (1.0f - zRoll));
    float verd = smoothstep(0.55f, 0.9f, k.patina) * max(wet - floorE - wall, 0.0f) * site * smoothstep(0.4f, 0.7f, grain) * (1.0f - 0.5f * zSeam);
    tarn = max(tarn, 0.9f * smoothstep(0.0f, 0.3f, verd));      // a cuprite-brown margin round each crust
    cav = max(cav, 0.5f * verd);
    Surf sf;
    sf.P = float3(p, h0); sf.n = n; sf.n0 = n0; sf.ne = nEnv; sf.crisp = 1.0f - zFace; sf.t = t; sf.er = er;
    sf.at = at; sf.ab = ab; sf.cav = cav; sf.tarn = tarn; sf.verd = verd;
    sf.coat = 0.85f * (1.0f - high) * (1.0f - 0.7f * k.patina) * (1.0f - zSeam);
    sf.coat = max(sf.coat, floorE);                              // the wax's own 4 % gloss
    sf.metal = 1.0f - max(zSeam, floorE);
    sf.alb = zSeam * ALB_PUTTY + floorE * ALB_WAX;
    float3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0f) + k.lamp * LAMP_COL * LAMP_DIR.z);
    float3 bowl = 0.25f * k.card + 0.3f * k.A;
    float3 c = shade(sf, k, 0.0f, bowl, wool);
    return finish(c, alpha, k);
}

// ---------- the crown ----------
inline float crownH(float rho) {
    float x = clamp(rho, 0.0f, 0.165f);
    float jewel = 0.075762f + sqrt(max(0.00050464f - x * x, 0.0f));
    float sink = 0.092991f - (0.027f - x);
    float dome = -0.0267f + sqrt(max(0.015055f - x * x, 0.0f));
    float cv = x - 0.099f;
    float cove = 0.0539f - sqrt(max(0.00002809f - cv * cv, 0.0f));
    float bd = x - 0.114f;
    float bead = 0.0515f + sqrt(max(0.0001f - bd * bd, 0.0f));
    float skirt = 0.0515f - 0.809f * (x - 0.131f);
    return x < 0.020f ? jewel : x < 0.027f ? sink : x < 0.094f ? dome : x < 0.104f ? cove : x < 0.124f ? bead : x < 0.131f ? 0.0515f
         : x < 0.155f ? skirt : 0.032084f - (x - 0.155f);        // the skirt ends in a polished 45-degree foot chamfer
}
inline float knurl(float u) { return -(1.0f - abs(2.0f * fract(u + 0.5f) - 1.0f)); }   // straight knurl: sharp ridges at half-units, slope +-2

inline half4 crown(float2 p, float3 card, Lit k) {
    float px = k.px, dc = length(p);                               // dc: on the card, where the foot stands
    float alpha = saturate((0.165f - dc) / px + 0.5f);             // a round foot
    float3 Lr = refrIn(k.L);                                       // contact shadow: blocks only the ambient
    float kd = dot(k.K, float3(0.2126f, 0.7152f, 0.0722f)) * smoothstep(-0.05f, 0.15f, k.L.z) * max(Lr.z, 0.0f);
    float share = kd / (kd + dot(k.A, float3(0.2126f, 0.7152f, 0.0722f)) + 1e-3f);
    float facing = max(dot(p / max(dc, 1e-5f), normalize(Lr.xy + 1e-4f)), 0.0f);
    float ao = 0.5f * (1.0f - smoothstep(0.165f, 0.176f, dc)) * (1.0f - 0.75f * share * facing) * (1.0f - alpha);
    if (alpha <= 0.0f) return half4(0.0f, 0.0f, 0.0f, half(ao));
    // height parallax: the eye's ray meets the crown at q, not over p (two fixed-point steps), by the card's own rule
    // (Pose.cardShift: a point D below the glass shows displaced by D * V.xy / V.z)
    float2 sv = k.V.xy / max(k.V.z, 0.2f), q = p;
    for (int i = 0; i < 2; i++) q = p + crownH(length(q)) * sv;
    float d = length(q);
    const float NF = 48.0f;
    float th = atan2(q.y, q.x), u = (th + card.x) * NF / (2.0f * PI);   // card-frame angle: the card turns clockwise by card.x
    float3 er = float3(q / max(d, 1e-5f), 0.0f), et = float3(-er.y, er.x, 0.0f);
    float fp = px * (abs(er.x) + abs(er.y)), ft = px * (abs(et.x) + abs(et.y));
    float hm = crownH(d - fp), hq = crownH(d - 0.5f * fp), h0 = crownH(d), hr = crownH(d + 0.5f * fp), hp = crownH(d + fp);
    float s = 0.5f * (hp - hm) / fp;                               // the 2-px box slope; its variance from four half-pixel slopes
    float q0 = 2.0f * (hq - hm) / fp - s, q1 = 2.0f * (h0 - hq) / fp - s, q2 = 2.0f * (hr - h0) / fp - s, q3 = 2.0f * (hp - hr) / fp - s;
    float varB = 0.25f * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
    float depth = 0.0055f * band(d, 0.135f, 0.155f, fp);           // 48 cut teeth, 30-degree flanks, clear of the land's arris
    float kU = NF / (2.0f * PI * max(d, 1e-3f)), fw = ft * kU;
    float fm = knurl(u - 0.5f * fw), f0 = knurl(u), fpl = knurl(u + 0.5f * fw);
    float fsl = depth * (fpl - fm) / fw * kU;
    float t1 = depth * 2.0f * (f0 - fm) / fw * kU, t2 = depth * 2.0f * (fpl - f0) / fw * kU;
    float varT = 0.25f * (t2 - t1) * (t2 - t1);
    float zWall = smoothstep(0.165f, 0.165f + fp, d);              // the foot's upright wall, seen only from your side
    float3 nl = normalize(mix3(float3(-s * er.xy, 1.0f) - fsl * et, float3(er.xy, 0.1f), zWall));
    float3 n0l = normalize(mix3(float3(-s * er.xy, 1.0f), float3(er.xy, 0.1f), zWall));
    float ca = cos(card.y), sa = sin(card.y), cb = cos(card.z), sb = sin(card.z);
    float3 n = float3(nl.x, ca * nl.y - sa * nl.z, sa * nl.y + ca * nl.z); n = float3(cb * n.x + sb * n.z, n.y, -sb * n.x + cb * n.z);
    float3 n0 = float3(n0l.x, ca * n0l.y - sa * n0l.z, sa * n0l.y + ca * n0l.z); n0 = float3(cb * n0.x + sb * n0.z, n0.y, -sb * n0.x + cb * n0.z);
    float3 t = normalize(et - dot(et, n) * n);
    float w = fp;
    float zJewel = 1.0f - smoothstep(0.020f - w, 0.020f + w, d);
    float zSink = band(d, 0.020f, 0.027f, w), zDome = band(d, 0.027f, 0.094f, w), zCove = band(d, 0.094f, 0.104f, w);
    float zBead = band(d, 0.104f, 0.124f, w), zLand = band(d, 0.124f, 0.131f, w), zSkirt = band(d, 0.131f, 0.135f, w);
    float zKnurl = band(d, 0.135f, 0.155f, w), zFoot = smoothstep(0.155f - w, 0.155f + w, d);
    float at = zSink * 0.03f + zDome * 0.025f + zCove * 0.05f + zBead * 0.03f + zLand * 0.035f + zSkirt * 0.035f + zKnurl * 0.06f + zFoot * 0.03f + zJewel * 0.02f;
    float ab = zSink * 0.03f + zDome * 0.025f + zCove * 0.15f + zBead * 0.05f + zLand * 0.25f + zSkirt * 0.25f + zKnurl * 0.12f + zFoot * 0.05f + zJewel * 0.02f;
    at = sqrt(at * at + 2.0f * varT); ab = sqrt(ab * ab + 2.0f * varB);
    float valley = zKnurl * 0.3f * f0 * f0;                       // occlusion only at the root of the V
    float recess = max(zCove, max(0.7f * zSink, max(valley, 0.6f * zFoot * smoothstep(0.161f, 0.165f, d))));
    float cr = cos(card.x), sr = sin(card.x);
    float nz = vnoise(float2(cr * q.x - sr * q.y, sr * q.x + cr * q.y) * 60.0f + 1.7f * k.seed);   // card frame: fixed to the card
    nz = mix(0.5f, nz, 1.0f - smoothstep(0.2f, 0.45f, 60.0f * px));
    float tarn = saturate(k.patina * (0.6f + 0.25f * nz + 0.3f * recess));   // immersed, never handled: even and mottled
    Surf sf;
    sf.P = float3(q, CARD_Z + h0); sf.n = n; sf.n0 = n0; sf.ne = n; sf.crisp = 1.0f - zLand - zSkirt; sf.t = t; sf.er = er;
    sf.at = at; sf.ab = ab; sf.cav = 0.75f * recess; sf.tarn = tarn; sf.verd = 0.0f;   // sealed in the bowl: no verdigris
    sf.coat = 0.0f; sf.metal = 1.0f; sf.alb = float3(0.0f);
    float3 c = shade(sf, k, 1.0f, 0.3f * k.card, k.card);
    if (zJewel > 0.0f) {
        float3 V = refrIn(k.V), Lk = refrIn(k.L);
        float NoV = max(dot(n, V), 1e-4f);
        float3 r = reflect(-V, n), b = cross(n, t);
        float wZ = lobeWidth(n, t, b, V, float3(0.0f, 0.0f, 1.0f), 0.02f, 0.02f), wU = lobeWidth(n, t, b, V, k.U, 0.02f, 0.02f), wV = lobeWidth(n, t, b, V, k.V, 0.02f, 0.02f);
        float vis = smoothstep(-0.05f, 0.15f, k.L.z);
        float3 Lp = LAMP_DIR * LAMP_DIST, ld = normalize(Lp - sf.P);
        float3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dot(Lp - sf.P, Lp - sf.P));
        float2 away = -normalize(Lk.xy + 1e-4f);
        float glow = smoothstep(-0.6f, 0.9f, dot(q / 0.020f, away));
        float3 Ein = k.A + k.K * vis * max(Lk.z, 0.0f) + El * max(refrIn(ld).z, 0.0f);
        float3 cj = GARNET * Ein * (0.35f + 1.1f * glow);
        cj += envLiquid(r, k, wU, wZ, wV, k.card) * envBRDF(float3(0.077f), 0.14f, NoV);
        float thk = 0.005f + 0.667f * max(k.soft - 0.1f, 0.0f);
        cj += PI * k.K * vis * ggx(n, t, b, Lk, V, 0.012f + thk / 3.0f, 0.012f + thk / 3.0f, float3(0.077f));
        cj += PI * El * ggx(n, t, b, refrIn(ld), V, 0.012f + LAMP_TH / 3.0f, 0.012f + LAMP_TH / 3.0f, float3(0.077f));
        c = mix3(c, cj, zJewel);
    }
    half4 o = finish(c, alpha, k);
    return o + half4(0.0f, 0.0f, 0.0f, half(ao * (1.0f - alpha)));
}

// ---------- flat facets ----------
inline half4 facet(float2 p, float3 nrm, float4 ring, float2 zl, Lit k) {
    float3 n = normalize(nrm);
    if (ring.w > 0.0f) {
        float2 q = p - ring.xy; float dq = length(q);
        float x = clamp((dq - ring.z) / ring.w, -0.95f, 0.95f);
        float2 rq = q / max(dq, 1e-5f);
        n = normalize(float3(rq * (x / sqrt(1.0f - x * x)), 1.0f));
    }
    float3 t0 = abs(n.z) < 0.999f ? normalize(cross(float3(0.0f, 0.0f, 1.0f), n)) : float3(1.0f, 0.0f, 0.0f);
    Surf sf;
    sf.P = float3(p, zl.x); sf.n = n; sf.n0 = n; sf.ne = n; sf.crisp = 0.0f; sf.t = t0; sf.er = float3(normalize(p + 1e-5f), 0.0f);
    sf.at = 0.05f; sf.ab = 0.05f; sf.cav = 0.0f; sf.tarn = 0.8f * k.patina; sf.verd = 0.0f;
    sf.coat = zl.y > 0.5f ? 0.0f : 0.6f * (1.0f - 0.7f * k.patina); sf.metal = 1.0f; sf.alb = float3(0.0f);
    float3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0f) + k.lamp * LAMP_COL * LAMP_DIR.z);
    float3 c = zl.y > 0.5f ? shade(sf, k, 1.0f, k.card, k.card) : shade(sf, k, 0.0f, wool, wool);
    return finish(c, 1.0f, k);
}

} // namespace brass

// ======== Entry points (SwiftUI) ========
// Positions arrive in points, origin top left, y down. A point's device
// position in R is ((x - cx) / R, (cy - y) / R).

/// The bezel, as a layerEffect over its engraving: the layer is white letters
/// on black (any channel), sampled 1.5 device pixels either side (bilinear,
/// so each tap averages two pixels) for the V-cut's walls.
[[ stitchable ]] half4 brassBezel(float2 position, SwiftUI::Layer layer, float2 center, float radius,
                                  device const float *lit, int count) {
    if (count < 24 || radius <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float2 p = float2(position.x - center.x, center.y - position.y) / radius;
    float e = 1.5f * k.px * radius;                              // 1.5 device pixels, in points
    float m = float(layer.sample(position).g);
    float gx = float(layer.sample(position + float2(e, 0.0f)).g) - float(layer.sample(position - float2(e, 0.0f)).g);
    float gy = float(layer.sample(position - float2(0.0f, e)).g) - float(layer.sample(position + float2(0.0f, e)).g);
    return brass::bezel(p, m, (1.0f / 3.0f) * float2(gx, gy), k);
}

/// The crown over the pivot, as a fill of a circle 0.40 R across centred on
/// the compass (it draws its own contact shadow just outside its foot).
/// card: (the card's turn, its rock about x, about y), radians.
[[ stitchable ]] half4 brassCrown(float2 position, float2 center, float radius, float3 card,
                                  device const float *lit, int count) {
    if (count < 24 || radius <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float2 p = float2(position.x - center.x, center.y - position.y) / radius;
    return brass::crown(p, card, k);
}

/// A flat brass facet or a half-round ring, as the fill of its own shape.
/// place: (compass centre x, y in this shape's points; R in points; the
/// shape's turn on screen, radians clockwise). normal: the facet's normal in
/// the shape's own frame (device axes, y up). ring: (centre x, y in R in the
/// shape's own frame, mid radius, half width); half width 0 for a facet.
/// zl: (height above the glass seat in R; 1 under the liquid, 0 in air).
[[ stitchable ]] half4 brassFacet(float2 position, float4 place, float3 normal, float4 ring, float2 zl,
                                  device const float *lit, int count) {
    if (count < 24 || place.z <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float c = cos(place.w), s = sin(place.w);
    float2 q = float2(position.x - place.x, place.y - position.y) / place.z;
    float2 p = float2(c * q.x + s * q.y, -s * q.x + c * q.y);        // turned with the shape
    float3 n = float3(c * normal.x + s * normal.y, -s * normal.x + c * normal.y, normal.z);
    float2 rc = float2(c * ring.x + s * ring.y, -s * ring.x + c * ring.y);
    return brass::facet(p, n, float4(rc, ring.z, ring.w), zl, k);
}
