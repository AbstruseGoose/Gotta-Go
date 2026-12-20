"""Winter 2026 seasonal extras for the Throne Builder (480x450, 3px pixels)."""
import math, os, sys
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/gotta-go/web/shop/winter-2026'
A = '/home/claude/gotta-go/assets/throne/'
W, H = 160, 150  # grid cells (3px each)
INK = (26, 28, 44, 255)


def hexc(h, a=255):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def grid_mask(name):
    a = np.asarray(Image.open(A + name + '.png').convert('RGBA'))[..., 3]
    return a[1::3, 1::3][:H, :W] > 0


class Canvas:
    def __init__(self):
        self.px = np.zeros((H, W, 4), np.uint8)

    def set(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < W and 0 <= y < H:
            self.px[y, x] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def outline(self):
        """Ink outline around everything drawn (4-neighbour)."""
        a = self.px[..., 3] > 0
        edge = np.zeros_like(a)
        edge[1:, :] |= a[:-1, :]
        edge[:-1, :] |= a[1:, :]
        edge[:, 1:] |= a[:, :-1]
        edge[:, :-1] |= a[:, 1:]
        edge &= ~a
        self.px[edge] = INK

    def save(self, name):
        os.makedirs(OUT, exist_ok=True)
        Image.fromarray(self.px, 'RGBA').resize((W * 3, H * 3), Image.NEAREST).save(os.path.join(OUT, name))


def wall_top(x):
    return 12 + 0.5 * abs(x - 80)


# ---------------------------------------------------------------- lights
def save_gif(frames, name, ms):
    """Animated GIF (1-bit transparency suits the pixel art)."""
    os.makedirs(OUT, exist_ok=True)
    imgs = [Image.fromarray(f.px, 'RGBA').resize((W * 3, H * 3), Image.NEAREST) for f in frames]
    imgs[0].save(os.path.join(OUT, name), save_all=True, append_images=imgs[1:], duration=ms,
                 loop=0, disposal=2, optimize=False)


def lights():
    """Twinkling string lights: each bulb fades on and off on its own beat."""
    wall = grid_mask('mask_wall')
    hues = ['#e8434f', '#4fc36a', '#f2c14e', '#4a9df0']
    wire = hexc('#2b3a2b')
    hooks = list(range(18, 144, 16))
    pts = []
    for x in range(17, 144):
        seg = max(h for h in hooks if h <= x) if x >= hooks[0] else hooks[0]
        frac = (x - seg) / 16
        pts.append((x, round(wall_top(x) + 5 + 3 * math.sin(math.pi * frac))))
    bulbs = [(x, y) for k, (x, y) in enumerate(pts) if k % 5 == 2 and wall[y, x]]
    phase = [int(v) for v in np.random.default_rng(3).integers(0, 8, len(bulbs))]
    frames = []
    for f in range(8):
        c = Canvas()
        for x, y in pts:
            if wall[y, x]:
                c.set(x, y, wire)
        for i, (x, y) in enumerate(bulbs):
            h = hues[i % 4]
            step = (f + phase[i]) % 8  # 0-3 bright, 4 dimming, 5-6 off, 7 warming
            base = hexc(h)
            if step in (5, 6):
                col = tuple(int(v * 0.38) for v in base[:3]) + (255,)
            elif step in (4, 7):
                col = tuple(int(v * 0.7) for v in base[:3]) + (255,)
            else:
                col = base
            c.set(x, y + 1, INK)
            c.rect(x, y + 2, x + 1, y + 3, col)
            if step in (0, 1, 2, 3):
                c.set(x, y + 2, (255, 255, 255, 255))
            if step == 1:  # sparkle
                c.set(x - 1, y + 2, (255, 248, 220, 255))
                c.set(x + 2, y + 3, (255, 248, 220, 255))
        frames.append(c)
    save_gif(frames, 'lights.gif', 220)


# ------------------------------------------------------------------ snow
def snow():
    """Snow falling through the room, looping seamlessly."""
    room = grid_mask('mask_wall') | grid_mask('mask_trim') | grid_mask('mask_floor')
    flake, blue = hexc('#ffffff'), hexc('#7fa6d6')
    r = np.random.default_rng(8)
    n_frames, loop_h = 72, 144
    flakes = [dict(x=int(r.integers(18, 144)), y=int(r.integers(0, loop_h)), big=bool(r.random() < 0.5),
                   sway=int(r.integers(1, 3)), ph=float(r.random() * 6.28)) for _ in range(46)]
    frames = []
    for f in range(n_frames):
        c = Canvas()
        for fl in flakes:
            y = (fl['y'] + 2 * f) % loop_h - 6
            x = fl['x'] + round(1.4 * math.sin(2 * math.pi * fl['sway'] * f / n_frames + fl['ph']))
            pix = ([(0, 0, flake), (1, 0, flake), (-1, 0, flake), (0, 1, flake), (0, -1, flake),
                    (1, 1, blue), (-1, 1, blue), (1, -1, blue), (-1, -1, blue), (0, 2, blue)]
                   if fl['big'] else [(0, 0, flake), (1, 0, flake), (0, 1, blue), (1, 1, blue)])
            for dx, dy, col in pix:
                px, py = x + dx, y + dy
                if 0 <= px < W and 0 <= py < H and room[py, px]:
                    c.set(px, py, col)
        frames.append(c)
    save_gif(frames, 'snow.gif', 90)


# ------------------------------------------------------------------ tree
def tree():
    c = Canvas()
    dark, mid, light = hexc('#1f5e3a'), hexc('#2f8a4a'), hexc('#4fb36a')
    cx, base = 113, 97
    # pot
    c.rect(cx - 4, base - 3, cx + 4, base, hexc('#b23a3a'))
    c.rect(cx - 4, base - 3, cx + 4, base - 3, hexc('#d9544f'))
    c.rect(cx + 2, base - 2, cx + 4, base, hexc('#8a2a2e'))
    c.rect(cx - 1, base - 5, cx + 1, base - 4, hexc('#6b4423'))
    # three tiers, bottom to top
    tiers = [(base - 6, 9, 10), (base - 14, 7, 9), (base - 21, 5, 8)]
    for bottom, half, height in tiers:
        for r in range(height):
            y = bottom - r
            w = round(half * (1 - r / height)) + 1
            for x in range(cx - w, cx + w + 1):
                col = light if x < cx - w + 2 else (dark if x > cx + w - 3 else mid)
                c.set(x, y, col)
            if r == 0:
                for x in range(cx - w, cx + w + 1, 2):
                    c.set(x, y + 1, dark)
    top = base - 21 - 8
    # ornaments
    for (dx, dy, col) in [(-5, -8, '#e8434f'), (4, -9, '#f2c14e'), (-2, -16, '#4a9df0'),
                          (3, -18, '#e8434f'), (-1, -24, '#f2c14e'), (6, -11, '#4a9df0'), (-7, -10, '#f2c14e')]:
        c.set(cx + dx, base + dy, hexc(col))
    # garland
    for x in range(cx - 7, cx + 8):
        c.set(x, base - 10 + (x - cx) // 3, hexc('#f4efe2'))
    c.outline()
    # star (after outline so it pops)
    gold = hexc('#f2c14e')
    for dx, dy in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (0, -2)]:
        c.set(cx + dx, top - 1 + dy, gold)
    c.set(cx, top - 1, (255, 255, 255, 255))
    c.save('tree.png')


# ----------------------------------------------------------------- gifts
def iso_box(c, x, y, w, h, top, left, right, ribbon):
    """Iso gift box. (x, y) = front-bottom corner; w = half-width; h = height."""
    for i in range(w + 1):
        # left face
        for k in range(h):
            c.set(x - i, y - i // 2 - k, left)
        # right face
        for k in range(h):
            c.set(x + i, y - i // 2 - k, right)
    # top rhombus
    for i in range(-w, w + 1):
        depth = w - abs(i)
        for k in range(depth + 1):
            c.set(x + i, y - h - abs(i) // 2 - k, top)
    # ribbon: vertical on both faces and a cross on top
    for k in range(h):
        c.set(x - w // 2, y - (w // 2) // 2 - k, ribbon)
        c.set(x + w // 2, y - (w // 2) // 2 - k, ribbon)
    for i in range(-w, w + 1):
        c.set(x + i // 2 - w // 4 + w // 4, y - h - w // 2 - i // 4, ribbon) if False else None
    for t in range(w + 1):
        c.set(x - w // 2 + t, y - h - (w // 2) // 2 - t // 2, ribbon)
        c.set(x + w // 2 - t, y - h - (w // 2) // 2 - t // 2, ribbon)
    # bow
    bx, by = x, y - h - w // 2 - 1
    for dx, dy in [(0, 0), (-1, -1), (1, -1), (-2, -1), (2, -1)]:
        c.set(bx + dx, by + dy, ribbon)


def gifts():
    c = Canvas()
    iso_box(c, 104, 118, 6, 7, hexc('#e8434f'), hexc('#c23440'), hexc('#8f2532'), hexc('#f2c14e'))
    iso_box(c, 113, 121, 5, 5, hexc('#4fc36a'), hexc('#36a052'), hexc('#24763a'), hexc('#f4efe2'))
    iso_box(c, 109, 108, 4, 5, hexc('#4a9df0'), hexc('#367fd0'), hexc('#245ea0'), hexc('#e8434f'))
    c.outline()
    c.save('gifts.png')


if __name__ == '__main__':
    lights(); snow(); tree(); gifts()
    print('wrote', OUT)
