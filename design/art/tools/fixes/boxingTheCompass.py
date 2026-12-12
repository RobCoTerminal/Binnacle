"""Boxing the Compass: set the oxidised rose on the dial's centre and even its arms.

  python3 -I -B design/art/tools/fixes/boxingTheCompass.py v3/boxingTheCompass.png v3/boxingTheCompass-n.png OUT NORMAL_OUT

From the repo root, on the reseated piece and its normal map before `opaque` (design/art/README.md, Rebuilding;
they are design/art/pins/ and normals/ as of commit e0425a1). Not on today's pins/: they are already fixed.

The generated rose sits about (+9, -6) px off the ivory dial's centre, and its south and west
points are about 10 px longer than its north and east ones (187 against 177.5 from the hub;
the intercardinals are all even at about 121). Done on the piece and its normal map together,
with the same geometry, so the relief moves with the colour:

1. Move. The dial's inner disc (within r 194 of the new hub) is moved as one piece by a whole
   number of pixels, (-9, +6), so the rose and the ivory round it are copied pixel for pixel,
   nothing resampled. The ivory it uncovers is the piece's own ivory, moved with it. Between
   r 194 and 204 the moved and the unmoved ivory are blended: the dial's light on them (a
   quadratic fitted to the clean ivory) is matched, and each band of their texture (grain,
   mottling, broad mottling) is blended so its strength holds across the join (a plain
   cross-fade of two unrelated textures thins them where they mix).
2. Even the arms. The south and west points are shortened along their own length only (rows
   for south, columns for west, so nothing is resampled across the arm and its edges stay as
   crisp as north's and east's): nothing moves within r 55 of the hub, then a short ramp, then
   an even squeeze of about 8% out to the tip, so their tips land at 177.5 like north's and
   east's. Only the arm and a few pixels of ivory round it take the squeezed version, feathered
   into the ivory the same way as the disc's join.

The texture bands are taken from the ivory alone (blurs that leave the brass out), so the dark
of a brass edge never passes for texture and is never strengthened by a blend.

Alpha is left exactly as it is. The normal map's vectors are moved, not turned (no rotation),
and an 8% squeeze along the arm needs no change to them.
"""
import os, sys, numpy as np
from PIL import Image, ImageFilter

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # design/art/tools
sys.dont_write_bytecode = True     # no .pyc written under the repo
sys.path.insert(0, TOOLS)
from post import load, gblur, enamel_of  # noqa: E402
from finish import to_lab, SIZE  # noqa: E402

DIAL = (507.3, 513.0)      # the ivory dial's centre (its colour edge and the normal map's bezel wall)
C0 = (516.4, 506.6)        # the rose's centre: its hub ring's outer edge, its axes, its intercardinals
T = (-9, 6)                # the move, whole pixels, so the hub lands on the dial's centre
H1 = (C0[0] + T[0], C0[1] + T[1])
ARM = 177.5                # north's and east's length from the hub, which south and west take
SRC = {'S': 187.3, 'W': 186.9}   # south's and west's length now
U0, B = 55.0, 20.0         # the squeeze starts at r 55 and ramps in over 20 px
SEAM = (194.0, 204.0)      # where the moved disc meets the unmoved dial
SPLITS = (2.0, 8.0)        # grain | mottling | broad mottling (sigma, px), each blended for itself
EDGE = 4                   # px round the brass left out of the ivory's texture (its edge and falloff)


def dilate(m, r):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1))) > 0


def shift(a, dx, dy):
    """out(x, y) = a(x - dx, y - dy), whole pixels (edges repeat; they are far from the work)."""
    ys = np.clip(np.arange(SIZE) - dy, 0, SIZE - 1); xs = np.clip(np.arange(SIZE) - dx, 0, SIZE - 1)
    return a[ys][:, xs]


def lanczos(t, a=3):
    t = np.asarray(t, np.float64); out = np.sinc(t) * np.sinc(t / a)
    return np.where(np.abs(t) < a, out, 0.0)


def remap_1d(img, src, axis):
    """img resampled along one axis: output line i takes source line src[i] (a float index),
    Lanczos-3. Lines where src is a whole number come through unchanged."""
    out = np.zeros(img.shape, np.float64)
    f = np.floor(src).astype(int); wsum = np.zeros(SIZE)
    taps = []
    for o in range(-2, 4):
        j = np.clip(f + o, 0, SIZE - 1); w = lanczos(src - (f + o)); taps.append((j, w)); wsum += w
    for j, w in taps:
        w = w / wsum
        if axis == 0: out += img[j] * w[:, None, None]
        else: out += img[:, j] * w[None, :, None]
    return out


def G(u, k):
    """Where output distance u (from the hub, along the arm) takes its source from."""
    r = np.where(u <= U0, 0.0, np.where(u < U0 + B, (u - U0) ** 2 / (2 * B), u - U0 - B / 2))
    return u + k * r


def metal_of(rgb, en):
    return np.linalg.norm(to_lab(np.clip(rgb, 0, 255)) - en, axis=-1) > 12


def level(img, known):
    """The dial's light on the ivory: a quadratic in x and y fitted to the clean ivory only. Only
    the light, so the move doesn't retint the rose (or the ivory inside its outlines) by what a
    finer estimate of the level would guess inside it."""
    gx, gy = np.meshgrid((np.arange(SIZE) + 0.5) / SIZE - 0.5, (np.arange(SIZE) + 0.5) / SIZE - 0.5)
    X = np.stack([np.ones_like(gx), gx, gy, gx * gx, gx * gy, gy * gy], -1)
    coef = np.linalg.lstsq(X[known].astype(np.float64), img[known].astype(np.float64), rcond=None)[0]
    return X @ coef


def smooth_ivory(img, iv, sigma):
    """A blur of the ivory alone (the brass left out); deep in the brass it falls back to a
    plain blur, so it stays finite everywhere."""
    m = iv.astype(np.float64)
    num = gblur((img * m[..., None]).astype(np.float32), sigma).astype(np.float64)
    den = gblur(m.astype(np.float32), sigma).astype(np.float64)[..., None]
    plain = gblur(img.astype(np.float32), sigma, edge=True).astype(np.float64)
    return (num + 0.02 * plain) / (den + 0.02)


def bands(img, lev, iv):
    """img - lev as grain (finer than SPLITS[0]), mottling, and broad mottling, measured on the
    ivory alone. They add back to img - lev exactly, wherever they are taken."""
    img = img.astype(np.float64)
    s1 = smooth_ivory(img, iv, SPLITS[0]); s2 = smooth_ivory(img, iv, SPLITS[1])
    return [img - s1, s1 - s2, s2 - lev]


def corr_at(band, known, dx, dy):
    """The band's correlation with itself moved by (dx, dy), over clean ivory."""
    b = band - band[known].mean(0)
    s = shift(b, dx, dy); k2 = known & shift(known, dx, dy)
    return float((b[k2] * s[k2]).sum() / np.sqrt((b[k2] ** 2).sum() * (s[k2] ** 2).sum()))


def acf(band, known, axis, n=16):
    return np.array([1.0] + [corr_at(band, known, d if axis == 1 else 0, d if axis == 0 else 0) for d in range(1, n + 1)])


def blend(levp, A, B_, alpha, rho, gvar, ivory):
    """Level levp, plus A's and B's bands blended by alpha so their strength holds: rho is each
    band's correlation between A and B (a scalar or per pixel). The finest band is kept a little
    under its strength where two unrelated grains really mix on the ivory (ivory: both are), by
    what rounding the result back to whole levels will add (1/12 of a level squared); gvar is
    that band's variance per channel. Where alpha is 0 or 1, or A and B are the same, this
    gives A or B exactly."""
    out = levp.copy()
    al = alpha[..., None].astype(np.float64)
    for i, (a, b, r) in enumerate(zip(A, B_, rho)):
        r = np.asarray(r, np.float64)
        if r.ndim == 2: r = r[..., None]
        norm = np.sqrt(np.maximum(al ** 2 + (1 - al) ** 2 + 2 * al * (1 - al) * r, 1e-6))
        if i == 0:
            mix = np.clip(8 * al * (1 - al), 0, 1) * np.clip(1 - r, 0, 1) * ivory[..., None]
            norm = norm / np.sqrt(np.maximum(gvar - mix / 12, 0.25 * gvar) / gvar)
        out = out + (al * b + (1 - al) * a) / norm
    return out


def main(piece, normal, out, nout):
    P = load(piece); N = np.asarray(Image.open(normal).convert('RGB')).astype(np.float64)
    rgb = P[..., :3].astype(np.float64)
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    en = enamel_of(P, '#ECE3CE')
    metal = metal_of(rgb, en)
    iv0 = ~dilate(metal, EDGE)
    # clean ivory, both where it is and where it goes, for the light and the texture's statistics:
    # well clear of the brass and of the bezel's shadow
    known = ~dilate(metal, 16) & (np.hypot(gx - DIAL[0], gy - DIAL[1]) < 200) & (P[..., 3] > 250)
    known = known & shift(known, *T)
    img = {'c': rgb, 'n': N}
    lev = {c: level(img[c], known) for c in 'cn'}

    # 1. move the disc: the rose with the ivory round it, whole pixels
    r1 = np.hypot(gx - H1[0], gy - H1[1])
    aU = np.clip((SEAM[1] - r1) / (SEAM[1] - SEAM[0]), 0, 1); aU = aU * aU * (3 - 2 * aU)
    out1 = {}; rho_T = {}; gvar = {}
    for c in 'cn':
        A = bands(img[c], lev[c], iv0); Bm = bands(shift(img[c], *T), shift(lev[c], *T), shift(iv0, *T))
        rho_T[c] = [corr_at(A[i], known, *T) for i in range(3)]
        gvar[c] = A[0][known].var(0)
        out1[c] = blend(lev[c], A, Bm, aU, rho_T[c], gvar[c], (iv0 & shift(iv0, *T)).astype(np.float64))

    # 2. shorten south and west along their own length
    notes = []
    for arm, axis in (('S', 0), ('W', 1)):
        m1 = metal_of(out1['c'], en)
        k = (SRC[arm] - ARM) / (ARM - U0 - B / 2)
        idx = np.arange(SIZE) + 0.5
        if arm == 'S':
            u = idx - H1[1]; src = np.where(u > U0, H1[1] + G(u, k) - 0.5, idx - 0.5)
            uu = gy - H1[1]; vv = gx - H1[0]
        else:
            u = H1[0] - idx; src = np.where(u > U0, H1[0] - G(u, k) - 0.5, idx - 0.5)
            uu = H1[0] - gx; vv = gy - H1[1]
        lag = np.abs(src - (idx - 0.5))                 # how far each line's source is
        band = m1 & (uu > U0 - 10) & (uu < SRC[arm] + 6) & (np.abs(vv) < 33)   # the arm only (the intercardinals start at |v| 35), out to its old tip
        aA = np.clip(gblur(dilate(band, 6).astype(np.float32), 1.5), 0, 1)
        S_img = {c: remap_1d(out1[c], src, axis) for c in 'cn'}
        ivA = ~dilate(m1, EDGE); ivB = ~dilate(metal_of(S_img['c'], en), EDGE)
        for c in 'cn':
            S_lev = remap_1d(lev[c], src, axis)
            A = bands(out1[c], lev[c], ivA); Bm = bands(S_img[c], S_lev, ivB)
            # each band's correlation at the lag the squeeze brings, line by line
            rho = []
            for i in range(3):
                ac = acf(A[i], known, axis)
                rl = np.interp(lag, np.arange(len(ac)), ac)
                rho.append(rl[:, None] * np.ones((1, SIZE)) if axis == 0 else np.ones((SIZE, 1)) * rl[None, :])
            out1[c] = blend(lev[c], A, Bm, aA, rho, gvar[c], (ivA & ivB).astype(np.float64))
        notes.append(f'{arm} squeezed by {1 / (1 + k):.3f} beyond r {U0 + B:.0f} ({SRC[arm]:.1f} -> {ARM:.1f})')

    res = np.asarray(Image.open(piece).convert('RGBA')).copy()          # alpha exactly as it was
    res[..., :3] = out1['c'].clip(0, 255).round().astype(np.uint8)
    Image.fromarray(res, 'RGBA').save(out)
    Image.fromarray(out1['n'].clip(0, 255).round().astype(np.uint8), 'RGB').save(nout)
    print(f'{os.path.basename(out)}: rose moved ({T[0]:+d}, {T[1]:+d}) px, hub ({C0[0]:.1f}, {C0[1]:.1f}) -> '
          f'({H1[0]:.1f}, {H1[1]:.1f}) on the dial at ({DIAL[0]:.1f}, {DIAL[1]:.1f}); seam r {SEAM[0]:.0f}-{SEAM[1]:.0f} '
          f'(correlation across it: grain {rho_T["c"][0]:.2f}, mottling {rho_T["c"][1]:.2f}, broad {rho_T["c"][2]:.2f}); '
          + '; '.join(notes))


if __name__ == '__main__':
    if len(sys.argv) != 5: sys.exit(__doc__)
    main(*sys.argv[1:5])
