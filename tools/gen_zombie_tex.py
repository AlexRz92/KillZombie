"""Convierte las texturas (paletas) de los aventureros KayKit en versiones zombi.

Uso: python3 tools/gen_zombie_tex.py <carpeta_con_texturas_originales>
La piel (tonos durazno) pasa a verde podrido y la ropa se desatura y oscurece.
"""
import colorsys
import os
import sys
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else 'tex'
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'textures')
os.makedirs(OUT, exist_ok=True)

VARIANTS = {
    # nombre de salida: (textura origen, tono de piel (0-1), saturacion piel, factor ropa)
    'zombie_barbarian': ('barbarian_texture.png', 0.27, 0.42, 0.55),
    'zombie_engineer': ('engineer_texture.png', 0.24, 0.45, 0.6),
    'zombie_druid': ('druid_texture.png', 0.30, 0.38, 0.55),
    'zombie_rogue': ('rogue_texture.png', 0.22, 0.5, 0.6),
    'zombie_knight': ('knight_texture.png', 0.28, 0.4, 0.6),
    'zombie_king': ('barbarian_texture.png', 0.33, 0.48, 0.75),
    'zombie_bomber': ('engineer_texture.png', 0.17, 0.6, 0.9),
}


def is_skin(h, s, v):
    return 0.02 <= h <= 0.11 and 0.18 <= s <= 0.62 and v >= 0.55


def convert(src, skin_h, skin_s, cloth):
    im = Image.open(src).convert('RGB')
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if is_skin(hh, ss, vv):
                nr, ng, nb = colorsys.hsv_to_rgb(skin_h, skin_s + (ss - 0.4) * 0.4, vv * 0.82)
            else:
                # ropa: menos saturada, mas oscura y con un toque verdoso/sucio
                ss2 = ss * cloth
                vv2 = vv * (0.72 + 0.2 * cloth)
                nr, ng, nb = colorsys.hsv_to_rgb(hh, ss2, vv2)
                nr, ng, nb = nr * 0.95, ng * 1.0, nb * 0.88
            px[x, y] = (int(min(1, nr) * 255), int(min(1, ng) * 255), int(min(1, nb) * 255))
    return im


for name, (src, h, s, c) in VARIANTS.items():
    p = os.path.join(SRC, src)
    convert(p, h, s, c).save(os.path.join(OUT, name + '.png'))
    print('ok', name)
