"""Genera las texturas de la interfaz (botones, paneles, marcos, barras, fondo, logo).

Uso: PYTHONPATH=<pillow+numpy> python3 tools/gen_ui.py
Todo se dibuja con supermuestreo para bordes suaves y degradados tipo juego movil actual.
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'ui')
FONT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'fonts', 'LilitaOne-Regular.ttf')
os.makedirs(OUT, exist_ok=True)
SS = 3
OUTLINE = np.array([30, 16, 38], dtype=np.float32)


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def mix(a, b, t):
    return a + (b - a) * t


def lighten(c, t):
    return mix(c, np.array([255, 255, 255], dtype=np.float32), t)


def darken(c, t):
    return mix(c, np.array([10, 4, 24], dtype=np.float32), t)


def rr_mask(w, h, r, inset=0.0):
    """Mascara (0..1) de rectangulo redondeado con antialias."""
    im = Image.new('L', (w * SS, h * SS), 0)
    d = ImageDraw.Draw(im)
    i = inset * SS
    d.rounded_rectangle([i, i, w * SS - 1 - i, h * SS - 1 - i], radius=max(0, (r - inset) * SS), fill=255)
    im = im.resize((w, h), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def vgrad(w, h, stops):
    """Degradado vertical. stops = [(pos 0..1, color)]"""
    ys = np.linspace(0, 1, h, dtype=np.float32)
    out = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        col = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])
        out[:, :, c] = col[:, None]
    return out


def radial(w, h, cx, cy, rx, ry, power=1.6):
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2)
    return np.clip(1.0 - d, 0, 1) ** power


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), dtype=np.float32)
        self.a = np.zeros((h, w), dtype=np.float32)

    def paint(self, mask, color, alpha=1.0):
        m = (mask * alpha)[:, :, None] if mask.ndim == 2 else mask * alpha
        col = color if isinstance(color, np.ndarray) and color.ndim == 3 else np.broadcast_to(color, (self.h, self.w, 3))
        a_old = self.a[:, :, None]
        a_new = m + a_old * (1 - m)
        with np.errstate(divide='ignore', invalid='ignore'):
            self.rgb = np.where(a_new > 1e-5, (col * m + self.rgb * a_old * (1 - m)) / np.maximum(a_new, 1e-5), self.rgb)
        self.a = a_new[:, :, 0]

    def save(self, name):
        arr = np.dstack([np.clip(self.rgb, 0, 255), np.clip(self.a * 255, 0, 255)]).astype(np.uint8)
        Image.fromarray(arr, 'RGBA').save(os.path.join(OUT, name))


# ------------------------------------------------------------------ BOTONES
BTN = {
    'orange': '#ff8a2a', 'green': '#4cc441', 'blue': '#3d8ee8', 'red': '#e84a4a',
    'purple': '#9a5ae0', 'gray': '#8d8aa0', 'gold': '#f2b21c', 'dark': '#3a2d5c',
}


def button(name, base, pressed=False, w=192, h=128, r=36):
    c = hexc(base)
    cv = Canvas(w, h)
    lip = 10 if not pressed else 4
    cv.paint(rr_mask(w, h, r), OUTLINE)
    # cuerpo (con el borde inferior mas grueso = "labio")
    body = rr_mask(w, h, r, 5)
    ys = np.arange(h, dtype=np.float32)[:, None]
    body_top = np.where(ys < h - 5 - lip, 1.0, 0.0)
    lip_mask = body * (1 - body_top)
    main = body * body_top
    if pressed:
        c2 = darken(c, 0.12)
    else:
        c2 = c
    grad = vgrad(w, h, [(0, lighten(c2, 0.30)), (0.45, c2), (1.0, darken(c2, 0.22))])
    cv.paint(rr_mask(w, h - lip, r - 2, 5) if False else main, grad)
    cv.paint(lip_mask, darken(c2, 0.42))
    # brillo superior
    gl = rr_mask(w, int((h - lip) * 0.46), r - 6, 0)
    glc = np.zeros((h, w), dtype=np.float32)
    off = 9
    glh = gl.shape[0]
    glc[off:off + glh, :] = gl
    sh = np.zeros((h, w), dtype=np.float32)
    sh[:, :] = glc
    # recorte horizontal para que no toque los bordes
    xs = np.arange(w, dtype=np.float32)[None, :]
    fade_x = np.clip((np.minimum(xs, w - 1 - xs) - 14) / 22.0, 0, 1)
    ys2 = np.arange(h, dtype=np.float32)[:, None]
    fade_y = np.clip(1.0 - (ys2 - off) / max(glh, 1), 0, 1)
    cv.paint(sh * fade_x * (0.18 + 0.30 * fade_y), np.array([255, 255, 255], dtype=np.float32))
    # linea clara interior arriba
    inner = rr_mask(w, h, r, 5) - rr_mask(w, h, r, 8)
    top_line = np.clip(1.0 - (ys2 - 5) / 18.0, 0, 1)
    cv.paint(np.clip(inner, 0, 1) * top_line * 0.9, lighten(c2, 0.6), 0.6)
    cv.save(name)


# ------------------------------------------------------------------ PANELES
def panel(name, top, bottom, edge, w=160, h=160, r=34, line=None, hi=0.10):
    cv = Canvas(w, h)
    cv.paint(rr_mask(w, h, r), OUTLINE)
    body = rr_mask(w, h, r, 5)
    cv.paint(body, vgrad(w, h, [(0, hexc(top)), (1, hexc(bottom))]))
    # borde de color (marco interior)
    ring = rr_mask(w, h, r, 5) - rr_mask(w, h, r, 9)
    cv.paint(np.clip(ring, 0, 1), hexc(edge), 0.9)
    # linea clara interior
    if line:
        ring2 = rr_mask(w, h, r, 11) - rr_mask(w, h, r, 13)
        cv.paint(np.clip(ring2, 0, 1), hexc(line), 0.35)
    # brillo en la mitad superior
    ys = np.arange(h, dtype=np.float32)[:, None]
    top_hi = np.clip(1 - ys / (h * 0.5), 0, 1) ** 1.5
    cv.paint(body * top_hi, np.array([255, 255, 255], dtype=np.float32), hi)
    # sombra interior abajo
    bot = np.clip((ys - h * 0.7) / (h * 0.3), 0, 1)
    cv.paint(body * bot, np.array([0, 0, 0], dtype=np.float32), 0.18)
    cv.save(name)


# ------------------------------------------------------------------ MARCOS DE OBJETO POR RAREZA
def slot(name, edge, in_top, in_bot, glow, w=128, h=128, r=26):
    cv = Canvas(w, h)
    cv.paint(rr_mask(w, h, r), OUTLINE)
    cv.paint(rr_mask(w, h, r, 4), hexc(edge))
    inner = rr_mask(w, h, r, 9)
    base = vgrad(w, h, [(0, hexc(in_top)), (1, hexc(in_bot))])
    cv.paint(inner, base)
    g = radial(w, h, w / 2, h * 0.55, w * 0.62, h * 0.62, 1.2)
    cv.paint(inner * g, hexc(glow), 0.38)
    # bisel claro arriba / oscuro abajo
    ring = rr_mask(w, h, r, 4) - rr_mask(w, h, r, 8)
    ys = np.arange(h, dtype=np.float32)[:, None]
    top = np.clip(1 - ys / (h * 0.55), 0, 1)
    cv.paint(np.clip(ring, 0, 1) * top, np.array([255, 255, 255], dtype=np.float32), 0.55)
    cv.paint(np.clip(ring, 0, 1) * (1 - top), np.array([0, 0, 0], dtype=np.float32), 0.35)
    # destello esquina
    sp = radial(w, h, w * 0.22, h * 0.18, w * 0.32, h * 0.22, 1.4)
    cv.paint(inner * sp, np.array([255, 255, 255], dtype=np.float32), 0.4)
    cv.save(name)


# ------------------------------------------------------------------ BARRAS
def bar_bg(name='ui_bar_bg.png', w=160, h=40, r=18):
    cv = Canvas(w, h)
    cv.paint(rr_mask(w, h, r), OUTLINE)
    cv.paint(rr_mask(w, h, r, 4), vgrad(w, h, [(0, hexc('#0d0818')), (1, hexc('#2a1d44'))]))
    cv.save(name)


def bar_fill(name, base, w=160, h=40, r=14):
    c = hexc(base)
    cv = Canvas(w, h)
    m = rr_mask(w, h, r)
    cv.paint(m, vgrad(w, h, [(0, lighten(c, 0.42)), (0.5, c), (1, darken(c, 0.3))]))
    ys = np.arange(h, dtype=np.float32)[:, None]
    gloss = np.clip(1 - ys / (h * 0.5), 0, 1)
    cv.paint(m * gloss, np.array([255, 255, 255], dtype=np.float32), 0.35)
    cv.save(name)


# ------------------------------------------------------------------ INSIGNIA DE NIVEL
def badge(name='ui_badge.png', s=128):
    cv = Canvas(s, s)
    ys, xs = np.mgrid[0:s, 0:s].astype(np.float32)
    d = np.sqrt((xs - s / 2) ** 2 + (ys - s / 2) ** 2) / (s / 2)
    aa = lambda r: np.clip((r - d) * (s / 2) / 1.2, 0, 1)
    cv.paint(aa(1.0), OUTLINE)
    cv.paint(aa(0.93), vgrad(s, s, [(0, hexc('#ffe27a')), (0.5, hexc('#f2b21c')), (1, hexc('#b8740c'))]))
    cv.paint(aa(0.76), OUTLINE)
    cv.paint(aa(0.70), vgrad(s, s, [(0, hexc('#4a3a8a')), (1, hexc('#1e1440'))]))
    gl = np.clip(1 - ys / (s * 0.5), 0, 1) * aa(0.70)
    cv.paint(gl, np.array([255, 255, 255], dtype=np.float32), 0.14)
    cv.save(name)


# ------------------------------------------------------------------ FONDO DEL MENU
def menu_bg(name='bg_menu.png', w=540, h=960):
    rng = np.random.RandomState(5)
    base = vgrad(w, h, [(0, hexc('#3b2478')), (0.45, hexc('#26164f')), (1, hexc('#0f0820'))])
    glow = radial(w, h, w * 0.5, h * 0.36, w * 0.75, h * 0.4, 1.5)[:, :, None]
    base = base + glow * hexc('#7a52ff') * 0.42
    # bokeh
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')
    over = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for _ in range(46):
        x, y, r = rng.randint(0, w), rng.randint(0, h), rng.randint(6, 34)
        a = rng.randint(10, 34)
        col = [(160, 120, 255), (255, 170, 90), (110, 190, 255)][rng.randint(0, 3)]
        d.ellipse([x - r, y - r, x + r, y + r], fill=col + (a,))
    over = over.filter(ImageFilter.GaussianBlur(5))
    img = Image.alpha_composite(img, over)
    # rejilla de rombos muy sutil
    pat = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pat)
    for i in range(-h, w + h, 90):
        pd.line([(i, 0), (i + h, h)], fill=(255, 255, 255, 7), width=2)
        pd.line([(i, h), (i + h, 0)], fill=(255, 255, 255, 7), width=2)
    img = Image.alpha_composite(img, pat)
    arr = np.asarray(img.convert('RGB'), dtype=np.float32)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    v = np.sqrt(((xs - w / 2) / (w * 0.75)) ** 2 + ((ys - h / 2) / (h * 0.7)) ** 2)
    arr = arr * (1 - np.clip(v - 0.55, 0, 1)[:, :, None] * 0.7)
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGB').save(os.path.join(OUT, name))


# ------------------------------------------------------------------ LOGO
def logo(name='logo.png'):
    W, H = 960, 560
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))

    def text_layer(txt, size, y, top, bot, outline_w=16, shadow=14):
        f = ImageFont.truetype(FONT, size)
        l = Image.new('L', (W * 2, H * 2), 0)
        ImageDraw.Draw(l).text((W, y * 2 + size), txt, font=f, fill=255, anchor='ms')
        l = l.resize((W, H), Image.LANCZOS)
        a = np.asarray(l, dtype=np.float32) / 255.0
        # contorno grueso por dilatacion
        ol = l.filter(ImageFilter.GaussianBlur(outline_w * 0.75)).point(lambda v: 255 if v > 38 else 0).filter(ImageFilter.GaussianBlur(1.2))
        oa = np.asarray(ol, dtype=np.float32) / 255.0
        sh = np.roll(oa, shadow, axis=0)
        cv = Canvas(W, H)
        cv.paint(np.clip(sh, 0, 1), np.array([8, 3, 18], dtype=np.float32), 0.55)
        cv.paint(oa, OUTLINE)
        ys = np.arange(H, dtype=np.float32)[:, None]
        ytop, ybot = y + size * 0.1, y + size * 1.0
        t = np.clip((ys - ytop) / (ybot - ytop), 0, 1)
        grad = np.zeros((H, W, 3), dtype=np.float32)
        for c in range(3):
            grad[:, :, c] = np.interp(t[:, 0], [0, 0.5, 1], [top[c], mix(top, bot, 0.5)[c], bot[c]])[:, None]
        cv.paint(a, grad)
        # brillo superior
        hi = np.clip(1 - (ys - ytop) / (size * 0.38), 0, 1)
        cv.paint(a * hi, np.array([255, 255, 255], dtype=np.float32), 0.5)
        # linea inferior oscura (volumen)
        lo = np.clip((ys - (ybot - size * 0.22)) / (size * 0.22), 0, 1)
        cv.paint(a * lo, np.array([0, 0, 0], dtype=np.float32), 0.28)
        arr = np.dstack([np.clip(cv.rgb, 0, 255), np.clip(cv.a * 255, 0, 255)]).astype(np.uint8)
        return Image.fromarray(arr, 'RGBA')

    z = text_layer('ZOMBIE', 300, 150, hexc('#c8ff4a'), hexc('#2f9a1a'), 20, 16)
    k = text_layer('KILL', 230, 10, hexc('#ffe27a'), hexc('#e8481a'), 18, 14)
    img = Image.alpha_composite(img, z)
    img = Image.alpha_composite(img, k)
    bb = img.getbbox()
    img = img.crop((max(0, bb[0] - 12), max(0, bb[1] - 12), min(W, bb[2] + 12), min(H, bb[3] + 30)))
    img.save(os.path.join(OUT, name))


def shape_icon(name, draw_fn, top='#ffffff', bot='#c8c0e8', size=96):
    big = size * SS
    im = Image.new('L', (big, big), 0)
    draw_fn(ImageDraw.Draw(im), big)
    m = im.resize((size, size), Image.LANCZOS)
    mask = np.asarray(m, dtype=np.float32) / 255.0
    ol = im.filter(ImageFilter.GaussianBlur(big * 0.035)).point(lambda v: 255 if v > 30 else 0).resize((size, size), Image.LANCZOS)
    olm = np.asarray(ol, dtype=np.float32) / 255.0
    cv = Canvas(size, size)
    cv.paint(olm, OUTLINE)
    cv.paint(mask, vgrad(size, size, [(0, hexc(top)), (1, hexc(bot))]))
    ys = np.arange(size, dtype=np.float32)[:, None]
    cv.paint(mask * np.clip(1 - ys / (size * 0.5), 0, 1), np.array([255, 255, 255], dtype=np.float32), 0.35)
    cv.save(name)


def arrow_draw(d, s):
    d.polygon([(s * .30, s * .16), (s * .30, s * .84), (s * .80, s * .50)], fill=255)


def gear_draw(d, s):
    cx = cy = s / 2
    for i in range(8):
        a = math.radians(i * 45)
        x, y = cx + math.cos(a) * s * .33, cy + math.sin(a) * s * .33
        d.regular_polygon((x, y, s * .11), 4, rotation=i * 45, fill=255)
    d.ellipse([cx - s * .30, cy - s * .30, cx + s * .30, cy + s * .30], fill=255)
    d.ellipse([cx - s * .13, cy - s * .13, cx + s * .13, cy + s * .13], fill=0)


def check_draw(d, s):
    d.line([(s * .22, s * .52), (s * .43, s * .72), (s * .80, s * .30)], fill=255, width=int(s * .16), joint='curve')


def plus_draw(d, s):
    d.rounded_rectangle([s * .40, s * .18, s * .60, s * .82], radius=s * .05, fill=255)
    d.rounded_rectangle([s * .18, s * .40, s * .82, s * .60], radius=s * .05, fill=255)


def lock_draw(d, s):
    d.rounded_rectangle([s * .24, s * .46, s * .76, s * .84], radius=s * .08, fill=255)
    d.arc([s * .32, s * .16, s * .68, s * .64], 180, 360, fill=255, width=int(s * .09))
    d.line([(s * .34, s * .40), (s * .34, s * .50)], fill=255, width=int(s * .09))
    d.line([(s * .66, s * .40), (s * .66, s * .50)], fill=255, width=int(s * .09))


def main():
    shape_icon('ui_arrow.png', arrow_draw)
    shape_icon('ui_gear.png', gear_draw, '#ffffff', '#b8b0d8')
    shape_icon('ui_check.png', check_draw, '#d8ffd0', '#5ee05a')
    shape_icon('ui_plus.png', plus_draw, '#ffffff', '#d0c8f0')
    shape_icon('ui_lock.png', lock_draw, '#ffe27a', '#e0a010')
    for k, v in BTN.items():
        button('ui_btn_%s.png' % k, v)
        button('ui_btn_%s_p.png' % k, v, pressed=True)
    panel('ui_panel_dark.png', '#3d2f6e', '#1c1238', '#5a43a6', line='#9a82ff')
    panel('ui_panel_deep.png', '#241a46', '#120b28', '#3a2c70', line='#6a52c0', hi=0.05)
    panel('ui_panel_cream.png', '#fbefd2', '#e6cf9c', '#c9a15a', line='#ffffff', hi=0.25)
    panel('ui_panel_gold.png', '#ffd96a', '#e2931a', '#fff0a8', line='#ffffff', hi=0.2)
    panel('ui_panel_glass.png', '#4a3a86', '#2a1d52', '#7a62d0', line='#c0aaff', w=128, h=128, r=28)
    slot('ui_slot_0.png', '#8f9bb0', '#59657c', '#2f3750', '#b8c6dc')
    slot('ui_slot_1.png', '#3aa6f0', '#2a6fb8', '#16335e', '#5ec4ff')
    slot('ui_slot_2.png', '#b64cf0', '#8a38c8', '#3a1a66', '#d880ff')
    slot('ui_slot_3.png', '#ffb02a', '#d9801a', '#6a3208', '#ffd870')
    slot('ui_slot_empty.png', '#4c3d7a', '#2a2050', '#1a1236', '#4a3a80')
    sel = Canvas(128, 128)
    ring_o = rr_mask(128, 128, 26)
    ring_i = rr_mask(128, 128, 26, 7)
    sel.paint(np.clip(ring_o - ring_i, 0, 1), hexc('#ffe27a'))
    sel.paint(np.clip(rr_mask(128, 128, 26, 7) - rr_mask(128, 128, 26, 11), 0, 1), hexc('#ffffff'), 0.25)
    sel.save('ui_slot_sel.png')
    bar_bg()
    bar_bg('ui_bars_bg.png', 96, 16, 8)
    for n, c in [('green', '#52d84a'), ('red', '#f0453a'), ('blue', '#3fa4ff'), ('gold', '#ffc928'), ('purple', '#b050f0')]:
        bar_fill('ui_bars_fill_%s.png' % n, c, 96, 16, 6)
    for n, c in [('green', '#52d84a'), ('red', '#f0453a'), ('blue', '#3fa4ff'), ('gold', '#ffc928'), ('purple', '#b050f0')]:
        bar_fill('ui_bar_fill_%s.png' % n, c)
    badge()
    panel('ui_tabbar.png', '#2a1d52', '#0e0820', '#6a52c0', w=160, h=140, r=30, line='#9a82ff', hi=0.08)
    panel('ui_tab_on.png', '#ffb83a', '#e8741a', '#fff0a8', w=128, h=128, r=30, line='#ffffff', hi=0.25)
    panel('ui_tab_off.png', '#3a2c6c', '#241a48', '#4a3a88', w=128, h=128, r=30, line='#8a74e0', hi=0.1)
    menu_bg()
    logo()
    print('ok')


if __name__ == '__main__':
    main()
