"""Dibuja los iconos de poderes (assets/sprites/s_*.png y evolucionados e_*.png).
Uso: python3 tools/skill_icons.py assets/sprites [nombre ...]   (necesita playwright con Chromium)"""
import sys, math, random
OUT = sys.argv[1]; ONLY = sys.argv[2:]
defs = {}
def g(*cols, d=(0, 0, 0, 1), rad=False):
    k = 'g%d' % (abs(hash((cols, d, rad))) % 10**9)
    st = ''.join('<stop offset="%.3f" stop-color="%s"/>' % (i / max(1, len(cols) - 1), c) for i, c in enumerate(cols))
    defs[k] = ('<radialGradient id="%s" cx=".4" cy=".35" r=".75">%s</radialGradient>' % (k, st)) if rad else \
        '<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % ((k,) + d + (st,))
    return 'url(#%s)' % k
def P(d, fill, vol='v', extra=''):
    return '<path d="%s" fill="%s" %s %s/>' % (d, fill, 'filter="url(#%s)"' % vol if vol else '', extra)
def C(x, y, r, fill, vol='v', ry=None, extra=''):
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" %s %s/>' % (x, y, r, ry or r, fill, 'filter="url(#%s)"' % vol if vol else '', extra)
def T(s, x=0, y=0, rot=0, sc=1, sy=None):
    return '<g transform="translate(%s %s) rotate(%s) scale(%s %s)">%s</g>' % (x, y, rot, sc, sy or sc, s)
def G(s, **kw):
    return '<g %s>%s</g>' % (' '.join('%s="%s"' % (k.replace('_', '-'), v) for k, v in kw.items()), s)
def L(d, col, w, extra=''):
    return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" %s/>' % (d, col, w, extra)
def out(s): return '<g filter="url(#o)">%s</g>' % s          # contorno grueso del conjunto
def thin(s): return '<g filter="url(#o2)">%s</g>' % s        # contorno fino entre piezas
def glow(x, y, r, col, op=.9):
    k = 'q%d' % (abs(hash((col, op))) % 10**9)
    defs[k] = '<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset=".5" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (k, col, op, col, op * .4, col)
    return '<circle cx="%s" cy="%s" r="%s" fill="url(#%s)"/>' % (x, y, r, k)
def spark(x, y, r, col='#fff'):
    q = r * .16
    return P('M%s %s L%s %s L%s %s L%s %s L%s %s L%s %s L%s %s L%s %sZ' % (x, y-r, x+q, y-q, x+r, y, x+q, y+q, x, y+r, x-q, y+q, x-r, y, x-q, y-q), col, '')
def rays(n, r0, r1, w, col, op=.9, cx=128, cy=128, off=0):
    s = ''
    for i in range(n):
        s += '<path transform="rotate(%s %s %s)" d="M%s %s L%s %s L%s %s Z" fill="%s" opacity="%s"/>' % (off + 360 * i / n, cx, cy, cx - w, cy - r0, cx, cy - r1, cx + w, cy - r0, col, op)
    return s
GOLD = lambda: g('#fff3a6', '#ffc93a', '#d98308')
STEEL = lambda: g('#ffffff', '#c3d2e8', '#6f86ad', d=(0, 0, 1, .3))
WOOD = lambda: g('#a9683a', '#5b2f17')
FL = 'M128 236 C74 236 42 200 48 152 C52 122 76 110 78 74 C98 86 106 102 106 120 C120 96 124 58 104 18 C160 38 182 86 178 122 C188 114 192 102 190 86 C212 112 220 146 210 180 C200 216 170 236 128 236 Z'
def flame(c=('#ff5a1f', '#d81a12', '#ffb01f', '#ff7a10', '#fffbd0', '#ffe25a')):
    return thin(P(FL, g(c[0], c[1]))) + T(P(FL, g(c[2], c[3]), 's'), 128 * .36, 236 * .35 - 3, 0, .64) + T(P(FL, g(c[4], c[5]), ''), 128 * .64, 236 * .63 - 5, 0, .36)
BLUEF = ('#38b6ff', '#1546d8', '#8fe9ff', '#2f9bff', '#ffffff', '#c8f6ff')
def sword(blade=None, guard=None, gem='#ff4a5a'):
    b = blade or STEEL()
    return P('M0 -118 L19 -90 L16 34 L-16 34 L-19 -90 Z', b) + P('M0 -118 L19 -90 L16 34 L0 34 Z', '#1d2c58', '', 'opacity=".28"') + L('M0 -92 L0 26', '#fff', 4, 'opacity=".75"') \
        + thin(P('M-10 50 H10 V92 H-10Z', WOOD(), 's') + P('M-46 28 Q0 46 46 28 L50 44 Q0 64 -50 44 Z', guard or GOLD()) + C(0, 100, 15, guard or GOLD())) + C(0, 45, 8, gem, 's')
def kunai(bl=None):
    return P('M0 -96 L24 -30 L10 6 L-10 6 L-24 -30 Z', bl or STEEL()) + P('M0 -96 L24 -30 L10 6 L0 6 Z', '#16244c', '', 'opacity=".38"') \
        + thin(P('M-9 4 H9 V56 H-9Z', g('#e0425a', '#8c1430'), 's')) + L('M-9 18 L9 26 M-9 32 L9 40', '#ffd0d6', 4) \
        + '<circle cx="0" cy="72" r="14" fill="none" stroke="%s" stroke-width="9" filter="url(#s)"/>' % '#aebcd6'
SH = 'M128 22 C156 42 188 48 218 46 C222 130 200 196 128 236 C56 196 34 130 38 46 C68 48 100 42 128 22 Z'
def shield(rim, a, b, emblem):
    return P(SH, rim) + T(thin(P(SH, a)), 128 * .2, 126 * .2, 0, .8) + T(P('M128 22 C156 42 188 48 218 46 C222 130 200 196 128 236 Z', b, ''), 128 * .2, 126 * .2, 0, .8, .8) + emblem
def star(cx, cy, R, r, n=5, off=-90):
    return 'M' + ' L'.join('%.1f %.1f' % (cx + (R if i % 2 == 0 else r) * math.cos(math.radians(off + 180 * i / n)), cy + (R if i % 2 == 0 else r) * math.sin(math.radians(off + 180 * i / n))) for i in range(2 * n)) + ' Z'
HEART = 'M128 226 C40 160 26 118 34 84 C44 40 102 32 128 78 C154 32 212 40 222 84 C230 118 216 160 128 226 Z'
def shine(x, y, r, rot=-35): return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#fff" opacity=".85" transform="rotate(%s %s %s)"/>' % (x, y, r, r * .5, rot, x, y)
def rock(x, y, r, seed, hot='#ffb52a'):
    R = random.Random(seed); pts = [(x + r * R.uniform(.88, 1.06) * math.cos(TA(i)), y + r * R.uniform(.88, 1.06) * math.sin(TA(i))) for i in range(11)]
    s = P('M' + ' L'.join('%.1f %.1f' % p for p in pts) + 'Z', g('#a8663f', '#5a2a1c', '#2c1210', d=(0, 0, .9, 1)))
    cr = ''.join(L('M%.1f %.1f l%.1f %.1f l%.1f %.1f' % (x + a * r, y + b * r, c * r, d * r, e * r, f * r), hot, r * .11) for a, b, c, d, e, f in [(-.55, -.3, .4, .22, .1, .42), (.2, -.62, .1, .4, .42, .1), (-.2, .62, .3, -.3, .4, .06)])
    return s + G(cr, filter='url(#hot)')
def TA(i, n=11): return 2 * math.pi * i / n
def meteor(x, y, r, seed, ang=45, c=('#ff5a1f', '#d81a12', '#ffc13a', '#ff7a10', '#fffbd0', '#ffe25a')):
    k = r / 50
    tail = 'M-50 0 C-54 -60 -30 -110 -40 -150 C-20 -132 -14 -120 -10 -104 C0 -150 14 -180 34 -206 C30 -160 40 -140 34 -112 C44 -118 50 -128 54 -138 C60 -90 52 -50 50 0 C50 66 -50 66 -50 0 Z'
    return T(P(tail, g(c[1], c[0])) + T(P(tail, g(c[3], c[2]), 's'), 0, 4, 0, .74) + T(P(tail, g(c[5], c[4]), ''), 0, 6, 0, .46), x, y, ang, k * 1.08, k * .84) + thin(rock(x, y, r * .86, seed))
def dragon(sk, dk, belly, eye, fl):
    s = ''
    for m in (1, -1):
        s += T(P('M30 -52 C52 -70 66 -96 60 -124 C92 -104 100 -62 70 -26 Z', g('#fff2cf', '#d6a25a', '#8a5426')) + P('M62 -20 L108 -42 L92 -14 L112 2 L84 6 L92 26 L62 18 Z', dk), 128, 126, 0, m, 1)
    s += P('M128 44 C168 44 200 76 198 116 C196 142 176 150 170 172 C166 192 150 204 128 204 C106 204 90 192 86 172 C80 150 60 142 58 116 C56 76 88 44 128 44 Z', sk)
    s += thin(P('M98 142 C104 126 152 126 158 142 L174 176 C178 200 152 214 128 214 C104 214 78 200 82 176 Z', belly, 's'))
    s += P('M128 40 L144 72 L128 100 L112 72 Z', dk, 's') + ''.join(P('M%s 168 q%s -14 %s -4 q%s 10 %s 4 Z' % (128 + m * 9, m * 10, m * 22, -m * 8, -m * 22), '#2a070c', '') for m in (1, -1)) + ''.join(P('M116 %s h24 l-12 13 Z' % y, dk, 's') for y in (112, 128, 144))
    for m in (1, -1):
        s += T(P('M14 -8 C28 -26 50 -30 62 -26 C58 -4 40 8 22 6 Z', '#24060c', '') + P('M20 -7 C30 -20 46 -24 55 -22 C50 -6 38 2 25 1 Z', eye, '') + C(38, -11, 4, '#1a0508', '', 9) + P('M8 -16 C26 -38 50 -42 72 -34 L66 -24 C48 -30 30 -26 14 -8 Z', dk, 's'), 128, 124, 0, m, 1)
    f = T(flame(fl), 128 - 128 * .56, 262, 0, .56, -.44) if fl else ''
    teeth = ''.join(P('M%s 190 l7 21 l8 -20 Z' % x, '#fff8e6', '') for x in (92, 149))
    return f + s + L('M84 184 Q106 200 128 192 Q150 200 172 184', '#2a070c', 6) + teeth
def helm(a, b, c, eye, crest):
    s = crest + P('M128 34 C186 34 206 80 204 130 L198 196 C176 220 152 230 128 234 C104 230 80 220 58 196 L52 130 C50 80 70 34 128 34 Z', a)
    s += thin(P('M60 112 C96 98 160 98 196 112 L192 150 C168 158 148 166 140 214 L128 224 L116 214 C108 166 88 158 64 150 Z', c, 's'))
    s += P('M74 122 C92 116 108 118 118 126 L114 144 C98 146 84 142 72 138 Z', eye, 'hot') + P('M182 122 C164 116 148 118 138 126 L142 144 C158 146 172 142 184 138 Z', eye, 'hot')
    s += P('M118 32 H138 L136 112 L128 124 L120 112 Z', b, 's') + ''.join(C(128 + m * x, y, 5, b, 's') for m in (1, -1) for x, y in [(56, 178), (44, 200)])
    return s
def wing(c1, c2):
    return ''.join(P('M0 0 C%s %s %s %s %s %s C%s %s %s %s 0 26 Z' % (30, -30 + 14 * i, 60, -46 + 26 * i, 96 - 16 * i, -62 + 38 * i, 86 - 14 * i, -14 + 32 * i, 40, 26 + 14 * i), g(c1, c2, d=(1, 0, 0, 1))) for i in (2, 1, 0))
def skull(a, eye, extra=''):
    s = P('M128 34 C184 34 214 72 210 118 C208 146 196 160 178 168 L174 206 C152 220 104 220 82 206 L78 168 C60 160 48 146 46 118 C42 72 72 34 128 34 Z', a)
    s += ''.join(P('M%s 104 C%s 82 %s 82 %s 106 C%s 138 %s 142 %s 104Z' % (128 + m * 22, 128 + m * 30, 128 + m * 66, 128 + m * 68, 128 + m * 66, 128 + m * 26, 128 + m * 22), '#23092c', '') + C(128 + m * 46, 116, 10, eye, 'hot') for m in (1, -1))
    return s + P('M128 134 L140 158 L128 154 L116 158 Z', '#23092c', '') + extra
def snow(col, w, cx=128, cy=128, R=98):
    a = 'M0 0 V%s M0 %s l-24 -20 M0 %s l24 -20 M0 %s l-17 -15 M0 %s l17 -15' % (-R, -R * .5, -R * .5, -R * .8, -R * .8)
    return ''.join('<g transform="translate(%s %s) rotate(%s)">%s</g>' % (cx, cy, 60 * i, L(a, col, w)) for i in range(6))
def shard(x, y, h, w, rot, c=('#ffffff', '#8fe4ff', '#2a86e8')):
    return T(P('M0 %s L%s %s L%s 0 L%s 0 L%s %s Z' % (-h, w, -h * .68, w * .6, -w * .6, -w, -h * .68), g(*c, d=(0, 0, 1, .7))) + P('M0 %s L%s %s L%s 0 L0 0 Z' % (-h, w, -h * .68, w * .6), '#0d3f9c', '', 'opacity=".3"'), x, y, rot)
def arrow(a=None, fe=('#ff6a5a', '#b81c2c')):
    return P('M-6 -60 H6 V70 H-6Z', g('#d99a5a', '#7a431e', d=(0, 0, 1, 0)), 's') + thin(P('M0 104 L24 58 L0 70 L-24 58 Z', a or STEEL())) \
        + thin(P('M-4 -44 L-26 -66 V-98 L-4 -78 Z M4 -44 L26 -66 V-98 L4 -78 Z', g(*fe), 's'))
def slug(c=('#fff0b0', '#e8a83a', '#8a5212'), tip=('#ffb08a', '#c2501e', '#6a2410')):
    return P('M-22 -18 H22 V74 H-22 Z', g(*c, d=(0, 0, 1, 0))) + P('M-27 74 H27 V90 H-27 Z', g(*c, d=(0, 0, 1, 0)), 's') + P('M-22 -18 C-22 -62 -8 -88 0 -98 C8 -88 22 -62 22 -18 Z', g(*tip, d=(0, 0, 1, 0))) + L('M-11 -10 V64', '#fff', 6, 'opacity=".6"')
def mine(body, spike, core, sym):
    s = ''.join(T(P('M-17 -62 L0 -110 L17 -62 Z', spike), 128, 128, 45 * i) for i in range(8))
    s += thin(C(128, 128, 74, body)) + thin(C(128, 128, 44, g('#4a4f66', '#1c1e2e'), 's')) + C(128, 128, 34, core, 'hot')
    return s + ''.join(C(128 + 59 * math.cos(math.radians(22.5 + 45 * i)), 128 + 59 * math.sin(math.radians(22.5 + 45 * i)), 5, '#fff', '', None, 'opacity=".55"') for i in range(8)) + sym + shine(96, 78, 17)
def hole(cols, core='#0a0216', hot='#fff'):
    s = ''
    for i, (r, c, w) in enumerate(cols):
        s += '<ellipse cx="128" cy="128" rx="%s" ry="%s" fill="none" stroke="%s" stroke-width="%s" stroke-dasharray="%s %s" stroke-linecap="round" transform="rotate(%s 128 128)" filter="url(#s)"/>' % (r, r * .94, c, w, r * 3.6, r * 1.2, i * 70)
    return s + C(128, 128, 46, hot, 'hot') + C(128, 128, 40, core, '')
BOLT = 'M150 14 L62 138 L116 138 L88 242 L200 100 L142 104 Z'
def bolt(a, b, c): return P(BOLT, g(a, b, c)) + L('M140 36 L82 126 L130 126 L112 186', '#fff', 7, 'opacity=".8"')
def coin(x, y, r): return C(x, y, r, GOLD()) + '<circle cx="%s" cy="%s" r="%s" fill="none" stroke="#b86a06" stroke-width="%s"/>' % (x, y, r * .72, r * .1) + P(star(x, y, r * .5, r * .22), '#fff3a6', 's')
CLOUD = 'M62 128 C30 128 22 86 54 76 C52 40 100 26 120 52 C146 22 196 42 192 78 C230 80 230 128 194 128 Z'

I = {}
I['s_slash'] = ('#dfe9ff', lambda: out(P('M58 218 C168 214 226 132 206 30 C262 146 178 254 58 218 Z', g('#ffffff', '#8fc7ff')) + T(sword(), 112, 120, 38, .98)))
I['s_kunai'] = ('#9fc4ff', lambda: out(T(kunai(), 66, 142, -30, .98) + T(kunai(), 190, 142, 30, .98) + T(kunai(), 128, 126, 0, 1.12)))
I['s_fire'] = ('#ff7a1a', lambda: out(T(P(FL, g('#ff6a1f', '#d81a12')) + T(P(FL, g('#ffc23a', '#ff7a10'), 's'), 46, 80, 0, .64), 2, -8, 0, .98) + T(sword(g('#fffbe0', '#ffd45a', '#ff7a10', d=(0, 0, 1, .3))), 128, 134, 0, .98)))
I['s_bolt'] = ('#4aa8ff', lambda: L('M40 60 L62 84 L48 100 L72 128 M214 150 L192 168 L212 184 L190 214', '#7fd4ff', 8) + out(bolt('#fffce0', '#ffe23a', '#ff9d0a')))
I['s_frost'] = ('#5ad0ff', lambda: out(snow(g('#ffffff', '#9fe8ff'), 17)) + snow('#ffffff', 6) + out(P(star(128, 128, 38, 24, 6), g('#ffffff', '#58c4ff'))) + spark(200, 52, 18))
I['s_meteor'] = ('#ff6a1a', lambda: out(meteor(92, 166, 58, 3)) + spark(196, 190, 14, '#ffd45a') + spark(48, 70, 11, '#ffd45a'))
I['s_guardian'] = ('#4ad8ff', lambda: out(helm(g('#c8fbff', '#4ac4f0', '#1762b8'), g('#ffffff', '#8fe9ff'), g('#2a5a9c', '#0c2350'), '#d8ffff', P('M120 40 C96 6 150 -2 214 30 C196 32 198 44 210 60 C180 48 150 48 138 58 Z', g('#7ff0ff', '#1f8fe0')))))
I['s_barrier'] = ('#ffd35a', lambda: C(128, 128, 112, '#ffe07a', '', None, 'opacity=".22"') + '<circle cx="128" cy="128" r="110" fill="none" stroke="#ffe48a" stroke-width="9"/>' + L('M52 84 A88 88 0 0 1 96 44', '#fff', 10) + out(T(shield(GOLD(), g('#fffdf0', '#ffe9ae'), '#ffcf6a', P('M116 78 H140 V108 H168 V132 H140 V184 H116 V132 H88 V108 H116 Z', g('#ffcf3a', '#e08a0a'))), 36, 34, 0, .72)))
I['s_mines'] = ('#ff5a2a', lambda: out(mine(g('#8a90ac', '#4a4f6c', '#23263a', rad=True), STEEL(), g('#ffd45a', '#ff3a1a', rad=True), P('M128 104 L148 138 H108 Z', '#fff4c0', ''))))
I['s_poison'] = ('#7ae03a', lambda: out(P('M30 178 C28 150 226 150 226 178 C232 220 200 214 196 232 C188 248 176 226 160 224 C140 222 136 246 122 240 C108 234 112 222 88 222 C52 222 28 214 30 178 Z', g('#c8ff5a', '#5ac81a', '#23780c')) + T(skull(g('#f8ffdc', '#c4ea8a', '#6aa83a'), '#a8ff2a'), 34, 6, 0, .74)) + ''.join(out(C(x, y, r, g('#efffb0', '#7ae02a'), 's')) + shine(x - r * .3, y - r * .35, r * .3) for x, y, r in [(36, 110, 15), (222, 96, 18), (206, 146, 11), (52, 62, 9)]))
I['s_vortex'] = ('#a04aff', lambda: out(hole([(104, '#6a22d8', 15), (82, '#b04aff', 16), (60, '#f0a8ff', 15)])) + spark(210, 48, 15) + spark(42, 204, 12, '#e8b0ff'))
I['s_arrows'] = ('#ffb03a', lambda: ''.join(L('M%s %s l-26 -66' % (x, y), '#ffe0a0', 9, 'opacity=".6"') for x, y in [(62, 78), (126, 62), (190, 84)]) + out(T(slug(), 76, 138, 158, .8) + T(slug(), 196, 142, 158, .8) + T(slug(), 138, 142, 158, 1.02)) + spark(104, 232, 20, '#ffe27a') + spark(206, 226, 15, '#ffb03a'))
I['s_dragon'] = ('#ff6a1a', lambda: out(T(dragon(g('#ff8a4a', '#d8301f', '#7c0f1c'), g('#a81c24', '#5a0a18'), g('#ffc27a', '#e8662a'), '#ffe23a', None), 0, -2, 0, 1.02)) + ''.join(out(T(flame(), 128 + m * 96 - 34, 172, 0, .27)) for m in (1, -1)))
I['s_heart'] = ('#ff3a5a', lambda: out(P(HEART, g('#ff8a96', '#f0203e', '#9c0a2c'))) + shine(78, 84, 25) + shine(56, 116, 8, -70))
def boot():
    b = P('M92 40 H164 C162 80 158 104 164 126 C182 140 218 142 228 168 C232 182 230 194 226 204 H82 C78 170 98 110 92 40 Z', g('#d98a4a', '#9c4f22', '#5a2612'))
    b += thin(P('M76 198 H232 C234 214 228 222 218 222 H86 C76 222 74 210 76 198 Z', g('#5a3a2a', '#2a140e'), 's') + P('M84 32 H172 C178 32 178 60 172 60 H84 C78 60 78 32 84 32 Z', GOLD()) + P('M92 126 H166 L172 144 H90 Z', GOLD(), 's'))
    return b + C(130, 135, 9, '#58d8ff', 's') + T(wing('#ffffff', '#b8d8ff'), 104, 104, 0, -.98, .98)
I['s_boots'] = ('#8fd0ff', lambda: out(T(boot(), 4, 0)) + L('M20 186 H54 M10 210 H48', '#e8f6ff', 8, 'opacity=".8"'))
def mag():
    b = P('M-86 -70 V10 A86 86 0 0 0 86 10 V-70 H38 V10 A38 38 0 0 1 -38 10 V-70 Z', g('#ff7a7a', '#e01e36', '#8c0a26'))
    return b + thin(P('M-90 -104 H-34 V-58 H-90Z', STEEL()) + P('M90 -104 H34 V-58 H90Z', STEEL())) + L('M-68 -46 V8 A68 68 0 0 0 -34 66', '#ffc8c8', 9, 'opacity=".85"')
I['s_magnet'] = ('#5ab8ff', lambda: out(T(mag(), 122, 140, 28, .96)) + out(L('M126 34 l14 14 l-10 12 l16 16 M206 78 l14 14 l-10 12 l14 16', '#8fe4ff', 9)) + out(P('M176 24 L194 42 L176 62 L158 42 Z', g('#d8ffff', '#2ab8ff'))))
def eyes(): return ''.join(T(P('M10 0 L50 -20 C54 6 36 20 18 14 Z', '#4a0610', '') + C(33, 0, 7, '#fff6b0', ''), 128, 172, 0, m, 1) for m in (1, -1)) + P('M100 204 Q128 190 156 204 Q128 222 100 204 Z', '#4a0610', '')
I['s_fury'] = ('#ff3a1a', lambda: out(flame()) + eyes())
I['s_shield'] = ('#4a9aff', lambda: out(shield(STEEL(), g('#6ab8ff', '#1f62d8'), '#12429c', P(star(128, 122, 50, 21), GOLD()))) + shine(74, 74, 14))
def clock():
    s = thin(P('M112 14 H144 V44 H112Z', GOLD()) + '<circle cx="128" cy="16" r="14" fill="none" stroke="#e89a14" stroke-width="8"/>') + C(128, 140, 100, GOLD()) + thin(C(128, 140, 78, g('#ffffff', '#dfe6f6', '#a8b6d8'), 's'))
    s += ''.join('<rect x="124" y="%s" width="8" height="%s" rx="3" fill="#3a2c5a" transform="rotate(%s 128 140)"/>' % (70, 16 if i % 3 == 0 else 9, 30 * i) for i in range(12))
    return s + P('M128 140 L128 82 A58 58 0 0 1 178 169 Z', '#58c8ff', '', 'opacity=".45"') + L('M128 140 V88', '#2a1c4a', 12) + L('M128 140 L166 162', '#2a1c4a', 12) + C(128, 140, 11, '#ff4a5a', 's')
I['s_clock'] = ('#ffc93a', lambda: out(clock()) + shine(68, 92, 14))
def leaf(i): return T(P('M0 4 C-52 -28 -60 -62 -48 -80 C-36 -98 -10 -94 0 -72 C10 -94 36 -98 48 -80 C60 -62 52 -28 0 4 Z', g('#a8ff8a', '#34c84a', '#0c7a34')) + L('M0 -8 V-56', '#d8ffc0', 5, 'opacity=".8"'), 128, 118, 45 + 90 * i, 1.04)
I['s_clover'] = ('#4ae06a', lambda: out(L('M130 120 C134 170 150 200 176 230', '#1c8a3a', 17) + ''.join(leaf(i) for i in range(4)) + C(128, 118, 11, '#e8ffd0', 's')) + spark(212, 44, 17, '#fff6b0') + spark(38, 198, 12, '#fff6b0'))
CR = 'M98 40 H158 V98 H216 V158 H158 V216 H98 V158 H40 V98 H98 Z'
I['s_regen'] = ('#4ae08a', lambda: out(P(CR, g('#c8ffd8', '#38d878', '#0a8a4a'), 'v', 'stroke="#38d878" stroke-width="18" stroke-linejoin="round"') + T(P(HEART, g('#ffffff', '#c8ffd8'), 's'), 64, 66, 0, .5)) + shine(80, 104, 13) + ''.join(out(P('M%s %s h9 v-9 h11 v9 h9 v11 h-9 v9 h-11 v-9 h-9 Z' % p, '#b8ffd0', '')) for p in [(200, 42), (24, 196)]))
def bag():
    s = P('M92 78 C36 110 20 168 38 206 C50 232 206 232 218 206 C236 168 220 110 164 78 Z', g('#e8a85a', '#a8622a', '#5c2c12')) + P('M80 28 C98 44 108 26 128 40 C148 26 158 44 176 28 C186 48 170 64 162 80 H94 C86 64 70 48 80 28 Z', g('#f0bc74', '#a8622a'))
    return s + thin(P('M84 72 H172 C180 72 180 92 172 92 H84 C76 92 76 72 84 72 Z', g('#ff6a5a', '#a81c2c'), 's')) + thin(coin(128, 152, 42))
I['s_greed'] = ('#ffc93a', lambda: out(bag() + coin(212, 210, 28) + coin(46, 216, 25) + coin(174, 224, 22)))

I['u_skull'] = ('#c8b8ff', lambda: out(skull(g('#ffffff', '#e6e0f4', '#9a90c0'), '#ff5a3a', L('M112 196 V212 M128 196 V214 M144 196 V212', '#3a2350', 6))))
I['u_danger'] = ('#ff9a2a', lambda: out(P('M128 24 C140 24 148 32 154 42 L232 186 C242 206 232 224 210 224 H46 C24 224 14 206 24 186 L102 42 C108 32 116 24 128 24 Z', g('#ffe25a', '#ffab1a', '#e05a0a')) + P('M114 84 H142 L138 158 H118 Z', '#3a1420', '') + C(128, 188, 14, '#3a1420', '')))
I['coin'] = ('#ffc93a', lambda: out(coin(128, 128, 100)) + shine(84, 78, 20))
I['e_kunai'] = ('#8fe0ff', lambda: rays(12, 60, 126, 9, '#bfe8ff', .55, off=15) + out(''.join(T(kunai(g('#ffffff', '#8fe4ff', '#2a78d8', d=(0, 0, 1, .3))), 128 + 58 * math.sin(math.radians(45 * i)), 128 - 58 * math.cos(math.radians(45 * i)), 45 * i, .62) for i in range(8)) + P(star(128, 128, 44, 19, 4), GOLD()) + C(128, 128, 11, '#58d8ff', 's')))
I['e_fire'] = ('#ff8a1a', lambda: out(''.join(T(T(flame(), -128, -236), 128, 134, 60 * i, .36, .5) for i in range(6)) + C(128, 128, 62, g('#fffbd0', '#ffc13a', '#ff6a10', rad=True)) + T(sword(g('#fff', '#ffe27a', '#ff8a1a', d=(0, 0, 1, .3))), 128, 134, 45, .9) + T(sword(g('#fff', '#ffe27a', '#ff8a1a', d=(0, 0, 1, .3))), 128, 134, -45, .9)))
I['e_bolt'] = ('#4a9aff', lambda: out(T(bolt('#ffffff', '#8fe4ff', '#2a86ff'), -14, 96, 8, .58) + T(bolt('#ffffff', '#8fe4ff', '#2a86ff'), 134, 76, -6, .58) + T(bolt('#fffce0', '#ffe23a', '#ff9d0a'), 32, 54, 0, .8) + T(P(CLOUD, g('#a8c4ff', '#5268c8', '#28266c')), 0, -14)) + L('M66 66 C72 50 88 44 100 50', '#e8f0ff', 8))
I['e_frost'] = ('#4ac4ff', lambda: out(''.join(shard(128, 128, 116 if i % 2 == 0 else 84, 19 if i % 2 == 0 else 14, 30 * i) for i in (1, 3, 5, 7, 9, 11, 0, 2, 4, 6, 8, 10)) + P(star(128, 128, 46, 27, 6), g('#ffffff', '#c8f6ff', '#58c4ff'))) + snow('#1f78d8', 5, R=30) + spark(208, 46, 18) + spark(48, 206, 14))
I['e_meteor'] = ('#ff5a1a', lambda: out(T(meteor(92, 166, 58, 5), 104, -6, 0, .56) + T(meteor(92, 166, 58, 9), -26, -8, 0, .56) + T(meteor(92, 166, 58, 3), 22, 40, 0, .84) + P('M20 232 C60 206 190 206 236 232 C200 248 60 248 20 232 Z', g('#ffe25a', '#ff5a10'))))
I['e_guardian'] = ('#ffc93a', lambda: rays(14, 70, 126, 10, '#ffe27a', .6) + out(T(T(wing('#fffbe0', '#ffc13a'), 0, 0, 0, .8), 176, 128) + T(T(wing('#fffbe0', '#ffc13a'), 0, 0, 0, -.8, .9), 80, 128) + T(helm(g('#fff6b0', '#ffc02a', '#b8640a'), g('#ffffff', '#ffe89a'), g('#8c4a10', '#3a1a08'), '#fff6c0', P('M78 60 L70 6 L100 30 L128 -8 L156 30 L186 6 L178 60 Z', GOLD())), 24, 34, 0, .82)))
I['e_barrier'] = ('#ffd35a', lambda: rays(16, 60, 128, 12, '#fff0a0', .75) + out(T(T(wing('#ffffff', '#ffe08a'), 0, 0, 0, .78), 178, 120) + T(T(wing('#ffffff', '#ffe08a'), 0, 0, 0, -.78, .88), 78, 120) + T(shield(GOLD(), g('#fffdf0', '#ffe28a'), '#ffb93a', P(star(128, 122, 58, 26, 8), g('#fff6b0', '#ff9d0a')) + C(128, 122, 17, '#fff', 's')), 24, 26, 0, .8)))
I['e_mines'] = ('#ffc02a', lambda: rays(8, 70, 128, 14, '#ffe27a', .6, off=22.5) + out(mine(g('#fff3a6', '#ffb81f', '#a85a08', rad=True), g('#fff6c0', '#f0a01a', '#8a4806'), g('#ffffff', '#ff7a1a', rad=True), P(star(128, 128, 28, 12), '#fff6c0', ''))) + spark(208, 44, 17) + spark(46, 212, 13))
I['e_poison'] = ('#ff2a4a', lambda: out(P('M24 184 C22 152 232 152 232 184 C238 224 204 214 198 234 C190 250 178 228 162 226 C142 224 138 248 124 242 C110 236 112 224 88 224 C50 224 22 218 24 184 Z', g('#ff5a6a', '#b80a28', '#560414')) + T(skull(g('#fff4ee', '#f0c0b8', '#a85a5c'), '#ff2038', P('M96 176 L106 212 L118 176 Z M138 176 L150 212 L160 176 Z', '#ffffff', 's')) + ''.join(T(P('M40 -86 C70 -110 74 -134 70 -148 C100 -124 106 -88 82 -56 Z', g('#7a1020', '#2c0410')), 128, 128, 0, m, 1) for m in (1, -1)), 28, 16, 0, .78)) + ''.join(out(P('M%s %s c-%s %s -%s %s 0 %s c%s 0 %s -%s 0 -%s Z' % (x, y, r, r * 1.3, r, r * 2, r * 2, r, r, r * .7, r * 2), g('#ff8a96', '#c80a2c'), 's')) for x, y, r in [(34, 84, 14), (224, 100, 15)]))
I['e_vortex'] = ('#8a3aff', lambda: rays(10, 60, 128, 10, '#e0a8ff', .5) + out(hole([(112, '#3a1ab8', 13), (94, '#7a2aff', 15), (76, '#d85aff', 14), (60, '#ffd0ff', 13)], hot='#ffffff') + '<ellipse cx="128" cy="128" rx="116" ry="24" fill="none" stroke="#fff0c0" stroke-width="13" transform="rotate(-22 128 128)" filter="url(#hot)"/>') + P('M82.5 128 A46 46 0 0 1 171 110 L88 146 Z', '#0a0216', '') + spark(206, 46, 20) + spark(50, 210, 15))
I['e_arrows'] = ('#ff7a1a', lambda: rays(12, 40, 126, 12, '#ffd08a', .5) + out(T(P(FL, g('#ff6a1f', '#d81a12')) + T(P(FL, g('#ffc23a', '#ff7a10'), 's'), 46, 80, 0, .64), 2, -6, 0, .98)) + out(T(slug(('#fffbe0', '#ffd45a', '#c87a10'), ('#ffffff', '#ffb05a', '#e0501a')), 62, 152, -24, .74) + T(slug(('#fffbe0', '#ffd45a', '#c87a10'), ('#ffffff', '#ffb05a', '#e0501a')), 194, 152, 24, .74) + T(slug(('#fffbe0', '#ffd45a', '#c87a10'), ('#ffffff', '#ffb05a', '#e0501a')), 128, 140, 0, 1.08)))
I['e_dragon'] = ('#2a9aff', lambda: out(''.join(T(flame(BLUEF), 128 + m * 74 - 70, 84 if m else 0, 0, .55) for m in (1, -1)) + T(dragon(g('#8fdcff', '#2a7ae0', '#122a8c'), g('#1f4ac0', '#0c1c64'), g('#d8f8ff', '#58b8ff'), '#ffffff', None), 6, 0, 0, .95)) + ''.join(out(T(flame(BLUEF), 128 + m * 96 - 34, 172, 0, .27)) for m in (1, -1)))

# --- menus: misiones, premios, mascotas y conjuntos
CROWN = 'M34 186 L22 74 L76 118 L128 40 L180 118 L234 74 L222 186 Z'
def trophy():
    s = '<path d="M62 62 C10 54 18 130 84 134 M194 62 C246 54 238 130 172 134" fill="none" stroke="#e89a14" stroke-width="17" filter="url(#s)"/>'
    s += P('M58 34 H198 C200 110 184 156 142 166 V190 H114 V166 C72 156 56 110 58 34 Z', GOLD())
    return s + thin(P('M84 186 H172 L184 226 H72 Z', g('#a9683a', '#5b2f17'))) + P(star(128, 94, 34, 15), '#fff6c0', 's')
PAW = ''.join(['<ellipse cx="%s" cy="%s" rx="%s" ry="%s" transform="rotate(%s %s %s)" fill="FILL" filter="url(#v)"/>' % (x, y, 24, 32, r, x, y) for x, y, r in [(50, 110, -24), (98, 62, -8), (158, 62, 8), (206, 110, 24)]]) + '<path d="M128 112 C170 112 202 160 196 192 C190 222 158 214 128 214 C98 214 66 222 60 192 C54 160 86 112 128 112 Z" fill="FILL" filter="url(#v)"/>'
def egg(a, b, c, sp):
    s = P('M128 18 C186 18 222 104 218 154 C214 208 176 238 128 238 C80 238 42 208 38 154 C34 104 70 18 128 18 Z', g(a, b, c))
    s += ''.join(C(x, y, r, sp, 's', r * 1.15) for x, y, r in [(80, 92, 17), (176, 118, 21), (98, 190, 20), (158, 62, 11), (196, 178, 12), (58, 146, 11)])
    return s
I['u_quest'] = ('#ffc93a', lambda: out(P('M56 40 H200 V200 C200 220 188 230 172 230 H56 Z', g('#fff6dc', '#f0d49a', '#c89a56')) + P('M40 24 H186 C208 24 208 58 186 58 H40 C20 58 20 24 40 24 Z', g('#e8b468', '#9a5c26')) + P('M36 206 H166 C186 206 186 240 166 240 H36 C16 240 16 206 36 206 Z', g('#e8b468', '#9a5c26')) + L('M112 92 H176 M112 132 H176 M112 172 H164', '#a8713a', 11) + ''.join(L('M%s %s l9 10 l16 -20' % (68, y), '#2fae4a', 11) for y in (90, 130, 170))))
I['u_gift'] = ('#ff5a7a', lambda: out(P('M40 112 H216 V214 C216 226 210 232 198 232 H58 C46 232 40 226 40 214 Z', g('#ff7a8a', '#e02848', '#9a0e34')) + thin(P('M26 76 H230 C238 76 240 82 240 88 V118 H16 V88 C16 82 18 76 26 76 Z', g('#ff98a4', '#e83a56'))) + P('M106 76 H150 V232 H106 Z', GOLD(), 's') + thin(P('M128 76 C94 80 48 70 54 38 C62 10 112 26 128 76 Z M128 76 C162 80 208 70 202 38 C194 10 144 26 128 76 Z', GOLD())) + C(128, 74, 15, g('#fff3a6', '#ffb52a'), 's')))
I['u_trophy'] = ('#ffc93a', lambda: out(trophy()) + shine(84, 66, 13))
I['u_crown'] = ('#ffc93a', lambda: out(P(CROWN, GOLD()) + thin(P('M34 176 H222 V218 H34 Z', g('#ffe27a', '#e8930e'))) + ''.join(C(x, y, 13, c, 's') for x, y, c in [(22, 72, '#ff5a6a'), (128, 38, '#58d8ff'), (234, 72, '#ff5a6a')]) + C(128, 197, 12, '#ff4a5a', 's') + C(78, 197, 9, '#58d8ff', 's') + C(178, 197, 9, '#58d8ff', 's')))
I['u_star'] = ('#ffd35a', lambda: out(P(star(128, 134, 112, 54), g('#fff8c0', '#ffd02a', '#f08a0a'), 'v', 'stroke="#ffc42a" stroke-width="14" stroke-linejoin="round"')) + shine(100, 94, 14))
def beast_egg():
    # huevo de bestia: cascara oscura de escamas con grietas de lava
    sh = 'M128 20 C176 20 212 104 212 156 C212 206 174 238 128 238 C82 238 44 206 44 156 C44 104 80 20 128 20Z'
    sc = ''.join('<path d="M%.0f %.0f q14 24 28 0" fill="none" stroke="#0c0714" stroke-width="5" opacity=".55"/><path d="M%.0f %.0f q14 24 28 0" fill="none" stroke="#8a6cc0" stroke-width="2.4" opacity=".55"/>' % (x, y, x, y + 4)
        for r, y in enumerate(range(46, 236, 21)) for x in range(30 + (r % 2) * 14, 220, 28))
    cr = 'M150 26 L138 62 L160 88 L132 118 L150 146 L120 176 L134 204 M160 88 L188 104 L196 134 M132 118 L98 108 L78 128 L56 122 M120 176 L88 184 L74 206 M150 146 L182 168 L178 196'
    return ('<clipPath id="eg"><path d="%s"/></clipPath>' % sh + '<path d="%s" fill="%s"/>' % (sh, g('#5b4484', '#1d1230')) + '<g clip-path="url(#eg)">%s' % sc
        + '<path d="%s" fill="none" stroke="#2a0a08" stroke-width="13" stroke-linejoin="round"/><g filter="url(#hot)"><path d="%s" fill="none" stroke="#ff6a14" stroke-width="7" stroke-linejoin="round"/></g><path d="%s" fill="none" stroke="#ffe08a" stroke-width="3" stroke-linejoin="round"/></g>' % (cr, cr, cr))
I['u_egg'] = ('#ff8a3a', lambda: out(beast_egg()))
I['u_paw'] = ('#ffb45a', lambda: out(PAW.replace('FILL', g('#ffd9a0', '#f0913a', '#b0521a'))))
I['u_endless'] = ('#b46aff', lambda: out(G('<rect width="256" height="256" fill="none"/><path d="M128 128 C98 78 34 78 34 128 C34 178 98 178 128 128 C158 78 222 78 222 128 C222 178 158 178 128 128 Z" fill="none" stroke="%s" stroke-width="38" stroke-linejoin="round"/>' % g('#ffa0ff', '#a04aff', '#4a5aff', d=(0, 0, 1, 0)), filter='url(#v)')) + spark(200, 48, 18) + spark(54, 208, 14))
I['u_fuse'] = ('#ff9a3a', lambda: out(P('M40 150 H196 C196 176 166 184 156 190 V206 H176 V230 H80 V206 H100 V190 C70 184 44 176 40 150 Z', g('#aab4cc', '#5c6684', '#2c3248')) + P('M196 150 H236 C230 172 212 178 194 178 Z', g('#8a94b0', '#444c68')) + T(P('M-52 -26 H52 V26 H-52 Z', STEEL()) + thin(P('M-9 26 H9 V104 H-9 Z', WOOD(), 's')), 142, 74, 38)) + spark(74, 118, 26, '#ffe27a') + spark(112, 134, 13, '#fff') + spark(44, 84, 12, '#ffb03a'))
def chest(a, trim, lock):
    s = P('M30 128 H226 V204 C226 218 218 226 204 226 H52 C38 226 30 218 30 204 Z', g(*a)) + P('M30 128 C28 74 52 42 92 42 H164 C204 42 228 74 226 128 Z', g(a[0], a[1]))
    s += L('M62 74 V120 M128 48 V84 M194 74 V120 M30 178 H226', '#1c0a14', 5, 'opacity=".28"')
    s += thin(P('M22 112 H234 V142 H22 Z', g(*trim))) + thin(P('M52 48 C62 42 72 42 82 42 V226 H52 Z M174 42 C184 42 194 42 204 48 V226 H174 Z', g(*trim)))
    s += ''.join(C(x, y, 5, '#fff', '', None, 'opacity=".7"') for x in (67, 189) for y in (66, 98, 160, 208))
    return s + thin(P('M100 100 H156 V146 C156 164 144 172 128 172 C112 172 100 164 100 146 Z', g(*lock))) + C(128, 128, 9, '#2a1020', '') + P('M123 130 H133 L136 154 H120 Z', '#2a1020', '')
I['chest_1'] = ('#c2873a', lambda: out(chest(('#d99a5a', '#9a5c2c', '#5a3016'), ('#b8bccc', '#6c7288', '#3c4156'), ('#d8dcea', '#8a90a8'))))
I['chest_2'] = ('#8fc4ff', lambda: out(chest(('#8fb8f0', '#4a76c4', '#24407e'), ('#ffffff', '#c8d4ea', '#7c8cb0'), ('#ffffff', '#a8b8d8'))) + spark(206, 46, 15))
I['chest_3'] = ('#ffc93a', lambda: rays(12, 70, 126, 9, '#ffe27a', .5) + out(chest(('#ff6a7a', '#c41e48', '#6c0a2c'), ('#fff3a6', '#ffc02a', '#c87408'), ('#fff3a6', '#ffb01f')) + C(128, 62, 13, g('#d8ffff', '#2ab8ff'), 's')) + spark(212, 40, 19) + spark(40, 58, 13))
SETBG = {'fenix': ('#ffb03a', '#e8401a', '#7a1010'), 'tormenta': ('#8fe4ff', '#2a7ae8', '#182a8c'), 'coloso': ('#e8c894', '#a0703a', '#4a2c14'), 'viento': ('#c0ffd8', '#2ac88a', '#0a6a5a'), 'vampiro': ('#ff8aa0', '#d01a48', '#5a0628')}
HEX = 'M128 14 L226 70 V186 L128 242 L30 186 V70 Z'
def badge(k, art): return out(P(HEX, GOLD()) + T(thin(P(HEX, g(*SETBG[k]))), 128 * .16, 128 * .16, 0, .84) + art)
I['set_fenix'] = ('#ff7a3a', lambda: badge('fenix', T(P('M128 218 C96 196 104 168 118 152 C70 160 44 128 40 84 C62 104 84 106 98 100 C78 84 74 62 80 40 C96 74 116 84 128 92 C140 84 160 74 176 40 C182 62 178 84 158 100 C172 106 194 104 216 84 C212 128 186 160 138 152 C152 168 160 196 128 218 Z', g('#fffbd0', '#ffd43a', '#ff8a1a')) + C(128, 74, 17, '#fff3a6', 's'), 26, 28, 0, .8)))
I['set_tormenta'] = ('#6ac8ff', lambda: badge('tormenta', T(bolt('#ffffff', '#fff27a', '#ffb01a'), 40, 40, 0, .69)))
I['set_coloso'] = ('#c8a06a', lambda: badge('coloso', T(P('M58 96 C58 78 82 78 84 94 V76 C84 56 112 56 114 76 V70 C114 50 144 50 144 72 V80 C146 62 172 64 172 84 V96 C176 82 198 86 198 104 V150 C198 196 170 220 128 220 C86 220 58 192 58 150 Z', g('#fff0d0', '#d8a86a', '#8a5426')) + L('M86 98 V124 M114 92 V122 M144 94 V122 M172 100 V126 M58 142 C90 130 128 136 140 158', '#5a3414', 8), 30, 26, 0, .77)))
I['set_viento'] = ('#7ae8b0', lambda: badge('viento', L('M56 106 H148 C186 106 184 62 154 64 C140 66 136 80 144 88 M50 138 H186 C216 138 212 182 184 178 C172 176 170 162 178 156 M64 168 H128 C154 168 152 206 128 202', '#ffffff', 17, 'filter="url(#s)"')))
I['set_vampiro'] = ('#e8406a', lambda: badge('vampiro', T(P('M128 120 C140 96 150 88 158 76 L166 94 C194 84 224 96 240 124 C222 120 210 128 206 142 C190 132 178 138 174 152 C160 146 142 160 128 186 C114 160 96 146 82 152 C78 138 66 132 50 142 C46 128 34 120 16 124 C32 96 62 84 90 94 L98 76 C106 88 116 96 128 120 Z', g('#5a3a6a', '#1c0a2c')) + ''.join(C(x, 116, 6, '#ff4a5a', 'hot') for x in (116, 140)), 24, 22, 0, .81)))

# --- atributos del heroe
def fist():
    sk = g('#ffd9b0', '#e8985a', '#a8562a')
    s = P('M84 168 H176 V232 C176 240 84 240 84 232 Z', g('#c8d4ea', '#6f7fa8')) + P('M76 176 H184 V198 H76 Z', GOLD(), 's')
    s += P('M62 92 C60 60 88 58 96 74 C98 48 126 46 132 66 C138 48 164 50 166 72 C178 60 200 68 198 94 L196 146 C194 172 176 182 150 182 H104 C78 182 64 168 62 142 Z', sk)
    s += L('M97 78 V112 M132 72 V112 M166 78 V112', '#7a3a1a', 6, 'opacity=".75"') + thin(P('M60 112 C76 100 128 104 138 118 C146 132 132 146 116 142 L84 138 C66 136 52 122 60 112 Z', sk, 's'))
    return s
I['a_str'] = ('#ff8a3a', lambda: ''.join(L('M%s %s L%s %s' % p, '#ffd08a', 10) for p in [(38, 62, 22, 44), (128, 36, 128, 14), (218, 62, 234, 44)]) + out(fist()))
I['a_hp'] = ('#ff4a6a', lambda: out(T(P(HEART, g('#ff8a9a', '#f0284a', '#8a0a2c')), 128 * .06, 128 * .06, 0, .94)) + thin(P('M112 84 H144 V112 H172 V144 H144 V172 H112 V144 H84 V112 H112 Z', '#ffffff', 's')) + shine(70, 76, 17))
I['a_agi'] = ('#4ae88a', lambda: L('M26 150 Q70 84 150 40 M44 196 Q104 110 196 62', '#b8ffd0', 15, 'opacity=".75"') + L('M16 104 Q48 62 92 36', '#b8ffd0', 9, 'opacity=".55"') + out(T(sword(g('#ffffff', '#a8f0c0', '#2aa86a', d=(0, 0, 1, .3)), g('#fff3a6', '#ffc93a', '#d98308'), '#2ae07a'), 148, 142, 52, 1.02)) + spark(214, 84, 20, '#eafff0'))
I['a_crit'] = ('#ffd84a', lambda: out('<circle cx="128" cy="128" r="84" fill="none" stroke="%s" stroke-width="20" filter="url(#v)"/>' % GOLD() + ''.join(T(P('M-9 -116 H9 V-62 H-9 Z', STEEL(), 's'), 128, 128, 90 * i) for i in range(4))) + thin(P(star(128, 128, 44, 19, 4), g('#fff', '#ff5a4a', '#b8142a'), 's')))
I['a_int'] = ('#9a6aff', lambda: out(P('M128 196 C100 176 62 172 28 182 V92 C62 82 100 86 128 106 C156 86 194 82 228 92 V182 C194 172 156 176 128 196 Z', g('#fffdf2', '#e6dcc8', '#b8a688')) + P('M128 106 V196 C156 176 194 172 228 182 V198 C194 190 156 194 128 214 C100 194 62 190 28 198 V182 C62 172 100 176 128 196 Z', g('#8a5aff', '#4a1ec0'), 's')) + L('M48 112 Q84 104 112 122 M48 136 Q84 128 112 146 M208 112 Q172 104 144 122 M208 136 Q172 128 144 146', '#8a78b8', 6) + out(C(128, 62, 32, g('#ffffff', '#c8a0ff', '#6a2af0', rad=True))) + spark(128, 62, 22) + spark(66, 52, 14, '#d8b8ff') + spark(192, 46, 12, '#d8b8ff'))
I['a_def'] = ('#4aa8ff', lambda: out(T(shield(STEEL(), g('#6ac8ff', '#1f6ae0', '#0c2f8a'), '#08205e', thin(P(star(128, 116, 42, 18), GOLD(), 's'))), 128 * .05, 126 * .05, 0, .95)))

# --- poderes del Nigromante
BONE = lambda: g('#fffdf0', '#e6dcb8', '#9a8a68')
def skel_hand(x, y, s=1, rot=0):
    f = ''.join(L('M%s %s L%s %s' % q, 'X', 15) for q in [(-36, -8, -52, -58), (-12, -14, -16, -78), (12, -14, 18, -76), (36, -6, 52, -50), (-40, 22, -70, -6)])
    f2 = f.replace('"X"', '"#efe6c6"').replace('X', '#efe6c6')
    return T(f2 + P('M-42 -12 H42 L30 34 H-30 Z', BONE()) + L('M-10 34 V92 M12 34 V92', '#efe6c6', 15), x, y, rot, s)
I['p_legion'] = ('#3aff9a', lambda: glow(128, 150, 110, '#3aff9a', .6) + out(T(skull(g('#f4ffe8', '#b8d8b0', '#5a7a68'), '#4affa0'), 22, 74, 0, .5) + T(skull(g('#f4ffe8', '#b8d8b0', '#5a7a68'), '#4affa0'), 106, 74, 0, .5)) + out(T(skull(BONE(), '#3aff9a'), 52, 18, 0, .72) + P('M70 62 L62 16 L94 42 L128 4 L162 42 L194 16 L186 62 Z', GOLD(), 's')) + spark(44, 50, 14, '#b8ffd8') + spark(214, 60, 14, '#b8ffd8'))
I['p_bones'] = ('#c8ffb0', lambda: out(''.join(P(d, BONE()) for d in ('M30 226 C22 150 40 84 92 40 C78 96 76 156 84 226 Z', 'M226 226 C234 150 216 84 164 40 C178 96 180 156 172 226 Z', 'M96 232 C92 150 104 80 128 14 C152 80 164 150 160 232 Z'))) + out(P('M14 236 C40 196 90 210 128 214 C166 210 216 196 242 236 Z', g('#8a6a4a', '#4a3424', '#2a1a14'))) + L('M116 90 Q122 60 128 44 M62 120 Q70 90 78 76 M192 120 Q186 90 178 76', '#ffffff', 7, 'opacity=".7"') + spark(128, 190, 18, '#8affc0'))
I['p_drain'] = ('#2affa0', lambda: L('M34 48 C90 40 60 130 128 128 M222 48 C166 40 196 130 128 128 M34 214 C80 226 70 140 128 128 M222 214 C176 226 186 140 128 128', '#1fae6a', 22, 'opacity=".9"') + L('M34 48 C90 40 60 130 128 128 M222 48 C166 40 196 130 128 128 M34 214 C80 226 70 140 128 128 M222 214 C176 226 186 140 128 128', '#c8ffe0', 8) + out(T(P(HEART, g('#8affc8', '#12c878', '#05603a')), 60, 62, 0, .54)) + shine(100, 102, 12) + ''.join(out(T(skull(BONE(), '#3aff9a'), x, y, 0, .25)) for x, y in ((4, 12), (190, 12), (4, 180), (190, 180))))
I['p_reaper'] = ('#3affa8', lambda: out(L('M70 236 L188 40', '#5a3a2a', 17) + P('M196 48 C150 -6 58 8 20 84 C74 52 128 56 176 84 Z', STEEL())) + L('M40 68 C76 36 130 30 172 56', '#eafff4', 7, 'opacity=".8"') + out(P('M58 236 C44 160 74 102 136 98 C196 102 224 160 210 236 C190 222 176 240 160 226 C146 242 124 242 110 226 C94 240 76 222 58 236 Z', g('#3a4a5a', '#16202a', '#05080c')) + P('M92 176 C88 132 108 116 136 116 C164 116 182 132 176 176 C168 206 104 206 92 176 Z', '#04120c', '')) + T(skull(BONE(), '#4affa8'), 82, 112, 0, .42))

# --- disco de sierra
def sawd(a, hub, n=12):
    pts = []
    for i in range(n):
        for q, r in ((0, 78), (.62, 106), (.7, 78)): t = 2 * math.pi * (i + q) / n; pts.append('%.1f %.1f' % (128 + r * math.sin(t), 128 - r * math.cos(t)))
    return P('M' + ' L'.join(pts) + ' Z', a) + C(128, 128, 54, 'none', '', extra='stroke="#1c0638" stroke-width="6" stroke-opacity=".35"') + ''.join(C(128 + 50 * math.cos(k * 1.571 + .6), 128 + 50 * math.sin(k * 1.571 + .6), 9, '#2a1a44', '') for k in range(4)) + C(128, 128, 24, hub, 's') + C(128, 128, 9, '#2a1a44', '')
I['s_saw'] = ('#ffb04a', lambda: L('M8 150 Q40 220 120 246', '#ffd98a', 12, 'opacity=".7"') + L('M28 120 Q34 186 84 226', '#ffd98a', 8, 'opacity=".5"') + out(sawd(STEEL(), GOLD())) + ''.join(spark(x, y, r, '#ffe8a8') for x, y, r in ((226, 214, 20), (202, 238, 13), (240, 180, 12))))
I['e_saw'] = ('#ff4a1a', lambda: rays(14, 74, 126, 11, '#ffb03a', .7) + out(sawd(g('#fff3a6', '#ff7a1a', '#a81208', rad=True), g('#ffffff', '#ff4a5a', '#8a0a2c'))) + ''.join(spark(x, y, r, '#fff3c8') for x, y, r in ((226, 210, 20), (30, 52, 16), (214, 34, 13))))

I['u_suit'] = ('#b46aff', lambda: out(P('M88 40 C70 90 42 150 26 226 C60 238 92 232 112 220 L128 96 L144 220 C164 232 196 238 230 226 C214 150 186 90 168 40 Z', g('#b46aff', '#6a1fd0', '#2f0a78')) + P('M104 54 L128 96 L152 54 L144 220 C132 226 124 226 112 220 Z', g('#4a1a90', '#200848'), 's') + P('M26 226 C60 238 92 232 112 220 L110 202 C88 214 58 218 30 208 Z M230 226 C196 238 164 232 144 220 L146 202 C168 214 198 218 226 208 Z', GOLD(), 's') + P('M82 44 C98 70 158 70 174 44 L166 26 C148 42 108 42 90 26 Z', GOLD(), 's') + C(128, 66, 15, g('#ffffff', '#ff6a8a', '#b8102a', rad=True), 's')) + spark(206, 70, 15, '#f0d8ff'))

FILT = '''
<filter id="v" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
 <feGaussianBlur in="SourceAlpha" stdDeviation="3" result="b"/>
 <feOffset in="b" dx="5" dy="7" result="b1"/><feComposite in="SourceAlpha" in2="b1" operator="out" result="hi"/>
 <feFlood flood-color="#fff" flood-opacity=".72"/><feComposite in2="hi" operator="in" result="hi2"/>
 <feOffset in="b" dx="-6" dy="-9" result="b2"/><feComposite in="SourceAlpha" in2="b2" operator="out" result="lo"/>
 <feFlood flood-color="#1c0638" flood-opacity=".5"/><feComposite in2="lo" operator="in" result="lo2"/>
 <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="lo2"/><feMergeNode in="hi2"/></feMerge></filter>
<filter id="s" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
 <feGaussianBlur in="SourceAlpha" stdDeviation="1.5" result="b"/>
 <feOffset in="b" dx="2.5" dy="3.5" result="b1"/><feComposite in="SourceAlpha" in2="b1" operator="out" result="hi"/>
 <feFlood flood-color="#fff" flood-opacity=".6"/><feComposite in2="hi" operator="in" result="hi2"/>
 <feOffset in="b" dx="-3" dy="-4" result="b2"/><feComposite in="SourceAlpha" in2="b2" operator="out" result="lo"/>
 <feFlood flood-color="#1c0638" flood-opacity=".42"/><feComposite in2="lo" operator="in" result="lo2"/>
 <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="lo2"/><feMergeNode in="hi2"/></feMerge></filter>
<filter id="hot" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="5" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="o" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
 <feMorphology in="SourceAlpha" operator="dilate" radius="5" result="d"/><feGaussianBlur in="d" stdDeviation="1.6" result="d0"/><feComponentTransfer in="d0" result="d1"><feFuncA type="linear" slope="3" intercept="-.9"/></feComponentTransfer>
 <feFlood flood-color="#170a2c"/><feComposite in2="d1" operator="in" result="ol"/><feOffset in="ol" dy="5" result="ol2"/>
 <feMerge><feMergeNode in="ol2"/><feMergeNode in="ol"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="o2" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
 <feMorphology in="SourceAlpha" operator="dilate" radius="3" result="d"/><feFlood flood-color="#170a2c" flood-opacity=".9"/><feComposite in2="d" operator="in" result="ol"/>
 <feMerge><feMergeNode in="ol"/><feMergeNode in="SourceGraphic"/></feMerge></filter>'''
def svg(name):
    defs.clear(); col, f = I[name]; body = glow(128, 128, 128, col, .75) + '<g transform="translate(12 10) scale(.905)">%s</g>' % f()
    return '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><defs>%s%s</defs>%s</svg>' % (FILT, ''.join(defs.values()), body)
if __name__ == '__main__':
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        b = p.chromium.launch(); pg = b.new_page(viewport={'width': 256, 'height': 256})
        for n in (ONLY or I):
            pg.set_content('<style>body{margin:0;background:transparent}svg{display:block}</style>' + svg(n))
            pg.screenshot(path='%s/%s.png' % (OUT, n), omit_background=True)
        b.close()
