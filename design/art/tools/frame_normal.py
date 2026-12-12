"""Frame a normal map exactly as finish.py framed its piece, so the two line up pixel for pixel.

usage: python3 -I frame_normal.py RAW NORMAL FINISHED OUT [--seal]
RAW is the generated RGBA piece, NORMAL the normal map made from it (same size), FINISHED the
1024 px piece finish.py wrote (its alpha masks the map). --seal frames as the seal sheet did:
the piece's box padded to a square that it fills 86% of. Prints how well the map's relief lines
up with the piece's outline.
"""
import sys, numpy as np
from PIL import Image

SIZE = 1024
SPAN = {'roundel': (1.0, 1.0), 'lozenge': (1.0, 1.0), 'star': (1.0, 1.0), 'shield': (0.80, 0.94)}


def main():
    a = sys.argv[1:]
    raw, normal, finished, out = a[:4]
    form = a[a.index('--form') + 1] if '--form' in a else 'roundel'
    im = Image.open(raw).convert('RGBA')
    nm = Image.open(normal).convert('RGB')
    if nm.size != im.size:
        print(f'note: normal map {nm.size} resized to {im.size}')
        nm = nm.resize(im.size, Image.LANCZOS)
    alpha = np.asarray(im)[..., 3] / 255
    thr = 0.5
    ys, xs = np.where(alpha > thr); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    piece = nm.crop((x0, y0, x1, y1))
    if '--seal' in a:
        s = max(x1 - x0, y1 - y0); k = SIZE / (s / 0.86)
    else:
        sx, sy = SPAN[form]; box = max((x1 - x0) / sx, (y1 - y0) / sy); k = SIZE * 0.86 / box
    piece = piece.resize((round((x1 - x0) * k), round((y1 - y0) * k)), Image.LANCZOS)
    canvas = Image.new('RGB', (SIZE, SIZE), (128, 128, 255))
    canvas.paste(piece, ((SIZE - piece.width) // 2, (SIZE - piece.height) // 2))
    fin = Image.open(finished).convert('RGBA')
    fa = np.asarray(fin)[..., 3:4] / 255
    n = np.asarray(canvas).astype(np.float32)
    flat = np.array([128, 128, 255], np.float32)
    n = n * fa + flat * (1 - fa)
    Image.fromarray(n.round().clip(0, 255).astype(np.uint8)).save(out)
    # alignment: where the map leaves flat (relief) vs where the piece's outline is
    dev = np.abs(np.asarray(canvas).astype(np.float32) - flat).sum(-1) > 40
    inside = fa[..., 0] > 0.5
    spill = (dev & ~inside).mean() / max(inside.mean(), 1e-6)
    print(f'{out.split("/")[-1]}: relief outside the outline {100 * spill:.2f}% of the piece')


if __name__ == '__main__':
    main()
