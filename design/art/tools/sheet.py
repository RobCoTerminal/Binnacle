"""Review sheets for the finished art: the set large on navy, the set at the size the logbook shows
it, and a sweep of the light round a few pieces using their normal maps.

usage: python3 -I sheet.py ART_DIR OUT_DIR
  ART_DIR holds pins/, normals/ and paper.png (design/art). Writes set.jpg, set-small.png and
  relit.gif to OUT_DIR.
"""
import os, re, sys
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from relight import relight  # noqa: E402

NAVY = (17, 28, 46)
ORDER = ['firstWatch', 'sixtyNorth', 'chartedWaters', 'oldHand', 'northernWaters', 'shoreLeave',
         'allWeathers', 'courtesyFlag', 'arcticCircle', 'overland', 'boxingTheCompass',
         'insigniaRating', 'insigniaOfficer', 'seal']


def title(key):
    words = re.sub(r'([A-Z])', r' \1', key).split()
    small = {'the', 'of', 'and'}
    return ' '.join(w if i and w.lower() in small else w.capitalize() for i, w in enumerate(w.lower() for w in words))


def font(size):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', '/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf'):
        if os.path.exists(f): return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def on_navy(im, size):
    im = im.convert('RGBA').resize((size, size), Image.LANCZOS)
    bg = Image.new('RGBA', im.size, NAVY + (255,))
    return Image.alpha_composite(bg, im).convert('RGB')


def main(art, out):
    pins = {k: Image.open(os.path.join(art, 'pins', k + '.png')) for k in ORDER}
    # 1. the set, large, with the paper and seal together as a last tile
    cell, pad, cols = 360, 36, 5
    label = font(20)
    rows = (len(ORDER) + 1 + cols - 1) // cols
    W = cols * cell + (cols + 1) * pad; H = rows * (cell + 40) + (rows + 1) * pad
    sheet = Image.new('RGB', (W, H), NAVY); d = ImageDraw.Draw(sheet)
    for i, k in enumerate(ORDER):
        x = pad + (i % cols) * (cell + pad); y = pad + (i // cols) * (cell + 40 + pad)
        sheet.paste(on_navy(pins[k], cell), (x, y))
        t = title(k); tw = d.textlength(t, font=label)
        d.text((x + (cell - tw) / 2, y + cell + 8), t, fill=(201, 165, 107), font=label)
    i = len(ORDER); x = pad + (i % cols) * (cell + pad); y = pad + (i // cols) * (cell + 40 + pad)
    paper = Image.open(os.path.join(art, 'paper.png')).convert('RGB')
    pw = int(cell * paper.width / paper.height)
    tile = paper.resize((pw, cell), Image.LANCZOS)
    seal = pins['seal'].convert('RGBA').resize((cell // 3, cell // 3), Image.LANCZOS)
    tile.paste(seal, ((pw - seal.width) // 2, cell - seal.height - cell // 10), seal)
    sheet.paste(tile, (x + (cell - pw) // 2, y))
    t = 'Paper and seal'; tw = d.textlength(t, font=label)
    d.text((x + (cell - tw) / 2, y + cell + 8), t, fill=(201, 165, 107), font=label)
    sheet.save(os.path.join(out, 'set.jpg'), quality=90)
    # 2. at the logbook's size: 132 px (44 pt at 3x), two rows
    s, g = 132, 24
    small = Image.new('RGB', (7 * s + 8 * g, 2 * s + 3 * g), NAVY)
    for i, k in enumerate(ORDER):
        small.paste(on_navy(pins[k], s), (g + (i % 7) * (s + g), g + (i // 7) * (s + g)))
    small.save(os.path.join(out, 'set-small.png'))
    # 3. the light going round five pieces, low and raking, as the compass's lamp would
    keys = ['firstWatch', 'boxingTheCompass', 'insigniaOfficer', 'courtesyFlag', 'seal']
    size = 220; frames = []
    normals = {k: Image.open(os.path.join(art, 'normals', k + '.png')) for k in keys}
    for az in range(0, 360, 30):
        f = Image.new('RGB', (len(keys) * size + (len(keys) + 1) * 12, size + 24), NAVY)
        for j, k in enumerate(keys):
            lit = relight(pins[k], normals[k], az, 32)
            f.paste(on_navy(lit, size), (12 + j * (size + 12), 12))
        frames.append(f.quantize(colors=192, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    frames[0].save(os.path.join(out, 'relit.gif'), save_all=True, append_images=frames[1:], duration=260, loop=0, optimize=True)


if __name__ == '__main__':
    main(*sys.argv[1:3])
