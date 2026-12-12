"""Northern Waters: bring the shield's brass rim back to its sisters' width (Charted Waters, Old Hand),
the piece and its normal map together, pixel for pixel.

  python3 -I -B design/art/tools/fixes/northernWaters.py v2/northernWaters.png v2/northernWaters-n.png OUT NORMAL_OUT

From the repo root, on the finished piece and its normal map before `opaque` (design/art/README.md, Rebuilding;
they are design/art/pins/ and normals/ as of commit e0425a1). Not on today's pins/: they are already fixed.

Measured, not assumed. The three shields share one silhouette, and across the rim each has the same
parts, outward to inward: a rounded outer bevel, a flat brushed face, a groove, a raised bead, then
the enamel. Northern Waters' bevel is about 2 px wider and its face about 13 px wider than the
sisters'; its groove and bead are the same width as theirs. So the rim is not scaled as a whole.
Along every normal of the outline the cross-section is remapped through its own landmarks (the
bevel's middle, the bead's outer and inner flanks, the enamel's edge, read off the normal map and
the colour) onto the sisters' landmarks at the same place round the outline (TARGET, measured from
them): the bevel takes up its 2 px, the groove and bead move outward whole, and the enamel's edge
(its shadow against the bead) moves out with the bead.

The face can't be squeezed without making its brushing finer than the sisters' (both have the same
brush spacing). So only its broad tone (wear, the darkening toward the groove; broader than about
5 px) is squeezed with the rest, and everything finer, its brushing, is carried at full size from
either side: from the bevel's side for the outer part, from the groove's side for the inner part,
so each meets the bevel and the groove's lip as it did. A strip of brushing is left out instead of
squeezed. (Second pass, after review of the first:)
- Nothing on the face is resampled between pixels: each side's brushing is a whole-pixel copy of the
  piece's own, the shift nearest the exact move across the brush lines (within 0.3 px) and free
  along them, held over long stretches of the rim and handed over between stretches gradually.
  Over the bevel's foot and the groove's lip, where the colour stays the remap's own, the finest
  band (under 0.8 px) is put back from the same copies. So the brushing is as sharp as the piece's.
- The two sides do not meet on a line: they are handed over across the middle half of the face,
  band by band in quadrature with their measured correlation where they meet, so the brushing keeps
  its strength through it. The stripe is regular (about two pixels), so the bevel side's copy is
  chosen to be in step with the groove side's where they meet. Where a stray scratch crosses the
  face, both sides carry it a few pixels apart, so the hand-over slides toward one edge there and
  one side shows it whole.

The strip freed inside the bead becomes enamel. Next to the bead the piece's own enamel moves out
with it whole, its shadow against the bead and all. Past that the enamel is rebuilt from three parts
measured on the piece: its open level, the shadow the bead casts on it (a profile by depth from the
edge, measured all round the rim), and its own grain. The level and the bead's shadow are laid
where the new edge puts them; the old shadow's long faint tail is lifted. The grain is carried from
where the bead's move takes it, easing back to where it was over about six times the move, so it is
stretched a little and evenly (never cut, never doubled). The saltire's own soft shadow on the
enamel round it stays where it is, and the grain's move is held off the saltire (to about a third
of the distance to it). Between the bead and the saltire's arm ends there isn't room for
that, so there the grain is a copy of the piece's own enamel from a little way along the rim (the
patch shifted whole, never stretched), faded in and out at full strength. Fine grain softened by sampling between pixels is given back its measured strength.

At the peak and the tip the two sides are mirror images, and the remap along each normal meets
itself in a clean mitre (moves are made along a broad average of the normals, so the enamel there
moves as one, straight along the bisector). At the two top corners the side and the top are not
the same width, so there each pixel is placed by its distance from the side and its distance from
the top separately, each through that arm's own landmarks; the corner's inner angle moves out
diagonally and the face's mitre with it. Where one arm's move would cut across the other arm's
brass, it is eased out along that arm instead, along its brushing.

Every move is made on the normal map too, with the same sources and the same weights (in-plane
components carried as they are: the sisters' bevels reach the same tilt in their narrower width).
Alpha is not touched. The saltire and the 2 px round it are left exactly as they are.
"""
import os, sys, numpy as np
from PIL import Image, ImageFilter, ImageDraw

SIZE = 1024
FLAT = np.array([128, 128, 255], np.float32)


# -- the art tools' own helpers (design/art/tools: finish.py, post.py), copied so this stands alone

def hex_rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def srgb_to_lin(c):
    c = c / 255.0; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_lab(rgb):
    lin = srgb_to_lin(rgb)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], np.float32)
    xyz = lin @ M.T / np.array([0.95047, 1.0, 1.08883], np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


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


def cubic(src, xs, ys):
    """Bicubic (Catmull-Rom) sample of an H x W x C float array at float pixel-index coordinates,
    edges clamped."""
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


def enamel_of(P, hint):
    """The enamel's colour as it stands in the piece: the pixels near the palette's colour."""
    c = SIZE / 2
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    rho = np.hypot(gx - c, gy - c); lab = to_lab(P[..., :3])
    h = to_lab(hex_rgb(hint)[None])[0]
    near = (np.linalg.norm(lab - h, axis=-1) < 14) & (P[..., 3] > 250) & (rho < 430)
    return lab[near].mean(0)

nan = np.nan
HINT = '#1D4F91'
NB = 260          # bins round the outline (10 px each), from the top centre, clockwise
EDGE = 24.0       # how far in from the bead the enamel is moved with it, shadow and all (px) ...
EDGE_NEAR = 12.0  # ... and next to the saltire, whose own soft shadow on the enamel stays where it is
TAIL = 30.0       # how far the enamel's shadow against the bead fades out altogether (px)
RAMP = 140.0      # at the top corners: how far along an arm the other arm's move is eased out
KL = 6.0          # past the moved strip, the enamel's grain eases back to where it was over KL x the move
LMIN = 24.0       # ... and never over less than this (px)
KAPPA = 0.35      # toward the saltire, the grain's move is held to this fraction of the distance from it
JLO = 0.5         # stretched more than 1 / JLO, the enamel's grain is copied from a little way along the rim
LVL_S = (5.0, 10.0, 20.0)  # the face's tone, squeezed with the rim: broader than this; everything finer is carried whole
XW = 0.5          # the face's two brushings are handed over across this fraction of its width, in its middle
XW_MIN = 0.25     # ... and never across less (about 9 px), where it slides toward an edge about a stray scratch
XC = (0.14, 0.27, 0.5, 0.73, 0.86)  # where across the face the hand-over may sit
XK, XMU, XT = 4.0, 0.02, 0.01      # ... showing a scratch twice counts XK; sliding off the middle costs XMU (c - 0.5)^2; softness
SN, ST = 0.3, 3.0 # whole-pixel copies: how far a copy may stray from the exact move across the brush lines, and along them (px)
SS, SWT = 10.0, 2.5  # ... the scale over which one copy is chosen, and the width of the hand-over between copies (px)
RHO_S = 6.0       # the scale over which the two sides' copies are compared where they meet (px)
COH, SN_A = 3.0, 0.45  # how much being in step counts in choosing the bevel side's copy, and its tolerance across the lines (px)
EDGE_IN, EDGE_RAMP = 0.25, 2.0  # the whole-pixel copies start this far inside the face's edges, over this (px, as it was)

# The sisters' landmarks in each bin round the outline (px in from the outline): bevel middle, bead
# outer flank, bead inner flank, enamel edge; the mean of Charted Waters and Old Hand, measured by
# landmarks() below on their own pieces. nan where the cross-section isn't one profile (corners).
TARGET = np.array([
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, 5.2, 52.9, 61.2, 66.2,
    5.6, 53.0, 61.1, 66.4, 5.6, 52.8, 60.8, 65.9,
    5.6, 52.5, 60.5, 65.7, 5.6, 52.3, 60.2, 65.5,
    5.6, 52.0, 59.8, 65.1, 5.5, 51.7, 59.5, 64.5,
    5.6, 51.4, 59.3, 64.7, 5.5, 51.1, 58.9, 64.3,
    5.6, 50.8, 58.5, 63.9, 5.7, 50.5, 58.2, 63.6,
    5.5, 50.1, 57.8, 63.1, 5.6, 49.8, 57.3, 62.9,
    5.6, 49.5, 57.0, 62.6, 5.7, 49.1, 56.7, 62.3,
    5.6, 48.8, 56.4, 61.9, 5.7, 48.4, 55.9, 61.1,
    5.5, 48.0, 55.5, 61.0, 5.9, 48.0, 55.5, 61.1,
    5.4, 47.2, 54.8, 60.5, 5.5, 47.1, 54.6, 60.0,
    5.6, 47.0, 54.4, 60.2, 5.7, 46.8, 54.4, 60.1,
    5.9, 46.9, 54.4, 59.1, 5.9, 46.7, 54.3, 59.8,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, 6.0, 50.0, 58.9, 64.5,
    6.0, 49.9, 58.8, 64.0, 6.3, 50.3, 59.2, 64.5,
    6.3, 50.3, 59.2, 64.5, 6.2, 50.3, 59.2, 64.5,
    6.2, 50.3, 59.1, 64.5, 6.1, 50.2, 59.1, 64.5,
    6.1, 50.2, 59.0, 64.5, 6.0, 50.1, 59.0, 64.5,
    6.0, 50.0, 58.9, 64.5, 5.9, 50.0, 58.9, 64.5,
    5.9, 49.9, 58.8, 64.5, 5.9, 49.9, 58.8, 64.5,
    5.8, 49.9, 58.7, 64.5, 5.8, 49.8, 58.7, 64.5,
    5.8, 49.8, 58.7, 64.5, 5.8, 49.8, 58.7, 64.5,
    5.8, 49.8, 58.7, 64.5, 5.8, 49.7, 58.7, 64.5,
    5.8, 49.7, 58.7, 64.5, 5.8, 49.7, 58.7, 64.5,
    5.9, 49.7, 58.7, 64.5, 6.0, 49.8, 58.8, 64.5,
    6.1, 49.8, 58.9, 64.5, 6.2, 49.8, 59.0, 64.5,
    6.4, 49.9, 59.1, 64.5, 6.5, 49.8, 59.1, 64.3,
    6.5, 49.7, 58.9, 64.0, 6.2, 49.2, 58.4, 64.0,
    6.3, 49.2, 58.4, 63.9, 6.3, 48.9, 58.4, 63.9,
    6.3, 48.8, 58.0, 63.5, 6.2, 48.5, 57.9, 63.5,
    6.3, 48.4, 57.7, 63.4, 6.2, 48.0, 57.5, 63.4,
    6.2, 47.8, 57.4, 63.1, 6.1, 47.8, 57.4, 62.9,
    6.2, 47.6, 57.4, 63.0, 6.3, 47.5, 57.3, 63.0,
    6.3, 47.6, 57.3, 62.8, 6.3, 47.5, 57.2, 62.7,
    6.2, 47.5, 57.2, 63.1, 6.4, 47.6, 57.1, 62.9,
    6.5, 47.6, 57.1, 63.0, 6.4, 47.7, 57.4, 63.2,
    6.4, 47.8, 57.4, 63.0, 6.4, 47.9, 57.3, 63.2,
    6.3, 47.9, 57.4, 63.1, 6.4, 48.1, 57.6, 63.4,
    6.4, 48.1, 57.6, 63.4, 6.5, 48.1, 57.5, 63.4,
    6.4, 48.2, 57.5, 63.2, 6.4, 48.2, 57.5, 63.4,
    6.5, 48.3, 57.6, 63.4, 6.5, 48.3, 57.6, 63.4,
    6.5, 48.4, 57.4, 63.3, 6.4, 48.4, 57.7, 63.5,
    6.7, 48.5, 57.6, 63.4, 6.5, 48.5, 57.6, 63.5,
    6.5, 48.6, 57.7, 63.3, 6.6, 48.6, 57.8, 63.5,
    6.5, 48.7, 57.9, 63.5, 6.3, 48.8, 58.0, 63.6,
    6.4, 49.0, 58.2, 63.6, 6.5, 49.1, 58.2, 64.0,
    6.4, 49.3, 58.4, 64.0, 6.4, 49.5, 58.5, 64.2,
    6.5, 49.6, 58.6, 64.3, 6.6, 49.7, 58.7, 64.5,
    6.5, 49.8, 58.8, 64.5, 6.4, 49.9, 58.9, 64.6,
    6.5, 50.1, 59.0, 64.6, 6.5, 50.1, 59.2, 64.8,
    6.4, 50.2, 59.3, 64.8, 6.3, 50.3, 59.3, 65.0,
    6.4, 50.5, 59.4, 65.0, 6.4, 50.7, 59.6, 65.0,
    6.4, 50.8, 59.7, 65.4, 6.3, 51.1, 59.9, 65.4,
    6.3, 51.3, 60.1, 65.5, 6.2, 51.5, 60.3, 65.7,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    5.8, 50.8, 60.6, 65.0, 5.8, 51.3, 60.5, 65.6,
    5.9, 51.1, 60.1, 65.5, 5.9, 50.7, 59.8, 65.3,
    5.9, 50.5, 59.6, 64.9, 5.9, 50.2, 59.4, 64.7,
    5.9, 49.8, 59.1, 64.5, 5.8, 49.6, 59.0, 64.2,
    5.8, 49.4, 58.7, 64.0, 5.9, 49.3, 58.7, 64.0,
    5.9, 49.1, 58.4, 63.8, 5.7, 48.9, 58.4, 63.6,
    6.0, 48.8, 58.2, 63.5, 6.0, 48.7, 58.1, 63.3,
    6.0, 48.6, 58.1, 63.2, 6.0, 48.4, 57.9, 63.1,
    6.0, 48.3, 57.7, 63.1, 6.0, 48.1, 57.7, 63.0,
    6.0, 47.9, 57.5, 62.9, 6.0, 47.7, 57.4, 62.7,
    6.2, 47.6, 57.2, 62.5, 6.1, 47.4, 57.2, 62.4,
    6.2, 47.3, 57.0, 62.4, 6.1, 47.1, 57.0, 62.1,
    6.1, 47.1, 56.8, 62.0, 6.3, 47.2, 56.8, 62.2,
    6.2, 47.1, 56.9, 62.1, 6.3, 47.1, 56.9, 62.0,
    6.1, 47.1, 56.8, 62.0, 6.1, 47.1, 56.8, 62.0,
    6.2, 47.2, 56.9, 62.2, 6.3, 47.2, 57.0, 62.2,
    6.4, 47.2, 57.0, 62.4, 6.4, 47.3, 57.0, 62.3,
    6.5, 47.2, 57.1, 62.3, 6.5, 47.1, 57.1, 62.4,
    6.5, 47.2, 57.0, 62.3, 6.6, 47.1, 56.9, 62.2,
    6.6, 47.0, 57.0, 62.2, 6.7, 47.2, 57.0, 62.2,
    6.6, 47.2, 57.0, 62.3, 6.5, 47.2, 57.1, 62.2,
    6.6, 47.3, 57.1, 62.4, 6.6, 47.5, 57.1, 62.5,
    6.5, 47.5, 57.2, 62.6, 6.4, 47.6, 57.5, 62.9,
    6.4, 47.9, 57.7, 63.0, 6.7, 48.1, 57.8, 63.1,
    6.6, 48.3, 58.0, 63.2, 6.7, 48.5, 58.2, 63.6,
    6.8, 48.8, 58.5, 63.9, 6.7, 48.8, 58.6, 63.8,
    6.8, 49.1, 58.7, 63.8, 6.7, 49.3, 58.8, 64.0,
    6.7, 49.4, 59.0, 64.1, 6.7, 49.6, 59.2, 64.5,
    6.5, 49.6, 59.1, 64.5, 6.4, 49.6, 59.1, 64.5,
    6.4, 49.5, 59.0, 64.5, 6.3, 49.5, 59.0, 64.5,
    6.3, 49.5, 59.0, 64.5, 6.3, 49.6, 59.1, 64.5,
    6.3, 49.6, 59.1, 64.5, 6.3, 49.6, 59.1, 64.5,
    6.3, 49.7, 59.1, 64.5, 6.3, 49.7, 59.1, 64.5,
    6.3, 49.7, 59.1, 64.5, 6.4, 49.7, 59.2, 64.5,
    6.5, 49.8, 59.2, 64.5, 6.5, 49.8, 59.2, 64.5,
    6.5, 49.9, 59.3, 64.5, 6.5, 49.9, 59.3, 64.5,
    6.6, 49.9, 59.4, 64.5, 6.7, 50.0, 59.4, 64.5,
    6.6, 49.9, 59.3, 64.4, 6.3, 49.5, 59.0, 64.0,
    6.3, 49.6, 59.0, 64.0, 6.3, 49.6, 59.0, 64.0,
    6.4, 49.7, 59.1, 64.5, 6.6, 49.8, 59.1, 64.5,
    6.6, 49.8, 59.1, 64.5, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
    6.0, 48.2, 56.1, 61.7, 5.8, 48.2, 56.1, 61.7,
    6.1, 48.6, 56.4, 62.2, 5.8, 48.6, 56.4, 62.0,
    5.7, 48.6, 56.3, 62.0, 5.8, 48.9, 56.6, 62.0,
    5.9, 49.1, 56.7, 62.5, 5.7, 49.1, 56.8, 62.1,
    5.8, 49.2, 56.9, 62.7, 5.7, 49.4, 57.1, 63.0,
    5.7, 49.6, 57.3, 62.6, 5.8, 49.7, 57.4, 62.8,
    5.6, 50.0, 57.7, 62.9, 5.7, 50.4, 57.8, 63.0,
    5.7, 50.5, 58.0, 63.5, 5.6, 50.8, 58.2, 63.4,
    5.7, 51.0, 58.6, 63.2, 5.7, 51.2, 58.8, 63.5,
    5.7, 51.6, 59.1, 64.1, 5.7, 51.8, 59.4, 64.0,
    5.9, 52.1, 59.6, 65.0, 5.8, 52.4, 60.0, 64.6,
    5.8, 52.6, 60.3, 64.9, 5.9, 52.9, 60.7, 65.1,
    5.8, 53.1, 61.0, 66.2, nan, nan, nan, nan,
    nan, nan, nan, nan, nan, nan, nan, nan,
]).reshape(-1, 4)


def load(p):
    return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)


def outline(alpha, n=4096, thr=127.5):
    """The silhouette's half-alpha outline as a closed polygon found along n rays from its middle
    (the shield is star-shaped about it), clockwise from the top, its pixel noise smoothed off."""
    ys, xs = np.where(alpha > thr); c = (xs.mean() + 0.5, ys.mean() + 0.5)
    th = np.arange(n) * 2 * np.pi / n; rr = np.arange(200, 520, 0.25)
    X = c[0] + np.sin(th)[:, None] * rr[None] - 0.5; Y = c[1] - np.cos(th)[:, None] * rr[None] - 0.5
    a = sample(alpha[..., None], X, Y)[..., 0]
    inside = a > thr
    last = inside.shape[1] - 1 - np.argmax(inside[:, ::-1], 1)
    i0 = np.clip(last, 0, len(rr) - 2)
    a0 = a[np.arange(n), i0]; a1 = a[np.arange(n), i0 + 1]
    r = rr[i0] + np.clip((a0 - thr) / np.maximum(a0 - a1, 1e-6), 0, 1) * 0.25
    k = np.arange(-4, 5); g = np.exp(-0.5 * (k / 1.5) ** 2); g /= g.sum()
    r = sum(g[i] * np.roll(r, -k[i]) for i in range(len(k)))
    return np.stack([c[0] + np.sin(th) * r, c[1] - np.cos(th) * r], -1)


def seg_dist(A, B, s0, mask_px, tile=32, reach=150, closed_len=None):
    """For the pixels in mask_px: distance to the segments A->B, the nearest point's arc length
    (s0 at each segment's start), and the unit vector from that point to the pixel."""
    AB = B - A; L2 = (AB ** 2).sum(1); seglen = np.sqrt(L2)
    D = np.full((SIZE, SIZE), 1e3, np.float32); S = np.zeros((SIZE, SIZE), np.float32)
    U = np.zeros((SIZE, SIZE, 2), np.float32)
    lo = np.minimum(A, B); hi = np.maximum(A, B)
    for ty in range(0, SIZE, tile):
        for tx in range(0, SIZE, tile):
            m = mask_px[ty:ty + tile, tx:tx + tile]
            if not m.any(): continue
            yy, xx = np.where(m); px = np.stack([xx + tx + 0.5, yy + ty + 0.5], -1)
            r = reach
            while True:
                # every segment that could be nearest (widened until the nearest found is well within)
                sel = (hi[:, 0] > tx - r) & (lo[:, 0] < tx + tile + r) & (hi[:, 1] > ty - r) & (lo[:, 1] < ty + tile + r)
                if sel.any():
                    a, ab, l2 = A[sel], AB[sel], L2[sel]
                    t = np.clip(((px[:, None, :] - a[None]) * ab[None]).sum(-1) / np.maximum(l2[None], 1e-9), 0, 1)
                    q = a[None] + t[..., None] * ab[None]
                    d2 = ((px[:, None, :] - q) ** 2).sum(-1)
                    j = d2.argmin(1); k = np.arange(len(px)); d = np.sqrt(d2[k, j]); qq = q[k, j]
                    if d.max() < r - tile * 1.5: break
                if r >= 2 * SIZE: break
                r *= 2
            if not sel.any(): continue
            D[yy + ty, xx + tx] = d
            S[yy + ty, xx + tx] = s0[sel][j] + t[k, j] * seglen[sel][j]
            U[yy + ty, xx + tx] = (px - qq) / np.maximum(d, 1e-6)[:, None]
    return D, S, U


def crossing(prof, t0, t1, level, rising):
    for i in range(max(int(t0), 0), min(int(t1), len(prof) - 1)):
        a, b = prof[i], prof[i + 1]
        if (rising and a < level <= b) or ((not rising) and a > level >= b):
            return i + (level - a) / (b - a) + 0.5
    return np.nan


def landmarks(P, N, D, S, U, tot, inside):
    """The rim's landmarks in each bin round the outline, from the mean cross-section there: the
    outer bevel's middle (the normal's inward tilt back up through -0.5), the bead's outer flank
    (down through -0.4 after the face), its inner flank (up through +0.4), the enamel's edge (half
    the pixels at that depth enamel-coloured). nan where the bin doesn't hold one clean profile."""
    NT = 110
    nx = 1 - 2 * N[..., 0] / 255; ny = 2 * N[..., 1] / 255 - 1
    nin = nx * U[..., 0] - ny * U[..., 1]
    en = enamel_of(P, HINT); isen = (np.linalg.norm(to_lab(P[..., :3]) - en, axis=-1) < 12).astype(np.float32)
    sel = inside & (D < NT)
    idx = ((S[sel] / tot * NB).astype(int) % NB) * NT + D[sel].astype(int)
    cnt = np.bincount(idx, minlength=NB * NT).reshape(NB, NT)
    def avg(v):
        a = np.bincount(idx, v[sel], NB * NT).reshape(NB, NT) / np.maximum(cnt, 1)
        for b in range(NB):
            ok = cnt[b] > 0
            if ok.sum() > 2: a[b] = np.interp(np.arange(NT), np.where(ok)[0], a[b, ok])
        return a
    pn, pe = avg(nin), avg(isen)
    out = np.full((NB, 4), np.nan)
    for b in range(NB):
        if (cnt[b, 2:100] > 0).sum() < 80: continue
        a1 = crossing(pn[b], 1, 20, -0.5, True)
        a2 = crossing(pn[b], 25, 100, -0.4, False)
        a3 = crossing(pn[b], a2 + 1, 105, 0.4, True) if a2 == a2 else np.nan
        a4 = crossing(pe[b], a3 if a3 == a3 else 30, 108, 0.5, True)
        out[b] = a1, a2, a3, a4
    return out


def smooth_along(v, sigma, circular):
    k = np.arange(-int(4 * sigma), int(4 * sigma) + 1); g = np.exp(-0.5 * (k / sigma) ** 2); g /= g.sum()
    n = len(v)
    if circular:
        return np.array([np.dot(g, v[(i + k) % n]) for i in range(n)])
    return np.array([np.dot(g, v[np.clip(i + k, 0, n - 1)]) for i in range(n)])


def bridged(tab, sigma=1.5):
    """Gaps bridged round the circle (for the peak and the tip, mirror images either side), smoothed."""
    n = len(tab); out = tab.copy(); idx = np.arange(n)
    for j in range(tab.shape[1]):
        v = tab[:, j]; ok = ~np.isnan(v)
        f = np.interp(idx, np.r_[idx[ok] - n, idx[ok], idx[ok] + n], np.r_[v[ok], v[ok], v[ok]])
        out[:, j] = smooth_along(f, sigma, True)
    return out


def held(tab, b0, b1, sigma=1.5):
    """One arm's table, bins b0 to b1 round the circle: its gaps held at the nearest bin of the same
    arm (never bridged across the corner to the other arm), smoothed along the arm only."""
    n = len(tab); bins = np.arange(b0, b1 + 1) % n
    sub = tab[bins]; out = np.empty_like(sub); idx = np.arange(len(bins))
    for j in range(tab.shape[1]):
        v = sub[:, j]; ok = ~np.isnan(v)
        out[:, j] = smooth_along(np.interp(idx, idx[ok], v[ok]), sigma, False)
    full = np.full_like(tab, np.nan); full[bins] = out
    return full


def lookup(tab, s, tot):
    n = len(tab); x = s / tot * n - 0.5
    i0 = np.floor(x).astype(int); f = (x - i0)[..., None]
    return tab[i0 % n] * (1 - f) + tab[(i0 + 1) % n] * f


def norm_blur(v, w, sigmas):
    """v spread from where w is set to everywhere, nearest scales first (as post.fill_enamel)."""
    w = w.astype(np.float32)
    out = np.zeros(w.shape + v.shape[2:], np.float32); have = np.zeros(w.shape, bool)
    for s in sigmas:
        kw = gblur(w, s); num = gblur(v * w[..., None], s) if v.ndim == 3 else gblur(v * w, s)
        ok = (kw > 0.02) & ~have
        q = num / np.maximum(kw, 1e-6)[..., None] if v.ndim == 3 else num / np.maximum(kw, 1e-6)
        out[ok] = q[ok]; have |= ok
    return out


def dist_from(mask, maxd):
    """Distance from a mask, up to maxd: octagonal steps (square and cross in turn), within a few
    per cent of the true distance in every direction."""
    d = np.full(mask.shape, float(maxd), np.float32); d[mask] = 0
    m = mask.copy()
    for k in range(1, maxd):
        n = m.copy()
        n[1:] |= m[:-1]; n[:-1] |= m[1:]; n[:, 1:] |= m[:, :-1]; n[:, :-1] |= m[:, 1:]
        if k % 2 == 0:
            n[1:, 1:] |= m[:-1, :-1]; n[1:, :-1] |= m[:-1, 1:]; n[:-1, 1:] |= m[1:, :-1]; n[:-1, :-1] |= m[1:, 1:]
        d[n & ~m] = k
        m = n
    return d


def _ramp_table(a=0.25, n=2001):
    """1 -> 0 over [0, 1]: smooth at both ends, and as straight as it can be between, so the grain it
    carries is stretched as little and as evenly as possible."""
    x = np.linspace(0, 1, n)
    s = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
    w = np.minimum(s(x / a), s((1 - x) / a))
    c = np.r_[0, np.cumsum((w[1:] + w[:-1]) / 2)]
    return x, 1 - c / c[-1]
RX, RY = _ramp_table()


def ramp(x):
    return np.interp(x, RX, RY)


class Profile:
    """One arm's remap across the rim, per pixel: from the piece's landmarks (n1..n4) to the
    sisters' (t1..t4). f: where a pixel at depth t takes its colour from; g: where it takes the
    face's brushing from, at full size, from the bevel's side or the groove's."""
    def __init__(self, n, t, edge=EDGE):
        self.n1, self.n2, self.n3, self.n4 = n
        self.t1, self.t2, self.t3, self.t4 = t
        s12 = (self.n2 - self.n1) / np.maximum(self.t2 - self.t1, 1e-3)
        self.f0n, self.f1n = self.n1 + 6.0, self.n2 - 4.0           # the face: bevel's foot to groove's lip
        self.f0t, self.f1t = self.t1 + 6.0 / s12, self.t2 - 4.0 / s12
        self.shift = self.n4 - self.t4                              # how far the bead moves out
        self.edge = edge
        self.tj = self.n4 + edge                                    # untouched from here in
        self.kO = [self.t1, self.f0t, self.f1t, self.t2, self.t3, self.t4]
        self.kS = [self.n1, self.f0n, self.f1n, self.n2, self.n3, self.n4]

    def f(self, t):
        xs = [np.zeros_like(t)] + self.kO; ys = [np.zeros_like(t)] + self.kS
        out = t - xs[-1] + ys[-1]
        for i in range(len(xs) - 1, 0, -1):
            a, b, fa, fb = xs[i - 1], xs[i], ys[i - 1], ys[i]
            out = np.where(t < b, fa + (t - a) * (fb - fa) / np.maximum(b - a, 1e-3), out)
        return out

    def g(self, t, base=None, side=None):
        """Where the face's brushing is carried from at full size: from the bevel's side (side 0,
        continuous with the bevel at the face's outer edge) or from the groove's side (side 1,
        continuous with the groove's lip at its inner edge). Off the face, f (or base)."""
        src = self.f0n + (t - self.f0t) if side == 0 else self.f1n - (self.f1t - t)
        return np.where((t > self.f0t) & (t < self.f1t), src, self.h(t) if base is None else base)

    def h(self, t, L=None):
        """f, with the move eased back to nothing past the moved strip (over L, by default KL x the
        move), so the enamel there is stretched a little instead of cut."""
        L = self.L if L is None else L
        x = np.clip((t - (self.t4 + self.edge)) / L, 0, 1)
        return np.where(t < self.t4 + self.edge, self.f(t), t + self.shift * ramp(x))

    @property
    def L(self):
        return np.maximum(KL * np.abs(self.shift), LMIN)

    @property
    def reach(self):
        """How deep (new depth) anything is moved at all."""
        return self.t4 + self.edge + np.maximum(self.L, 0) + 2


def march(D, x, y, vx, vy, depth, iters=8):
    """From each (x, y), along (vx, vy), to where the distance from the outline is `depth`."""
    lam = depth - sample(D[..., None], x - 0.5, y - 0.5)[..., 0]
    for _ in range(iters):
        px, py = x + lam * vx, y + lam * vy
        d = sample(D[..., None], px - 0.5, py - 0.5)[..., 0]
        dp = sample(D[..., None], px + 0.5 * vx - 0.5, py + 0.5 * vy - 0.5)[..., 0]
        dm = sample(D[..., None], px - 0.5 * vx - 0.5, py - 0.5 * vy - 0.5)[..., 0]
        lam = lam + (depth - d) / np.maximum(dp - dm, 0.3)
    return x + lam * vx, y + lam * vy


def solve2(Fu, Fv, x, y, tu, tv, iters=10):
    """The point where the two distance fields read (tu, tv), from (x, y), by Newton's method."""
    sx, sy = x.copy(), y.copy()
    smp = lambda F, a, b: sample(F[..., None], a - 0.5, b - 0.5)[..., 0]
    for _ in range(iters):
        u, v = smp(Fu, sx, sy), smp(Fv, sx, sy)
        ux = (smp(Fu, sx + 0.5, sy) - smp(Fu, sx - 0.5, sy)); uy = (smp(Fu, sx, sy + 0.5) - smp(Fu, sx, sy - 0.5))
        vx = (smp(Fv, sx + 0.5, sy) - smp(Fv, sx - 0.5, sy)); vy = (smp(Fv, sx, sy + 0.5) - smp(Fv, sx, sy - 0.5))
        det = ux * vy - uy * vx; det = np.where(np.abs(det) < 0.2, np.sign(det + 1e-9) * 0.2, det)
        eu, ev = tu - u, tv - v
        sx = sx + (vy * eu - uy * ev) / det; sy = sy + (-vx * eu + ux * ev) / det
    return sx, sy


def smooth01(q):
    q = np.clip(q, 0, 1); return q * q * (3 - 2 * q)


def carry_whole(SRC, dx, dy, ys, xs, need, Un, notes=None, name='', sn=None, extra=None):
    """SRC carried by the moves (dx, dy) to the pixels (xs, ys)[need], as copies of itself shifted by
    whole pixels, so nothing is resampled between pixels and nothing softens. Each stretch of the
    rim takes the one whole-pixel shift nearest its exact move: held within SN px of it across the
    brush lines (Un, the rim's local normal, is across them) and within ST px along them, where a
    shift costs nothing to see, chosen over SS px so a stretch is long; between stretches the two
    copies are handed over across SWT px. Returns len(xs) x C (zero where not needed)."""
    sn = SN if sn is None else sn
    m = np.zeros((SIZE, SIZE), bool); m[ys[need], xs[need]] = True
    DX = np.zeros((SIZE, SIZE), np.float32); DY = np.zeros((SIZE, SIZE), np.float32)
    DX[ys, xs] = dx; DY[ys, xs] = dy
    nx, ny = Un[..., 0], Un[..., 1]
    rx, ry = np.round(dx[need]).astype(int), np.round(dy[need]).astype(int)
    cand = np.unique(np.stack([np.r_[[rx + i for i in (-1, 0, 1) for j in (-1, 0, 1)]].ravel(),
                               np.r_[[ry + j for i in (-1, 0, 1) for j in (-1, 0, 1)]].ravel()], -1), axis=0)
    BIG = 40.0
    best = np.full((SIZE, SIZE), np.inf, np.float32); lab = np.full((SIZE, SIZE), -1, np.int32)
    pad = int(3 * SS) + 2
    for ci, (kx, ky) in enumerate(cand):
        near = m & (np.abs(kx - DX) <= 2.5) & (np.abs(ky - DY) <= 2.5)
        if not near.any(): continue
        yy, xx = np.where(near)
        y0, y1 = max(yy.min() - pad, 0), min(yy.max() + pad + 1, SIZE); x0, x1 = max(xx.min() - pad, 0), min(xx.max() + pad + 1, SIZE)
        ex, ey = kx - DX[y0:y1, x0:x1], ky - DY[y0:y1, x0:x1]
        en = ex * nx[y0:y1, x0:x1] + ey * ny[y0:y1, x0:x1]; et = -ex * ny[y0:y1, x0:x1] + ey * nx[y0:y1, x0:x1]
        mc = m[y0:y1, x0:x1]
        cost = np.where(near[y0:y1, x0:x1], np.minimum((en / sn) ** 2 + (et / ST) ** 2, BIG), BIG)
        if extra is not None: cost = cost + extra(kx, ky, y0, y1, x0, x1)
        cost = cost * mc
        sc = gblur(cost.astype(np.float32), SS) / np.maximum(gblur(mc.astype(np.float32), SS), 1e-6)
        sub = best[y0:y1, x0:x1]; upd = mc & (sc < sub)
        sub[upd] = sc[upd]; lab[y0:y1, x0:x1][upd] = ci
    out = np.zeros((len(xs), SRC.shape[-1]), np.float32); wsum = np.zeros(len(xs), np.float32)
    idx = np.full((SIZE, SIZE), -1, np.int64); idx[ys, xs] = np.arange(len(xs))
    padw = int(3 * SWT) + 2
    used = np.unique(lab[m])
    for ci in used:
        kx, ky = cand[ci]
        yy, xx = np.where(lab == ci)
        y0, y1 = max(yy.min() - padw, 0), min(yy.max() + padw + 1, SIZE); x0, x1 = max(xx.min() - padw, 0), min(xx.max() + padw + 1, SIZE)
        mc = m[y0:y1, x0:x1]
        w = gblur((lab[y0:y1, x0:x1] == ci).astype(np.float32), SWT) / np.maximum(gblur(mc.astype(np.float32), SWT), 1e-6)
        sel = mc & (w > 1e-4)
        py, px = np.where(sel); py += y0; px += x0
        k = idx[py, px]
        out[k] += w[sel][:, None] * SRC[np.clip(py + ky, 0, SIZE - 1), np.clip(px + kx, 0, SIZE - 1)]
        wsum[k] += w[sel]
    out = out / np.maximum(wsum, 1e-6)[:, None] * need[:, None]
    if notes is not None:
        e = np.hypot(*(np.stack([cand[lab[ys[need], xs[need]], 0] - dx[need], cand[lab[ys[need], xs[need]], 1] - dy[need]])))
        en = np.abs((cand[lab[ys[need], xs[need]], 0] - dx[need]) * nx[ys[need], xs[need]] + (cand[lab[ys[need], xs[need]], 1] - dy[need]) * ny[ys[need], xs[need]])
        notes.append(f'face, {name} side: {len(used)} whole-pixel copies over {need.sum()} px; off the exact move by '
                     f'{np.median(e):.2f} px median ({np.percentile(e, 99):.2f} p99), across the brush lines {np.median(en):.2f} ({np.percentile(en, 99):.2f} p99)')
    return out


def main(piece, normal, out, nout):
    P = load(piece); N = load(normal)[..., :3]
    notes = []
    alpha = P[..., 3]; a = alpha / 255.0
    pts = outline(alpha); npt = len(pts)
    seg = np.sqrt(((np.roll(pts, -1, 0) - pts) ** 2).sum(1)); cs = np.r_[0, np.cumsum(seg)]; tot = cs[-1]
    near = np.asarray(Image.fromarray(((alpha > 0) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
    D, S, U = seg_dist(pts, np.roll(pts, -1, 0), cs[:-1], near)
    inside = alpha > 127.5
    gx, gy = np.meshgrid(np.arange(SIZE) + 0.5, np.arange(SIZE) + 0.5)
    band = inside & (D < 125)

    # landmarks: the piece's own, and the sisters' at the same places round the outline
    own_raw = landmarks(P, N, D, S, U, tot, inside)
    own, tgt = bridged(own_raw), bridged(TARGET)
    def field(tab, sigma=5.0):
        v = lookup(tab, S, tot); w = band.astype(np.float32)
        num = gblur(v * w[..., None], sigma); den = gblur(w, sigma)
        return np.where(band[..., None], num / np.maximum(den, 1e-6)[..., None], v)
    LN, LT = field(own), field(tgt)
    t = np.where(inside, D, -D)

    # the saltire, which is never touched, and its soft shadow on the enamel round it
    en = enamel_of(P, HINT); de = np.linalg.norm(to_lab(P[..., :3]) - en, axis=-1)
    emb = (de > 14) & inside & (D > LN[..., 3] + EDGE_NEAR) & (alpha > 250)
    emb = np.asarray(Image.fromarray((emb * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))) > 0
    dil = lambda m, k: np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(k))) > 0
    protect = dil(emb, 21)
    near_emb = np.clip(gblur(dil(emb, 31).astype(np.float32), 6.0) * 2, 0, 1)
    edge = EDGE - (EDGE - EDGE_NEAR) * near_emb
    prof = Profile([LN[..., i] for i in range(4)], [LT[..., i] for i in range(4)], edge)

    # -- along each normal (everywhere but the top corners)
    # moves are made along a broad version of it: at the peak and the tip the enamel then moves as a
    # whole, straight along the bisector, instead of folding onto itself along the mitre (the brass
    # still meets itself in a mitre: every move lands at its own depth, sliding only along the rim)
    Ub2 = gblur(U * band[..., None], 20.0); Ub2 /= np.maximum(np.linalg.norm(Ub2, axis=-1, keepdims=True), 1e-6)
    work = inside & ((t < prof.n4 + TAIL) | (t < prof.reach))

    # -- the two top corners: each pixel placed by its distance from the side and from the top
    turn = np.degrees(np.arctan2(*(np.roll(pts, -8, 0) - pts).T[::-1]) - np.arctan2(*(pts - np.roll(pts, 8, 0)).T[::-1]))
    turn = (turn + 180) % 360 - 180
    corners = []
    for half in (pts[:, 0] < SIZE / 2, pts[:, 0] >= SIZE / 2):
        cand = np.where(half & (pts[:, 1] < 250) & (np.abs(pts[:, 0] - SIZE / 2) > 200))[0]
        corners.append(int(cand[np.argmax(np.abs(turn[cand]))]))
    cw_list = []
    for ci in corners:
        sc = cs[ci]
        # the side (away from the top) and the top (toward the peak), each extended past the corner
        def arm(direction):
            ss = sc + direction * np.arange(20, 330, 0.5)
            ss = np.mod(ss, tot); i = np.clip(np.searchsorted(cs, ss) - 1, 0, npt - 1)
            f = ((ss - cs[i]) / np.maximum(seg[i], 1e-6))[:, None]
            p = pts[i] * (1 - f) + pts[(i + 1) % npt] * f
            tdir = p[0] - p[40]; tdir /= np.linalg.norm(tdir)
            ext = p[0][None] + tdir[None] * np.arange(250, 0, -0.5)[:, None]
            poly = np.r_[ext, p]
            sarc = np.r_[np.full(len(ext), ss[0]), ss]          # the extension reads as the arm's end
            return poly, sarc
        bc = sc / tot * NB
        box = (np.abs(gx - pts[ci, 0]) < 330) & (np.abs(gy - pts[ci, 1]) < 330) & near
        arms = []
        for direction in (-1, 1) if ci > npt // 2 else (1, -1):
            # left corner: side is back along the outline (-1), top forward (+1); right corner: mirrored
            poly, sarc = arm(direction)
            A, B = poly[:-1], poly[1:]
            Dd, Ss, _ = seg_dist(A, B, np.arange(len(A), dtype=np.float32), box, reach=340)
            k = np.clip(Ss.astype(int), 0, len(sarc) - 2); fr = Ss - k
            s_arc = sarc[k] * (1 - fr) + sarc[k + 1] * fr
            b0, b1 = (int(bc) - 36, int(bc)) if direction == -1 else (int(bc), int(bc) + 36)
            tab_o = held(own_raw, b0, b1); tab_t = held(TARGET, b0, b1)
            ln = lookup(np.nan_to_num(tab_o), s_arc, tot); lt = lookup(np.nan_to_num(tab_t), s_arc, tot)
            arms.append((Dd, Profile([ln[..., i] for i in range(4)], [lt[..., i] for i in range(4)], edge), s_arc, (b0, b1)))
        cw_list.append((ci, box, arms))

    # the region each corner rules, and the pixels any of it changes
    cgrid = []
    for ci, box, ((Du, pu, _, _), (Dv, pv, _, _)) in cw_list:
        lim_u = pu.t4 + pu.edge + RAMP + 25; lim_v = pv.t4 + pv.edge + RAMP + 25
        beta = np.clip((lim_u - Du) / 20, 0, 1) * np.clip((lim_v - Dv) / 20, 0, 1) * np.clip((D - 8) / 12, 0, 1) * box * inside
        beta = beta * beta * (3 - 2 * beta)
        deep = (Du >= np.maximum(pu.n4 + TAIL, pu.reach)) & (Dv >= np.maximum(pv.n4 + TAIL, pv.reach))
        work |= (beta > 0) & ~deep & inside
        cgrid.append((beta, deep))
    btot = np.zeros((SIZE, SIZE), np.float32)
    for beta, _ in cgrid: btot = np.maximum(btot, beta)

    work &= ~dil(emb, 5)

    # depth from the enamel's edge, as it was (dOld) and as it will be (dNew), and where round the
    # rim (for the edge shadow's profile there); at the top corners, from the nearer arm
    dOld = D - prof.n4; dNew = D - prof.t4; sArc = S.copy()
    for (ci, box, ((Du, pu, sL, _), (Dv, pv, sT, _))), (beta, deep) in zip(cw_list, cgrid):
        dOc = np.minimum(Du - pu.n4, Dv - pv.n4); dNc = np.minimum(Du - pu.t4, Dv - pv.t4)
        sc_ = np.where(Du - pu.n4 < Dv - pv.n4, sL, sT)
        dOld = dOld * (1 - beta) + dOc * beta; dNew = dNew * (1 - beta) + dNc * beta
        sArc = np.where(beta > 0, sArc * (1 - beta) + sc_ * beta, sArc)

    ys_, xs_ = np.where(work)
    pick = lambda F: F[work]
    tw = t[work]; x0, y0 = gx[work], gy[work]
    vv = Ub2[work]
    vx, vy = vv[:, 0], vv[:, 1]
    p1 = Profile([pick(k) for k in (prof.n1, prof.n2, prof.n3, prof.n4)], [pick(k) for k in (prof.t1, prof.t2, prof.t3, prof.t4)], pick(edge))
    sx, sy = march(D, x0, y0, vx, vy, p1.h(tw))
    # the face's brushing, from either side (0: the bevel's, 1: the groove's)
    gsrc = [list(march(D, x0, y0, vx, vy, p1.g(tw, side=k))) for k in (0, 1)]
    for (ci, box, ((Du, pu, _, _), (Dv, pv, _, _))), (beta, deep) in zip(cw_list, cgrid):
        b = pick(beta); sel = b > 0
        if not sel.any(): continue
        u, v = pick(Du)[sel], pick(Dv)[sel]
        PU = Profile([pick(k)[sel] for k in (pu.n1, pu.n2, pu.n3, pu.n4)], [pick(k)[sel] for k in (pu.t1, pu.t2, pu.t3, pu.t4)], pick(edge)[sel])
        PV = Profile([pick(k)[sel] for k in (pv.n1, pv.n2, pv.n3, pv.n4)], [pick(k)[sel] for k in (pv.t1, pv.t2, pv.t3, pv.t4)], pick(edge)[sel])
        # each arm's move: as along its normal where it is the brass or the enamel beside it; across
        # the other arm's brass, eased out along that arm instead of stopping dead
        # (k: how far into the other arm's moved strip, 1 there, easing to 0 over 20 px past it)
        sm = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
        kv = 1 - sm((v - (PV.t4 + PV.edge)) / 20.0); ku = 1 - sm((u - (PU.t4 + PU.edge)) / 20.0)
        tu = kv * PU.h(u, RAMP) + (1 - kv) * PU.h(u); tv = ku * PV.h(v, RAMP) + (1 - ku) * PV.h(v)
        cx, cy = solve2(Du, Dv, x0[sel], y0[sel], tu, tv)
        bb = b[sel]
        sx[sel] = sx[sel] * (1 - bb) + cx * bb; sy[sel] = sy[sel] * (1 - bb) + cy * bb
        for k in (0, 1):
            hx, hy = solve2(Du, Dv, x0[sel], y0[sel], PU.g(u, tu, side=k), PV.g(v, tv, side=k))
            gsrc[k][0][sel] = gsrc[k][0][sel] * (1 - bb) + hx * bb; gsrc[k][1][sel] = gsrc[k][1][sel] * (1 - bb) + hy * bb

    # premultiplied, so the transparent surround (black) never bleeds into the edge
    PM = np.dstack([P[..., :3] * a[..., None], a])
    NM = N - FLAT                                      # finish.py weighted it by alpha
    NMu = NM / np.maximum(a, 1e-3)[..., None]          # the same, unweighted, for levels
    def take(x, y):
        pm = cubic(PM, x - 0.5, y - 0.5)
        aa = np.maximum(pm[..., 3:4], 1e-3)
        return pm[..., :3] / aa, cubic(NM, x - 0.5, y - 0.5) / aa

    # the face's tone, to carry the squeeze while its brushing is carried at full size
    srcface = inside & (t > prof.f0n - 1.5) & (t < prof.f1n + 1.5)
    lvlP = norm_blur(P[..., :3], srcface, LVL_S); lvlN = norm_blur(NMu, srcface, LVL_S)
    LVL = np.concatenate([lvlP, lvlN], -1)
    DET = np.concatenate([P[..., :3], NMu], -1) - LVL          # the face's brushing: finer than its tone
    lvS = cubic(LVL, sx - 0.5, sy - 0.5)                       # the tone, squeezed with the rest
    # the brushing carried smoothly from each side (used only at the face's two edges, where it
    # meets the bevel and the lip exactly)
    detc = []
    for k in (0, 1):
        r_, n_ = take(*gsrc[k])
        detc.append(np.concatenate([r_, n_], -1) - cubic(LVL, gsrc[k][0] - 0.5, gsrc[k][1] - 0.5))
    # where a pixel lies across the face, and how far inside it, read where its tone comes from
    frO = (t - prof.f0n) / np.maximum(prof.f1n - prof.f0n, 1.0)
    wO = (smooth01((t - prof.f0n - EDGE_IN) / EDGE_RAMP) * smooth01((prof.f1n - EDGE_IN - t) / EDGE_RAMP) * inside).astype(np.float32)
    fr = sample(frO[..., None].astype(np.float32), sx - 0.5, sy - 0.5)[..., 0]
    wF = np.clip(sample(wO[..., None], sx - 0.5, sy - 0.5)[..., 0], 0, 1)
    wF[wF < 1e-3] = 0
    # the two sides' brushing handed over across the face, gradually: over XW of its width, in its
    # middle, except where a stray scratch crosses the face. Both sides carry it, a few pixels apart,
    # so a hand-over across it would show it twice, faintly; there the hand-over slides toward one
    # edge so that one side shows the scratch whole and the other's copy of it is not shown at all
    Lo = P[..., :3].mean(-1); bp = gblur(Lo, 0.7, edge=True) - gblur(Lo, 3.0, edge=True)
    gyb, gxb = np.gradient(bp)
    Ut = gblur(U * band[..., None], 3.0); Ut /= np.maximum(np.linalg.norm(Ut, axis=-1, keepdims=True), 1e-6)
    facem = (inside & (t > prof.f0n) & (t < prof.f1n) & (alpha > 250)).astype(np.float32)
    across = np.abs(-gxb * Ut[..., 1] + gyb * Ut[..., 0])      # change along the brush lines: a scratch across them
    sal = gblur(across * facem, 2.0) / np.maximum(gblur(facem, 2.0), 1e-3) * facem
    sal = np.clip(sal / max(float(np.median(sal[facem > 0])), 1e-6) - 2.5, 0, 3).astype(np.float32)
    sA = sample(sal[..., None], gsrc[0][0] - 0.5, gsrc[0][1] - 0.5)[..., 0] * (wF > 0)
    sB = sample(sal[..., None], gsrc[1][0] - 0.5, gsrc[1][1] - 0.5)[..., 0] * (wF > 0)
    def im1(v):
        q = np.zeros((SIZE, SIZE), np.float32); q[ys_, xs_] = v; return q
    fm = im1((wF > 0).astype(np.float32)) > 0
    Cs, cens = [], []
    for c in XC:
        xw = max(min(XW, 2 * min(c, 1 - c) - 0.02), XW_MIN)
        b_ = smooth01((fr - (c - xw / 2)) / xw)
        part = (sA + sB) * 4 * b_ * (1 - b_)
        dup = norm_blur(im1(sA * (1 - b_)), fm, (12.0, 30.0)) * norm_blur(im1(sB * b_), fm, (12.0, 30.0))
        Cs.append(norm_blur(im1(part) + XK * dup, fm, (15.0, 40.0))[ys_, xs_] + XMU * (c - 0.5) ** 2)
        cens.append(c)
    Cs = np.stack(Cs, -1); wj = np.exp(-(Cs - Cs.min(-1, keepdims=True)) / XT); wj /= wj.sum(-1, keepdims=True)
    cen = norm_blur(im1((wj * np.array(cens)).sum(-1)), fm, (8.0, 20.0))[ys_, xs_]
    xwv = np.maximum(np.minimum(XW, 2 * np.minimum(cen, 1 - cen) - 0.02), XW_MIN)
    beta = smooth01((fr - (cen - xwv / 2)) / xwv)
    cA, cB = 1 - beta, beta
    moved = (np.abs(cen - 0.5) > 0.1) & (wF > 0)
    if moved.any():
        notes.append(f'face: hand-over slid toward an edge round {moved.sum()} px about a stray scratch near '
                     + ', '.join(f'({xs_[moved][i]:.0f},{ys_[moved][i]:.0f})' for i in np.linspace(0, moved.sum() - 1, min(3, moved.sum())).astype(int)))
    # each side's brushing as whole-pixel copies of the piece's own (never resampled between pixels),
    # in four bands: the finest (a close, regular stripe of about two pixels), two more, and the rest
    Ul = gblur(U * band[..., None], 3.0); Ul /= np.maximum(np.linalg.norm(Ul, axis=-1, keepdims=True), 1e-6)
    X = np.concatenate([P[..., :3], NMu], -1)
    PF = X - gblur(X, 0.8, edge=True)                          # the finest band, as the piece has it
    PF2 = gblur(X, 0.8, edge=True) - gblur(X, 1.6, edge=True)  # the next bands up
    PF3 = gblur(X, 1.6, edge=True) - gblur(X, 3.2, edge=True)
    DET2 = np.concatenate([PF, PF2, PF3, DET - PF - PF2 - PF3], -1)
    # past the face's edges, over the bevel's foot and the groove's lip, the colour is the remap's
    # own (exact to the bevel and the groove), but its finest band too is put back from the same
    # whole-pixel copies as the face next to it, so nothing there is softened either
    wFo = smooth01((t - (prof.n1 + 3.0)) / 1.5) * (1 - smooth01((t - (prof.f0n + EDGE_IN + EDGE_RAMP)) / 1.0))
    wLo = smooth01((t - (prof.f1n - EDGE_IN - EDGE_RAMP - 1.0)) / 1.0) * (1 - smooth01((t - (prof.n2 - 2.5)) / 1.0))
    wFoot = np.clip(sample((wFo * inside)[..., None].astype(np.float32), sx - 0.5, sy - 0.5)[..., 0], 0, 1); wFoot[wFoot < 1e-3] = 0
    wLip = np.clip(sample((wLo * inside)[..., None].astype(np.float32), sx - 0.5, sy - 0.5)[..., 0], 0, 1); wLip[wLip < 1e-3] = 0
    def im(v):
        q = np.zeros((SIZE, SIZE) + v.shape[1:], np.float32); q[ys_, xs_] = v; return q
    DI = [None, None]
    DI[1] = carry_whole(DET2, gsrc[1][0] - x0, gsrc[1][1] - y0, ys_, xs_, ((wF > 0) & (cB > 1e-4)) | (wLip > 0), Ul, notes, 'groove')
    # the bevel side's copy is kept in step with the groove side's where the two meet: the stripe is
    # regular, so two copies some pixels apart across it can cancel each other. Of the copies close
    # enough to the exact move, the one most in step is taken (compared over the hand-over, and the
    # same choice held across the face's whole width, so a copy never changes partway across it)
    FB = im(DI[1][:, :3].sum(-1)); mh = im(((wF > 0.5) & (cA > 0.15) & (cB > 0.15)).astype(np.float32)) > 0.5
    DETfL = PF[..., :3].sum(-1)
    def in_step(kx, ky, y0, y1, x0, x1):
        mm = mh[y0:y1, x0:x1]
        if mm.sum() < 20: return 0.0
        yy, xx = np.mgrid[y0:y1, x0:x1]
        fa = DETfL[np.clip(yy + ky, 0, SIZE - 1), np.clip(xx + kx, 0, SIZE - 1)]; fb = FB[y0:y1, x0:x1]
        sg = (RHO_S, 2 * RHO_S, 4 * RHO_S)
        c = norm_blur(fa * fb, mm, sg) / np.sqrt(np.maximum(norm_blur(fa * fa, mm, sg) * norm_blur(fb * fb, mm, sg), 1e-9))
        return COH * (1 - np.clip(c, -1, 1))
    DI[0] = carry_whole(DET2, gsrc[0][0] - x0, gsrc[0][1] - y0, ys_, xs_, ((wF > 0) & (cA > 1e-4)) | (wFoot > 0), Ul, notes, 'bevel', sn=SN_A, extra=in_step)
    mid = im(((wF > 0.5) & (cA > 0.1) & (cB > 0.1)).astype(np.float32)) > 0.5
    DETi = np.zeros((len(xs_), 6), np.float32); rhos = []
    for b in range(4):
        f0, f1 = im(DI[0][:, 6 * b:6 * b + 3].sum(-1)), im(DI[1][:, 6 * b:6 * b + 3].sum(-1))
        cov = norm_blur(f0 * f1, mid, (RHO_S, 2 * RHO_S, 4 * RHO_S)); v0 = norm_blur(f0 * f0, mid, (RHO_S, 2 * RHO_S, 4 * RHO_S))
        v1 = norm_blur(f1 * f1, mid, (RHO_S, 2 * RHO_S, 4 * RHO_S))
        rho = np.clip(cov / np.sqrt(np.maximum(v0 * v1, 1e-9)), -0.6, 0.9)[ys_, xs_]
        nq = np.sqrt(np.maximum(cA ** 2 + cB ** 2 + 2 * rho * cA * cB, 1e-6))[:, None]
        DETi += (cA[:, None] * DI[0][:, 6 * b:6 * b + 6] + cB[:, None] * DI[1][:, 6 * b:6 * b + 6]) / nq
        rhos.append(rho[mid[ys_, xs_]])
    DETc = cA[:, None] * detc[0] + cB[:, None] * detc[1]
    Ein0 = lvS + wF[:, None] * DETi + (1 - wF[:, None]) * DETc
    Q = X.copy(); Q[ys_, xs_] = Ein0
    fineQ = (Q - gblur(Q, 0.8, edge=True))[ys_, xs_]
    Ein0 = Ein0 + wFoot[:, None] * (DI[0][:, :6] - fineQ) + wLip[:, None] * (DI[1][:, :6] - fineQ)
    rgb, nrm = Ein0[:, :3], Ein0[:, 3:]
    rho = [f'{np.percentile(r, 5):+.2f} to {np.percentile(r, 95):+.2f}' for r in rhos]
    notes.append(f'face: brushing carried whole from both sides, handed over across {XW * 100:.0f}% of the face (correlation where they meet: by band, finest first: ' + '; '.join(rho) + ')')

    # the enamel: its open level (Lp), its shadow against the bead as a profile in depth round the rim
    # (sh), and its own grain (the rest). Moved enamel keeps its grain and takes the level and the
    # shadow of where it lands: the old shadow's long faint tail is lifted, the new one laid down.
    clean = (de < 10) & inside & (dOld > TAIL) & ~protect
    Lp = norm_blur(P[..., :3], clean, (12, 30, 80)); LpN = norm_blur(NMu, clean, (12, 30, 80))
    ND = 34                                               # depth bins: -2 .. 32 px from the edge
    meas = inside & (alpha > 250) & ~protect & (dOld > -2) & (dOld < ND - 2)
    sb = (sArc[meas] / tot * NB).astype(int) % NB; db = np.clip((dOld[meas] + 2).astype(int), 0, ND - 1)
    idx = sb * ND + db; cnt = np.bincount(idx, minlength=NB * ND)
    dev = np.concatenate([P[..., :3] - Lp, NMu - LpN], -1)[meas]
    SH = np.stack([np.bincount(idx, dev[:, c], NB * ND) / np.maximum(cnt, 1) for c in range(6)], -1).reshape(NB, ND, 6)
    SH[cnt.reshape(NB, ND) < 8] = np.nan
    dd = np.arange(ND) - 2 + 0.5
    taper = np.where(dd < TAIL - 8, 1.0, 0.5 * (1 + np.cos(np.pi * np.clip((dd - (TAIL - 8)) / 8, 0, 1))))
    # smooth round the rim (40 px) and, past the steep part next to the bead, in depth (1.5 px)
    SHb = np.stack([bridged(SH[:, :, c], 4.0) for c in range(6)], -1)
    k = np.arange(-4, 5); gk = np.exp(-0.5 * (k / 1.5) ** 2); gk /= gk.sum()
    sm = sum(gk[i] * SHb[:, np.clip(np.arange(ND) + k[i], 0, ND - 1)] for i in range(len(k)))
    wd = np.clip((dd - 4) / 4, 0, 1)[None, :, None]
    SHb = (SHb * (1 - wd) + sm * wd) * taper[None, :, None]
    def sh_at(tab, s_, d_):
        x = s_ / tot * NB - 0.5; i0 = np.floor(x).astype(int); fx = (x - i0)[..., None]
        y = np.clip(d_ + 2 - 0.5, 0, ND - 1.001); j0 = np.floor(y).astype(int); fy = (y - j0)[..., None]
        t0 = tab[i0 % NB]; t1 = tab[(i0 + 1) % NB]
        r0 = t0[np.arange(len(j0)), j0] * (1 - fy) + t0[np.arange(len(j0)), j0 + 1] * fy
        r1 = t1[np.arange(len(j0)), j0] * (1 - fy) + t1[np.arange(len(j0)), j0 + 1] * fy
        return r0 * (1 - fx) + r1 * fx
    reg = inside & (D < 160)
    SHold = np.zeros((SIZE, SIZE, 6), np.float32); SHnew = np.zeros((SIZE, SIZE, 6), np.float32)
    SHold[reg] = sh_at(SHb, sArc[reg], dOld[reg]); SHnew[reg] = sh_at(SHb, sArc[reg], dNew[reg])
    G = np.concatenate([P[..., :3], NMu], -1) - np.concatenate([Lp, LpN], -1) - SHold     # the enamel's own grain
    # the saltire's own soft shadow and occlusion on the enamel round it (A) stays where it is
    enamel_px = inside & ~dil(emb, 3) & (dOld > 0)
    Wn = np.clip(gblur(dil(emb, 29).astype(np.float32), 4.0) * 1.5, 0, 1)
    A = norm_blur(G, enamel_px, (3.0, 8.0)) * Wn[..., None]; G = G - A
    # in two parts: its mottle, and its fine grain (kept at full strength where two sources meet)
    GLo = norm_blur(G, inside, (2.0,)); GHi = G - GLo
    GLpm, GHpm = GLo * a[..., None], GHi * a[..., None]
    # sampling between pixels softens the fine grain (most at half a pixel): measured on the grain
    # itself and given back, so enamel that has moved keeps the strength of enamel that hasn't
    cy_, cx_ = np.where(clean & (gx > 8) & (gx < SIZE - 8) & (gy > 8) & (gy < SIZE - 8))
    k_ = np.linspace(0, len(cy_) - 1, min(len(cy_), 40000)).astype(int); cy_, cx_ = cy_[k_], cx_[k_]
    ph = np.linspace(0, 1, 5); sd0 = np.sqrt((GHi[cy_, cx_] ** 2).mean(0))
    gain_t = np.ones((5, 5, GHi.shape[-1]), np.float32)
    for i, fy_ in enumerate(ph):
        for j, fx_ in enumerate(ph):
            s_ = cubic(GHi, cx_ + fx_, cy_ + fy_)
            gain_t[i, j] = sd0 / np.maximum(np.sqrt((s_ ** 2).mean(0)), 1e-6)
    def gain(x, y):
        u_ = (x - np.floor(x)) * 4; v_ = (y - np.floor(y)) * 4
        i0 = np.clip(np.floor(v_).astype(int), 0, 3); j0 = np.clip(np.floor(u_).astype(int), 0, 3)
        fv = (v_ - i0)[:, None]; fu = (u_ - j0)[:, None]
        return (gain_t[i0, j0] * (1 - fu) * (1 - fv) + gain_t[i0, j0 + 1] * fu * (1 - fv)
                + gain_t[i0 + 1, j0] * (1 - fu) * fv + gain_t[i0 + 1, j0 + 1] * fu * fv)
    def grain(x, y):
        aa = np.maximum(cubic(a[..., None], x - 0.5, y - 0.5), 1e-3)
        return cubic(GLpm, x - 0.5, y - 0.5) / aa, cubic(GHpm, x - 0.5, y - 0.5) / aa * gain(x - 0.5, y - 0.5)
    base = np.concatenate([Lp, LpN], -1)[work] + SHnew[work] + A[work]
    dN = dNew[work]
    zw = np.clip(dN + 0.5, 0, 1)[:, None]                  # enamel-ness
    wM = np.clip((dN - (pick(edge) - 4)) / 4, 0, 1)[:, None]   # moved whole (shadow and all) near the bead
    Ein = np.concatenate([rgb, nrm], -1)

    # the grain's source: the colour's, eased back to where it is toward the saltire's soft shadow,
    # which stays where it is
    embX = dil(emb, 9)                                   # the saltire and 4 px round it
    # no further than KAPPA x the distance from it, so the grain is never stretched more than
    # 1 / (1 - KAPPA) on its way back to where it was
    dE = gblur(dist_from(embX, 64), 1.5)[work]
    mv = np.hypot(sx - x0, sy - y0); pfw = np.minimum(1.0, KAPPA * np.maximum(dE - 2.5, 0) / np.maximum(mv, 1e-6))
    qx = x0 + (sx - x0) * pfw; qy = y0 + (sy - y0) * pfw
    QX, QY = gx.copy(), gy.copy(); QX[work] = qx; QY[work] = qy
    dXy, dXx = np.gradient(QX); dYy, dYx = np.gradient(QY)
    J = (dXx * dYy - dXy * dYx)[work]                     # how much the grain is stretched (1 / J)
    # moved whole, the enamel next to the bead would bring the saltire's soft shadow out with it from
    # where it was: that is taken off, and the shadow laid where it belongs
    aS = np.maximum(cubic(a[..., None], sx - 0.5, sy - 0.5), 1e-3)
    Ein = Ein + (A[work] - cubic(A * a[..., None], sx - 0.5, sy - 0.5) / aS) * zw
    hitE = sample(gblur(embX.astype(np.float32), 1.0)[..., None], sx - 0.5, sy - 0.5)[..., 0]
    hitE[hitE < 1e-3] = 0                                # (the blur's round-off, not a hit)
    wM = np.maximum(wM, np.clip(hitE * 3, 0, 1)[:, None])

    # where grain may be taken from: the piece's enamel as it was, clear of the saltire (a pixel in,
    # for the sampler's reach)
    clean_d = inside & ~embX & (de < 14)
    clean_d = ((np.asarray(Image.fromarray((clean_d * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))) > 0) & (dOld > -2)).astype(np.float32)
    ok_at = lambda x, y: np.clip((sample(clean_d[..., None], x - 0.5, y - 0.5)[..., 0] - 0.9) / 0.1, 0, 1) ** 2
    vq = np.maximum(ok_at(qx, qy), np.clip(1 - np.hypot(qx - x0, qy - y0) / 0.5, 0, 1))   # (a pixel that stays is itself)

    # where the grain would be stretched too far (between the bead and the saltire's arm ends): a
    # copy from a little way along the rim instead, faded in and out
    # (nor from the old edge's steep shadow for enamel deeper than that)
    dq = sample(dOld[..., None], qx - 0.5, qy - 0.5)[..., 0]
    inprot = np.maximum(1 - vq, np.clip(dN - dq - 1, 0, 1) * np.clip((3 - dq) / 1.5, 0, 1))
    bad = np.maximum(np.clip((JLO - J) / 0.12, 0, 1), np.clip(inprot * 4, 0, 1)) * (zw[:, 0] > 0) * (wM[:, 0] > 1e-3)   # (only where the grain is laid)
    badF = np.zeros((SIZE, SIZE), np.float32); badF[ys_, xs_] = bad
    badF = np.asarray(Image.fromarray((badF * 255).round().astype(np.uint8)).filter(ImageFilter.MaxFilter(5))).astype(np.float32) / 255
    cwt = np.clip(gblur(badF, 2.0)[work] * 1.6, 0, 1) * (zw[:, 0] > 0); cwt[cwt < 2e-3] = 0
    need = cwt > 0
    gL, gH = grain(qx, qy)
    a1 = (1 - cwt) * vq; a2 = np.zeros_like(a1)
    if need.any():
        tan = np.roll(pts, -2, 0) - np.roll(pts, 2, 0); tan /= np.linalg.norm(tan, axis=1, keepdims=True)
        inw = np.stack([-tan[:, 1], tan[:, 0]], -1)
        if np.mean(((pts.mean(0) - pts) * inw).sum(1)) < 0: inw = -inw
        Ssm = norm_blur(S, band, (3.0,))                  # the nearest point's arc length, its steps smoothed
        arr = np.zeros((SIZE, SIZE), np.uint8); arr[ys_[need], xs_[need]] = 255
        groups = []
        while True:
            yy, xx = np.where(arr == 255)
            if len(yy) == 0: break
            im = Image.fromarray(arr).copy(); ImageDraw.floodfill(im, (int(xx[0]), int(yy[0])), 128)
            c = np.asarray(im) == 128; arr[c] = 0; groups.append(c)
        sP = pick(Ssm)
        dxq, dyq = qx.copy(), qy.copy()
        for c in groups:
            gi = np.where(c[ys_, xs_] & need)[0]
            # the whole patch, carried along the rim as it runs there (turned about the rim's own
            # centre of curvature where it curves): a copy, never stretched
            sm_ = np.median(sP[gi]) % tot
            at = lambda s_: pts[int(np.clip(np.searchsorted(cs, s_ % tot) - 1, 0, npt - 1))]
            i0 = int(np.clip(np.searchsorted(cs, sm_) - 1, 0, npt - 1)); nv_ = inw[i0]
            A_, B_, C_ = at(sm_ - 60), at(sm_), at(sm_ + 60)
            dd = 2 * (A_[0] * (B_[1] - C_[1]) + B_[0] * (C_[1] - A_[1]) + C_[0] * (A_[1] - B_[1]))
            if abs(dd) > 1e-6:
                ux = ((A_ ** 2).sum() * (B_[1] - C_[1]) + (B_ ** 2).sum() * (C_[1] - A_[1]) + (C_ ** 2).sum() * (A_[1] - B_[1])) / dd
                uy = ((A_ ** 2).sum() * (C_[0] - B_[0]) + (B_ ** 2).sum() * (A_[0] - C_[0]) + (C_ ** 2).sum() * (B_[0] - A_[0])) / dd
                R_ = float(np.hypot(*(B_ - (ux, uy))))
            else:
                R_ = np.inf
            def carry(dl, k_):
                px_, py_ = x0[gi] + nv_[0] * k_, y0[gi] + nv_[1] * k_
                if not np.isfinite(R_) or R_ > 3000:
                    tv_ = tan[i0]; return px_ + tv_[0] * dl, py_ + tv_[1] * dl
                r_ = B_ - (ux, uy); th = dl / R_ * np.sign(r_[0] * tan[i0][1] - r_[1] * tan[i0][0])
                c_, s_ = np.cos(th), np.sin(th)
                return ux + (px_ - ux) * c_ - (py_ - uy) * s_, uy + (px_ - ux) * s_ + (py_ - uy) * c_
            best = None
            for k_ in (0, 8, -8, 16):
                for dl in [s * m for m in range(30, 250, 10) for s in (1, -1)]:
                    bx, by = carry(dl, k_)
                    bad_ = (sample(clean_d[..., None], bx - 0.5, by - 0.5)[..., 0] < 0.999).mean()
                    if best is None or bad_ < best[0] - 1e-6: best = (bad_, dl, k_, bx, by)
                    if bad_ == 0: break
                if best[0] == 0: break
            dxq[gi], dyq[gi] = best[3], best[4]
            notes.append(f'enamel: {len(gi)} px near ({xs_[gi].mean():.0f},{ys_[gi].mean():.0f}) from {best[1]:+d} px along the rim'
                         + (f', {best[2]:+d} in' if best[2] else '') + ('' if best[0] == 0 else f' ({best[0] * 100:.1f}% not clear)'))
        dL, dH = grain(dxq[need], dyq[need])
        a2[need] = cwt[need] * ok_at(dxq[need], dyq[need])
        gL[need] = (gL[need] * a1[need, None] + dL * a2[need, None]) / np.maximum(a1[need] + a2[need], 1e-6)[:, None]
        gH[need] = (gH[need] * a1[need, None] + dH * a2[need, None]) / np.maximum(np.hypot(a1[need], a2[need]), 1e-6)[:, None]
    # where neither is clear enamel, the grain fades out and the enamel is its level alone
    fade = np.clip(a1 + a2, 0, 1)[:, None]
    gL = gL * fade; gH = gH * fade
    E = Ein * (1 - wM) + (base + gL + gH) * wM
    Eout = Ein * (1 - zw) + E * zw
    rgb, nrm = Eout[:, :3], Eout[:, 3:]

    outP = P.copy(); outN = N.copy()
    outP[ys_, xs_, :3] = rgb
    outN[ys_, xs_] = FLAT + nrm * a[work][:, None]
    Image.fromarray(outP.clip(0, 255).round().astype(np.uint8)).save(out)
    Image.fromarray(outN.clip(0, 255).round().astype(np.uint8)).save(nout)
    med = lambda v: float(np.median(v[band]))
    print(f'{os.path.basename(out)}: rim remapped onto the sisters\' landmarks; enamel edge {med(prof.n4):.1f} -> {med(prof.t4):.1f} px '
          f'(median), face {med(prof.n2 - prof.n1):.1f} -> {med(prof.t2 - prof.t1):.1f}, bevel middle {med(prof.n1):.1f} -> '
          f'{med(prof.t1):.1f}, bead {med(prof.n3 - prof.n2):.1f} -> {med(prof.t3 - prof.t2):.1f}; top corners at '
          + ', '.join(f'({pts[c, 0]:.0f},{pts[c, 1]:.0f})' for c in corners) + f'; {work.sum()} px changed')
    for s in notes: print('  ' + s)


if __name__ == '__main__':
    if len(sys.argv) != 5: sys.exit(__doc__)
    main(*sys.argv[1:5])
