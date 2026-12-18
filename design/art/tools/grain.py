"""Write the share cards' grain tile into the app's asset catalog, the same every time.

  python3 -I -B design/art/tools/grain.py [CATALOG]          write it (and check it)
  python3 -I -B design/art/tools/grain.py --check [CATALOG]  check what's there

Default CATALOG: Binnacle/Assets.xcassets/Cards (a folder of its own, providing the namespace
Cards/, so the app asks for Image("Cards/grain"); catalog.py clears and checks Keepsakes/ as
exactly the generated set, so the tile stays out of it). Needs Python 3 with NumPy and Pillow.

The tile, as the cards' spec has it (Claude's default, the owner's to change): 384 px square,
grey, mean 128, sigma 13.5; fine noise blurred 0.7 px, plus a faint 45-degree twill repeating
every 9.6 px across, whose strength wanders. The cards lay it over their ground at soft light,
55% (CardMetrics.grainOpacity), in place of the room's wool twill, whose regular 3 pt lines
WhatsApp's and Instagram's re-encoding turn to moire. At 3x it covers 128 pt, and it tiles: the
blur and the twill wrap round (40 twill periods across 384 px), so no seam shows.

Reproducible on any machine: its own SplitMix64 stream and Box-Muller normals (NumPy's own
generators may change their streams between versions), the blur done exactly in the frequency
domain. --check rebuilds the pixels and compares them with the file, value for value.
"""
import json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
ARGS = [a for a in sys.argv[1:] if a != '--check']
CATALOG = ARGS[0] if ARGS else os.path.join(ROOT, 'Binnacle', 'Assets.xcassets', 'Cards')
NAME = 'grain'

N = 384            # px: 128 pt at 3x
MEAN = 128.0
SIGMA = 13.5       # grey levels
BLUR = 0.7         # px, the Gaussian's sigma
TWILL = 40         # periods across the tile on each axis: one every 9.6 px across, at 45 degrees
TWILL_SHARE = 0.18 # the twill's mean amplitude as a share of the noise's sigma: faint
WANDER = (0.45, 1.55)  # how far its strength wanders, as multiples of that mean
WANDER_K = 3       # the wandering's slowest waves: at most 3 across the tile
SEED = 0x42696E6E61636C65  # 'Binnacle'

M64 = (1 << 64) - 1

def splitmix64(seed, n):
    """n successive SplitMix64 outputs (Steele, Lea and Flood, 2014), as uint64."""
    with np.errstate(over='ignore'):
        i = np.arange(1, n + 1, dtype=np.uint64)
        z = np.uint64(seed) + i * np.uint64(0x9E3779B97F4A7C15)
        z = (z ^ (z >> np.uint64(30))) * np.uint64(0xBF58476D1CE4E5B9)
        z = (z ^ (z >> np.uint64(27))) * np.uint64(0x94D049BB133111EB)
        return z ^ (z >> np.uint64(31))

def normals(seed, n):
    """n standard normals by Box-Muller from the stream's top 53 bits."""
    u = (splitmix64(seed, 2 * n) >> np.uint64(11)).astype(np.float64) / float(1 << 53)
    u1, u2 = 1.0 - u[0::2], u[1::2]          # u1 in (0, 1]: log is finite
    return np.sqrt(-2.0 * np.log(u1)) * np.cos(2.0 * np.pi * u2)

def tile():
    f = np.fft.fftfreq(N)
    fy, fx = np.meshgrid(f, f, indexing='ij')
    # Fine noise, blurred 0.7 px: a Gaussian's transfer function, wrapping round the tile.
    noise = normals(SEED, N * N).reshape(N, N)
    noise = np.real(np.fft.ifft2(np.fft.fft2(noise) * np.exp(-2.0 * np.pi**2 * BLUR**2 * (fx**2 + fy**2))))
    noise = (noise - noise.mean()) / noise.std()
    # The twill's wandering strength: noise kept to the slowest waves, scaled into WANDER.
    slow = normals(SEED + 1, N * N).reshape(N, N)
    k = np.fft.fftfreq(N, 1.0 / N)
    ky, kx = np.meshgrid(k, k, indexing='ij')
    slow = np.real(np.fft.ifft2(np.fft.fft2(slow) * ((kx**2 + ky**2) <= WANDER_K**2)))
    slow = (slow - slow.min()) / (slow.max() - slow.min())
    strength = WANDER[0] + (WANDER[1] - WANDER[0]) * slow
    strength /= strength.mean()
    # The twill: crests along the anti-diagonal, so it runs down to the right at 45 degrees.
    y, x = np.mgrid[0:N, 0:N]
    twill = TWILL_SHARE * strength * np.cos(2.0 * np.pi * TWILL * (x + y) / N)
    field = noise + twill
    grey = MEAN + SIGMA * (field - field.mean()) / field.std()
    return np.clip(np.round(grey), 0, 255).astype(np.uint8)

def paths():
    d = os.path.join(CATALOG, NAME + '.imageset')
    return d, os.path.join(d, NAME + '.png'), os.path.join(d, 'Contents.json')

def write():
    d, png, contents = paths()
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(CATALOG, 'Contents.json'), 'w') as f:
        json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': True}}, f, indent=2)
        f.write('\n')
    Image.fromarray(tile(), 'L').save(png, optimize=True)
    with open(contents, 'w') as f:
        json.dump({'images': [{'filename': NAME + '.png', 'idiom': 'universal', 'scale': '3x'}],
                   'info': {'author': 'xcode', 'version': 1},
                   'properties': {'compression-type': 'lossless', 'template-rendering-intent': 'original'}},
                  f, indent=2)
        f.write('\n')

def check():
    d, png, contents = paths()
    with open(os.path.join(CATALOG, 'Contents.json')) as f:
        assert json.load(f)['properties'] == {'provides-namespace': True}
    with open(contents) as f:
        c = json.load(f)
    assert c['images'] == [{'filename': NAME + '.png', 'idiom': 'universal', 'scale': '3x'}]
    assert c['properties'] == {'compression-type': 'lossless', 'template-rendering-intent': 'original'}
    im = Image.open(png)
    assert im.mode == 'L' and im.size == (N, N), (im.mode, im.size)
    a = np.asarray(im)
    assert np.array_equal(a, tile()), 'the tile is not what this script makes'
    g = a.astype(np.float64)
    assert abs(g.mean() - MEAN) < 0.5 and abs(g.std() - SIGMA) < 0.2, (g.mean(), g.std())
    # The twill is the strongest wave, at 45 degrees, 40 periods across.
    F = np.abs(np.fft.fft2(g - g.mean()))
    i, j = np.unravel_index(np.argmax(F), F.shape)
    assert {(i, j), (N - i, N - j)} == {(TWILL, TWILL), (N - TWILL, N - TWILL)}, (i, j)
    # It tiles: across the wrap, neighbours differ as they do inside.
    inside = np.abs(np.diff(g, axis=1)).mean()
    across = np.abs(g[:, 0] - g[:, -1]).mean()
    assert abs(across - inside) < 0.1 * inside, (across, inside)
    inside = np.abs(np.diff(g, axis=0)).mean()
    across = np.abs(g[0] - g[-1]).mean()
    assert abs(across - inside) < 0.1 * inside, (across, inside)
    print(f'grain: {N} px, mean {g.mean():.2f}, sigma {g.std():.2f}, twill at ({i}, {j}), tiles; ok')

if __name__ == '__main__':
    if '--check' not in sys.argv:
        write()
    check()
