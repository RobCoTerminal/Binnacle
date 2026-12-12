"""Finish one generated pin, and its normal map with it, so the two stay pixel for pixel.

  python3 -I finish.py RAW FORM ENAMEL_HEX FINISH OUT [options]

FORM is roundel|shield|lozenge|star; FINISH is gilt|oxidised. Writes OUT (1024 px RGBA).

Geometry (applied to the piece and, with --normal, to its normal map):
  1. crop to the piece and scale it into its form's box, which fills 86% of the frame as in
     the working drawings; the box's proportions come from the form's own mask, so a piece the
     model drew a little narrow is brought back to the drawing's proportions;
  2. a roundel is trued up: its outline's radius is measured all the way round and the piece
     is scaled radially, angle by angle, onto a true circle;
  3. the outline is trimmed with the form's mask (--trim off keeps the piece's own outline,
     for the stars, whose rays follow the approved star rather than the drawing).
Colour (the piece only):
  4. the piece's pixels are clustered in Lab and the enamel, the gilt and any darkened brass
     are graded toward their targets, keeping each one's spread of light and dark;
  5. --sheen F (roundels) evens out the turned rim's brightness round the circle by F, 0 to 1,
     so the light the app adds can move over it without a sheen painted in the same place.

Options: --normal IN --normal-out OUT, --brass HEX (#9F8259), --brass-weight W (1.0),
--brass-light W (1.0: how far the gilt's lightness moves too), --enamel-weight W (0.85),
--oxide HEX (#4E3B28), --oxide-weight W (0.75), --oxide-dark F (0.78), --oxide-quiet F (0.7),
--trim on|off, --sheen F (0).
"""
import os, sys, numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
MASKS = os.path.join(HERE, '..', 'masks', 'mask-{}.png')
SIZE = 1024
FILL = 0.86
FLAT = np.array([128, 128, 255], np.float32)


def hex_rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def srgb_to_lin(c):
    c = c / 255.0; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(c):
    c = np.clip(c, 0, 1); return 255.0 * np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def to_lab(rgb):
    lin = srgb_to_lin(rgb)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], np.float32)
    xyz = lin @ M.T / np.array([0.95047, 1.0, 1.08883], np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def from_lab(lab):
    fy = (lab[..., 0] + 16) / 116; fx = fy + lab[..., 1] / 500; fz = fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], -1)
    xyz = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * np.array([0.95047, 1.0, 1.08883], np.float32)
    Mi = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]], np.float32)
    return lin_to_srgb(xyz @ Mi.T)


def kmeans(x, k, init, iters=20):
    c = init.copy()
    for _ in range(iters):
        d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(-1); lab = d.argmin(1)
        for j in range(k):
            if (lab == j).any(): c[j] = x[lab == j].mean(0)
    return c, lab


def sample(src, xs, ys):
    """Bilinear sample of an H x W x C float array at float coordinates; outside reads as zero."""
    h, w = src.shape[:2]
    x0 = np.floor(xs).astype(int); y0 = np.floor(ys).astype(int); fx = xs - x0; fy = ys - y0
    out = 0
    for dy, wy in ((0, 1 - fy), (1, fy)):
        for dx, wx in ((0, 1 - fx), (1, fx)):
            xi, yi = x0 + dx, y0 + dy
            ok = (xi >= 0) & (xi < w) & (yi >= 0) & (yi < h)
            v = src[np.clip(yi, 0, h - 1), np.clip(xi, 0, w - 1)] * ok[..., None]
            out = out + v * (wx * wy)[..., None]
    return out


def form_span(form):
    m = Image.open(MASKS.format(form)).convert('L'); b = m.getbbox(); s = m.size[0]
    return (b[2] - b[0]) / s, (b[3] - b[1]) / s


def outline_radius(alpha, c, n=720):
    """The outline's radius at n angles round centre c (angle 0 at the top, clockwise)."""
    th = np.arange(n) * 2 * np.pi / n
    rr = np.arange(0, SIZE / 2, 0.5)
    xs = c[0] + np.sin(th)[:, None] * rr[None]; ys = c[1] - np.cos(th)[:, None] * rr[None]
    a = sample(alpha[..., None], xs, ys)[..., 0]
    inside = a > 0.5
    last = np.where(inside.any(1), inside.shape[1] - 1 - np.argmax(inside[:, ::-1], 1), 0)
    return th, rr[last]


def smooth_circular(v, sigma):
    n = len(v); k = np.arange(-3 * int(sigma) - 1, 3 * int(sigma) + 2)
    g = np.exp(-0.5 * (k / sigma) ** 2); g /= g.sum()
    return np.array([np.dot(g, v[(i + k) % n]) for i in range(n)])


def frame(raw, normal, form):
    """Crop, rescale into the form's box, centre. Returns premultiplied RGBA and the normal map."""
    A = np.asarray(raw).astype(np.float32) / 255
    alpha = A[..., 3]
    ys, xs = np.where(alpha > 0.5); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    spx, spy = form_span(form)
    bw, bh = SIZE * FILL * spx, SIZE * FILL * spy
    # output pixel -> source pixel: scale each axis separately onto the form's box
    ox, oy = (SIZE - bw) / 2, (SIZE - bh) / 2
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    sx = x0 + (gx - ox) * (x1 - x0) / bw - 0.5; sy = y0 + (gy - oy) * (y1 - y0) / bh - 0.5
    # pre-blur by the downscale so the resample doesn't alias
    k = float((x1 - x0) / bw)
    pm = np.dstack([A[..., :3] * alpha[..., None], alpha])
    if k > 1.2:
        img = Image.fromarray((pm * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.42 * k))
        pm = np.asarray(img).astype(np.float32) / 255
    out = sample(pm, sx, sy)
    nout = None
    if normal is not None:
        N = np.asarray(normal.convert('RGB').resize(raw.size, Image.LANCZOS)).astype(np.float32)
        if k > 1.2:
            N = np.asarray(Image.fromarray(N.astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.42 * k))).astype(np.float32)
        nout = sample(N - FLAT, sx, sy) + FLAT
    return out, nout, (x1 - x0) / (y1 - y0), (bw / bh)


def true_up(pm, nm):
    """Scale a roundel radially, angle by angle, so its outline is a true circle."""
    c = (SIZE / 2, SIZE / 2); R = SIZE * FILL / 2
    th, r = outline_radius(pm[..., 3], c)
    r = smooth_circular(r, 4.0)  # 2 degrees: the outline's shape, not its pixels
    before = (r.max() - r.min()) / R
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    dx, dy = gx - c[0], gy - c[1]
    ang = np.mod(np.arctan2(dx, -dy), 2 * np.pi); rho = np.hypot(dx, dy)
    idx = ang / (2 * np.pi) * len(r); i0 = np.floor(idx).astype(int) % len(r); f = idx - np.floor(idx)
    rt = r[i0] * (1 - f) + r[(i0 + 1) % len(r)] * f
    s = rt / R
    sx = c[0] + dx * s - 0.5; sy = c[1] + dy * s - 0.5
    pm2 = sample(pm, sx, sy)
    nm2 = None if nm is None else sample(nm - FLAT, sx, sy) + FLAT
    return pm2, nm2, before


def form_mask(form, trim, alpha):
    if trim == 'off':
        near = np.asarray(Image.fromarray(((alpha > 0.5) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
        return np.where(near, 1.0, 0.0) * (alpha > 0.04)
    spx, spy = form_span(form)
    bw, bh = round(SIZE * FILL * spx), round(SIZE * FILL * spy)
    m = Image.open(MASKS.format(form)).convert('L'); m = m.crop(m.getbbox()).resize((bw, bh), Image.LANCZOS)
    m = m.filter(ImageFilter.MinFilter(3))  # a hair inside, so no fringe survives
    full = Image.new('L', (SIZE, SIZE), 0); full.paste(m, ((SIZE - bw) // 2, (SIZE - bh) // 2))
    return np.asarray(full).astype(np.float32) / 255


def flatten_sheen(lab, alpha, enamel_cls, strength):
    """Even out the turned rim's brightness round the circle (roundels)."""
    c = SIZE / 2; R = SIZE * FILL / 2
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    dx, dy = gx - c, gy - c; rho = np.hypot(dx, dy); ang = np.mod(np.arctan2(dx, -dy), 2 * np.pi)
    # the rim band: from where the enamel stops to just inside the edge
    radii = np.arange(int(0.6 * R), int(R))
    ri = rho.astype(int); ok = alpha > 0.9
    cnt = np.bincount(ri[ok], minlength=SIZE); en = np.bincount(ri[ok], weights=enamel_cls[ok].astype(float), minlength=SIZE)
    enamel_frac = en[radii] / np.maximum(cnt[radii], 1)
    lip = radii[np.where(enamel_frac > 0.5)[0].max()] if (enamel_frac > 0.5).any() else int(0.83 * R)
    lo, hi = lip + 6, R - 4
    band = (rho >= lo) & (rho <= hi) & (alpha > 0.9)
    n = 360; bins = (ang / (2 * np.pi) * n).astype(int) % n
    L = lab[..., 0]
    c_ = np.bincount(bins[band], minlength=n); s_ = np.bincount(bins[band], weights=L[band], minlength=n)
    prof = np.where(c_ > 0, s_ / np.maximum(c_, 1), np.nan)
    prof = np.where(np.isnan(prof), np.nanmean(prof), prof)
    prof = smooth_circular(prof, 6.0)
    target = prof.mean()
    # weight: full inside the band, easing to nothing over a few pixels at its edges
    w = np.clip(np.minimum(rho - (lip + 2), (R - 1) - rho) / 6, 0, 1) * (alpha > 0.5)
    i0 = bins; delta = (target - prof[i0]) * strength * w
    lab = lab.copy(); lab[..., 0] += delta
    return lab, (prof.max() - prof.min()) / max(target, 1e-6), lip


def main():
    a = sys.argv[1:]
    raw_p, form, enamel_hex, finish, out = a[:5]
    opts = dict(zip(a[5::2], a[6::2]))
    raw = Image.open(raw_p).convert('RGBA')
    normal = Image.open(opts['--normal']) if '--normal' in opts else None
    pm, nm, asp_in, asp_out = frame(raw, normal, form)
    note = [f'aspect {asp_in:.3f} -> {asp_out:.3f}']
    if form == 'roundel':
        pm, nm, before = true_up(pm, nm)
        note.append(f'out of round {100 * before:.1f}% -> 0')
    alpha = pm[..., 3]
    rgb = np.where(alpha[..., None] > 1e-4, pm[..., :3] / np.maximum(alpha[..., None], 1e-4), 0) * 255
    alpha2 = np.minimum(alpha, form_mask(form, opts.get('--trim', 'on'), alpha))
    # colour
    inside = alpha2 > 0.9
    lab = to_lab(rgb); px = lab[inside]
    en_t = to_lab(hex_rgb(enamel_hex)[None])[0]; br_t = to_lab(hex_rgb(opts.get('--brass', '#9F8259'))[None])[0]
    groups = [(en_t, float(opts.get('--enamel-weight', 0.85)), 'enamel'), (br_t, float(opts.get('--brass-weight', 1.0)), 'gilt')]
    if finish == 'oxidised':
        groups.append((to_lab(hex_rgb(opts.get('--oxide', '#4E3B28'))[None])[0], float(opts.get('--oxide-weight', 0.75)), 'oxide'))
    inits = [en_t, br_t] + ([to_lab(hex_rgb('#3B2A17')[None])[0]] if finish == 'oxidised' else [])
    sample_px = px[:: max(1, len(px) // 60000)]
    cent, _ = kmeans(sample_px, len(inits), np.array(inits, np.float32))
    d = ((lab[..., None, :] - cent[None, None]) ** 2).sum(-1); cls = d.argmin(-1)
    w = np.exp(-(d - d.min(-1, keepdims=True)) / 60.0); w /= w.sum(-1, keepdims=True)
    shift = np.zeros_like(lab); report = {}
    for j, (target, weight, name) in enumerate(groups):
        sel = inside & (cls == j)
        mean = lab[sel].mean(0); delta = (target - mean) * weight
        if name == 'gilt':
            delta[0] *= float(opts.get('--brass-light', 1.0))
        shift += w[..., j:j + 1] * delta
        report[name] = (mean, delta, sel.mean() / inside.mean())
    lab2 = lab + shift
    if finish == 'oxidised':
        wo = w[..., 2:3] * inside[..., None]
        dark = float(opts.get('--oxide-dark', 0.78)); quiet = float(opts.get('--oxide-quiet', 0.7))
        lab2 = np.concatenate([lab2[..., :1] * (1 - wo * (1 - dark)), lab2[..., 1:] * (1 - wo * (1 - quiet))], -1)
    sheen = float(opts.get('--sheen', 0))
    if sheen > 0 and form == 'roundel':
        lab2, swing, lip = flatten_sheen(lab2, alpha2, (cls == 0), sheen)
        note.append(f'rim sheen swing {100 * swing:.0f}% evened by {sheen:.2f} (lip at r={lip})')
    res = np.dstack([from_lab(lab2), alpha2 * 255]).clip(0, 255).round().astype(np.uint8)
    Image.fromarray(res).save(out)
    if nm is not None:
        n = nm * alpha2[..., None] + FLAT * (1 - alpha2[..., None])
        Image.fromarray(n.clip(0, 255).round().astype(np.uint8)).save(opts['--normal-out'])
    hx = lambda l: '#%02X%02X%02X' % tuple(int(v) for v in from_lab(np.array(l, np.float32)[None])[0])
    print(f"{os.path.basename(out)}: " + '; '.join(note) + '; ' + '; '.join(
        f"{n} {100 * frac:.0f}% {hx(mean)} -> {hx(mean + delta)}" for n, (mean, delta, frac) in report.items()))


if __name__ == '__main__':
    main()
