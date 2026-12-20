"""Split the bathroom accessories into separately styled, recolourable layers.

For each style we write:
  acc_<kind>_<style>.png       art, with the recolourable part in greyscale
  acc_<kind>_<style>_mask.png  where the chosen colour is multiplied in
The app draws the art, then multiplies the colour through the mask (same as
the throne body).
"""
import numpy as np
from PIL import Image

A = '/home/claude/gotta-go/assets/throne/'
INK = np.array([26, 28, 44, 255], np.uint8)
rng = np.random.default_rng(5)


def load(n):
    return np.asarray(Image.open(A + n + '.png').convert('RGBA')).copy()


def lum(rgb):
    rgb = rgb.astype(np.float32)
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


def save(name, art, mask):
    Image.fromarray(art, 'RGBA').save(A + name + '.png')
    m = np.zeros_like(art)
    m[..., :3] = 255
    m[..., 3] = np.where(mask, 255, 0)
    Image.fromarray(m, 'RGBA').save(A + name + '_mask.png')


def greyify(art, mask, ref_rgb):
    """Recolourable pixels → grey shade relative to the reference colour."""
    shade = np.clip(lum(art[..., :3]) / lum(np.array(ref_rgb)), 0, 1.25)
    g = np.clip(shade * 255, 0, 255).astype(np.uint8)
    for c in range(3):
        art[..., c] = np.where(mask, g, art[..., c])


def upscale(grid):
    return np.repeat(np.repeat(grid, 3, 0), 3, 1)


def outline(grid):
    a = grid[..., 3] > 0
    e = np.zeros_like(a)
    e[1:] |= a[:-1]; e[:-1] |= a[1:]; e[:, 1:] |= a[:, :-1]; e[:, :-1] |= a[:, 1:]
    e &= ~a
    grid[e] = INK
    return grid


def grey(v):
    return np.array([v, v, v, 255], np.uint8)


# ------------------------------------------------------------ split originals
back = load('acc_back')
front = load('acc_front')
H, W = back.shape[:2]
xs = np.arange(W)[None, :].repeat(H, 0)

plunger = back.copy(); plunger[xs < 352] = 0
mat = back.copy(); mat[xs >= 352] = 0

# Mat: purple body recolours, gold trim stays.
GRAPE = (123, 79, 160)
m = mat[..., 3] > 0
purple = m & (mat[..., 2] > mat[..., 1] + 30) & (mat[..., 0] < 200)
contour = mat.copy(); greyify(contour, purple, GRAPE)
save('acc_mat_contour', contour, purple)

# Shag: same shape, fluffy edge and texture, no trim.
shag = mat.copy()
body = m & ~np.all(mat[..., :3] == INK[:3], -1)
gsh = shag[1::3, 1::3].copy()
gbody = body[1::3, 1::3]
gsh[gbody] = grey(235)
noise = rng.random(gbody.shape)
gsh[gbody & (noise < 0.22)] = grey(200)
gsh[gbody & (noise > 0.86)] = grey(255)
# fuzz: grow the edge outward at random
grow = np.zeros_like(gbody)
grow[1:] |= gbody[:-1]; grow[:-1] |= gbody[1:]; grow[:, 1:] |= gbody[:, :-1]; grow[:, :-1] |= gbody[:, 1:]
grow &= ~gbody & (rng.random(gbody.shape) < 0.45)
gsh[...] = 0
gsh[gbody | grow] = grey(235)
gsh[(gbody | grow) & (noise < 0.22)] = grey(196)
gsh[(gbody | grow) & (noise > 0.86)] = grey(255)
gmask = (gbody | grow).copy()
gsh = outline(gsh)
shag = upscale(gsh)
save('acc_mat_shag', shag, upscale(gmask[..., None])[..., 0])

# Round rug in front of the throne.
GH, GW = H // 3, W // 3
g = np.zeros((GH, GW, 4), np.uint8)
cx, cy, rx, ry = 82, 112, 22, 9
yy, xx = np.mgrid[0:GH, 0:GW]
d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
rug = d <= 1
g[rug] = grey(225)
g[rug & (d > 0.62) & (d <= 0.78)] = grey(255)          # inner ring
g[rug & (d > 0.92)] = grey(185)                         # rim shade
g[rug & (yy < cy - 2) & (d < 0.5)] = grey(240)          # light on the far half
rmask = rug.copy()
g = outline(g)
# fringe dots at the ends
for x in (cx - rx - 1, cx + rx + 1):
    for y in range(cy - 2, cy + 3, 2):
        g[y, x] = grey(255)
        rmask[y, x] = True
save('acc_mat_round', upscale(g), upscale(rmask[..., None])[..., 0])

# Plunger: red cup recolours, wooden stick stays.
CHERRY = (217, 74, 74)
pm = plunger[..., 3] > 0
red = pm & (plunger[..., 0] > plunger[..., 1] + 60) & (plunger[..., 0] > 140)
classic = plunger.copy(); greyify(classic, red, CHERRY)
save('acc_plunger_classic', classic, red)

# Bellows plunger: same stick, accordion cup.
bel = plunger.copy()
cup_top = 286
bel[cup_top:] = 0
gb = bel[1::3, 1::3].copy()
bmask = np.zeros(gb.shape[:2], bool)
stick_x = 107  # grid column of the stick (art ~321-324)
cols = np.nonzero(gb[..., 3].any(0))[0]
stick_x = int(np.round(cols.mean()))
base = 104
rings = [(7, 2), (6, 2), (5, 2), (3, 2)]  # half-width, height (bottom → top)
y = base
for hw, hh in rings:
    for r in range(hh):
        for x in range(stick_x - hw, stick_x + hw + 1):
            shade = 255 if x < stick_x - hw + 2 else (190 if x > stick_x + hw - 2 else 228)
            gb[y - r, x] = grey(shade)
            bmask[y - r, x] = True
    # dark seam between rings
    for x in range(stick_x - hw + 1, stick_x + hw):
        gb[y - hh + 1, x] = grey(170) if hw > 3 else gb[y - hh + 1, x]
    y -= hh
# floor shadow lip
for x in range(stick_x - 8, stick_x + 9):
    gb[base + 1, x] = grey(160)
    bmask[base + 1, x] = True
gb = outline(gb)
save('acc_plunger_bellows', upscale(gb), upscale(bmask[..., None])[..., 0])

# Paper: holder (original), greys recolour.
pmk = (front[..., 3] > 0) & ~np.all(front[..., :3] == INK[:3], -1)
holder = front.copy(); greyify(holder, pmk, (255, 255, 255))
save('acc_paper_holder', holder, pmk)

# Paper: a little pyramid of spare rolls on the floor.
g = np.zeros((GH, GW, 4), np.uint8)
pmask = np.zeros((GH, GW), bool)


def roll(cx, bottom):
    w, h = 4, 6
    for yy_ in range(bottom - h, bottom + 1):
        for xx_ in range(cx - w, cx + w + 1):
            sh = 255 if xx_ < cx - w + 2 else (188 if xx_ > cx + w - 2 else 228)
            g[yy_, xx_] = grey(sh)
            pmask[yy_, xx_] = True
    # top end: lighter oval with the cardboard core
    top = bottom - h
    for xx_ in range(cx - w + 1, cx + w):
        g[top - 1, xx_] = grey(255); pmask[top - 1, xx_] = True
    g[top, cx - 1:cx + 2] = np.array([176, 132, 84, 255], np.uint8)
    g[top - 1, cx] = np.array([120, 84, 50, 255], np.uint8)
    pmask[top, cx - 1:cx + 2] = False
    pmask[top - 1, cx] = False
    # a seam line partway down
    g[bottom - 2, cx - w + 1:cx + w] = grey(206)


roll(26, 106)
roll(36, 104)
roll(31, 97)
g = outline(g)
save('acc_paper_stack', upscale(g), upscale(pmask[..., None])[..., 0])
print('done')
