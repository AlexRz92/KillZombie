"""Logo, icono y pantalla de arranque de KillZone.  Uso: python3 tools/gen_brand.py"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
A = os.path.join(R, 'assets')
FONT = os.path.join(A, 'fonts', 'LilitaOne-Regular.ttf')
B = os.path.join(R, 'tools', 'brand')
hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def grad(w, h, stops):
    y = np.linspace(0, 1, h)
    g = np.stack([np.interp(y, [s[0] for s in stops], [hx(s[1])[c] for s in stops]) for c in range(3)], 1)
    return np.repeat(g[:, None], w, 1)


def layer(mask, col, a=1.0):
    m = np.asarray(mask, float) / 255
    c = col if getattr(col, 'ndim', 1) == 3 else np.broadcast_to(np.asarray(col, float), m.shape + (3,))
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), m * 255 * a]).astype(np.uint8), 'RGBA')


def shift(m, dx, dy):
    o = Image.new('L', m.size, 0); o.paste(m, (dx, dy)); return o


def sub(a, b):
    return Image.fromarray(np.clip(np.asarray(a, int) - np.asarray(b, int), 0, 255).astype(np.uint8))


def metal(size, text, stops, W, y, ring=None):
    """Palabra en metal biselado. ring = indice de la letra O que se cambia por una mira."""
    f = ImageFont.truetype(FONT, size)
    m = Image.new('L', (W, int(size * 1.15)), 0); d = ImageDraw.Draw(m)
    gap = size * .015
    ws = [f.getlength(c) for c in text]
    x = (W - sum(ws) - gap * (len(text) - 1)) / 2
    H = m.size[1]; base = int(size * .95); cap = size * .70
    for i, c in enumerate(text):
        if i == ring:
            r = cap * .56; cx, cy = x + ws[i] / 2, base - cap / 2
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
            q = r * .60; d.ellipse([cx - q, cy - q, cx + q, cy + q], fill=0)
            t = r * .115
            for k in range(4):
                a = k * math.pi / 2; ux, uy = math.cos(a), math.sin(a)
                p0, p1 = r * .26, r * .7
                d.line([cx + ux * p0, cy + uy * p0, cx + ux * p1, cy + uy * p1], fill=255, width=int(t * 2))
            d.ellipse([cx - t * 1.1, cy - t * 1.1, cx + t * 1.1, cy + t * 1.1], fill=255)
        else:
            d.text((x, base), c, font=f, fill=255, anchor='ls')
        x += ws[i] + gap
    full = Image.new('L', (W, W), 0); full.paste(m, (0, int(y)))
    top, bot = int(y + base - cap * 1.05), int(y + base + cap * .05)
    g = np.zeros((W, W, 3)); gg = grad(W, bot - top, stops)
    g[:top] = gg[0]; g[top:bot] = gg; g[bot:] = gg[-1]
    return full, g


def wordmark(W=1200, S=2):
    N = W * S
    k, gk = metal(int(400 * S), 'KILL', [(0, 'ffffff'), (.40, 'c9d6ea'), (.50, '6f80a6'), (.56, 'aebcd8'), (1, 'e9f0fb')], N, 40 * S)
    z, gz = metal(int(450 * S), 'ZONE', [(0, 'fff6b0'), (.36, 'ffb52e'), (.50, 'd8420c'), (.56, 'ff7a1a'), (1, 'ffd452')], N, 375 * S, ring=1)
    img = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    both = Image.fromarray(np.maximum(np.asarray(k), np.asarray(z)))
    grow = lambda m, r: Image.fromarray(np.where(np.asarray(m.filter(ImageFilter.GaussianBlur(r * S))) > 22, 255, 0).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.3 * S))
    out = grow(both, 17); edge = grow(both, 11)
    img.alpha_composite(layer(shift(out, 0, 20 * S).filter(ImageFilter.GaussianBlur(5 * S)), (6, 2, 16), .7))
    for i in range(14):  # canto con volumen
        img.alpha_composite(layer(shift(out, 0, (14 - i) * S), (30, 10, 34)))
    img.alpha_composite(layer(out, (22, 10, 32)))
    img.alpha_composite(layer(edge, grad(N, N, [(0, '8a4a1a'), (.35, 'ffd27a'), (.6, '9a4a14'), (1, '5a1e0c')])))
    img.alpha_composite(layer(grow(both, 6), (26, 8, 28)))
    for m, g in ((k, gk), (z, gz)):
        img.alpha_composite(layer(m, g))
        img.alpha_composite(layer(sub(m, shift(m, 0, 7 * S)), (255, 255, 255), .75))   # filo de luz
        img.alpha_composite(layer(sub(m, shift(m, 0, -9 * S)), (60, 10, 20), .45))      # sombra inferior
    # chispas de brillo
    d = Image.new('RGBA', img.size, (0, 0, 0, 0)); q = ImageDraw.Draw(d)
    for x, y, r in ((300, 118, 46), (985, 478, 54)):
        x, y, r = x * S, y * S, r * S
        q.polygon([(x + math.cos(a * math.pi / 4) * (r if a % 2 == 0 else r * .14), y + math.sin(a * math.pi / 4) * (r if a % 2 == 0 else r * .14)) for a in range(8)], fill=(255, 255, 255, 255))
    img.alpha_composite(d.filter(ImageFilter.GaussianBlur(9 * S))); img.alpha_composite(d)
    img = img.resize((W, W), Image.LANCZOS); return img.crop(img.getbbox())


def zone_bg(w, h, cx, cy, r, rays=True):
    """Fondo: noche violeta con el circulo de la zona ardiendo."""
    y, x = np.mgrid[0:h, 0:w].astype(float); d = np.hypot(x - cx, y - cy) / r; a = np.arctan2(y - cy, x - cx)
    c = hx('0d0820') + (hx('3a1a6a') - hx('0d0820')) * np.exp(-(d / 1.5) ** 2)[..., None]
    if rays:
        c += hx('ff6a20') * (np.clip(np.cos(a * 12 + .3), 0, 1) ** 3 * np.exp(-d * 1.1) * .30)[..., None]
    c += hx('ff5a14') * (np.exp(-((d - 1) / .10) ** 2) * .55)[..., None] + hx('ffd070') * (np.exp(-((d - 1) / .018) ** 2) * .95)[..., None]
    c += hx('ff9a3a') * (np.exp(-((d - .84) / .010) ** 2) * .35)[..., None]
    tick = (np.abs(((a / (2 * math.pi) * 48) % 1) - .5) < .13) & (d > .87) & (d < .95)
    c += hx('ffb050') * (tick * .55)[..., None]
    c += hx('ff8a30') * (np.exp(-(d / .75) ** 2) * .30)[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')


def fit(im, w): return im.resize((int(w), int(im.height * w / im.width)), Image.LANCZOS)


def put(bg, im, cx, cy, glow=0):
    x, y = int(cx - im.width / 2), int(cy - im.height / 2)
    if glow:
        s = Image.new('L', bg.size, 0); s.paste(im.getchannel('A'), (x, y))
        bg.alpha_composite(layer(s.filter(ImageFilter.GaussianBlur(glow)), (8, 3, 20), .75))
    t = Image.new('RGBA', bg.size, (0, 0, 0, 0)); t.paste(im, (x, y)); bg.alpha_composite(t)


logo = wordmark(); fit(logo, 640).save(os.path.join(A, 'ui', 'logo.png'))
hero = Image.open(os.path.join(B, 'guerrero.png')).convert('RGBA'); hero = hero.crop(hero.getbbox())
trio = Image.open(os.path.join(B, 'heroes.png')).convert('RGBA'); trio = trio.crop(trio.getbbox())
fit(trio, 820).save(os.path.join(A, 'ui', 'heroes.png'))
# icono adaptable: Android recorta en circulo o cuadrado; solo es seguro el centro (264 de 432)
K = 864
bg = zone_bg(K, K, K / 2, K / 2, K * .30); fg = Image.new('RGBA', (K, K), (0, 0, 0, 0))
put(fg, fit(hero, 385), K * .5, K * .43, 10)
lw = fit(logo, 352); put(fg, lw, K * .5, K * .645, 9)
bg.convert('RGB').resize((432, 432), Image.LANCZOS).save(os.path.join(A, 'icon_bg.png'))
fg.resize((432, 432), Image.LANCZOS).save(os.path.join(A, 'icon_fg.png'))
c = int(K * .165); full = Image.alpha_composite(bg, fg).crop((c, c, K - c, K - c)).resize((512, 512), Image.LANCZOS)
m = Image.new('L', (2048, 2048), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, 2047, 2047], 400, fill=255); full.putalpha(m.resize((512, 512), Image.LANCZOS))
full.save(os.path.join(A, 'icon.png')); full.resize((192, 192), Image.LANCZOS).save(os.path.join(A, 'icon_192.png'))
# arranque: mismo color de fondo que boot_splash/bg_color para que no se note el borde
W, H = 1080, 1920
s = zone_bg(W, H, W / 2, H * .43, 430); base = np.array([23, 13, 48.])
y, x = np.mgrid[0:H, 0:W].astype(float); e = np.minimum.reduce([x, W - 1 - x, y, H - 1 - y]); t = np.clip(e / 150, 0, 1)[..., None]
s = Image.fromarray(np.dstack([np.asarray(s, float)[..., :3] * t + base * (1 - t), np.full((H, W), 255)]).astype(np.uint8), 'RGBA')
put(s, fit(trio, 960), W / 2, H * .40, 22); put(s, fit(logo, 800), W / 2, H * .60, 26)
s.convert('RGB').save(os.path.join(A, 'splash.png'))
