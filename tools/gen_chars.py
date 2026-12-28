"""Genera personaje, zombis y jefes."""
import os
from artlib import Art, hexc, star_points

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sprites')
os.makedirs(OUT, exist_ok=True)


def P(name):
    return os.path.join(OUT, name)


SKIN = '#ffd9b3'

# ------------------------------------------------------------------ HEROE
# colores de ropa segun rareza de la armadura
HERO_OUTFITS = [
    ('#4a8fe0', '#8a5a34', '#c0392b'),   # comun: tunica azul, cinturon, capa roja
    ('#3fbf6a', '#6b4b2a', '#2f6fb5'),   # raro
    ('#9b59d6', '#4a3060', '#f1c40f'),   # epico
    ('#f39c12', '#7a3f12', '#e74c3c'),   # legendario
]


def hero(variant=0, head_only=False):
    tunic, belt, cape = HERO_OUTFITS[variant]
    a = Art(64, 72) if not head_only else Art(64, 56)
    oy = 0 if not head_only else -2
    if not head_only:
        # capa
        a.part([('p', [(18, 34), (40, 33), (44, 60), (14, 62)])], cape, soff=2.5)
        # piernas y botas
        a.part([('r', 22, 52, 30, 64, 3)], '#3b2f4a', shade=0.2)
        a.part([('r', 34, 52, 42, 64, 3)], '#3b2f4a', shade=0.2)
        a.part([('r', 20, 60, 31, 68, 3)], '#6b3e26')
        a.part([('r', 33, 60, 44, 68, 3)], '#6b3e26')
        # cuerpo
        a.part([('r', 19, 36, 45, 57, 8)], tunic)
        a.part([('r', 19, 47, 45, 51, 1)], belt, outline=1.4, shade=0.1, light=0)
        a.part([('r', 29, 46, 35, 52, 1)], '#f5c542', outline=1.2, shade=0, light=0.2)
        # cuello de la tunica
        a.part([('p', [(25, 36), (39, 36), (32, 43)])], '#ffffff', outline=1.4, shade=0.15, light=0)
        # brazo trasero
        a.part([('e', 18, 45, 4.5, 5.5)], SKIN, outline=1.8, soff=1.5)
    # cabeza
    hy = 22 + oy
    a.part([('e', 32, hy, 20, 18)], SKIN, soff=3)
    # orejas
    a.part([('e', 13, hy + 2, 3.5, 4.5)], SKIN, outline=1.8, soff=1.4)
    # pelo: base + puntas
    spikes = [(10, hy - 2), (11, hy - 12), (6, hy - 18), (17, hy - 18), (16, hy - 26), (26, hy - 22),
              (30, hy - 31), (36, hy - 22), (46, hy - 27), (46, hy - 17), (56, hy - 19), (53, hy - 9), (55, hy - 1),
              (48, hy - 6), (42, hy - 10), (38, hy - 4), (33, hy - 10), (27, hy - 5), (22, hy - 10), (17, hy - 3)]
    a.part([('p', spikes)], '#ffcd3c', soff=2.5, loff=2)
    # mechones frontales
    a.part([('p', [(36, hy - 11), (47, hy - 12), (44, hy - 2)])], '#ffcd3c', outline=1.6, shade=0.25, soff=1.5)
    # ojos grandes mirando a la derecha
    a.eye(30, hy + 4, 4.2, iris='#3a5fcf', look=(0.3, 0.15), ry=5)
    a.eye(43, hy + 4, 4.2, iris='#3a5fcf', look=(0.3, 0.15), ry=5)
    # cejas decididas
    a.part([('l', [(26, hy - 3), (33, hy - 1)], 1.6)], '#6b4a1a', outline=0, shade=0, light=0)
    a.part([('l', [(40, hy - 1), (47, hy - 3)], 1.6)], '#6b4a1a', outline=0, shade=0, light=0)
    # mejillas y boca
    a.flat([('e', 25, hy + 11, 3.2, 2)], '#ff8a8a', alpha=170)
    a.flat([('e', 49, hy + 11, 3.2, 2)], '#ff8a8a', alpha=170)
    a.part([('p', [(34, hy + 12), (41, hy + 12), (37.5, hy + 15)])], '#a33a3a', outline=1.0, shade=0, light=0)
    if not head_only:
        # brazo delantero (donde va el arma)
        a.part([('e', 46, 45, 4.5, 5.5)], SKIN, outline=1.8, soff=1.5)
    return a


# ------------------------------------------------------------------ ZOMBIS
def zombie_normal():
    a = Art(64, 72)
    skin = '#8fd16a'
    # brazo trasero estirado
    a.part([('l', [(26, 40), (50, 37)], 6)], skin, outline=2, soff=1.8)
    a.part([('e', 52, 37, 4, 4)], skin, outline=1.8, soff=1.4)
    # piernas
    a.part([('r', 22, 52, 30, 66, 3)], '#6a4a3a', shade=0.25)
    a.part([('r', 34, 50, 42, 64, 3)], '#6a4a3a', shade=0.25)
    a.part([('e', 25, 66, 5.5, 3)], '#5a5a66')
    a.part([('e', 39, 64, 5.5, 3)], '#5a5a66')
    # camisa rota
    a.part([('p', [(19, 38), (45, 37), (46, 54), (41, 51), (37, 56), (32, 51), (26, 56), (19, 53)])], '#5b7fbf')
    a.part([('l', [(24, 43), (28, 48)], 1.2)], '#3a4f7a', outline=0, shade=0, light=0)
    # cabeza
    a.part([('e', 32, 24, 18, 16.5)], skin, soff=3)
    # pelo despeinado
    a.part([('p', [(15, 20), (14, 12), (20, 14), (21, 6), (28, 11), (33, 4), (37, 11), (44, 7), (45, 14), (50, 15), (48, 21), (40, 15), (30, 17), (22, 15)])], '#4a3a3a', soff=1.8)
    # cicatriz
    a.part([('l', [(19, 27), (24, 33)], 1)], '#4a6b35', outline=0, shade=0, light=0)
    for t in (0.3, 0.7):
        x, y = 19 + 5 * t, 27 + 6 * t
        a.part([('l', [(x - 2, y + 1.5), (x + 2, y - 1.5)], 0.8)], '#4a6b35', outline=0, shade=0, light=0)
    # ojos desiguales
    a.eye(30, 23, 5.5, iris='#e8e03a', look=(0.2, 0.2))
    a.eye(42, 25, 3.8, iris='#e8e03a', look=(0.2, 0.2))
    # boca con dientes
    a.part([('p', [(28, 32), (46, 31), (44, 37), (30, 37)])], '#5a1e2a', outline=1.5, shade=0, light=0)
    a.part([('p', [(32, 32), (35, 32), (33.5, 35)])], '#ffffff', outline=0, shade=0, light=0)
    a.part([('p', [(39, 32), (42, 31.5), (40.5, 34.5)])], '#ffffff', outline=0, shade=0, light=0)
    # brazo delantero estirado
    a.part([('l', [(30, 44), (55, 43)], 6.5)], skin, outline=2, soff=1.8)
    a.part([('e', 57, 43, 4.2, 4.2)], skin, outline=1.8, soff=1.4)
    a.part([('r', 30, 40, 38, 48, 2)], '#5b7fbf', outline=1.6, shade=0.25, soff=1.5)
    return a


def zombie_runner():
    a = Art(64, 72)
    skin = '#b5d96a'
    a.part([('l', [(28, 42), (52, 34)], 5)], skin, outline=2, soff=1.6)
    a.part([('r', 20, 52, 27, 66, 3)], '#3a3a4a')
    a.part([('r', 33, 48, 40, 62, 3)], '#3a3a4a')
    a.part([('e', 23, 66, 5, 3)], '#e8e8e8')
    a.part([('e', 37, 62, 5, 3)], '#e8e8e8')
    # sudadera roja inclinada
    a.part([('p', [(20, 40), (42, 34), (46, 50), (24, 56)])], '#e04a4a')
    a.part([('e', 33, 30, 18, 14)], '#c43a3a', soff=2)  # capucha
    a.part([('e', 36, 26, 14, 13)], skin, soff=2.5)
    a.eye(36, 24, 4.5, iris='#ff3030', look=(0.35, 0.1))
    a.eye(45, 25, 3.5, iris='#ff3030', look=(0.35, 0.1))
    a.part([('p', [(35, 32), (48, 31), (46, 36)])], '#5a1e2a', outline=1.4, shade=0, light=0)
    a.part([('p', [(38, 32), (40, 32), (39, 34)])], '#ffffff', outline=0, shade=0, light=0)
    a.part([('l', [(32, 44), (56, 38)], 5)], skin, outline=2, soff=1.6)
    a.part([('e', 57, 38, 3.6, 3.6)], skin, outline=1.6, soff=1.2)
    return a


def zombie_brute():
    a = Art(80, 84)
    skin = '#7fae7a'
    a.part([('e', 60, 44, 9, 10)], skin)
    a.part([('r', 24, 64, 36, 80, 4)], '#4a3a5a')
    a.part([('r', 44, 64, 56, 80, 4)], '#4a3a5a')
    # panzota
    a.part([('e', 40, 52, 26, 22)], skin, soff=4)
    a.part([('p', [(18, 40), (62, 40), (64, 58), (16, 58)])], '#f0f0e0', outline=2, shade=0.25, soff=2.5)
    a.part([('e', 40, 64, 14, 6)], skin, outline=1.6, shade=0.2)  # ombligo panza
    a.part([('e', 40, 64, 1.6, 1.2)], '#3a5a3a', outline=0, shade=0, light=0)
    # vendaje
    a.part([('l', [(22, 46), (52, 56)], 4)], '#e8dcc0', outline=1.4, shade=0.2, soff=1)
    # cabeza pequeña
    a.part([('e', 42, 24, 15, 13)], skin, soff=2.5)
    a.part([('r', 30, 13, 54, 17, 2)], '#3a2a2a', outline=1.5, shade=0, light=0)  # ceja unica
    a.eye(38, 22, 3.5, iris='#ff7a1a', look=(0.3, 0.2))
    a.eye(48, 22, 3.5, iris='#ff7a1a', look=(0.3, 0.2))
    a.part([('r', 32, 29, 54, 36, 3)], '#4a1e2a', outline=1.6, shade=0, light=0)
    for x in (35, 41, 47):
        a.part([('p', [(x, 36), (x + 3, 36), (x + 1.5, 31)])], '#fff3d0', outline=0.8, shade=0, light=0)
    # brazo gordo
    a.part([('l', [(26, 44), (16, 56)], 13)], skin, soff=2)
    a.part([('e', 14, 60, 8, 7)], skin, soff=2)
    return a


def zombie_spitter():
    a = Art(64, 72)
    skin = '#b48ad9'
    a.part([('r', 22, 52, 30, 66, 3)], '#3d2a4a')
    a.part([('r', 34, 52, 42, 66, 3)], '#3d2a4a')
    a.part([('r', 19, 38, 45, 56, 7)], '#4e9a50')
    a.part([('e', 32, 25, 19, 17)], skin, soff=3)
    # mejillas hinchadas verdes
    a.part([('e', 47, 30, 7, 6)], '#a4e04a', outline=1.8, soff=1.5)
    a.part([('e', 44, 22, 1.5, 1.5)], '#a4e04a', outline=0, shade=0, light=0)
    a.part([('p', [(16, 16), (22, 8), (28, 12), (34, 6), (40, 12), (47, 9), (48, 18), (16, 22)])], '#4a2a5a', soff=2)
    a.eye(30, 22, 5, iris='#7cff4a', look=(0.3, 0.1))
    a.eye(41, 21, 4, iris='#7cff4a', look=(0.3, 0.1))
    a.part([('e', 50, 33, 3.5, 3)], '#3a1a3a', outline=1.4, shade=0, light=0)
    a.part([('l', [(51, 36), (52, 43)], 2.4)], '#9bff4a', outline=1, shade=0, light=0.2)
    a.part([('e', 52, 45, 2.4, 2.4)], '#9bff4a', outline=1, shade=0, light=0.3)
    a.part([('e', 22, 46, 4.5, 5.5)], skin, outline=1.8)
    a.part([('e', 42, 46, 4.5, 5.5)], skin, outline=1.8)
    return a


def zombie_bomber():
    a = Art(72, 76)
    skin = '#cddc4a'
    a.glow([('e', 36, 40, 32, 30)], '#ffd84a', blur=4, alpha=110)
    a.part([('r', 26, 60, 33, 72, 3)], '#4a4a3a')
    a.part([('r', 40, 60, 47, 72, 3)], '#4a4a3a')
    a.part([('e', 36, 40, 26, 25)], skin, soff=4)
    for (x, y, r) in [(20, 34, 5), (50, 50, 6), (28, 56, 4), (52, 28, 4), (40, 20, 3.5)]:
        a.part([('e', x, y, r, r)], '#f2b02a', outline=1.6, soff=1.2, light=0.5)
    a.eye(32, 36, 5, iris='#ff4a1a', look=(0.3, 0.1))
    a.eye(45, 37, 4, iris='#ff4a1a', look=(0.3, 0.1))
    a.part([('e', 40, 48, 7, 4)], '#5a1e2a', outline=1.5, shade=0, light=0)
    a.part([('l', [(36, 15), (40, 6)], 2)], '#6b4a2a', outline=1.2, shade=0, light=0)
    a.glow([('e', 41, 5, 4, 4)], '#ffee88', blur=1.5, alpha=255)
    a.flat([('p', star_points(41, 5, 4, 1.8, 5))], '#ffffff')
    return a


# ------------------------------------------------------------------ JEFES
def boss_king():
    a = Art(128, 136)
    skin = '#7bc46a'
    # capa
    a.part([('p', [(30, 56), (98, 56), (112, 126), (16, 126)])], '#b5232f', soff=4)
    a.part([('p', [(30, 56), (98, 56), (100, 64), (28, 64)])], '#ffffff', outline=2, shade=0.2, soff=2)
    for x in range(34, 96, 10):
        a.flat([('e', x, 60, 1.6, 2)], '#222222')
    # piernas
    a.part([('r', 42, 104, 58, 128, 5)], '#4a3a5a')
    a.part([('r', 70, 104, 86, 128, 5)], '#4a3a5a')
    a.part([('e', 50, 128, 11, 6)], '#3a2a2a')
    a.part([('e', 78, 128, 11, 6)], '#3a2a2a')
    # cuerpo grande con armadura
    a.part([('e', 64, 88, 34, 28)], skin, soff=4)
    a.part([('r', 36, 70, 92, 108, 14)], '#8a8f9e', soff=4)
    a.part([('r', 52, 76, 76, 100, 6)], '#c9ccd6', outline=2, shade=0.2, soff=2)
    a.part([('e', 64, 88, 5, 5)], '#e04a4a', outline=1.6, light=0.6)
    # cabeza
    a.part([('e', 64, 44, 30, 27)], skin, soff=5)
    # mandibula grande
    a.part([('r', 42, 52, 88, 72, 10)], skin, soff=4)
    a.part([('r', 46, 54, 84, 66, 5)], '#4a1420', outline=2, shade=0, light=0)
    for x in range(48, 84, 7):
        a.part([('p', [(x, 54), (x + 5, 54), (x + 2.5, 60)])], '#fff6d8', outline=1, shade=0.1, light=0)
    for x in (52, 72):
        a.part([('p', [(x, 66), (x + 6, 66), (x + 3, 59)])], '#fff6d8', outline=1, shade=0.1, light=0)
    # ojos furiosos
    a.eye(52, 38, 7, iris='#ffdd33', look=(0.25, 0.2))
    a.eye(77, 38, 7, iris='#ffdd33', look=(0.25, 0.2))
    a.part([('p', [(42, 28), (60, 33), (59, 36), (42, 32)])], '#3a2a2a', outline=1.2, shade=0, light=0)
    a.part([('p', [(86, 28), (68, 33), (69, 36), (86, 32)])], '#3a2a2a', outline=1.2, shade=0, light=0)
    # corona
    a.part([('p', [(40, 22), (44, 2), (54, 14), (64, -2 + 2), (74, 14), (84, 2), (88, 22)])], '#ffc928', soff=3, light=0.5)
    for x, c in ((52, '#3a8fff'), (64, '#ff3a5a'), (76, '#3aff8f')):
        a.part([('e', x, 16, 3.5, 3.5)], c, outline=1.4, shade=0.2, light=0.5)
    # brazos
    a.part([('l', [(36, 80), (18, 100)], 16)], skin, soff=3)
    a.part([('e', 16, 104, 10, 9)], skin, soff=2.5)
    a.part([('l', [(92, 80), (112, 98)], 16)], skin, soff=3)
    a.part([('e', 114, 102, 10, 9)], skin, soff=2.5)
    return a


def boss_necro():
    a = Art(112, 136)
    a.glow([('e', 56, 70, 50, 60)], '#a04aff', blur=8, alpha=90)
    # baculo
    a.part([('l', [(96, 30), (92, 130)], 5)], '#5a3a2a', soff=1.5)
    a.part([('p', [(84, 30), (96, 14), (108, 30), (96, 22)])], '#d0d0d8', outline=2, shade=0.2, soff=2)
    a.glow([('e', 96, 24, 14, 14)], '#6aff6a', blur=4, alpha=180)
    a.part([('e', 96, 24, 7, 7)], '#9bff6a', outline=1.8, light=0.6)
    # tunica
    a.part([('p', [(30, 50), (82, 50), (96, 130), (16, 130)])], '#4a2a7a', soff=5)
    a.part([('p', [(46, 60), (66, 60), (72, 130), (40, 130)])], '#6a3aa0', outline=1.6, shade=0.2, soff=2)
    a.part([('r', 30, 84, 82, 92, 3)], '#c9a227', outline=1.6, shade=0.2, light=0.4)
    for y in (100, 112):
        a.flat([('p', star_points(56, y, 4, 1.8))], '#e8d0ff')
    # capucha
    a.part([('p', [(22, 58), (30, 20), (56, 4), (82, 20), (90, 58), (72, 64), (40, 64)])], '#3a1f60', soff=4)
    # cara-calavera en la sombra
    a.flat([('e', 56, 40, 20, 20)], '#120a1e')
    a.part([('e', 56, 38, 15, 15)], '#e8e4d8', outline=1.8, soff=2)
    a.part([('r', 46, 46, 66, 56, 4)], '#e8e4d8', outline=1.6, soff=2)
    a.glow([('e', 50, 37, 6, 6), ('e', 63, 37, 6, 6)], '#6aff6a', blur=2, alpha=255)
    a.part([('e', 50, 37, 4, 4.5), ('e', 63, 37, 4, 4.5)], '#1a0a1a', outline=0, shade=0, light=0)
    a.flat([('e', 50, 37, 2, 2), ('e', 63, 37, 2, 2)], '#aaffaa')
    a.part([('p', [(54, 44), (58, 44), (56, 48)])], '#1a0a1a', outline=0, shade=0, light=0)
    for x in range(48, 66, 4):
        a.part([('l', [(x, 50), (x, 55)], 0.8)], '#5a5050', outline=0, shade=0, light=0)
    # manos huesudas
    a.part([('e', 92, 76, 6, 6)], '#e8e4d8', outline=1.6, soff=1.5)
    a.part([('e', 22, 82, 6, 6)], '#e8e4d8', outline=1.6, soff=1.5)
    return a


def boss_abom():
    a = Art(136, 128)
    flesh = '#e0a0a8'
    a.part([('r', 38, 98, 56, 122, 5)], '#6a4a5a')
    a.part([('r', 80, 98, 98, 122, 5)], '#6a4a5a')
    a.part([('e', 68, 70, 50, 42)], flesh, soff=5)
    a.part([('e', 50, 80, 18, 14)], '#c98a92', outline=1.8, soff=2)
    a.part([('e', 92, 56, 14, 12)], '#b8d08a', outline=1.8, soff=2)  # parche zombi
    # costuras
    for pts in ([(30, 60), (60, 70), (84, 92)], [(70, 34), (76, 60)]):
        a.part([('l', pts, 1.6)], '#5a2a3a', outline=0, shade=0, light=0)
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            for t in (0.25, 0.5, 0.75):
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                a.part([('l', [(x - 2, y - 3), (x + 2, y + 3)], 1.1)], '#5a2a3a', outline=0, shade=0, light=0)
    # cabeza pequena encima
    a.part([('e', 74, 26, 18, 16)], '#a8c77a', soff=3)
    a.eye(68, 24, 5, iris='#ff2a2a', look=(0.3, 0.2))
    a.eye(82, 22, 7, iris='#ff2a2a', look=(0.3, 0.2))
    a.part([('r', 64, 32, 88, 38, 3)], '#3a1420', outline=1.4, shade=0, light=0)
    # boca en la panza
    a.part([('e', 72, 84, 20, 11)], '#4a1420', outline=2.2, shade=0, light=0)
    for x in range(56, 90, 6):
        a.part([('p', [(x, 75), (x + 4, 75), (x + 2, 81)])], '#fff6d8', outline=0.8, shade=0, light=0)
        a.part([('p', [(x + 1, 94), (x + 5, 94), (x + 3, 88)])], '#fff6d8', outline=0.8, shade=0, light=0)
    # brazo con cuchilla
    a.part([('l', [(110, 64), (124, 40)], 12)], flesh, soff=2)
    a.part([('p', [(112, 4), (134, 10), (130, 40), (116, 42)])], '#c4cad4', soff=3, light=0.5)
    a.part([('r', 116, 38, 130, 46, 2)], '#6a4a2a', outline=1.6)
    a.part([('l', [(28, 70), (14, 96)], 13)], flesh, soff=2)
    a.part([('e', 12, 100, 9, 8)], flesh, soff=2)
    return a


def main():
    for v in range(4):
        hero(v).save(P(f'hero_{v}.png'), silhouette=True)
    hero(0, head_only=True).save(P('hero_head.png'))
    for name, fn in [('z_normal', zombie_normal), ('z_runner', zombie_runner), ('z_brute', zombie_brute),
                     ('z_spitter', zombie_spitter), ('z_bomber', zombie_bomber),
                     ('boss_king', boss_king), ('boss_necro', boss_necro), ('boss_abom', boss_abom)]:
        fn().save(P(name + '.png'), silhouette=True)


if __name__ == '__main__':
    main()
