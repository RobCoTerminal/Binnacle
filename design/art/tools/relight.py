"""Relight a finished, evenly lit piece with its normal map: a preview of what a small Metal
shader in the app would do with the compass's light.

usage: python3 -I relight.py PIECE NORMAL OUT AZIMUTH_DEG ELEVATION_DEG
Azimuth is measured clockwise from up; elevation from the face of the piece (90 = straight on).
"""
import sys, numpy as np
from PIL import Image


def relight(piece, normal, az, el):
    P = np.asarray(piece.convert('RGBA')).astype(np.float32) / 255
    N = np.asarray(normal.convert('RGB')).astype(np.float32) / 255
    n = np.stack([1 - 2 * N[..., 0], 2 * N[..., 1] - 1, 2 * N[..., 2] - 1], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-6
    a, e = np.radians(az), np.radians(el)
    l = np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)], np.float32)
    v = np.array([0, 0, 1], np.float32); h = (l + v) / np.linalg.norm(l + v)
    rgb = P[..., :3]
    # brass and darkened brass are warm and chromatic; enamel is not treated as metal
    mx, mn = rgb.max(-1), rgb.min(-1)
    warm = (rgb[..., 0] > rgb[..., 2] + 0.08) & (rgb[..., 0] >= rgb[..., 1])
    metal = np.clip((mx - mn - 0.12) * 4, 0, 1) * warm
    ndl = np.clip(n @ l, 0, 1); base = 0.42 + 0.78 * max(l[2], 0)
    diffuse = (0.42 + 0.78 * ndl) / base
    spec = np.clip(n @ h, 0, 1) ** 36
    out = rgb * diffuse[..., None] * (1 - 0.35 * metal[..., None]) \
        + spec[..., None] * (metal[..., None] * rgb * 1.1 + (1 - metal[..., None]) * 0.06)
    return Image.fromarray((np.dstack([out.clip(0, 1), P[..., 3]]) * 255).astype(np.uint8))


if __name__ == '__main__':
    piece, normal, out, az, el = sys.argv[1:6]
    relight(Image.open(piece), Image.open(normal), float(az), float(el)).save(out)
