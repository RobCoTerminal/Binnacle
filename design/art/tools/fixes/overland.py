"""Overland: the path's last steps, and the cairn's and the hill's relief.

  python3 -I -B design/art/tools/fixes/overland.py v2/overland.png v2/overland-n.png OUT NORMAL_OUT

From the repo root, on the finished piece and its normal map before `opaque` (design/art/README.md, Rebuilding;
they are design/art/pins/ and normals/ as of commit e0425a1). Not on today's pins/: they are already fixed.

1. The path's last steps. The master casts them as two raised eyelets (a gilt ring with a
   bright lip round a dark core) above a wide rounded head. Both eyelets are healed into the
   hill's brass (from the calmest nearby brass, as post.py's heal takes its texture, set on
   the surrounding level with a membrane), the path's top is narrowed from its inner (right)
   side to the drawing's width, and two plain flush dots are cut above its new tip at the
   drawing's spacing. The new walls and the dots are cut with the path's own edge: its
   colour and its normals are measured all along the path's walls, by the wall's direction
   and the distance across it, and laid down again along the new outline.
2. The cairn's stones and the hill read flat-topped in the colour, but their normals are
   faceted (stones) and domed (hill). Inside each piece the normals are flattened to
   (128,128,255) beyond the edge chamfer, which keeps its own wall (about 3 px, where the colour's
   bevel highlights and shadows are) and eases out over the next px or so.

The colour of the stones and the hill is not touched by 2. Alpha is copied unchanged.
"""
import os, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # design/art/tools
sys.dont_write_bytecode = True     # nothing is written under the repo, not even a .pyc
sys.path.insert(0, TOOLS)
from finish import to_lab, FLAT, SIZE  # noqa: E402
from post import gblur  # noqa: E402

B0, B1 = -6.0, 20.0          # b* of the slate and of the brass walls: the cut's boundary is halfway
CHAMFER = (2.75, 4.0)        # the edge kept in the normals: all of it to 2.75 px in from the outline (the
                             # wall, where the colour's bevel is strong), easing out by 4 px (its falloff)
EYELETS = ((566, 536), (574, 523))   # where the generated eyelets are (found near these)
TIP_R = 2.9                  # the narrowed tip: half its width at the top (boundary to boundary)
TIP_GROW = 0.15             # and how fast it widens below
DOT_R = 3.0                  # the dots' radius (boundary; the chamfer adds about 1.5 px each side to the eye)
DOT1 = (2.0, -10.5)          # drawing: tip top -> first dot centre (px)
DOT2 = (5.0, -11.5)          # drawing: first dot -> second dot


# ---------------------------------------------------------------- small helpers

def load(p, mode):
    return np.asarray(Image.open(p).convert(mode)).astype(np.float32)


def comps(mask, least=30):
    """connected pieces of a mask, biggest first"""
    work = (mask * 255).astype(np.uint8); out = []
    while True:
        ys, xs = np.where(work == 255)
        if len(ys) == 0: break
        w = Image.fromarray(work).copy(); ImageDraw.floodfill(w, (int(xs[0]), int(ys[0])), 128)
        c = np.asarray(w) == 128; work[c] = 0
        if c.sum() > least: out.append(c)
    out.sort(key=lambda c: -c.sum())
    return out


def maxf(mask, k):
    return np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(k))) > 0


def unit(N):
    n = np.stack([1 - 2 * N[..., 0] / 255, 2 * N[..., 1] / 255 - 1, 2 * N[..., 2] / 255 - 1], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def encode(n):
    n = n / np.linalg.norm(n, axis=-1, keepdims=True)
    return np.stack([(1 - n[..., 0]) / 2 * 255, (1 + n[..., 1]) / 2 * 255, (1 + n[..., 2]) / 2 * 255], -1)


def inside_distance(mask, cap=8):
    """Euclidean distance from each pixel of mask to the nearest pixel outside it, up to cap"""
    ys, xs = np.where(mask)
    r = int(np.ceil(cap))
    y0, y1 = max(ys.min() - r - 1, 0), min(ys.max() + r + 2, SIZE); x0, x1 = max(xs.min() - r - 1, 0), min(xs.max() + r + 2, SIZE)
    m = mask[y0:y1, x0:x1]; out = ~m; h, w = m.shape
    d = np.full(m.shape, float(cap), np.float32)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            dd = np.hypot(dx, dy)
            if dd == 0 or dd >= cap: continue
            sh = np.ones_like(out)
            sh[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)] = out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)]
            d = np.where(sh & (d > dd), dd, d)
    full = np.zeros(mask.shape, np.float32); full[y0:y1, x0:x1] = np.where(m, d, 0)
    return full


def normconv(img, known, sigma, wide=None):
    kw = gblur(known.astype(np.float32), sigma)
    num = gblur(np.where(known[..., None], img, 0).astype(np.float32), sigma)
    out = num / np.maximum(kw, 1e-6)[..., None]
    if wide:   # where the known pixels are too far for sigma, a wider reach
        far = normconv(img, known, wide)
        out = np.where((kw < 0.02)[..., None], far, out)
    return out


def crossings(u, region):
    """points where u crosses 0.5 between 4-neighbours (pixel-index coordinates), in region"""
    pts = []
    H, W = u.shape
    for dy, dx in ((0, 1), (1, 0)):
        a = u[:H - dy, :W - dx]; b = u[dy:, dx:]
        reg = region[:H - dy, :W - dx] | region[dy:, dx:]
        m = ((a - 0.5) * (b - 0.5) < 0) & reg
        yy, xx = np.where(m)
        t = (0.5 - a[m]) / (b[m] - a[m])
        pts.append(np.c_[xx + dx * t, yy + dy * t])
    return np.concatenate(pts).astype(np.float32)


def point_dirs(u, pts):
    """the slate -> brass direction at boundary points, as an angle (degrees, y up, ccw from +x)"""
    us = gblur(u, 0.7, edge=True); gy, gx = np.gradient(us)
    xi = np.clip(np.round(pts[:, 0]).astype(int), 0, SIZE - 1); yi = np.clip(np.round(pts[:, 1]).astype(int), 0, SIZE - 1)
    return np.degrees(np.arctan2(-gy[yi, xi], gx[yi, xi])) % 360


def nearest(pts, qx, qy, chunk=2000):
    d = np.empty(len(qx), np.float32); idx = np.empty(len(qx), int)
    for i in range(0, len(qx), chunk):
        dd = (qx[i:i + chunk, None] - pts[None, :, 0]) ** 2 + (qy[i:i + chunk, None] - pts[None, :, 1]) ** 2
        j = dd.argmin(1); idx[i:i + chunk] = j; d[i:i + chunk] = np.sqrt(dd[np.arange(len(j)), j])
    return d, idx


# ---------------------------------------------------------------- the path's own edge, measured

SB = np.arange(-7, 7.01, 0.25).astype(np.float32)
TB = np.arange(0, 360, 5).astype(np.float32)


def edge_model(dev, nr, s, th):
    """Colour deviation by wall direction and signed distance (TB x SB x 3), from the path's walls;
    and the wall's normal profile across it (SB), which is the same whichever way the wall faces.
    Directions with few samples borrow from their neighbours (a wider window)."""
    C = np.zeros((len(TB), len(SB), 3), np.float32)
    ws_all = np.exp(-0.5 * ((s[None, :] - SB[:, None]) / 0.3) ** 2)
    near1 = np.exp(-0.5 * ((s - 1.0) / 0.6) ** 2)
    for i, tc in enumerate(TB):
        dth = (th - tc + 180) % 360 - 180
        for sig in (12, 16, 20, 26, 34, 45):
            wt = np.exp(-0.5 * (dth / sig) ** 2)
            if (wt * near1).sum() > 40: break
        w = ws_all * wt[None]
        C[i] = (w @ dev) / np.maximum(w.sum(1), 1e-6)[:, None]
    NR = (ws_all @ nr) / np.maximum(ws_all.sum(1), 1e-6)
    # far from the wall the measured profile carries the hill's dome, which goes; the wall stays
    NR = np.where(SB > 3.0, np.minimum(NR, 0) * np.clip((4.0 - SB) / 1.0, 0, 1), NR)
    NR = np.where(SB < -1.5, 0, NR)
    taper = np.clip((7.0 - np.abs(SB)) / 1.5, 0, 1)
    C *= taper[None, :, None]
    return C, NR


def lookup(C, NR, s, th):
    si = np.clip((s - SB[0]) / (SB[1] - SB[0]), 0, len(SB) - 1.001)
    s0 = np.floor(si).astype(int); fs = (si - s0)
    ti = (th % 360) / (TB[1] - TB[0]); t0 = np.floor(ti).astype(int) % len(TB); t1 = (t0 + 1) % len(TB); ft = (ti - np.floor(ti))
    fs3 = fs[..., None]; ft3 = ft[..., None]
    c = (C[t0, s0] * (1 - fs3) + C[t0, s0 + 1] * fs3) * (1 - ft3) + (C[t1, s0] * (1 - fs3) + C[t1, s0 + 1] * fs3) * ft3
    nr = NR[s0] * (1 - fs) + NR[s0 + 1] * fs
    return c, nr


# ---------------------------------------------------------------- healing (membrane clone)

def membrane(diff, omega, known, iters=600):
    """Harmonic interpolation over omega of diff given on known pixels next to it (Neumann elsewhere)."""
    ys, xs = np.where(omega)
    y0, y1, x0, x1 = ys.min() - 2, ys.max() + 3, xs.min() - 2, xs.max() + 3
    om = omega[y0:y1, x0:x1]; kn = known[y0:y1, x0:x1] & ~om
    D = diff[y0:y1, x0:x1]
    m = np.where(kn[..., None], D, 0).astype(np.float32)
    # start from a wide normalised blur of the boundary values
    ring = kn & maxf(om, 3)
    init = normconv(np.where(ring[..., None], D, 0), ring, 4.0)
    m = np.where(om[..., None], init, m)
    valid = (om | ring).astype(np.float32)
    for _ in range(iters):
        acc = np.zeros_like(m); cnt = np.zeros(om.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(np.roll(m * valid[..., None], dy, 0), dx, 1)
            cnt += np.roll(np.roll(valid, dy, 0), dx, 1)
        new = acc / np.maximum(cnt, 1e-6)[..., None]
        m = np.where(om[..., None], new, m)
    out = np.zeros_like(diff); out[y0:y1, x0:x1] = np.where(om[..., None], m, 0)
    return out


def clone(img, omega, known, clean, shifts, label, stat=None):
    """Fill omega from a clean donor among shifts (dx, dy): the one whose surroundings line up
    best with the hole's (so an edge's falloff nearby carries through) and whose grain is
    nearest the grain round the hole; its grain is scaled to that grain, and it is set on the
    surroundings' level by a membrane."""
    ys, xs = np.where(omega)
    L = img @ np.array([0.299, 0.587, 0.114], np.float32)
    fine = L - gblur(L, 1.5, edge=True)
    rsd = lambda v: 1.4826 * float(np.median(np.abs(v - np.median(v))))
    ring = maxf(omega, 9) & ~omega & known & (stat if stat is not None else True)
    ring_sd = rsd(fine[ring])
    edge = maxf(omega, 5) & ~omega & known
    ey, ex = np.where(edge)
    best = None
    for dx, dy in shifts:
        ty, tx = ys + dy, xs + dx
        if ty.min() < 0 or tx.min() < 0 or ty.max() >= SIZE or tx.max() >= SIZE: continue
        if not clean[ty, tx].all(): continue
        fit = float(np.std(L[ey, ex] - L[np.clip(ey + dy, 0, SIZE - 1), np.clip(ex + dx, 0, SIZE - 1)]))
        cost = fit + 0.5 * abs(rsd(fine[ty, tx]) - ring_sd) + 0.1 * float(np.abs(fine[ty, tx]).max())
        if best is None or cost < best[0]: best = (cost, dx, dy, fit)
    if best is None:
        raise SystemExit(f'{label}: no clean donor among the shifts')
    _, dx, dy, fit = best
    donor = np.roll(np.roll(img, -dy, 0), -dx, 1)
    lo = gblur(donor, 1.5, edge=True)
    k = float(np.clip(ring_sd / max(rsd(fine[ys + dy, xs + dx]), 1e-3), 0.6, 1.25))
    donor = lo + (donor - lo) * k
    m = membrane(img - donor, omega, known)
    out = img.copy()
    out[omega] = donor[omega] + m[omega]
    return out, (dx, dy, k, fit)


# ---------------------------------------------------------------- main

def main(piece, normal, out, nout):
    P = load(piece, 'RGBA'); N = load(normal, 'RGB')
    rgb0 = P[..., :3].copy()
    lab = to_lab(rgb0)
    u = np.clip((lab[..., 2] - B0) / (B1 - B0), 0, 1).astype(np.float32)
    # the metal: warm, or bright (the bevels' pale highlights are barely warm); the enamel is neither
    warm = ((lab[..., 2] > 4) | (lab[..., 0] > 55)) & (P[..., 3] > 250)
    gx, gy = np.meshgrid(np.arange(SIZE, dtype=np.float32), np.arange(SIZE, dtype=np.float32))

    # ---- the pieces: the rim (biggest), the hill, the stones (the cairn, above the hill)
    pcs = comps(warm)
    hill = pcs[1]
    hy = np.where(hill)[0].min()
    stones = [c for c in pcs[2:] if c.sum() > 400 and np.where(c)[0].max() < hy + 2]
    # the hill's holes: the path and the eyelets' cores
    ys, xs = np.where(hill); x0, x1, y0, y1 = xs.min() - 2, xs.max() + 3, ys.min() - 2, ys.max() + 3
    w = Image.fromarray((~hill[y0:y1, x0:x1] * 255).astype(np.uint8)).copy(); ImageDraw.floodfill(w, (0, 0), 128)
    holes = np.zeros_like(hill); holes[y0:y1, x0:x1] = np.asarray(w) == 255
    hc = comps(holes, least=5)
    path = hc[0]
    eyes = []
    eyeholes = np.zeros_like(hill)
    for ex, ey in EYELETS:
        cand = [c for c in hc[1:] if np.hypot(np.where(c)[1].mean() - ex, np.where(c)[0].mean() - ey) < 8]
        if not cand: raise SystemExit(f'no eyelet near ({ex},{ey})')
        c = cand[0]; eyes.append((float(np.where(c)[1].mean()), float(np.where(c)[0].mean()))); eyeholes |= c
    print(f'pieces: hill, {len(stones)} stones; path; eyelet cores at ' + ', '.join(f'({x:.1f},{y:.1f})' for x, y in eyes))

    # ---- 2. flatten the normals inside the stones and the hill beyond the edge chamfer
    n0 = unit(N)
    # the distance in from each piece's outline, measured to the outline itself (sub-pixel,
    # where the metal's coverage crosses one half), so the kept band is as smooth as the bevel
    cover = np.maximum(u, np.clip((lab[..., 0] - 45) / 20, 0, 1)).astype(np.float32)
    keep = np.zeros(hill.shape, np.float32); body = np.zeros(hill.shape, bool)
    for c in [hill] + stones:
        cp = crossings(cover, maxf(c, 5))
        cp = cp[maxf(c, 3)[np.round(cp[:, 1]).astype(int), np.round(cp[:, 0]).astype(int)]]
        py, px = np.where(c)
        dd, _ = nearest(cp, px.astype(np.float32), py.astype(np.float32))
        keep[py, px] = np.clip((CHAMFER[1] - dd) / (CHAMFER[1] - CHAMFER[0]), 0, 1); body |= c
    flat = np.zeros_like(n0); flat[..., 2] = 1
    nF = np.where(body[..., None], n0 * keep[..., None] + flat * (1 - keep[..., None]), n0)

    # ---- the path's walls, measured
    near = maxf(path, 17)
    pts = crossings(u, near)
    pts = pts[maxf(path, 5)[np.round(pts[:, 1]).astype(int), np.round(pts[:, 0]).astype(int)]]
    pth = point_dirs(u, pts)
    yy, xx = np.where(near)
    d, j = nearest(pts, xx.astype(np.float32), yy.astype(np.float32))
    s_old_px = np.where(u[yy, xx] > 0.5, d, -d)
    th_px = pth[j]
    S_old = np.full(hill.shape, 99.0, np.float32); S_old[yy, xx] = s_old_px
    eyezone = np.zeros_like(hill)
    for ex, ey in eyes:
        eyezone |= np.hypot(gx - ex, gy - ey) < 11
    brass_known = hill & (S_old > 5) & ~eyezone
    floor_known = path & (S_old < -4)
    BL = normconv(rgb0, brass_known, 6, wide=20); FL = normconv(rgb0, floor_known, 6, wide=20)
    m = np.clip(s_old_px + 0.5, 0, 1)[:, None]
    lvl = BL[yy, xx] * m + FL[yy, xx] * (1 - m)
    dev = rgb0[yy, xx] - lvl
    t = np.radians(th_px); nn = n0[yy, xx]
    nr = nn[:, 0] * np.cos(t) + nn[:, 1] * np.sin(t)
    use = (np.abs(s_old_px) < 7) & ~eyezone[yy, xx] & (xx > 452)   # not the eyelets, nor the path's blunt start
    C, NR = edge_model(dev[use], nr[use], s_old_px[use], th_px[use])

    # ---- the new tip: rows of the original left and right walls near the top
    def row_cross(y):
        r = u[y, 540:640]; xs_ = []
        for i in range(len(r) - 1):
            if (r[i] - 0.5) * (r[i + 1] - 0.5) < 0: xs_.append(540 + i + (0.5 - r[i]) / (r[i + 1] - r[i]))
        return xs_
    top = int(np.where(path)[0].min())
    rows = np.arange(top - 2, top + 60)
    XL = np.full(len(rows), np.nan); XR = np.full(len(rows), np.nan)
    for i, y in enumerate(rows):
        c = row_cross(int(y))
        if len(c) >= 2: XL[i], XR[i] = c[0], c[1]
    ok = ~np.isnan(XL)
    ytop = float(pts[(pts[:, 0] > np.nanmin(XL[ok]) - 2) & (pts[:, 0] < np.nanmax(XR[ok][:8]) + 2) & (pts[:, 1] < top + 6), 1].min())
    # the left wall below the head is straight: a line through it, carried up to the new cap
    yA = int(round(ytop + 6.5))
    sel = (rows >= yA) & (rows <= yA + 6) & ok
    fit = np.polyfit(rows[sel], XL[sel], 1)
    xl_line = lambda y: np.polyval(fit, y)
    xl_orig = lambda y: np.interp(y, rows[ok], XL[ok])
    xr_orig = lambda y: np.interp(y, rows[ok], XR[ok])
    yc = ytop + TIP_R                      # the cap's centre: the tip's top stays where it is
    cxc = float(xl_line(yc)) + TIP_R
    yJ0, yJ1 = yA + 5.0, yA + 19.0         # where the narrowed right wall eases back into the original

    def xl_new(y):
        return np.where(y < yA, xl_line(y), xl_orig(y))

    def xr_new(y):
        xn = xl_new(y) + 2 * TIP_R + TIP_GROW * (y - yc)
        a = np.clip((y - yJ0) / (yJ1 - yJ0), 0, 1); a = a * a * (3 - 2 * a)
        return xn * (1 - a) + xr_orig(y) * a

    # dots: continuing the path's line above the new tip, at the drawing's spacing
    tipx, tipy = cxc, yc - TIP_R
    d1 = (tipx + DOT1[0], tipy + DOT1[1]); d2 = (d1[0] + DOT2[0], d1[1] + DOT2[1])
    print(f'tip top ({tipx:.1f},{tipy:.1f}); dots at ({d1[0]:.1f},{d1[1]:.1f}) and ({d2[0]:.1f},{d2[1]:.1f}), r {DOT_R}')

    # ---- the new outline's points (with their slate -> brass directions)
    newp = []; newd = []
    ys_ = np.arange(yc, yA + 0.01, 0.2)                      # left side, from the cap down to the original wall
    newp.append(np.c_[xl_new(ys_), ys_]); newd.append(np.full(len(ys_), 180.0))
    a_ = np.radians(np.arange(0, 180.01, 3))                 # the cap (y up: angle ccw from +x)
    newp.append(np.c_[cxc + TIP_R * np.cos(a_), yc - TIP_R * np.sin(a_)]); newd.append(np.degrees(a_))
    ys_ = np.arange(yc, yJ1 + 1.01, 0.2)                     # right side, down to where it is the original again
    xr = xr_new(ys_)
    slope = np.gradient(xr, ys_)                             # dx/dy; outward normal (brass side) is +x, -slope*y
    newp.append(np.c_[xr, ys_]); newd.append(np.degrees(np.arctan2(slope, 1.0)) % 360)
    for cx_, cy_ in (d1, d2):
        a_ = np.radians(np.arange(0, 360, 2.5))
        newp.append(np.c_[cx_ + DOT_R * np.cos(a_), cy_ - DOT_R * np.sin(a_)]); newd.append(np.degrees(a_))
    newp = np.concatenate(newp).astype(np.float32); newd = np.concatenate(newd)
    # the original points that stay: all but the head and the right wall down to yJ1
    mid = lambda y: xl_orig(y) + 3
    gone = (pts[:, 1] < yJ1 + 1) & ((pts[:, 1] < yA) | (pts[:, 0] > mid(pts[:, 1]))) & (pts[:, 0] > 540) & (pts[:, 0] < 640)
    allp = np.concatenate([pts[~gone], newp]); alld = np.concatenate([pth[~gone], newd])

    # inside the new path (slate): the original below and left, the new tip and the dots
    win = (gx > 530) & (gx < 640) & (gy > ytop - 45) & (gy < yJ1 + 14)
    ins_new = (u < 0.5) & maxf(path, 3)
    head = win & (gy < yJ1 + 1)
    tipin = ((gy >= yc) & (gx >= xl_new(gy)) & (gx <= xr_new(gy))) | (np.hypot(gx - cxc, gy - yc) <= TIP_R)
    ins_new = np.where(head & (gy < yA), tipin, ins_new)
    ins_new = np.where(head & (gy >= yA), ins_new & (gx <= xr_new(gy)), ins_new)
    for cx_, cy_ in (d1, d2):
        ins_new |= np.hypot(gx - cx_, gy - cy_) <= DOT_R

    # signed distance to the new outline in the window, and the soft direction field
    wy, wx = np.where(win)
    qx, qy = wx.astype(np.float32), wy.astype(np.float32)
    dmin, _ = nearest(allp, qx, qy)
    s_new = np.where(ins_new[wy, wx], -dmin, dmin)
    s_old_w = S_old[wy, wx]
    S_new = np.full(hill.shape, 99.0, np.float32); S_new[wy, wx] = s_new

    # ---- what changes: the head, the old right wall, the eyelets, the dots
    Z = np.zeros_like(hill)
    Z[wy, wx] = (np.abs(s_new - s_old_w) > 0.2) & (np.minimum(np.abs(s_new), np.abs(s_old_w)) < 7)
    Z |= eyezone
    beta = np.clip(gblur(maxf(Z, 3).astype(np.float32), 1.0) * 1.15, 0, 1) * win
    beta = np.where(beta < 0.004, 0, beta)   # the FFT blur's far-off dust is not a change

    # ---- heal the eyelets (H), then clear the whole old head to brass (Hb)
    clean = hill & (inside_distance(hill, cap=8) >= 7.5) & (S_old > 7) & ~maxf(eyezone, 5)
    hilltop_band = hill & (inside_distance(hill | holes, cap=6) < 4.5)   # the hill's own top chamfer stays
    clean_e = hill & ~hilltop_band & (S_old > 7) & ~maxf(eyezone, 5)
    H = rgb0.copy(); notes = []
    disks = [np.hypot(gx - ex, gy - ey) < 10.5 for ex, ey in eyes]
    healed = np.zeros_like(hill)
    for k, (ex, ey) in enumerate(eyes):
        om = disks[k] & (hill | (holes & ~path)) & ~hilltop_band & (S_old > 4.6) & ~healed
        others = np.zeros_like(hill)
        for k2 in range(len(eyes)):
            if k2 > k: others |= disks[k2]
        known = (hill | healed) & ~om & ~others & (S_old > 4.6)
        shifts = [(sx, sy) for sx in range(-60, 61, 2) if abs(sx) >= 26 for sy in (-2, -1, 0, 1, 2)]
        H, info = clone(H, om, known, clean_e, shifts, 'eyelet', stat=clean_e)
        healed |= om
        notes.append(f'eyelet ({ex:.0f},{ey:.0f}) healed from {info[0]:+d},{info[1]:+d} (grain x{info[2]:.2f}, edge fit sd {info[3]:.1f})')
    om_t = win & (S_old < 6.5) & (S_new > -1.5) & (gy < yJ1 + 3) & (gx > xl_orig(gy) - 2) & ~(eyezone & (S_old > 6.5))
    om_t |= win & (S_old < 6.5) & (gy < yA) & (S_new > -1.5)
    om_t &= hill | path
    known_t = (hill | healed) & ~om_t & (S_old >= 6.5)
    shifts = [(sx, sy) for sx in range(-80, 81, 3) if abs(sx) >= 40 for sy in range(-12, 13, 3)]
    Hb, info = clone(H, om_t, known_t, clean, shifts, 'head', stat=clean)
    notes.append(f'old head cleared from {info[0]:+d},{info[1]:+d} (grain x{info[2]:.2f}, edge fit sd {info[3]:.1f})')

    # ---- cut the new outline with the path's own edge
    # soft nearest: every outline point within 2 px of the nearest contributes
    sel_y, sel_x = np.where(beta > 0)
    q = np.c_[sel_x, sel_y].astype(np.float32)
    ins = ins_new[sel_y, sel_x]
    devs = np.zeros((len(q), 3), np.float32)
    nxy = np.zeros((len(q), 2), np.float32); wsum = np.zeros(len(q), np.float32)
    dmin_q, _ = nearest(allp, q[:, 0], q[:, 1])
    for i in range(0, len(q), 500):
        qq = q[i:i + 500]
        dd = np.sqrt((qq[:, None, 0] - allp[None, :, 0]) ** 2 + (qq[:, None, 1] - allp[None, :, 1]) ** 2)
        wgt = np.exp(-0.5 * ((dd - dmin_q[i:i + 500, None]) / 0.6) ** 2) * (dd < dmin_q[i:i + 500, None] + 2.0)
        sgn = np.where(ins[i:i + 500], -1.0, 1.0)[:, None]
        ss = dd * sgn
        th = np.broadcast_to(alld[None, :], dd.shape)
        msk = wgt > 1e-3
        ii, kk = np.where(msk)
        c_, nr_ = lookup(C, NR, ss[ii, kk], th[ii, kk])
        ww = wgt[ii, kk]
        np.add.at(devs, i + ii, c_ * ww[:, None])
        tt = np.radians(th[ii, kk])
        np.add.at(nxy, i + ii, (nr_ * ww)[:, None] * np.c_[np.cos(tt), np.sin(tt)])
        np.add.at(wsum, i + ii, ww)
    devs /= wsum[:, None]; nxy /= wsum[:, None]
    s_q = S_new[sel_y, sel_x]
    mq = np.clip(s_q + 0.5, 0, 1)[:, None]
    # the slate: the path floor's level, with grain from the floor further down the path
    floor_fine = rgb0 - gblur(rgb0, 1.5, edge=True)
    fk = path & (S_old < -5)
    best = None
    for ox in range(-80, 81, 4):
        for oy in range(10, 120, 4):
            ty, tx = sel_y + oy, sel_x + ox
            if ty.max() >= SIZE or tx.min() < 0 or tx.max() >= SIZE: continue
            f = fk[ty, tx].mean()
            if best is None or f > best[0]: best = (f, ox, oy)
    _, ox, oy = best
    slate_lvl = FL[sel_y, sel_x]
    slate = slate_lvl + floor_fine[sel_y + oy, sel_x + ox] * fk[sel_y + oy, sel_x + ox, None]
    base = Hb[sel_y, sel_x] * mq + slate * (1 - mq)
    syn = base + devs
    nz = np.sqrt(np.clip(1 - (nxy ** 2).sum(1), 0, 1))
    nsyn = np.c_[nxy, nz]
    b = beta[sel_y, sel_x][:, None]
    out_rgb = H.copy()
    out_rgb[sel_y, sel_x] = H[sel_y, sel_x] * (1 - b) + syn * b
    n_out = nF.copy()
    # healed brass is flat, like the hill round it; the hill's own top chamfer keeps its normals
    n_out = np.where(healed[..., None], flat, n_out)
    bn = b * (1 - hilltop_band[sel_y, sel_x, None])
    n_out[sel_y, sel_x] = n_out[sel_y, sel_x] * (1 - bn) + nsyn * bn
    changed = (body & (keep < 1)) | healed | ((beta > 0) & ~hilltop_band)
    Nout = np.where(changed[..., None], encode(n_out), N)

    R_ = P.copy(); R_[..., :3] = out_rgb
    Image.fromarray(np.dstack([R_[..., :3].clip(0, 255).round(), P[..., 3]]).astype(np.uint8), 'RGBA').save(out)
    Image.fromarray(Nout.clip(0, 255).round().astype(np.uint8), 'RGB').save(nout)
    for nt in notes: print(nt)
    print(f'slate grain from the floor {ox:+d},{oy:+d}; changed {int((beta > 0).sum())} px in the head')


if __name__ == '__main__':
    if len(sys.argv) != 5: sys.exit(__doc__)
    main(*sys.argv[1:5])
