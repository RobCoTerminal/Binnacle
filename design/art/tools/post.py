"""Retouches after finish.py, on a finished piece and its normal map together.

  Each command that works on enamel takes --enamel HEX, the palette's colour for the field.

  python3 -I post.py reseat PIECE NORMAL DRAWING OUT NORMAL_OUT [--size F] [--parts N]
      Lift the emblem off the enamel, fill the enamel behind it, and set it back at the
      working drawing's size (F times it, 1.05 by default) and centre. With --parts N the N
      largest pieces of the emblem are matched to the drawing's one by one (the bell and its
      moon); otherwise the emblem moves as one.
  python3 -I post.py share PIECE NORMAL DONOR DONOR_NORMAL DRAWING OUT NORMAL_OUT [--size F]
      Replace PIECE's emblem with DONOR's, set at the drawing's size and centre (one anchor
      for both insignia).
  python3 -I post.py unring PIECE NORMAL OUT NORMAL_OUT
      Take out a thin gilt ring that sits inside the enamel (the drawings' cloison line, which
      no other piece in the set has), with its light and shadow, filled with the piece's own
      enamel from either side.
  python3 -I post.py retile PIECE NORMAL OUT NORMAL_OUT
      Re-cut an engraved degree ring so its 72 marks sit exactly 5 degrees apart (long every 30,
      middle every 10, as on the compass card), moving the piece's own marks rather than
      redrawing them.
  python3 -I post.py heal PIECE NORMAL OUT NORMAL_OUT [--outside R] [X,Y,R ...]
      Heal small round pits (the seal's bubbles) outside radius R (318 by default), found by
      themselves, and any circles given, from the surface round them.

  python3 -I post.py despeck IMAGE OUT [--least S]
      Heal the specks on a flat sheet (the paper's foxing), keeping its mottling and laid lines.
  python3 -I post.py opaque IMAGE OUT
      The last step for every finished piece: make its face fully opaque (the generator's alpha
      stops at 252-254) and clear the faint haze and stray dots round it. Changes alpha only, and
      blacks out the colour of fully clear pixels.

reseat, share, unring, retile and heal work on round pieces (roundels, the stars' medallions,
the insignia, the seal). The one-off retouches of single pieces are in tools/fixes/.
"""
import os, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from finish import to_lab, sample, smooth_circular, FLAT, SIZE  # noqa: E402


def gblur(a, sigma, edge=False):
    """Gaussian blur of a float array (2-D, or 3-D channel by channel), by FFT."""
    if a.ndim == 3:
        return np.dstack([gblur(a[..., i], sigma, edge) for i in range(a.shape[2])])
    pad = int(3 * sigma) + 2
    b = np.pad(a, pad, mode='edge' if edge else 'constant')
    fy = np.fft.fftfreq(b.shape[0])[:, None]; fx = np.fft.rfftfreq(b.shape[1])[None, :]
    g = np.exp(-2 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    out = np.fft.irfft2(np.fft.rfft2(b) * g, s=b.shape)
    return out[pad:-pad, pad:-pad].astype(np.float32)


def load(p):
    return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)


def polar():
    c = SIZE / 2
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    dx, dy = gx - c, gy - c
    return np.hypot(dx, dy), np.mod(np.arctan2(dx, -dy), 2 * np.pi)


def enamel_of(P, hint, lab_hint=None):
    """The enamel's colour as it stands in the piece: the pixels near the palette's colour."""
    rho, _ = polar(); lab = to_lab(P[..., :3])
    from finish import hex_rgb
    h = to_lab(hex_rgb(hint)[None])[0] if lab_hint is None else lab_hint
    near = (np.linalg.norm(lab - h, axis=-1) < 14) & (P[..., 3] > 250) & (rho < 430)
    return lab[near].mean(0)


def field_radius(P, en):
    """Where the enamel stops: the largest radius at which most of the ring is still enamel."""
    rho, _ = polar(); lab = to_lab(P[..., :3])
    is_en = (np.linalg.norm(lab - en, axis=-1) < 10) & (P[..., 3] > 250)
    ri = rho.astype(int)
    cnt = np.bincount(ri.ravel(), minlength=SIZE); e = np.bincount(ri.ravel(), weights=is_en.ravel().astype(float), minlength=SIZE)
    frac = e / np.maximum(cnt, 1)
    rs = np.arange(150, 440)
    good = rs[frac[rs] > 0.5]
    return int(good.max()) if len(good) else 320, is_en


def emblem_mask(P, en, rf, grow=7):
    rho, _ = polar(); lab = to_lab(P[..., :3])
    m = (np.linalg.norm(lab - en, axis=-1) > 9) & (rho < rf - 3)
    img = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    core = np.asarray(img) > 0
    grown = np.asarray(img.filter(ImageFilter.MaxFilter(2 * grow + 1)).filter(ImageFilter.GaussianBlur(2.5))).astype(np.float32) / 255
    return core, np.minimum(grown, (rho < rf - 2).astype(np.float32))


def components(core, n, least=400):
    """The n largest connected pieces of a mask, as separate masks, biggest first.
    Labelled at a quarter of the size (fast, and it ignores the enamel's specks), then
    each piece is taken back to full size from the mask itself."""
    small = Image.fromarray((core * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).resize((SIZE // 4, SIZE // 4), Image.BOX)
    arr = (np.asarray(small) > 64).astype(np.uint8) * 255
    found = []
    while True:
        ys, xs = np.where(arr == 255)
        if len(ys) == 0: break
        w = Image.fromarray(arr).copy()  # a copy: PIL will not flood-fill an array it only borrows
        ImageDraw.floodfill(w, (int(xs[0]), int(ys[0])), 128)
        comp = np.asarray(w) == 128
        arr[comp] = 0
        if comp.sum() * 16 >= least: found.append(comp)
    found.sort(key=lambda c: -c.sum())
    out = []
    for comp in found[:n]:
        big = np.asarray(Image.fromarray((comp * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.NEAREST)
                         .filter(ImageFilter.MaxFilter(9))) > 0
        out.append(core & big)
    return out


def fill_enamel(P, N, hole, rf, seed=7):
    """Fill the enamel behind a lifted emblem from the enamel around it, grain and all."""
    rho, _ = polar()
    field = rho < rf - 1
    known = field & (hole < 0.02) & (P[..., 3] > 250)
    rgb = P[..., :3]; out = rgb.copy()
    est = np.zeros_like(rgb); have = np.zeros(rgb.shape[:2], bool)
    for sigma in (12, 30, 70, 160):
        kw = gblur(known.astype(np.float32), sigma)
        num = gblur(np.where(known[..., None], rgb, 0).astype(np.float32), sigma)
        ok = (kw > 0.05) & ~have
        est[ok] = (num / np.maximum(kw, 1e-6)[..., None])[ok]; have |= ok
    # grain: the enamel's own fine texture, measured on plain enamel only (well clear of metal and
    # edges, which would swamp it) and robustly; enamel grain is light and dark, not coloured, so
    # one noise field drives all three channels
    fine = rgb - gblur(rgb, 2, edge=True)
    en = enamel_of(P, None, lab_hint=to_lab(np.median(rgb[known & (rho < rf - 12)], 0)[None])[0])
    pure = known & (rho < rf - 12) & (np.linalg.norm(to_lab(rgb) - en, axis=-1) < 5)
    pure = np.asarray(Image.fromarray((pure * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(7))) > 0
    f = fine[pure]
    sd = 1.4826 * np.median(np.abs(f - np.median(f, 0)), 0)
    rng = np.random.default_rng(seed)
    noise = gblur(rng.normal(0, 1, rgb.shape[:2]).astype(np.float32), 0.8, edge=True)
    noise = (noise / max(float(noise.std()), 1e-6))[..., None] * sd[None, None]
    filled = est + noise
    a = (hole * field)[..., None]
    out = rgb * (1 - a) + filled * a
    Pn = P.copy(); Pn[..., :3] = out
    Nn = None
    if N is not None:
        Nn = N * (1 - a) + FLAT * a
    return Pn, Nn


def drawing_emblem(D, limit=318):
    """The working drawing's emblem: gilt-line or darkened pixels inside its cloison line."""
    rho, _ = polar(); rgb = D[..., :3]
    gilt_line = np.linalg.norm(rgb - np.array([201, 165, 107]), axis=-1) < 30
    dark = np.linalg.norm(rgb - np.array([59, 42, 23]), axis=-1) < 30
    return (gilt_line | dark) & (rho < limit) & (D[..., 3] > 250)


def bbox(m):
    ys, xs = np.where(m); return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def place(P, N, alpha, src_c, dst_c, s):
    """The emblem layer (P, N, alpha) scaled by s about src_c and moved to dst_c."""
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    sx = src_c[0] + (gx - dst_c[0]) / s - 0.5; sy = src_c[1] + (gy - dst_c[1]) / s - 0.5
    pm = np.dstack([P[..., :3] * alpha[..., None], alpha])
    if s < 0.9:  # pre-blur so the shrink doesn't alias
        pm = gblur(pm, 0.4 / s, edge=True)
    out = sample(pm, sx, sy)
    a = out[..., 3]; rgb = out[..., :3] / np.maximum(a, 1e-4)[..., None]
    n = None if N is None else sample((N - FLAT) * alpha[..., None], sx, sy) / np.maximum(a, 1e-4)[..., None] + FLAT
    return rgb, n, a


def composite(P, N, layers):
    out = P.copy(); n = None if N is None else N.copy()
    for rgb, nl, a in layers:
        out[..., :3] = out[..., :3] * (1 - a[..., None]) + rgb * a[..., None]
        if n is not None and nl is not None:
            n = n * (1 - a[..., None]) + nl * a[..., None]
    return out, n


def save(P, N, out, nout):
    Image.fromarray(P.clip(0, 255).round().astype(np.uint8)).save(out)
    if N is not None:
        Image.fromarray(N[..., :3].clip(0, 255).round().astype(np.uint8)).save(nout)


def cmd_reseat(piece, normal, drawing, out, nout, hint, size=1.05, parts=1):
    P = load(piece); N = load(normal)[..., :3]; D = load(drawing)
    en = enamel_of(P, hint); rf, _ = field_radius(P, en)
    core, grown = emblem_mask(P, en, rf)
    dm = drawing_emblem(D, min(rf - 6, 318))
    centre = lambda m: ((bbox(m)[0] + bbox(m)[2]) / 2, (bbox(m)[1] + bbox(m)[3]) / 2)
    if parts > 1:
        pcs = components(core, parts)
        # the drawing cuts its shapes into more pieces than the casting has: give each of the
        # drawing's pieces to the casting's part nearest it, and match the parts to those unions
        owned = [np.zeros_like(dm) for _ in pcs]
        for dc in components(dm, 24, least=40):
            j = int(np.argmin([np.hypot(*np.subtract(centre(dc), centre(pc))) for pc in pcs]))
            owned[j] |= dc
        dcs = owned
    else:
        pcs, dcs = [core], [dm]
    bg, bgn = fill_enamel(P, N, grown, rf)
    layers, notes = [], []
    for pc, best in zip(pcs, dcs):
        px0, py0, px1, py1 = bbox(pc); pcen = centre(pc)
        dx0, dy0, dx1, dy1 = bbox(best); dcen = centre(best)
        s = size * max((dx1 - dx0) / (px1 - px0), (dy1 - dy0) / (py1 - py0))
        g = np.asarray(Image.fromarray((pc * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(15))
                       .filter(ImageFilter.GaussianBlur(2.5))).astype(np.float32) / 255 * grown
        layers.append(place(P, N, g, pcen, dcen, s))
        notes.append(f'part {px1 - px0}x{py1 - py0} at ({pcen[0]:.0f},{pcen[1]:.0f}) -> x{s:.2f} at ({dcen[0]:.0f},{dcen[1]:.0f})')
    R, Rn = composite(bg, bgn, layers)
    save(R, Rn, out, nout)
    print(f'{os.path.basename(out)}: field r={rf}; ' + '; '.join(notes))


def cmd_share(piece, normal, donor, donor_n, drawing, out, nout, hint, size=1.05):
    P = load(piece); N = load(normal)[..., :3]; Dn = load(donor); DnN = load(donor_n)[..., :3]; D = load(drawing)
    en = enamel_of(P, hint); rf, _ = field_radius(P, en)
    core, grown = emblem_mask(P, en, rf)
    bg, bgn = fill_enamel(P, N, grown, rf)
    den = enamel_of(Dn, hint); drf, _ = field_radius(Dn, den)
    dcore, dgrown = emblem_mask(Dn, den, drf)
    dm = drawing_emblem(D, min(rf - 6, 318))
    px0, py0, px1, py1 = bbox(dcore); pcen = ((px0 + px1) / 2, (py0 + py1) / 2)
    dx0, dy0, dx1, dy1 = bbox(dm); dcen = ((dx0 + dx1) / 2, (dy0 + dy1) / 2)
    s = size * max((dx1 - dx0) / (px1 - px0), (dy1 - dy0) / (py1 - py0))
    layer = place(Dn, DnN, dgrown, pcen, dcen, s)
    R, Rn = composite(bg, bgn, [layer])
    save(R, Rn, out, nout)
    print(f'{os.path.basename(out)}: donor emblem {px1 - px0}x{py1 - py0} -> x{s:.2f} at ({dcen[0]:.0f},{dcen[1]:.0f})')


def cmd_unring(piece, normal, out, nout, hint):
    """Take out a thin gilt ring inside the enamel, with its light and shadow on the enamel round
    it: measured at every angle, then filled with the piece's own enamel from just inside the
    ring (its inner half) and just outside it (its outer half), moved across."""
    P = load(piece); N = load(normal)[..., :3]
    en = enamel_of(P, hint); rho_im, ang_im = polar()
    rf, _ = field_radius(P, en)
    na = 1440; th = np.arange(na) * 2 * np.pi / na; rr = np.arange(200, rf - 2, 0.5)
    X = SIZE / 2 + np.sin(th)[None] * rr[:, None] - 0.5; Y = SIZE / 2 - np.cos(th)[None] * rr[:, None] - 0.5
    dE = np.linalg.norm(to_lab(sample(P[..., :3], X, Y)) - en, axis=-1)
    # the ring: radii where most of the circle is far from the enamel, with enamel both sides
    med = np.median(dE, 1)
    core = np.where(med > 10)[0]
    runs = np.split(core, np.where(np.diff(core) > 1)[0] + 1)
    runs = [r for r in runs if len(r) and 6 < len(r) * 0.5 < 40 and r.min() > 8 and r.max() < len(rr) - 8]
    if not runs:
        print('no inner ring found'); save(P, N, out, nout); return
    run = max(runs, key=lambda r: med[r].mean())
    # at each angle: out from the ring's middle until the enamel is itself again (within 2 of its
    # colour), which takes in the ring's soft light and shadow too
    mid = int(run.mean()); lo = np.empty(na); hi = np.empty(na)
    sm = gblur(dE, 1.0, edge=True)
    for j in range(na):
        i = mid
        while i > 0 and sm[i - 1, j] > 2.0: i -= 1
        lo[j] = rr[i]
        i = mid
        while i < len(rr) - 1 and sm[i + 1, j] > 2.0: i += 1
        hi[j] = rr[i]
    steady = lambda a: np.convolve(np.r_[a[-6:], np.median(np.stack([np.roll(a, k) for k in range(-6, 7)]), 0), a[:6]],
                                   np.ones(13) / 13, 'same')[6:-6]
    lo, hi = steady(lo) - 3.5, steady(hi) + 3.5   # the falloff starts a little before it shows
    j = np.round(ang_im / (2 * np.pi) * na).astype(int) % na
    a0, a1 = lo[j], hi[j]
    width = a1 - a0
    hole = np.clip(np.minimum(rho_im - a0, a1 - rho_im) / 3.0 + 0.5, 0, 1)
    # where each pixel of the band takes its enamel from: inner half from inside, outer from outside
    t = np.clip((rho_im - a0) / np.maximum(width, 1), 0, 1)
    shift = width + 3
    src_in = rho_im - shift; src_out = rho_im + shift
    if np.percentile(a1 + shift, 99) > rf - 3:   # no room outside: take it all from inside
        t = np.zeros_like(t)
    blend = np.clip((t - 0.5) / 0.12 + 0.5, 0, 1)[..., None]
    band = hole > 0
    def at(src):
        return SIZE / 2 + np.sin(ang_im[band]) * src - 0.5, SIZE / 2 - np.cos(ang_im[band]) * src - 0.5
    xi, yi = at(src_in[band]); xo, yo = at(src_out[band])
    # the enamel's smooth level, bridged across the band from either side: each copied pixel
    # brings only its grain, set on the level where it lands
    known = (hole == 0) & (np.linalg.norm(to_lab(P[..., :3]) - en, axis=-1) < 6) & (rho_im < rf - 2)
    lvl = np.zeros_like(P[..., :3]); have = np.zeros(known.shape, bool)
    for sg in (10, 25, 60):
        kw = gblur(known.astype(np.float32), sg); num = gblur(np.where(known[..., None], P[..., :3], 0), sg)
        ok = (kw > 0.05) & ~have
        lvl[ok] = (num / np.maximum(kw, 1e-6)[..., None])[ok]; have |= ok
    grain = lambda x, y: cubic(P[..., :3], x, y) - cubic(lvl, x, y)
    rgb = lvl[band] + grain(xi, yi) * (1 - blend[band]) + grain(xo, yo) * blend[band]
    nrm = cubic(N, xi, yi) * (1 - blend[band]) + cubic(N, xo, yo) * blend[band]
    w = hole[band][:, None]
    Pn = P.copy(); Nn = N.copy()
    Pn[band, :3] = P[band, :3] * (1 - w) + rgb * w
    Nn[band] = N[band] * (1 - w) + nrm * w
    save(Pn, Nn, out, nout)
    print(f'{os.path.basename(out)}: took out the ring at r {rr[run.min()]:.0f}-{rr[run.max()]:.0f} with its light and '
          f'shadow (r {lo.min():.1f}-{hi.max():.1f} at the widest), filled from the enamel either side')


def cubic(src, xs, ys):
    """Bicubic (Catmull-Rom) sample of an H x W x C float array at float pixel-index coordinates,
    edges clamped. Sharper than bilinear, for moving engraving without softening it."""
    h, w = src.shape[:2]
    x0 = np.floor(xs).astype(int); y0 = np.floor(ys).astype(int); fx = xs - x0; fy = ys - y0
    def wts(t):
        return (((-0.5 * t + 1.0) * t - 0.5) * t, (1.5 * t - 2.5) * t * t + 1,
                ((-1.5 * t + 2.0) * t + 0.5) * t, (0.5 * t - 0.5) * t * t)
    wx, wy = wts(fx), wts(fy)
    out = 0
    for j in range(4):
        yi = np.clip(y0 + j - 1, 0, h - 1); row = 0
        for i in range(4):
            row = row + src[yi, np.clip(x0 + i - 1, 0, w - 1)] * wx[i][..., None]
        out = out + row * wy[j][..., None]
    return out


def turn_normals(v, deg):
    """Turn normal-map vectors (as stored, FLAT at rest) with their surface, `deg` clockwise on
    screen. The maps keep screen x as it is and screen y upward, so that is clockwise in (x, y)."""
    ex = 1 - 2 * v[..., 0] / 255; ey = 2 * v[..., 1] / 255 - 1
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
    rx, ry = ex * c + ey * s, -ex * s + ey * c
    out = v.copy(); out[..., 0] = (1 - rx) / 2 * 255; out[..., 1] = (1 + ry) / 2 * 255
    return out


def find_marks(P, r0, r1, centre=(SIZE / 2, SIZE / 2), n=4096, dr=0.5):
    """The engraved marks of a degree ring between radii r0 and r1 about `centre`: for each, its
    angle (degrees clockwise from north), its length and radial span, and its outline in the
    unwrapped ring."""
    rr = np.arange(r0, r1, dr); th = np.arange(n) * 2 * np.pi / n
    X = centre[0] + np.sin(th)[None] * rr[:, None] - 0.5; Y = centre[1] - np.cos(th)[None] * rr[:, None] - 0.5
    lum = sample(P[..., :3], X, Y).mean(-1).astype(np.float32)
    # the brass without its marks: a bright percentile along the ring over a window that is
    # mostly brass even where the widest mark (north's) sits
    win = 49; bg = np.empty_like(lum)
    for a in range(0, lum.shape[0], 40):
        chunk = lum[a:a + 40]
        stack = np.stack([np.roll(chunk, k, axis=1) for k in range(-(win // 2), win // 2 + 1)])
        bg[a:a + 40] = np.percentile(stack, 75, axis=0)
    depth = np.clip(bg - lum, 0, None)
    depth = (depth + np.roll(depth, 1, 1) + np.roll(depth, -1, 1)) / 3
    prof = depth.sum(0)
    sm = np.convolve(np.r_[prof[-8:], prof, prof[:8]], np.ones(5) / 5, 'same')[8:-8]
    thr = 0.25 * np.percentile(sm, 99)
    peaks = [i for i in range(n) if sm[i] > thr and sm[i] == max(sm[(i + k) % n] for k in range(-8, 9))]
    merged = []
    for i in peaks:  # one mark per two degrees at most
        if merged and (i - merged[-1]) * 360 / n < 2.0:
            if sm[i] > sm[merged[-1]]: merged[-1] = i
        else: merged.append(i)
    if len(merged) > 1 and (merged[0] + n - merged[-1]) * 360 / n < 2.0:
        if sm[merged[-1]] > sm[merged[0]]: merged[0] = merged[-1]
        merged.pop()
    W = 22; marks = []
    for i in merged:
        cols = [(i + k) % n for k in range(-W, W + 1)]
        loc = depth[:, cols]
        rowmax = loc.max(1)
        on = rowmax > 0.3 * rowmax.max()
        peak = int(rowmax.argmax())
        a = peak
        while a > 0 and on[a - 1]: a -= 1
        b = peak
        while b < len(on) - 1 and on[b + 1]: b += 1
        mask = np.zeros_like(loc)
        for r in range(a, b + 1):
            hit = np.where(loc[r] > 0.3 * rowmax[r])[0]
            # the run of columns through the row's deepest point, so a neighbour's edge isn't taken
            c = int(loc[r].argmax()); lo = c; hi = c
            while lo > 0 and loc[r, lo - 1] > 0.3 * rowmax[r]: lo -= 1
            while hi < 2 * W and loc[r, hi + 1] > 0.3 * rowmax[r]: hi += 1
            mask[r, lo:hi + 1] = 1
        wgt = loc * mask
        centre = (wgt.sum(0) * np.arange(-W, W + 1)).sum() / max(wgt.sum(), 1e-6)
        marks.append(dict(angle=((i + centre) * 360 / n) % 360, length=(b - a) * dr,
                          inner=r0 + a * dr, outer=r0 + b * dr, mask=mask, col=i, depth=float(sm[i])))
    return marks, (n, dr, W)


def groove_circle(P, lo, hi, n=720):
    """The ring's true centre and radius, from the engraved line the marks run up to: the darkest
    radius between lo and hi at each angle, fitted with a circle (marks crossing it left out)."""
    th = np.arange(n) * 2 * np.pi / n; rr = np.arange(lo, hi, 0.25)
    X = SIZE / 2 + np.sin(th)[None] * rr[:, None] - 0.5; Y = SIZE / 2 - np.cos(th)[None] * rr[:, None] - 0.5
    g = rr[sample(P[..., :3], X, Y).mean(-1).argmin(0)]
    A = np.c_[np.ones(n), np.sin(th), -np.cos(th)]; keep = np.ones(n, bool)
    for _ in range(5):
        sol = np.linalg.lstsq(A[keep], g[keep], rcond=None)[0]
        res = g - A @ sol; keep = np.abs(res) < 2.5 * np.median(np.abs(res[keep])) + 0.25
    return (SIZE / 2 + sol[1], SIZE / 2 + sol[2]), sol[0]


def cmd_retile(piece, normal, out, nout, hint):
    """Re-cut a degree ring so its 72 marks sit exactly 5 degrees apart (long every 30, middle
    every 10, as on the compass card), without redrawing it: every mark is lifted out and the
    brass behind it filled from half a mark away, then each place takes the nearest real mark
    of its length, turned about the centre to its exact angle. The brushing and the cut of the
    marks are the piece's own; nothing is averaged or wiped."""
    P = load(piece); N = load(normal)[..., :3]
    en = enamel_of(P, hint); rf, _ = field_radius(P, en)
    r0, r1 = rf + 2, SIZE * 0.86 / 2 + 2
    # the ring's own centre, from the line its marks run up to (the casting can sit a pixel off)
    rough, _ = find_marks(P, r0, r1)
    top = float(np.median([m['outer'] for m in rough]))
    (cx, cy), G0 = groove_circle(P, top - 4, top + 8)
    marks, (n, dr, W) = find_marks(P, r0, r1, centre=(cx, cy))
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    rho_im = np.hypot(gx - cx, gy - cy); ang_im = np.mod(np.arctan2(gx - cx, -(gy - cy)), 2 * np.pi)
    # the groove's inner edge: where its radial profile comes halfway back up to the brass
    rr = np.arange(G0 - 9, G0 + 1, 0.25); th = np.arange(720) * 2 * np.pi / 720
    prof = np.median(sample(P[..., :3], cx + np.sin(th)[None] * rr[:, None] - 0.5,
                            cy - np.cos(th)[None] * rr[:, None] - 0.5).mean(-1), axis=1)
    band = np.median(prof[rr < G0 - 5]); low = prof[rr > G0 - 2].min()
    Gin = float(rr[np.where(prof > (band + low) / 2)[0].max()])
    lens = np.array([m['length'] for m in marks])
    # the three lengths, by their natural breaks
    srt = np.sort(lens); gaps = np.diff(srt); cut = np.sort(np.argsort(gaps)[-2:])
    b1, b2 = (srt[cut[0]] + srt[cut[0] + 1]) / 2, (srt[cut[1]] + srt[cut[1] + 1]) / 2
    for m in marks:
        m['kind'] = 0 if m['length'] < b1 else (1 if m['length'] < b2 else 2)
    ring = (rho_im >= r0) & (rho_im < r1 - 1)
    yy, xx = np.where(ring); rho_r = rho_im[ring]; ang_r = np.degrees(ang_im[ring])
    pad = 16; cache = {}
    def outline(m, at, grow, feather):
        """m's outline grown by `grow` px and feathered over about `feather` px, as it would lie
        turned to angle `at`: the ring's pixels near there, their weights, and their distance
        across the mark. (The unwrapped ring has 2 rows and about 1.7 columns to the pixel.)"""
        key = (id(m), grow, feather)
        if key not in cache:
            mk = np.pad(m['mask'], pad); gr, gc = int(round(grow * 2)), int(round(grow * 1.7))
            mk = np.maximum.reduce([np.roll(np.roll(mk, a_, 0), b_, 1) for a_ in range(-gr, gr + 1) for b_ in range(-gc, gc + 1)])
            cache[key] = np.clip(2 * gblur(mk.astype(np.float32), max(feather * 0.9, 0.3)), 0, 1)
        mk = cache[key]
        dif = (ang_r - at + 180) % 360 - 180
        sel = np.abs(dif) < 3.5
        rows = (rho_r[sel] - r0) / dr + pad; cols = dif[sel] * n / 360 + W + pad
        v = sample(mk[..., None], cols, rows)[..., 0]
        return sel, v, rho_r[sel] * np.sin(np.radians(dif[sel]))
    def matched(fill, ref, v, across, rho, ok=True):
        """fill, shifted to the brass it lands on: measured round the patch's edge on each side
        (clear of the groove, and only where `ok`: where the fill's source is clear of any mark)
        and eased across it, so a gradient in the brushing carries on."""
        zone = (v > 0.03) & (v < 0.5) & (rho < Gin - 2) & ok
        offs = []
        for side in (across < 0, across >= 0):
            z = zone & side
            offs.append(np.median(ref[z] - fill[z], axis=0) if z.sum() > 6 else None)
        if offs[0] is None and offs[1] is None: return fill
        offs = [o if o is not None else (offs[1] if offs[0] is None else offs[0]) for o in offs]
        hw = max(float(np.abs(across[v > 0.03]).max()), 1.0)
        t = np.clip(0.5 + across / (2 * hw), 0, 1)[:, None]
        return fill + offs[0][None] * (1 - t) + offs[1][None] * t
    # where the marks are (tightly), so a patch is never taken from one
    E = np.zeros(SIZE * SIZE, np.float32); flat = yy * SIZE + xx
    outlines = []
    for m in marks:
        sel, v, _ = outline(m, m['angle'], 1.0, 0.4)
        idx = flat[sel]; E[idx] = np.maximum(E[idx], v)
        outlines.append(outline(m, m['angle'], 3.0, 2.5))  # what is lifted: wide, to take a groove's soft shadow too
    Egrid = E.reshape(SIZE, SIZE)
    def src_xy(ang_deg, rho, turn):
        a_ = np.radians(ang_deg - turn)
        return cx + np.sin(a_) * rho - 0.5, cy - np.cos(a_) * rho - 0.5
    outP = P.copy(); outN = N.copy()
    # lift: fill each mark's place from the brass a little round the ring, where no mark is
    for m, (sel, v, across) in zip(marks, outlines):
        best = None
        for t in (2.5, -2.5, 2.0, -2.0, 3.0, -3.0, 1.6, -1.6, 3.4, -3.4):
            sx, sy = src_xy(ang_r[sel], rho_r[sel], t)
            hit = Egrid[np.clip(np.round(sy).astype(int), 0, SIZE - 1), np.clip(np.round(sx).astype(int), 0, SIZE - 1)]
            score = float((v * hit).sum())
            if best is None or score < best[0] - 1e-6: best = (score, t)
        t = best[1]
        sx, sy = src_xy(ang_r[sel], rho_r[sel], t)
        ys, xs = yy[sel], xx[sel]; a_ = v[:, None]
        clear = Egrid[np.clip(np.round(sy).astype(int), 0, SIZE - 1), np.clip(np.round(sx).astype(int), 0, SIZE - 1)] < 0.02
        fill = matched(cubic(P[..., :3], sx, sy), P[ys, xs, :3], v, across, rho_r[sel], clear)
        outP[ys, xs, :3] = outP[ys, xs, :3] * (1 - a_) + fill * a_
        outN[ys, xs] = outN[ys, xs] * (1 - a_) + turn_normals(cubic(N, sx, sy), t) * a_
    # the groove's inner edge all round, read off the lifted ring (no marks in the way): the
    # casting's line wanders a pixel or so, and each mark should end exactly on it
    na = 720; tha = np.arange(na) * 2 * np.pi / na; rg = np.arange(G0 - 7, G0 + 3, 0.25)
    pr = sample(outP[..., :3], cx + np.sin(tha)[None] * rg[:, None] - 0.5, cy - np.cos(tha)[None] * rg[:, None] - 0.5).mean(-1)
    pr = (np.roll(pr, 1, 1) + pr + np.roll(pr, -1, 1)) / 3
    bottom = pr[rg > G0 - 3].argmin(0) + int((rg <= G0 - 3).sum())
    half = (np.median(pr[rg < G0 - 5], 0) + pr[bottom, np.arange(na)]) / 2
    gin = np.array([rg[:bottom[j]][pr[:bottom[j], j] > half[j]].max() if (pr[:bottom[j], j] > half[j]).any() else Gin
                    for j in range(na)])
    gin = np.median(np.stack([np.roll(gin, k) for k in range(-4, 5)]), 0)   # steady it over 4 degrees
    gin = np.convolve(np.r_[gin[-3:], gin, gin[:3]], np.ones(7) / 7, 'same')[3:-3]
    edge = lambda deg: gin[int(round((deg % 360) * 2)) % na]
    # re-cut: every 5-degree place takes the nearest mark of its kind whose length is typical,
    # moved out or in so its end lands on the groove there, and stopping a pixel into the groove
    # so the groove itself stays one unbroken line
    med = {k: np.median([m['length'] for m in marks if m['kind'] == k]) for k in (0, 1, 2)}
    good = [m for m in marks if abs(m['length'] - med[m['kind']]) <= max(3.0, 0.12 * med[m['kind']])]
    used = []
    for k in range(72):
        kd = 2 if k % 6 == 0 else (1 if k % 2 == 0 else 0)
        cands = [m for m in good if m['kind'] == kd] or [m for m in marks if m['kind'] == kd]
        tgt = 5.0 * k
        m = min(cands, key=lambda c: abs((tgt - c['angle'] + 180) % 360 - 180))
        turn = (tgt - m['angle'] + 180) % 360 - 180
        sel, v, across = outline(m, tgt, 1.5, 1.5)
        rho_s = rho_r[sel]
        shift = edge(tgt) - edge(m['angle'])
        v = v * np.clip(edge(tgt) + 1.0 - rho_s, 0, 1)
        sx, sy = src_xy(ang_r[sel], rho_s - shift, turn)
        ys, xs = yy[sel], xx[sel]
        stamp = matched(cubic(P[..., :3], sx, sy), outP[ys, xs, :3], v, across, rho_s)
        a_ = v[:, None]
        outP[ys, xs, :3] = outP[ys, xs, :3] * (1 - a_) + stamp * a_
        outN[ys, xs] = outN[ys, xs] * (1 - a_) + turn_normals(cubic(N, sx, sy), turn) * a_
        used.append((k, kd, round(m['angle'], 2), round(turn, 2), round(shift, 2)))
    save(outP, outN, out, nout)
    kinds = [sum(1 for m in marks if m['kind'] == k) for k in (0, 1, 2)]
    far = [u for u in used if abs(u[3]) > 2.6]
    print(f'{os.path.basename(out)}: ring centre ({cx - SIZE / 2:+.2f}, {cy - SIZE / 2:+.2f}) px off the canvas\'s, '
          f'groove r {G0:.1f} (inner edge {Gin:.1f}); {len(marks)} marks found (short/middle/long '
          f'{kinds[0]}/{kinds[1]}/{kinds[2]}, lengths about {med[0]:.0f}/{med[1]:.0f}/{med[2]:.0f} px); lifted them all '
          f'and re-cut 72 at exact angles; turned further than 2.6 degrees: '
          + (', '.join(f'{5 * u[0]}deg from {u[2]} ({u[3]:+.1f})' for u in far) or 'none'))
    print(f'  groove edge r {gin.min():.1f}-{gin.max():.1f}; marks moved out/in by up to {max(abs(u[4]) for u in used):.1f} px')
    off = [m for m in marks if m not in good]
    if off: print('  left out as untypical: ' + ', '.join(f"{m['angle']:.1f}deg len {m['length']:.1f}" for m in off))


def find_pits(P, rmin, depth=24, least=25, roundness=0.5):
    """Small round pits (bubbles in wax) outside radius rmin: compact dark spots, at least `least`
    pixels, at least `roundness` as full as their circle, `depth` darker than the surface round
    them. The surface's own creases are long and thin, and are left as they are."""
    rho, _ = polar(); L = P[..., :3].mean(-1)
    M = np.asarray(Image.fromarray(L.clip(0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(21))).astype(np.float32)
    D = M - L
    inside = np.asarray(Image.fromarray(((P[..., 3] > 250) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(15))) > 0
    work = (((D > 18) & inside & (rho > rmin)) * 255).astype(np.uint8)
    pits = []
    while True:
        ys, xs = np.where(work == 255)
        if len(ys) == 0: break
        w = Image.fromarray(work).copy()
        ImageDraw.floodfill(w, (int(xs[0]), int(ys[0])), 128)
        comp = np.asarray(w) == 128; work[comp] = 0
        yy, xx = np.where(comp); n = len(yy)
        ext = max(xx.max() - xx.min(), yy.max() - yy.min()) + 1
        if n >= least and n / (np.pi * (ext / 2) ** 2) >= roundness and D[comp].max() >= depth:
            pits.append((comp, float(xx.mean()), float(yy.mean()), int(ext)))
    return pits


def cmd_heal(piece, normal, out, nout, rmin, spots):
    """Heal pits: found by find_pits outside rmin, and any X,Y,R given. Each takes the surface's
    level from round it (a median wider than any pit) and its fine texture from the surface a
    little way round the piece, so the patch is neither a hole nor a polished dot."""
    P = load(piece); N = load(normal)[..., :3]
    pits = find_pits(P, rmin)
    gx, gy = np.meshgrid(np.arange(SIZE), np.arange(SIZE))
    for sp in spots:
        x, y, r = [float(v) for v in sp.split(',')]
        pits.append((np.hypot(gx - x, gy - y) <= r, x, y, int(2 * r)))
    allpits = np.zeros(P.shape[:2], bool)
    for comp, *_ in pits: allpits |= comp
    med = np.asarray(Image.fromarray(P[..., :3].clip(0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(31))).astype(np.float32)
    medn = np.asarray(Image.fromarray(N.clip(0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(31))).astype(np.float32)
    fine = P[..., :3] - gblur(P[..., :3], 1.5, edge=True); finen = N - gblur(N, 1.5, edge=True)
    outP, outN = P.copy(), N.copy()
    for comp, x, y, ext in pits:
        grow = max(3, ext // 3)  # a bigger pit has a wider shadowed lip
        m = np.asarray(Image.fromarray((comp * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * grow + 1))
                       .filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
        wgt = np.clip(m * 2, 0, 1)
        ys, xs = np.where(wgt > 0)
        # texture from along the rim (across the radius): of a few places either side, the
        # calmest one clear of pits, so no crease or speck comes with it
        d = np.array([x - SIZE / 2, y - SIZE / 2]); d /= max(np.linalg.norm(d), 1e-6)
        step = ext + 16; lumf = fine.mean(-1); best = None
        for sgn in (1, -1, 1.5, -1.5, 2, -2, 2.5, -2.5, 3, -3):
            ox, oy = int(round(-d[1] * step * sgn)), int(round(d[0] * step * sgn))
            ty, tx = np.clip(ys + oy, 0, SIZE - 1), np.clip(xs + ox, 0, SIZE - 1)
            if allpits[ty, tx].any(): continue
            calm = float(np.abs(lumf[ty, tx]).max())
            if best is None or calm < best[0]: best = (calm, ty, tx)
        _, sy, sx = best
        w_ = wgt[ys, xs][:, None]
        # onto the result so far: a neighbour's feathered edge must not bring back a healed pit
        outP[ys, xs, :3] = outP[ys, xs, :3] * (1 - w_) + (med[ys, xs] + fine[sy, sx]) * w_
        outN[ys, xs] = outN[ys, xs] * (1 - w_) + (medn[ys, xs] + finen[sy, sx]) * w_
    save(outP, outN, out, nout)
    print(f'{os.path.basename(out)}: healed {len(pits)} pits: ' + ', '.join(f'({x:.0f},{y:.0f})' for _, x, y, _ in pits))


def cmd_despeck(image, out, least=11.0):
    """Heal the specks on a flat sheet (the paper's foxing): compact spots darker or browner than
    the sheet round them, stronger than `least`. Broad mottling is the paper's own and stays.
    Each takes the sheet's level from a wide median and its texture from the sheet beside it,
    moved along the laid lines (sideways), so their rhythm carries through."""
    P = np.asarray(Image.open(image).convert('RGB')).astype(np.float32)
    h, w = P.shape[:2]
    def med(a, k):
        return np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(k))).astype(np.float32)
    L = P.mean(-1); warm = P[..., 0] - P[..., 2]
    S = gblur(np.maximum(med(L, 25) - L, warm - med(warm, 25)), 2.0, edge=True)
    level = np.dstack([med(P[..., c], 31) for c in range(3)])
    fine = P - gblur(P, 1.5, edge=True); lumf = fine.mean(-1)
    S2 = S.copy(); outP = P.copy(); healed = []
    while True:
        i = int(np.argmax(S2)); y, x = divmod(i, w); v = float(S2[y, x])
        if v < least: break
        y0, y1, x0, x1 = max(0, y - 30), min(h, y + 31), max(0, x - 30), min(w, x + 31)
        S2[max(0, y - 40):y + 41, max(0, x - 40):x + 41] = 0
        spot = S[y0:y1, x0:x1] > 0.4 * v
        if spot.sum() > 400: continue   # broad: mottling, not a speck
        m = np.zeros((h, w), np.uint8); m[y0:y1, x0:x1] = spot * 255
        wgt = np.asarray(Image.fromarray(m).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
        wgt = np.clip(wgt * 2, 0, 1); ys, xs = np.where(wgt > 0)
        best = None
        for dx in (30, -30, 45, -45, 60, -60, 80, -80):
            tx = np.clip(xs + dx, 0, w - 1)
            calm = float(np.abs(lumf[ys, tx]).max()) + float(S[ys, tx].max())
            if best is None or calm < best[0]: best = (calm, tx)
        tx = best[1]; w_ = wgt[ys, xs][:, None]
        outP[ys, xs] = outP[ys, xs] * (1 - w_) + (level[ys, xs] + fine[ys, tx]) * w_
        healed.append((x, y, v))
    Image.fromarray(outP.clip(0, 255).round().astype(np.uint8)).save(out)
    print(f'{os.path.basename(out)}: healed {len(healed)} specks: ' + ', '.join(f'({x},{y})' for x, y, _ in healed))


def cmd_opaque(image, out):
    """Make a finished piece's face fully opaque and clear the haze round it.
    The generator's alpha tops out at 252-254, so a face laid over anything shows it through by
    a percent. Its ramp is stretched so 252 becomes 255 (the antialiased edge keeps its shape)
    and whatever was nearly opaque becomes opaque. Faint alpha (1-3) more than 3 px outside the
    piece (the seal's black haze, stray single dots) is cleared, and the colour of every pixel left
    fully clear is set to black."""
    im = np.asarray(Image.open(image).convert('RGBA')).copy()
    a = im[..., 3].astype(np.float32)
    na = np.where(a >= 249, 255, np.minimum(255, np.round(a * 255 / 252)))
    body = Image.fromarray(((a >= 128) * 255).astype(np.uint8))
    near = np.asarray(body.filter(ImageFilter.MaxFilter(7))) > 0
    na[(a <= 3) & ~near] = 0
    im[..., 3] = na.astype(np.uint8)
    im[na == 0, :3] = 0
    Image.fromarray(im).save(out, optimize=True)
    print(f'{os.path.basename(out)}: {int((a > 0).sum())} -> {int((na > 0).sum())} visible px, '
          f'{int((na == 255).sum())} opaque')


if __name__ == '__main__':
    a = sys.argv[1:]; cmd = a[0] if a else ''
    opts = {a[i]: a[i + 1] for i in range(len(a)) if a[i].startswith('--')}
    pos = [x for i, x in enumerate(a[1:], 1) if not x.startswith('--') and not a[i - 1].startswith('--')]
    if cmd == 'reseat': cmd_reseat(*pos[:5], opts['--enamel'], size=float(opts.get('--size', 1.05)), parts=int(opts.get('--parts', 1)))
    elif cmd == 'share': cmd_share(*pos[:7], opts['--enamel'], size=float(opts.get('--size', 1.05)))
    elif cmd == 'unring': cmd_unring(*pos[:4], opts['--enamel'])
    elif cmd == 'retile': cmd_retile(*pos[:4], opts['--enamel'])
    elif cmd == 'despeck': cmd_despeck(pos[0], pos[1], float(opts.get('--least', 11)))
    elif cmd == 'heal': cmd_heal(*pos[:4], float(opts.get('--outside', 318)), pos[4:])
    elif cmd == 'opaque' and len(pos) == 2: cmd_opaque(*pos)
    else: sys.exit(__doc__)
