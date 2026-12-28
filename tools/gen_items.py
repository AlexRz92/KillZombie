"""Genera armas, equipo, iconos, objetos, efectos, escenario e interfaz."""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter
from artlib import Art, hexc, star_points, arc_points, radial, lighter, darker

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sprites')
os.makedirs(OUT, exist_ok=True)


def P(name):
    return os.path.join(OUT, name)


# ================================================================ ARMAS EN MANO
# Dibujadas apuntando a la derecha, el mango en (8, 16).
def held_sword(blade='#dfe6ee', guard='#f5c542'):
    a = Art(64, 32)
    a.part([('p', [(18, 12), (54, 12), (62, 16), (54, 20), (18, 20)])], blade, soff=2, light=0.6)
    a.part([('l', [(22, 16), (52, 16)], 1)], darker(hexc(blade), 0.15), outline=0, shade=0, light=0)
    a.part([('r', 14, 5, 19, 27, 2)], guard, light=0.5)
    a.part([('r', 4, 13, 15, 19, 2)], '#6b3e26')
    a.part([('e', 4, 16, 3.5, 3.5)], guard, outline=1.6, light=0.5)
    return a


def held_hammer():
    a = Art(64, 40)
    a.part([('r', 4, 17, 44, 23, 2)], '#7a4a2a', soff=1.5)
    a.part([('r', 40, 4, 62, 36, 5)], '#9aa3b5', soff=3, light=0.5)
    a.part([('r', 38, 10, 64, 30, 3)], '#f5c542', outline=1.8, soff=2, light=0.5)
    a.flat([('p', star_points(51, 20, 6, 2.6))], '#fff3b0')
    return a


def held_spear():
    a = Art(80, 24)
    a.part([('r', 2, 10, 60, 14, 2)], '#8a5a34', soff=1.2)
    a.part([('p', [(56, 6), (78, 12), (56, 18), (60, 12)])], '#9fe8ff', soff=2, light=0.6)
    a.part([('l', [(52, 8), (52, 16)], 2.5)], '#e04a4a', outline=1.4, shade=0.1)
    return a


# ================================================================ ICONOS (64x64)
def icon_bg():
    return Art(64, 64)


def ic_sword():
    a = icon_bg()
    a.part([('p', [(14, 46), (44, 10), (54, 8), (52, 18), (18, 50)])], '#e6edf5', light=0.6)
    a.part([('l', [(18, 46), (48, 14)], 1)], '#aab4c4', outline=0, shade=0, light=0)
    a.part([('l', [(10, 40), (24, 54)], 5)], '#f5c542', light=0.5)
    a.part([('l', [(8, 56), (16, 48)], 5)], '#6b3e26')
    a.part([('e', 7, 57, 4, 4)], '#f5c542', outline=1.6)
    return a


def ic_hammer():
    a = icon_bg()
    a.part([('l', [(14, 52), (40, 26)], 6)], '#7a4a2a')
    a.part([('p', [(26, 18), (42, 2), (62, 22), (46, 38)])], '#9aa3b5', soff=3, light=0.5)
    a.part([('p', [(31, 18), (42, 7), (57, 22), (46, 33)])], '#f5c542', outline=1.6, light=0.5)
    a.flat([('p', star_points(44, 20, 7, 3))], '#fff3b0')
    return a


def ic_spear():
    a = icon_bg()
    a.part([('l', [(8, 56), (42, 22)], 5)], '#8a5a34')
    a.part([('p', [(36, 22), (58, 6), (42, 28)])], '#9fe8ff', soff=2, light=0.6)
    a.part([('p', [(36, 22), (58, 6), (42, 28), (40, 24)])], '#9fe8ff', soff=2, light=0.6)
    a.part([('l', [(34, 20), (44, 30)], 4)], '#e04a4a', outline=1.4)
    return a


def ic_helmet():
    a = icon_bg()
    a.part([('e', 32, 36, 22, 22)], '#a7b0c0', soff=4, light=0.5)
    a.part([('r', 8, 34, 56, 44, 4)], '#7d8799', soff=2)
    a.part([('r', 18, 40, 46, 50, 3)], '#2a2030', outline=1.6, shade=0, light=0)
    a.part([('p', [(28, 14), (32, 2), (36, 14)])], '#e04a4a', outline=1.6)
    a.part([('l', [(32, 16), (32, 34)], 3)], '#f5c542', outline=1.4, light=0.5)
    return a


def ic_armor():
    a = icon_bg()
    a.part([('p', [(10, 14), (22, 8), (32, 14), (42, 8), (54, 14), (56, 30), (48, 30), (48, 58), (16, 58), (16, 30), (8, 30)])], '#a7b0c0', soff=4, light=0.5)
    a.part([('p', [(22, 16), (32, 22), (42, 16), (42, 50), (22, 50)])], '#8590a4', outline=1.6, shade=0.2)
    a.part([('e', 32, 32, 6, 6)], '#3a8fff', outline=1.6, light=0.7)
    return a


def ic_gloves():
    a = icon_bg()
    a.part([('r', 16, 40, 44, 58, 4)], '#8a5a34', soff=2)
    a.part([('r', 14, 18, 46, 46, 10)], '#c27a3a', soff=3, light=0.4)
    for x in (18, 26, 34):
        a.part([('r', x, 8, x + 8, 28, 4)], '#c27a3a', outline=1.8, soff=2)
    a.part([('e', 46, 32, 6, 9)], '#c27a3a', outline=1.8, soff=2)
    a.part([('r', 16, 44, 44, 48, 1)], '#f5c542', outline=1.2, shade=0, light=0.4)
    return a


def ic_boots():
    a = icon_bg()
    a.part([('p', [(14, 8), (34, 8), (34, 40), (54, 44), (56, 56), (10, 56), (12, 36)])], '#8a4a2a', soff=3, light=0.4)
    a.part([('r', 10, 52, 56, 58, 2)], '#3a2a2a', outline=1.6, shade=0, light=0)
    a.part([('r', 12, 8, 36, 16, 3)], '#e8dcc0', outline=1.6, shade=0.2)
    a.part([('p', [(36, 18), (52, 10), (48, 22)])], '#ffffff', outline=1.4, shade=0.2)  # ala
    return a


def ic_ring():
    a = icon_bg()
    a.part([('e', 32, 38, 20, 18)], '#f5c542', soff=3, light=0.5)
    a.flat([('e', 32, 40, 13, 11)], (0, 0, 0, 0))
    m = a.mask([('e', 32, 40, 12, 10)])
    a.img.putalpha(Image.composite(Image.new('L', a.img.size, 0), a.img.getchannel('A'), m))
    a.part([('e', 32, 38, 12.5, 10.5)], (0, 0, 0, 0), outline=1.6, shade=0, light=0)
    a.part([('p', [(22, 16), (32, 6), (42, 16), (32, 28)])], '#d04aff', soff=2, light=0.7)
    return a


# ---------- iconos de habilidades
def ic_slash():
    a = icon_bg()
    a.part([('p', arc_points(30, 34, 26, -150, 40) + arc_points(34, 30, 14, 40, -150, 16))], '#ffffff', outline=2, shade=0.15, light=0)
    ic = ic_sword()
    return a, ic


def ic_kunai():
    a = icon_bg()
    for dy in (-12, 0, 12):
        a.part([('p', [(10, 32 + dy), (40, 28 + dy), (58, 32 + dy), (40, 36 + dy)])], '#cfd8e6', outline=2, light=0.6, soff=1.5)
        a.part([('r', 4, 30 + dy, 14, 34 + dy, 1)], '#e04a4a', outline=1.4)
    return a


def ic_fireswords():
    a = icon_bg()
    a.glow([('e', 32, 32, 26, 26)], '#ff7a1a', blur=4, alpha=150)
    for ang in (0, 120, 240):
        r = math.radians(ang)
        cx, cy = 32 + math.cos(r) * 16, 32 + math.sin(r) * 16
        d = (math.cos(r + 1.57), math.sin(r + 1.57))
        a.part([('l', [(cx - d[0] * 10, cy - d[1] * 10), (cx + d[0] * 10, cy + d[1] * 10)], 6)], '#ffb02a', outline=1.8, light=0.6)
    a.part([('e', 32, 32, 6, 6)], '#ffe07a', outline=1.6)
    return a


def ic_lightning():
    a = icon_bg()
    a.glow([('p', [(38, 2), (14, 36), (30, 36), (22, 62), (52, 24), (34, 24), (44, 2)])], '#5ad8ff', blur=3, alpha=200)
    a.part([('p', [(38, 2), (14, 36), (30, 36), (22, 62), (52, 24), (34, 24), (44, 2)])], '#fff36a', light=0.6)
    return a


def ic_frost():
    a = icon_bg()
    a.glow([('e', 32, 32, 26, 26)], '#7ad8ff', blur=4, alpha=160)
    for i in range(6):
        r = math.radians(i * 60)
        x, y = 32 + math.cos(r) * 24, 32 + math.sin(r) * 24
        a.part([('l', [(32, 32), (x, y)], 4)], '#dff6ff', outline=1.6, shade=0.15)
        mx, my = 32 + math.cos(r) * 15, 32 + math.sin(r) * 15
        for s in (-0.7, 0.7):
            a.part([('l', [(mx, my), (mx + math.cos(r + s) * 7, my + math.sin(r + s) * 7)], 2.6)], '#dff6ff', outline=1.2, shade=0)
    a.part([('e', 32, 32, 6, 6)], '#9fe8ff', outline=1.6, light=0.6)
    return a


def ic_meteor():
    a = icon_bg()
    a.glow([('p', [(58, 4), (34, 22), (20, 46), (40, 36)])], '#ff7a1a', blur=4, alpha=200)
    a.part([('p', [(60, 2), (30, 24), (40, 38)])], '#ffb02a', outline=1.6, shade=0.1, light=0.4)
    a.part([('e', 24, 42, 15, 15)], '#ff5a1a', soff=3, light=0.6)
    a.part([('e', 21, 45, 6, 5)], '#a33a1a', outline=1.2, shade=0, light=0)
    return a


def ic_boomerang():
    a = icon_bg()
    a.part([('p', [(8, 14), (22, 8), (36, 30), (56, 40), (54, 54), (28, 46)])], '#e8a23a', soff=3, light=0.5)
    a.part([('l', [(16, 16), (30, 36), (50, 46)], 2)], '#c0392b', outline=0, shade=0, light=0)
    return a


def ic_aura():
    a = icon_bg()
    a.glow([('e', 32, 32, 28, 28)], '#fff3a0', blur=5, alpha=200)
    a.part([('e', 32, 32, 24, 24)], (0, 0, 0, 0), outline=0, shade=0, light=0)
    for r_ in (24, 16):
        a.part([('e', 32, 32, r_, r_)], '#ffe57a', outline=2, shade=0.2, light=0.4)
    a.part([('p', star_points(32, 32, 12, 5, 4, -90))], '#ffffff', outline=1.6, shade=0.1)
    return a


def ic_heart():
    a = icon_bg()
    a.part([('e', 22, 24, 13, 13), ('e', 42, 24, 13, 13), ('p', [(10, 30), (54, 30), (32, 56)])], '#ff4a5a', soff=3, light=0.6)
    return a


def ic_magnet():
    a = icon_bg()
    a.part([('l', arc_points(32, 30, 16, 0, 180, 20), 12)], '#e04a4a', soff=2, light=0.4)
    a.part([('r', 10, 30, 22, 46, 2), ('r', 42, 30, 54, 46, 2)], '#c9d0dc', light=0.6)
    return a


def ic_fury():
    a = icon_bg()
    a.glow([('e', 32, 34, 26, 26)], '#ff3a1a', blur=4, alpha=140)
    a.part([('p', [(32, 4), (44, 22), (52, 14), (54, 40), (32, 60), (10, 40), (12, 14), (20, 22)])], '#ff5a2a', soff=3, light=0.5)
    a.part([('p', [(32, 22), (42, 40), (32, 52), (22, 40)])], '#ffd84a', outline=1.4, shade=0.1)
    return a


def ic_shield():
    a = icon_bg()
    a.part([('p', [(32, 4), (56, 12), (54, 36), (32, 60), (10, 36), (8, 12)])], '#3a8fe0', soff=3, light=0.5)
    a.part([('p', [(32, 12), (48, 18), (46, 34), (32, 50), (18, 34), (16, 18)])], '#f5c542', outline=1.6, shade=0.2, light=0.5)
    return a


def ic_clock():
    a = icon_bg()
    a.part([('e', 32, 34, 24, 24)], '#f5c542', soff=3, light=0.5)
    a.part([('e', 32, 34, 18, 18)], '#ffffff', outline=1.6, shade=0.1)
    a.part([('l', [(32, 34), (32, 22)], 3)], '#2a2030', outline=0, shade=0, light=0)
    a.part([('l', [(32, 34), (41, 38)], 3)], '#2a2030', outline=0, shade=0, light=0)
    a.part([('r', 28, 4, 36, 12, 2)], '#f5c542', outline=1.6)
    return a


def ic_clover():
    a = icon_bg()
    a.part([('l', [(32, 34), (40, 58)], 3)], '#2f8a3a', outline=1.4)
    for ang in (0, 90, 180, 270):
        r = math.radians(ang + 45)
        x, y = 32 + math.cos(r) * 12, 32 + math.sin(r) * 12
        a.part([('e', x, y, 11, 11)], '#4ad06a', outline=2, soff=2, light=0.5)
    return a


def ic_skull():
    a = icon_bg()
    a.part([('e', 32, 28, 22, 20), ('r', 20, 36, 44, 54, 6)], '#f0ece0', soff=3, light=0.4)
    a.part([('e', 24, 30, 6, 7), ('e', 40, 30, 6, 7)], '#2a2030', outline=0, shade=0, light=0)
    a.part([('p', [(32, 38), (28, 44), (36, 44)])], '#2a2030', outline=0, shade=0, light=0)
    for x in (26, 32, 38):
        a.part([('l', [(x, 48), (x, 54)], 1.4)], '#2a2030', outline=0, shade=0, light=0)
    return a


def ic_pause():
    a = icon_bg()
    a.part([('r', 16, 12, 28, 52, 3), ('r', 36, 12, 48, 52, 3)], '#ffffff', shade=0.15, light=0)
    return a


def ic_lock():
    a = icon_bg()
    a.part([('l', arc_points(32, 28, 12, 180, 360, 16), 6)], '#a7b0c0')
    a.part([('r', 14, 28, 50, 56, 6)], '#f5c542', soff=2, light=0.5)
    a.part([('e', 32, 40, 4, 4), ('r', 30, 40, 34, 48, 1)], '#2a2030', outline=0, shade=0, light=0)
    return a


# ================================================================ OBJETOS
def gem(color):
    a = Art(24, 28)
    a.part([('p', [(12, 2), (22, 11), (12, 26), (2, 11)])], color, outline=1.8, soff=2.5, light=0.7)
    a.part([('p', [(12, 2), (16, 11), (12, 26), (8, 11)])], lighter(hexc(color), 0.25), outline=0, shade=0, light=0)
    a.flat([('p', [(5, 10), (9, 6), (11, 9)])], '#ffffff', alpha=220)
    return a


def coin():
    a = Art(28, 28)
    a.part([('e', 14, 14, 11, 11)], '#ffc928', soff=2.5, light=0.6)
    a.part([('e', 14, 14, 7, 7)], '#f0a818', outline=1.2, shade=0, light=0)
    a.part([('r', 12.5, 9, 15.5, 19, 1)], '#fff0a0', outline=0, shade=0, light=0)
    return a


def chest():
    a = Art(56, 48)
    a.part([('r', 6, 20, 50, 44, 4)], '#a0612e', soff=3)
    a.part([('r', 4, 8, 52, 24, 8)], '#c27a3a', soff=3, light=0.4)
    for x in (12, 40):
        a.part([('r', x, 8, x + 5, 44, 1)], '#f5c542', outline=1.4, light=0.5)
    a.part([('r', 4, 20, 52, 25, 1)], '#f5c542', outline=1.6, light=0.5)
    a.part([('r', 23, 18, 33, 30, 2)], '#f5c542', outline=1.6, light=0.6)
    a.part([('e', 28, 23, 1.6, 1.8)], '#2a2030', outline=0, shade=0, light=0)
    return a


def meat():
    a = Art(36, 28)
    a.part([('l', [(6, 22), (14, 16)], 4)], '#f0ece0', outline=1.6)
    a.part([('e', 4, 24, 3.5, 3.5), ('e', 7, 26, 3, 3)], '#f0ece0', outline=1.4)
    a.part([('e', 22, 12, 12, 9)], '#c4552e', soff=2.5, light=0.5)
    a.flat([('e', 19, 9, 4, 2)], '#ffffff', alpha=150)
    return a


def magnet_pick():
    return ic_magnet()


# ================================================================ EFECTOS
def fx_slash():
    """Media luna blanca (corte). Centro de giro en (16, 64)."""
    a = Art(128, 128, scale=2)
    outer = arc_points(16, 64, 104, -75, 75, 40)
    inner = arc_points(-40.8, 64, 130.8, 50.2, -50.2, 40)
    a.glow([('p', outer + inner)], '#ffffff', blur=3, alpha=140)
    a.flat([('p', outer + inner)], '#fff7c2', alpha=255)
    inner2 = arc_points(-60, 64, 165, 36, -36, 30)
    a.flat([('p', arc_points(16, 64, 104, -60, 60, 30) + inner2)], '#ffffff', alpha=255)
    return a


def fx_kunai():
    a = Art(36, 12)
    a.part([('p', [(8, 6), (24, 2), (35, 6), (24, 10)])], '#d8e2f0', outline=1.4, light=0.6, soff=1)
    a.part([('r', 1, 4.5, 9, 7.5, 1)], '#e04a4a', outline=1.2, shade=0, light=0)
    return a


def fx_firesword():
    a = Art(48, 20)
    a.glow([('l', [(6, 10), (44, 10)], 10)], '#ff6a1a', blur=3, alpha=180)
    a.part([('p', [(12, 6), (40, 7), (47, 10), (40, 13), (12, 14)])], '#ffd04a', outline=1.6, light=0.7, soff=1.5)
    a.part([('r', 8, 2, 12, 18, 1.5)], '#ff5a1a', outline=1.4)
    a.part([('r', 1, 8, 9, 12, 1.5)], '#6b3e26', outline=1.4, shade=0)
    return a


def fx_fireball():
    a = Art(48, 48)
    a.glow([('e', 24, 24, 22, 22)], '#ff5a1a', blur=4, alpha=200)
    a.flat([('e', 24, 24, 15, 15)], '#ff8a1a')
    a.flat([('e', 22, 22, 9, 9)], '#ffe07a')
    a.flat([('e', 20, 20, 4, 4)], '#ffffff')
    return a


def fx_acid():
    a = Art(24, 24)
    a.part([('e', 12, 12, 8, 8)], '#9bff4a', outline=1.8, light=0.6)
    a.flat([('e', 9, 9, 2.5, 2.5)], '#ffffff', alpha=220)
    return a


def fx_puddle():
    a = Art(64, 32)
    a.flat([('e', 32, 16, 30, 13), ('e', 14, 12, 10, 8), ('e', 50, 20, 11, 8)], '#7ae03a', alpha=170)
    a.flat([('e', 32, 15, 20, 8)], '#a8ff5a', alpha=120)
    return a


def fx_boomerang():
    a = Art(40, 40)
    a.part([('p', [(4, 8), (14, 3), (22, 18), (36, 26), (34, 37), (16, 30)])], '#e8a23a', soff=2, light=0.5)
    return a


def fx_ring(color, name, width=0.12):
    size = 256
    img = Image.new('RGBA', (size, size))
    px = img.load()
    c = (size - 1) / 2
    col = hexc(color)
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / c
            if d > 1:
                continue
            edge = max(0.0, 1 - abs(d - (1 - width)) / width)
            fill = 0.18 * d ** 2
            al = min(1.0, edge * 0.95 + fill)
            wh = edge ** 3
            px[x, y] = (int(col[0] + (255 - col[0]) * wh), int(col[1] + (255 - col[1]) * wh), int(col[2] + (255 - col[2]) * wh), int(al * 255))
    img.save(P(name))


def fx_glow():
    radial(64, (255, 255, 255, 255), (255, 255, 255, 0), 0.9).save(P('fx_glow.png'))


def fx_spark():
    a = Art(32, 32)
    a.glow([('e', 16, 16, 10, 10)], '#ffffff', blur=3, alpha=160)
    a.flat([('p', star_points(16, 16, 15, 3, 4, -90))], '#ffffff')
    return a


def fx_puff():
    a = Art(64, 64)
    for (x, y, r) in [(32, 34, 18), (20, 28, 12), (44, 26, 13), (24, 44, 11), (44, 44, 12)]:
        a.part([('e', x, y, r, r)], '#ffffff', outline=0, shade=0.12, light=0, soff=3)
    return a


def fx_shadow():
    a = Art(64, 24)
    a.flat([('e', 32, 12, 30, 10)], '#000000', alpha=255, blur=1.5)
    return a


def fx_warning():
    a = Art(64, 64)
    a.flat([('e', 32, 32, 31, 31)], '#ff2a2a', alpha=90)
    a.part([('e', 32, 32, 30, 30)], (0, 0, 0, 0), outline=0, shade=0, light=0)
    return a


# ================================================================ ESCENARIO
def grass_tile():
    size = 512
    rnd = random.Random(7)
    img = Image.new('RGBA', (size, size), hexc('#6cc24a'))
    blobs = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(blobs)
    for _ in range(26):
        x, y, r = rnd.randint(0, size), rnd.randint(0, size), rnd.randint(30, 80)
        col = hexc('#79cf55', 255) if rnd.random() < 0.55 else hexc('#62b545', 255)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.ellipse([x - r + ox, y - r * 0.7 + oy, x + r + ox, y + r * 0.7 + oy], fill=col)
    blobs = blobs.filter(ImageFilter.GaussianBlur(10))
    img = Image.alpha_composite(img, blobs)
    d = ImageDraw.Draw(img)
    for _ in range(140):
        x, y = rnd.randint(0, size), rnd.randint(0, size)
        col = hexc('#4f9e38') if rnd.random() < 0.6 else hexc('#8fde6a')
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                bx, by = x + ox, y + oy
                d.line([(bx, by), (bx - 3, by - 8)], fill=col, width=3)
                d.line([(bx + 4, by), (bx + 5, by - 10)], fill=col, width=3)
                d.line([(bx + 8, by), (bx + 11, by - 7)], fill=col, width=3)
    for _ in range(18):
        x, y = rnd.randint(0, size), rnd.randint(0, size)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=hexc('#d9f5a0', 200))
    img.save(P('grass.png'))


def env_pine():
    a = Art(72, 96)
    a.part([('r', 32, 74, 40, 92, 2)], '#7a4a2a')
    for i, (y, w) in enumerate([(76, 30), (58, 25), (40, 19)]):
        col = ['#2f8a4a', '#38a055', '#43b862'][i]
        a.part([('p', [(36 - w, y), (36 + w, y), (36, y - 30)])], col, soff=3, light=0.35)
    return a


def env_tree():
    a = Art(88, 100)
    a.part([('r', 38, 66, 50, 96, 4)], '#8a5a34', soff=2)
    a.part([('e', 44, 44, 38, 30), ('e', 24, 52, 18, 16), ('e', 64, 52, 18, 16), ('e', 44, 22, 24, 20)], '#4caf50', soff=5, light=0.4)
    for (x, y) in [(30, 36), (56, 30), (62, 56), (40, 58)]:
        a.part([('e', x, y, 3.5, 3.5)], '#ff5a5a', outline=1.4, light=0.6)
    return a


def env_bush():
    a = Art(56, 40)
    a.part([('e', 28, 24, 24, 14), ('e', 16, 20, 12, 11), ('e', 38, 18, 13, 12)], '#3f9e48', soff=3, light=0.4)
    return a


def env_rock():
    a = Art(48, 36)
    a.part([('p', [(4, 30), (8, 14), (20, 6), (36, 8), (44, 20), (44, 32)])], '#a6adb8', soff=4, light=0.5)
    a.part([('p', [(28, 30), (32, 20), (44, 22), (44, 32)])], '#8a919c', outline=1.4, shade=0.2)
    return a


def env_flowers():
    a = Art(40, 28)
    for (x, y, c) in [(8, 16, '#ff6a8a'), (20, 10, '#ffd84a'), (32, 18, '#ffffff')]:
        a.part([('l', [(x, y + 4), (x, y + 12)], 1.6)], '#2f8a3a', outline=0, shade=0, light=0)
        for i in range(5):
            r = math.radians(i * 72)
            a.part([('e', x + math.cos(r) * 3.5, y + math.sin(r) * 3.5, 3, 3)], c, outline=1.2, shade=0.1, light=0)
        a.part([('e', x, y, 2, 2)], '#ffb02a', outline=0.8, shade=0, light=0)
    return a


def env_grave():
    a = Art(40, 52)
    a.flat([('e', 20, 46, 18, 5)], '#5a8a3a', alpha=200)
    a.part([('r', 6, 6, 34, 48, 14)], '#9aa3b0', soff=3, light=0.4)
    a.part([('r', 18, 14, 22, 32, 1), ('r', 12, 18, 28, 22, 1)], '#6a7280', outline=0, shade=0, light=0)
    return a


def env_skullpole():
    a = Art(36, 72)
    a.part([('l', [(18, 26), (18, 68)], 4)], '#7a5a3a')
    a.part([('l', [(18, 40), (6, 32)], 2.5)], '#7a5a3a', outline=1.4)
    a.part([('e', 18, 18, 11, 10), ('r', 12, 22, 24, 30, 3)], '#f0ece0', soff=2)
    a.part([('e', 14, 18, 3, 3.5), ('e', 22, 18, 3, 3.5)], '#2a2030', outline=0, shade=0, light=0)
    return a


def env_mushroom():
    a = Art(32, 32)
    a.part([('r', 12, 16, 20, 30, 3)], '#f0ece0', soff=1.5)
    a.part([('e', 16, 15, 14, 10)], '#e04a4a', soff=2.5, light=0.4)
    for (x, y) in [(10, 12), (20, 10), (17, 17)]:
        a.flat([('e', x, y, 2.4, 2)], '#ffffff')
    return a


def env_campfire():
    a = Art(48, 40)
    a.part([('l', [(6, 34), (42, 26)], 6)], '#7a4a2a')
    a.part([('l', [(6, 26), (42, 34)], 6)], '#8a5a34')
    return a


# ================================================================ INTERFAZ
def ui_joy_base():
    a = Art(160, 160, scale=1)
    a.flat([('e', 80, 80, 76, 76)], '#000000', alpha=70)
    a.part([('e', 80, 80, 72, 72)], (0, 0, 0, 0), outline=0, shade=0, light=0)
    m = a.mask([('e', 80, 80, 74, 74)])
    m2 = a.mask([('e', 80, 80, 68, 68)])
    from PIL import ImageChops
    a._paint(ImageChops.subtract(m, m2), (255, 255, 255, 170))
    return a


def ui_joy_knob():
    a = Art(72, 72, scale=1)
    a.part([('e', 36, 36, 30, 30)], '#ffffff', outline=3, ocolor=(40, 26, 34, 200), shade=0.18, light=0, soff=4)
    return a


def app_icon():
    a = Art(192, 192, scale=1)
    a.part([('r', 6, 6, 186, 186, 40)], '#ff8a2a', outline=4, shade=0.25, light=0.2, soff=10)
    a.glow([('e', 96, 110, 74, 74)], '#ffe07a', blur=10, alpha=180)
    img = a.img
    return a


def main():
    # armas en mano
    held_sword().save(P('w_sword.png'))
    held_hammer().save(P('w_hammer.png'))
    held_spear().save(P('w_spear.png'))
    # iconos de equipo
    for name, fn in [('i_sword', ic_sword), ('i_hammer', ic_hammer), ('i_spear', ic_spear), ('i_helmet', ic_helmet),
                     ('i_armor', ic_armor), ('i_gloves', ic_gloves), ('i_boots', ic_boots), ('i_ring', ic_ring),
                     ('s_kunai', ic_kunai), ('s_fire', ic_fireswords), ('s_bolt', ic_lightning), ('s_frost', ic_frost),
                     ('s_meteor', ic_meteor), ('s_boomerang', ic_boomerang), ('s_aura', ic_aura),
                     ('s_heart', ic_heart), ('s_magnet', ic_magnet), ('s_fury', ic_fury), ('s_shield', ic_shield),
                     ('s_clock', ic_clock), ('s_clover', ic_clover), ('u_skull', ic_skull), ('u_pause', ic_pause),
                     ('u_lock', ic_lock)]:
        fn().save(P(name + '.png'))
    bg, sw = ic_slash()
    bg.img = Image.alpha_composite(bg.img, sw.img)
    bg.save(P('s_slash.png'))
    # objetos
    gem('#4ab8ff').save(P('gem_blue.png'))
    gem('#4ade6a').save(P('gem_green.png'))
    gem('#ff4a8a').save(P('gem_red.png'))
    coin().save(P('coin.png'))
    chest().save(P('chest.png'))
    meat().save(P('meat.png'))
    # efectos
    fx_slash().save(P('fx_slash.png'))
    fx_kunai().save(P('fx_kunai.png'))
    fx_firesword().save(P('fx_firesword.png'))
    fx_fireball().save(P('fx_fireball.png'))
    fx_acid().save(P('fx_acid.png'))
    fx_puddle().save(P('fx_puddle.png'))
    fx_boomerang().save(P('fx_boomerang.png'))
    fx_spark().save(P('fx_spark.png'))
    fx_puff().save(P('fx_puff.png'))
    fx_shadow().save(P('fx_shadow.png'))
    fx_glow()
    fx_ring('#7ad8ff', 'fx_frost.png')
    fx_ring('#ffe57a', 'fx_aura.png', 0.08)
    fx_ring('#ff7a3a', 'fx_shock.png')
    fx_ring('#ff3a3a', 'fx_warn.png', 0.06)
    # escenario
    grass_tile()
    for name, fn in [('e_pine', env_pine), ('e_tree', env_tree), ('e_bush', env_bush), ('e_rock', env_rock),
                     ('e_flowers', env_flowers), ('e_grave', env_grave), ('e_skullpole', env_skullpole),
                     ('e_mushroom', env_mushroom), ('e_logs', env_campfire)]:
        fn().save(P(name + '.png'))
    # interfaz
    ui_joy_base().save(P('u_joy_base.png'))
    ui_joy_knob().save(P('u_joy_knob.png'))


if __name__ == '__main__':
    main()


def make_app_icon():
    from artlib import Art
    a = Art(192, 192, scale=1)
    a.part([('r', 4, 4, 188, 188, 42)], '#ff8a2a', outline=4, shade=0.3, light=0.25, soff=12, loff=6)
    img = a.img.resize((192, 192), Image.LANCZOS)
    glow = radial(150, (255, 240, 150, 200), (255, 200, 80, 0), 1.2)
    img.alpha_composite(glow, (21, 30))
    z = Image.open(P('z_normal.png'))
    z = z.resize((int(z.width * 0.9), int(z.height * 0.9)), Image.LANCZOS)
    img.alpha_composite(z, (82, 52))
    h = Image.open(P('hero_0.png'))
    img.alpha_composite(h, (2, 44))
    w = Image.open(P('w_sword.png')).rotate(35, expand=True, resample=Image.BICUBIC)
    img.alpha_composite(w, (72, 20))
    img.save(os.path.join(OUT, '..', 'icon.png'))


make_app_icon()
