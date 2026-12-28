"""Mini libreria para dibujar arte estilo caricatura (contorno grueso + sombreado cel).

Coordenadas en "unidades de diseño". Se dibuja a alta resolucion y se reduce con
LANCZOS para conseguir bordes suaves.
"""
import math
from PIL import Image, ImageDraw, ImageChops, ImageFilter

SS = 4  # supermuestreo
OUTLINE = (40, 26, 34, 255)


def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (c1[3] if len(c1) > 3 else 255,)


def darker(c, t=0.28):
    return mix(c, (30, 15, 40, 255), t)


def lighter(c, t=0.35):
    return mix(c, (255, 255, 240, 255), t)


class Art:
    def __init__(self, w, h, scale=2):
        self.w, self.h = w, h
        self.scale = scale
        self.k = scale * SS
        self.img = Image.new('RGBA', (int(w * self.k), int(h * self.k)), (0, 0, 0, 0))

    # ---------- geometria
    def _draw_shapes(self, d, shapes, grow=0.0, fill=255):
        k = self.k
        for s in shapes:
            t = s[0]
            if t == 'e':
                _, cx, cy, rx, ry = s
                d.ellipse([(cx - rx - grow) * k, (cy - ry - grow) * k, (cx + rx + grow) * k, (cy + ry + grow) * k], fill=fill)
            elif t == 'p':
                pts = [(x * k, y * k) for x, y in s[1]]
                d.polygon(pts, fill=fill)
                if grow > 0:
                    w = int(grow * 2 * k)
                    d.line(pts + [pts[0]], fill=fill, width=w, joint='curve')
                    r = grow * k
                    for x, y in pts:
                        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)
            elif t == 'r':
                _, x0, y0, x1, y1, rad = s
                d.rounded_rectangle([(x0 - grow) * k, (y0 - grow) * k, (x1 + grow) * k, (y1 + grow) * k],
                                    radius=max(0, (rad + grow) * k), fill=fill)
            elif t == 'l':
                pts = [(x * k, y * k) for x, y in s[1]]
                wdt = s[2] + grow * 2
                d.line(pts, fill=fill, width=int(wdt * k), joint='curve')
                r = wdt / 2 * k
                for x, y in (pts[0], pts[-1]):
                    d.ellipse([x - r, y - r, x + r, y + r], fill=fill)

    def mask(self, shapes, grow=0.0):
        m = Image.new('L', self.img.size, 0)
        self._draw_shapes(ImageDraw.Draw(m), shapes, grow)
        return m

    @staticmethod
    def _shift(m, dx, dy):
        return ImageChops.offset(m, int(dx), int(dy))

    def _paint(self, m, color):
        layer = Image.new('RGBA', self.img.size, color)
        a = ImageChops.multiply(m, layer.getchannel('A'))
        layer.putalpha(a)
        self.img = Image.alpha_composite(self.img, layer)

    # ---------- partes
    def part(self, shapes, color, outline=2.2, shade=0.3, light=0.3, sdir=(1, 1), soff=3.0, loff=2.2, ocolor=OUTLINE):
        if isinstance(color, str):
            color = hexc(color)
        m = self.mask(shapes)
        if outline > 0:
            self._paint(self.mask(shapes, outline), ocolor)
        self._paint(m, color)
        k = self.k
        if shade > 0:
            inner = self._shift(m, -sdir[0] * soff * k, -sdir[1] * soff * k)
            sm = ImageChops.subtract(m, inner)
            self._paint(sm, darker(color, shade))
        if light > 0:
            inner = self._shift(m, sdir[0] * loff * k, sdir[1] * loff * k)
            lm = ImageChops.subtract(m, inner)
            lm = ImageChops.multiply(lm, self._shift(m, -sdir[0] * 1.2 * k, -sdir[1] * 1.2 * k))
            self._paint(lm, lighter(color, light))
        return m

    def flat(self, shapes, color, alpha=255, blur=0):
        if isinstance(color, str):
            color = hexc(color, alpha)
        m = self.mask(shapes)
        if blur:
            m = m.filter(ImageFilter.GaussianBlur(blur * self.k))
        if alpha < 255:
            m = m.point(lambda v: v * alpha // 255)
        self._paint(m, color[:3] + (255,))

    def glow(self, shapes, color, blur=4, alpha=200):
        self.flat(shapes, color, alpha, blur)

    def eye(self, cx, cy, r, pupil='#1d1420', iris=None, look=(0.25, 0.1), white=True, ry=None):
        ry = ry or r
        if white:
            self.part([('e', cx, cy, r, ry)], '#ffffff', outline=1.4, shade=0.12, light=0, soff=1.2)
            self.part([('e', cx + look[0] * r, cy + look[1] * r, r * 0.62, ry * 0.68)], iris or pupil, outline=0, shade=0, light=0)
        else:
            self.part([('e', cx, cy, r, ry)], pupil, outline=0, shade=0, light=0)
        self.flat([('e', cx + look[0] * r - r * 0.25, cy - ry * 0.3, r * 0.28, r * 0.28)], '#ffffff')

    # ---------- salida
    def save(self, path, silhouette=False):
        out = self.img.resize((int(self.w * self.scale), int(self.h * self.scale)), Image.LANCZOS)
        out.save(path)
        if silhouette:
            a = out.getchannel('A')
            white = Image.new('RGBA', out.size, (255, 255, 255, 255))
            white.putalpha(a)
            white.save(path.replace('.png', '_w.png'))
        return out


def star_points(cx, cy, r1, r2, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(rot + i * 180 / n)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def arc_points(cx, cy, r, a0, a1, n=24):
    return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r,
             cy + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]


def radial(size, inner, outer, power=1.6):
    """Imagen RGBA con degradado radial (para brillos y particulas)."""
    img = Image.new('RGBA', (size, size))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / c
            if d > 1:
                px[x, y] = (0, 0, 0, 0)
                continue
            t = d ** power
            col = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(4))
            px[x, y] = col
    return img
