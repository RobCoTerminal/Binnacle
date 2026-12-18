"""Write the generated set into the app's asset catalog, at the sizes the app draws it, and the
table the app reads it by. Re-runnable: it clears the catalog folder first and rewrites the table.

  python3 -I -B design/art/tools/catalog.py [ART] [CATALOG] [SWIFT]

Defaults: design/art, Binnacle/Assets.xcassets/Keepsakes, Binnacle/Design/KeepsakeCatalog.swift.
Needs Python 3 with NumPy and Pillow, nothing else.

For each pin, insignia base and the seal it writes, at each size class:
  <name>-<class>    the piece, RGBA, as approved (only resampled): what the app shows under the
                    studio light, unchanged;
  <name>-<class>-n  its normals and materials, RGB, opaque, lossless:
                      R = (1 - nx)/2, G = (1 + ny)/2  (the set's own encoding; z is rebuilt in the shader)
                      B = material: 0 enamel, 0.5 oxidised brass, 1 gilt (the seal: 1, its wax);
                      on the pieces in FIELD_ONLY (all but the seal), enamel outside the
                      enamel field's outline is gilt
                    smoothed by SIGMA px at 1024 (the highlight's lobe glittered on thin beads with
                    the raw normals), the enamel smoothed the same and given a slight dome (DOME), as
                    the code's gloss assumes: its texture is in its colour.
and the paper, flattened (its painted vignette taken out), at 330 x 430 pt, its middle band made to
tile so a taller paper (larger text) repeats it rather than stretching it.

The table holds, for each piece, its name, size classes and finish, and the diffuse fit of its gilt
under the light the set was painted in (BAKED), which the shader uses to find the painted highlight.

Every image set is 3x only (the natural point size stays px / 3, and a 2x phone gets the same file,
so cards rendered at 3x there stay sharp), lossless, its template-rendering intent original, and the
folder provides the namespace Keepsakes/. check() reads all of that back.
"""
import json, os, shutil, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
ART = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'design', 'art')
CATALOG = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'Binnacle', 'Assets.xcassets', 'Keepsakes')
SWIFT = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, 'Binnacle', 'Design', 'KeepsakeCatalog.swift')

FILL = 0.86          # each piece fills 86% of its frame
SIGMA = 2.0          # px at 1024: normals smoothed for the lobe and against orange-peel enamel
DOME = 0.25          # the enamel field's slight dome
STUDIO_SOFT = 0.36   # PinLight.studio.softness (0.35 rounded to 0.02); the fit's lobe mask is insensitive to it
GILT_P = 24.0        # the gilt's highlight exponent, as GILT in Keepsake.metal

def light_vec(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])

# The light the set was painted in: azimuth clockwise from up, elevation off the face. Fitted on the
# masters at 346 and 40 degrees (SD 6.6); taken at the studio light's own height, 44 (PinLight.studio:
# 320 / 44 after its 2-degree rounding), as the shader takes it, since every light is turned about the
# face's normal only (KeepsakeRelight.inPaintedFrame).
BAKED = light_vec(346, 44)

# name: (kind, Swift subject, enamel hex or None, finish)
PIECES = {
    'firstWatch':       ('pin', '.pin(.firstWatch)', '#1A273C', 'gilt'),
    'chartedWaters':    ('pin', '.pin(.chartedWaters)', '#1E4636', 'gilt'),
    'oldHand':          ('pin', '.pin(.oldHand)', '#111C2E', 'gilt'),
    'shoreLeave':       ('pin', '.pin(.shoreLeave)', '#5E1A1A', 'gilt'),
    'overland':         ('pin', '.pin(.overland)', '#4A5560', 'gilt'),
    'boxingTheCompass': ('pin', '.pin(.boxingTheCompass)', '#ECE3CE', 'oxidised'),
    'allWeathers':      ('pin', '.pin(.allWeathers)', '#2F3B45', 'gilt'),
    'courtesyFlag':     ('pin', '.pin(.courtesyFlag)', '#1E4636', 'gilt'),
    'northernWaters':   ('pin', '.pin(.northernWaters)', '#1D4F91', 'gilt'),
    'sixtyNorth':       ('pin', '.pin(.sixtyNorth)', '#111C2E', 'gilt'),
    'arcticCircle':     ('pin', '.pin(.arcticCircle)', '#CFE2EC', 'oxidised'),
    'insigniaRating':   ('insignia', '.insignia(officer: false)', '#111C2E', 'gilt'),
    'insigniaOfficer':  ('insignia', '.insignia(officer: true)', '#111C2E', 'gilt'),
    'seal':             ('seal', '.seal', None, 'wax'),
}

# Pieces whose enamel is all one field: every pin and insignia base (the seal has no enamel). On these
# the mask's enamel outside the field's outline is gilt. The field is the largest patch of opaque
# enamel (alpha over 0.5), and its outline is that patch with whatever it encloses, so windows in it
# stay enamel: Boxing the Compass's open rose halves and hub, Sixty North's lighthouse, Courtesy
# Flag's sail, Old Hand's sextant, the gap between Shore Leave's bollards. What lies outside is the
# gilt's brightest highlights, which the k-means puts with the enamel: pale as an ivory or ice enamel
# (Boxing the Compass, Arctic Circle), or near-white with a cool cast, closer in colour to a dark
# enamel than to the warm gilt (the top of All Weathers' rim), plus dark texels on the silhouette's
# edge. Increase Contrast's line and the enamel's relighting followed them. The field is looked for
# among opaque texels only because the k-means often puts the clear surround with a dark enamel, and
# the surround would then be the largest patch. Take a piece out of the set to keep its mask as the
# k-means made it. Claude's default, the owner's to change (design/art/README.md, "Into the app",
# step 1).
FIELD_ONLY = set(PIECES) - {'seal'}

# Size classes: (suffix, frame px, smallest form span in pt it serves). The frame is the largest use's
# span / 0.86 at 3x, so the shader's sampler never minifies the normals by much more than 1.7x at 3x.
CLASSES = {
    'pin':      [('L', 684, 100), ('M', 266, 50), ('S', 154, 0)],      # 196/150/140 | 76 | 44
    'insignia': [('L', 238, 50), ('S', 154, 0)],                        # 68/56 (51/49 on the cards) | 44/38
    'seal':     [('L', 534, 100), ('M', 224, 0)],                       # 153/120/109 | 64/62/58/56
}
PAPER_PT = (330, 430)       # PromotionPaper's width and least height
PAPER_CAPS_PT = (150, 150)  # top and bottom caps; the band between them tiles

# ---------------------------------------------------------------- colour

def hex_rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float64)

def srgb_to_lin(c):
    c = np.asarray(c, np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

def lin_to_srgb(c):
    c = np.clip(c, 0, 1); return 255.0 * np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)

def to_lab(rgb):
    lin = srgb_to_lin(rgb)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = lin @ M.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)

# ---------------------------------------------------------------- pieces

def gblur(x, sigma):
    r = int(3 * sigma + 1); k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2); k /= k.sum()
    pad = np.pad(x, ((r, r), (0, 0)), mode='edge')
    y = sum(k[i] * pad[i:i + x.shape[0]] for i in range(2 * r + 1))
    pad = np.pad(y, ((0, 0), (r, r)), mode='edge')
    return sum(k[i] * pad[:, i:i + x.shape[1]] for i in range(2 * r + 1))

def materials(rgb, alpha, enamel, finish):
    """0 enamel, 1 gilt, 2 oxidised brass, by k-means in Lab weighted toward chroma, so shaded gilt
    stays gilt (finish.py's targets)."""
    inside = alpha > 0.98
    lab = to_lab(rgb)
    inits = [to_lab(hex_rgb(enamel)[None])[0], to_lab(hex_rgb('#9F8259')[None])[0]]
    if finish == 'oxidised':
        inits.append(to_lab(hex_rgb('#3B2A17')[None])[0])
    W = np.array([0.35, 1, 1])
    px = (lab[inside] * W)[:: max(1, int(inside.sum()) // 60000)]
    c = np.array(inits) * W
    for _ in range(25):
        lab_ = ((px[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        for j in range(len(c)):
            if (lab_ == j).any(): c[j] = px[lab_ == j].mean(0)
    return (((lab * W)[..., None, :] - c[None, None]) ** 2).sum(-1).argmin(-1)

def components(mask):
    """Each pixel of mask labelled by the least flat index in its 4-connected patch (h·w off it): every
    pixel takes its neighbours' least label, then its label's own label, until nothing changes."""
    h, w = mask.shape
    off = h * w
    lab = np.where(mask, np.arange(off).reshape(h, w), off)
    while True:
        m = lab.copy()
        np.minimum(m[1:], lab[:-1], out=m[1:]); np.minimum(m[:-1], lab[1:], out=m[:-1])
        np.minimum(m[:, 1:], lab[:, :-1], out=m[:, 1:]); np.minimum(m[:, :-1], lab[:, 1:], out=m[:, :-1])
        m[~mask] = off
        f = m.ravel(); on = f < off
        f[on] = f[f[on]]; f[on] = f[f[on]]
        if np.array_equal(m, lab):
            return lab
        lab = m

def outline(mask):
    """The field's outline: the largest patch of mask with whatever it encloses, that is everything
    not joined to the frame's edge by a path off that patch."""
    lab = components(mask)
    ids, counts = np.unique(lab[mask], return_counts=True)
    field = lab == ids[counts.argmax()]
    rest = components(~field)
    edge = np.unique(np.concatenate([rest[0], rest[-1], rest[:, 0], rest[:, -1]]))
    return field | ~np.isin(rest, edge)

def outside_field(enamel, alpha):
    """The enamel outside the field's outline, the field being found among the opaque enamel (the
    clear surround left out, whatever its class)."""
    return enamel & ~outline(enamel & (alpha > 0.5))

def resize_f(x, size, resample=Image.BOX):
    return np.asarray(Image.fromarray(x.astype(np.float32), 'F').resize((size, size), resample), np.float64)

def build_piece(name, enamel, finish):
    P = np.asarray(Image.open(os.path.join(ART, 'pins', name + '.png')).convert('RGBA'), np.float64)
    N = np.asarray(Image.open(os.path.join(ART, 'normals', name + '.png')).convert('RGB'), np.float64) / 255
    rgb, alpha = P[..., :3], P[..., 3] / 255
    n = np.stack([1 - 2 * N[..., 0], 2 * N[..., 1] - 1, 2 * N[..., 2] - 1], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    # smoothed, weighted by coverage so the clear surround doesn't flatten the edge
    wa = gblur(alpha, SIGMA)
    ns = np.stack([gblur(n[..., i] * alpha, SIGMA) for i in range(3)], -1) / np.maximum(wa[..., None], 1e-4)
    ns = np.where(wa[..., None] > 1e-4, ns, [0, 0, 1])
    ns /= np.linalg.norm(ns, axis=-1, keepdims=True) + 1e-9
    h, w = alpha.shape
    if finish == 'wax':
        mat = np.ones_like(alpha); cls = gilt = None; enamel_w = np.zeros_like(alpha)
    else:
        cls = materials(rgb, alpha, enamel, finish)
        gilt = cls == 1   # for the fit: the highlights FIELD_ONLY moves into the gilt are painted light
        if name in FIELD_ONLY:
            cls = np.where(outside_field(cls == 0, alpha), 1, cls)
        mat = np.select([cls == 0, cls == 2], [0.0, 0.5], 1.0)
        enamel_w = gblur((cls == 0).astype(np.float64) * (alpha > 0.5), SIGMA)
    yy, xx = np.mgrid[0:h, 0:w]
    dome = np.stack([(xx + 0.5 - w / 2) / (w / 2), -(yy + 0.5 - h / 2) / (h / 2), np.zeros((h, w))], -1)
    nd = ns + DOME * enamel_w[..., None] * dome
    nd /= np.linalg.norm(nd, axis=-1, keepdims=True) + 1e-9
    # the gilt's diffuse under the baked light, per channel, linear, outside its painted highlight
    fit = [0.0] * 6
    if cls is not None and gilt.any():
        H = BAKED + np.array([0, 0, 1.0]); H /= np.linalg.norm(H)
        lb = np.clip(nd @ H, 0, None) ** (GILT_P / (1 + 3 * STUDIO_SOFT))
        d = np.clip(nd @ BAKED, 0, None)
        sel = gilt & (alpha > 0.98) & (lb < 0.3)
        lin = srgb_to_lin(rgb)
        A = np.column_stack([np.ones(sel.sum()), d[sel]])
        coef = [np.linalg.lstsq(A, lin[..., ch][sel], rcond=None)[0] for ch in range(3)]
        fit = [float(c[0]) for c in coef] + [float(c[1]) for c in coef]
    return P, alpha, nd, mat, fit

def write_png(arr, path, mode):
    Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), mode).save(path, optimize=True)

def image_set(folder, name, png_writer):
    d = os.path.join(folder, name + '.imageset'); os.makedirs(d)
    png_writer(os.path.join(d, name + '.png'))
    with open(os.path.join(d, 'Contents.json'), 'w') as f:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal', 'scale': '3x'}],
                   'info': {'author': 'xcode', 'version': 1},
                   'properties': {'compression-type': 'lossless', 'template-rendering-intent': 'original'}},
                  f, indent=2)
        f.write('\n')

def sizes_for(P, alpha, nd, mat, size):
    # the piece: premultiplied resample in float, then straight alpha again. Not Pillow's RGBA resize:
    # that premultiplies by itself (through RGBa, in 8 bits), and premultiplying before it too
    # brightened every anti-aliased edge by 1/alpha, a pale fringe round each piece
    a = np.clip(resize_f(alpha, size, Image.LANCZOS), 0, 1)[..., None]
    pc = np.stack([resize_f(P[..., i] * alpha, size, Image.LANCZOS) for i in range(3)], -1)
    piece = np.dstack([np.where(a > 1e-3, pc / np.maximum(a, 1e-3), 0), a * 255])
    # normals: area-averaged, weighted by coverage, renormalised; flat where nothing shows
    wa = resize_f(alpha, size)
    v = np.stack([resize_f(nd[..., i] * alpha, size) for i in range(3)], -1) / np.maximum(wa[..., None], 1e-4)
    v = np.where(wa[..., None] > 1e-4, v, [0, 0, 1])
    v /= np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9
    # the material, weighted by coverage like the normals, so the clear surround's class (whichever lies
    # nearest black) doesn't bleed into the rim's edge; clear surround: (128, 128, 255), the probe's flat texel
    m = np.where(wa > 1e-4, resize_f(mat * alpha, size) / np.maximum(wa, 1e-4), 1.0)
    normal = np.dstack([(1 - v[..., 0]) / 2 * 255, (1 + v[..., 1]) / 2 * 255, m * 255])
    return piece, normal

# ---------------------------------------------------------------- paper

def build_paper():
    img = np.asarray(Image.open(os.path.join(ART, 'paper.png')).convert('RGB'), np.float64)
    H, W = img.shape[:2]
    # flatten the painted light: divide by the luminance's broad blur (a quarter of the width), keep its mean
    lin = srgb_to_lin(img)
    Y = lin @ np.array([0.2126, 0.7152, 0.0722])
    small = np.asarray(Image.fromarray(Y.astype(np.float32), 'F').resize((W // 8, H // 8), Image.BOX), np.float64)
    broad = gblur(small, W / 8 / 8)
    broad = np.asarray(Image.fromarray(broad.astype(np.float32), 'F').resize((W, H), Image.BILINEAR), np.float64)
    flat = lin_to_srgb(lin * (broad.mean() / broad)[..., None])
    # the 330 x 430 pt sheet at 3x, cropped from the middle of the 3:4 stock
    w3, h3 = PAPER_PT[0] * 3, PAPER_PT[1] * 3
    src_h = int(round(h3 * W / w3)); top = (H - src_h) // 2
    sheet = np.asarray(Image.fromarray(np.round(flat[top:top + src_h]).astype(np.uint8)).resize((w3, h3), Image.LANCZOS), np.float64)
    # the band between the caps wraps into itself, and the bottom cap starts as the band does, so a
    # whole number of bands between the caps leaves no seam (a part band leaves one faint line)
    y0, y1 = PAPER_CAPS_PT[0] * 3, h3 - PAPER_CAPS_PT[1] * 3
    F = 36
    ramp = ((np.arange(F) + 0.5) / F)[:, None, None]
    out = sheet.copy()
    out[y1 - F:y1] = sheet[y1 - F:y1] * (1 - ramp) + sheet[y0 - F:y0] * ramp
    out[y1:y1 + F] = sheet[y0:y0 + F] * (1 - ramp) + sheet[y1:y1 + F] * ramp
    return out

# ---------------------------------------------------------------- main

def check():
    """Read back what was written: every image set 3x only, lossless, its template-rendering intent
    original; the folder a namespace; every piece and normal map the size its class says, the normal
    maps opaque RGB with the flat (128, 128, 255) at texel (1, 1), which the shader reads; the paper
    at 3x its points; nothing else in the folder."""
    with open(os.path.join(CATALOG, 'Contents.json')) as f:
        assert json.load(f)['properties'] == {'provides-namespace': True}
    expected = {'paper'}
    for name, (kind, *_rest) in PIECES.items():
        field = None
        for suffix, px, _ in CLASSES[kind]:
            expected |= {f'{name}-{suffix}', f'{name}-{suffix}-n'}
            n = Image.open(os.path.join(CATALOG, f'{name}-{suffix}-n.imageset', f'{name}-{suffix}-n.png'))
            p = Image.open(os.path.join(CATALOG, f'{name}-{suffix}.imageset', f'{name}-{suffix}.png'))
            assert n.mode == 'RGB' and n.size == (px, px) and p.mode == 'RGBA' and p.size == (px, px), (name, suffix)
            assert n.getpixel((1, 1)) == (128, 128, 255), (name, suffix, n.getpixel((1, 1)))
            if name in FIELD_ONLY:
                # The fix holds: every texel with enamel weight (B under 128) lies in the field's
                # outline, as this map has it or as the largest class's map (the first) has it,
                # scaled to this size. This map's own outline holds its field's edge; the larger
                # map's holds where an emblem cuts a small field in two (Overland's hill at S, which
                # leaves the hill and its road outside the S map's own outline).
                en = np.asarray(n)[:, :, 2] < 128
                own = outline(en)
                if field is None:
                    field = own.astype(np.float64)
                stray = en & ~own & ~(resize_f(field, px) > 0)
                assert not stray.any(), (name, suffix, int(stray.sum()))
    sets = {d[:-len('.imageset')] for d in os.listdir(CATALOG) if d.endswith('.imageset')}
    assert sets == expected, sorted(sets ^ expected)
    assert sorted(os.listdir(CATALOG)) == sorted([s + '.imageset' for s in sets] + ['Contents.json'])
    for name in sets:
        with open(os.path.join(CATALOG, name + '.imageset', 'Contents.json')) as f:
            c = json.load(f)
        assert c['images'] == [{'filename': name + '.png', 'idiom': 'universal', 'scale': '3x'}], name
        assert c['properties'] == {'compression-type': 'lossless', 'template-rendering-intent': 'original'}, name
    paper = Image.open(os.path.join(CATALOG, 'paper.imageset', 'paper.png'))
    assert paper.mode == 'RGB' and paper.size == (PAPER_PT[0] * 3, PAPER_PT[1] * 3), paper.size
    return len(sets)

def main():
    if os.path.isdir(CATALOG):
        shutil.rmtree(CATALOG)
    os.makedirs(CATALOG)
    with open(os.path.join(CATALOG, 'Contents.json'), 'w') as f:
        json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': True}}, f, indent=2)
        f.write('\n')
    rows = []
    for name, (kind, subject, enamel, finish) in PIECES.items():
        P, alpha, nd, mat, fit = build_piece(name, enamel, finish)
        classes = []
        for suffix, px, min_pt in CLASSES[kind]:
            piece, normal = sizes_for(P, alpha, nd, mat, px)
            image_set(CATALOG, f'{name}-{suffix}', lambda p: write_png(piece, p, 'RGBA'))
            image_set(CATALOG, f'{name}-{suffix}-n', lambda p: write_png(normal, p, 'RGB'))
            classes.append(f'.init(suffix: "{suffix}", pixels: {px}, fromPoints: {min_pt})')
        rows.append(f'        {subject}: Entry(name: "{name}", finish: .{finish},\n'
                    f'                         classes: [{", ".join(classes)}],\n'
                    f'                         giltFit: [{", ".join(f"{v:.5f}" for v in fit)}]),')
        print(f'{name}: {", ".join(f"{s}{p}" for s, p, _ in CLASSES[kind])}; gilt fit a {np.round(fit[:3], 4)} b {np.round(fit[3:], 4)}')
    paper = build_paper()
    image_set(CATALOG, 'paper', lambda p: write_png(paper, p, 'RGB'))
    print('checked', check(), 'image sets')
    swift = ('// Generated by design/art/tools/catalog.py from design/art/. Don\'t edit it: change the\n'
             '// script or the set and run it again (design/art/README.md, "Into the app").\n\n'
             'extension KeepsakeArt {\n'
             '    /// The generated pieces in Assets.xcassets/Keepsakes. Scapa Flow has none: it stays code-drawn.\n'
             '    /// `giltFit` is the gilt\'s diffuse under the light the set was painted in (azimuth 346°, at\n'
             '    /// the studio light\'s height, 44°), linear: a.r, a.g, a.b, b.r, b.g, b.b in\n'
             '    /// D = a + b·max(0, N·L_painted).\n'
             '    static let catalog: [Subject: Entry] = [\n' + '\n'.join(rows) + '\n    ]\n\n'
             f'    /// The paper: {PAPER_PT[0]} x {PAPER_PT[1]} pt at 3x; the band between the caps tiles.\n'
             f'    static let paperCaps: (top: Double, bottom: Double) = ({PAPER_CAPS_PT[0]}, {PAPER_CAPS_PT[1]})\n'
             '}\n')
    os.makedirs(os.path.dirname(SWIFT), exist_ok=True)
    with open(SWIFT, 'w', encoding='utf-8') as f:
        f.write(swift)
    print('wrote', CATALOG, 'and', SWIFT)

if __name__ == '__main__':
    main()
