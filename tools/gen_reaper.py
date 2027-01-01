"""Armas del Nigromante (assets/models/reaper): guadañas y baculos de calavera que KayKit no trae.
Usan las paletas de KayKit (skel y halloween) para que el color y el degradado sean los mismos."""
import numpy as np, json, os, math, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models'); OUT = R + '/reaper'; os.makedirs(OUT, exist_ok=True)
CELL = {'bone': (1, 0), 'white': (0, 0), 'metal': (3, 0), 'dark': (4, 0), 'black': (2, 0), 'wood': (7, 0), 'leather': (6, 0), 'purple': (2, 2), 'wine': (1, 2), 'red': (7, 1), 'gold': (1, 3), 'amber': (2, 3), 'cyan': (3, 3)}
class M:
    def __init__(s): s.p = []; s.n = []; s.u = []
    def tri(s, a, b, c, cell, out=None, v=None):
        a, b, c = map(np.array, (a, b, c)); n = np.cross(b - a, c - a); l = np.linalg.norm(n)
        if l < 1e-9: return
        n = n / l
        if out is not None and np.dot(n, out) < 0: b, c = c, b; n = -n; v = (v[0], v[2], v[1]) if v else v
        for i, q in enumerate((a, b, c)):
            s.p.append(q); s.n.append(n); k = v[i] if v else .5 - .35 * n[1]
            s.u.append(((CELL[cell][0] + .5) / 8, (CELL[cell][1] + .06 + .88 * min(1, max(0, k))) / 4))
    def quad(s, a, b, c, d, cell, out=None, v=None):
        s.tri(a, b, c, cell, out, (v[0], v[1], v[2]) if v else None); s.tri(a, c, d, cell, out, (v[0], v[2], v[3]) if v else None)
    def tube(s, pts, rad, cell, seg=7):
        pts = [np.array(p, float) for p in pts]; rings = []
        for i, p in enumerate(pts):
            d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d)
            u = np.cross(d, [0, 0, 1]) if abs(d[2]) < .9 else np.cross(d, [1, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
            rings.append([p + rad[i] * (u * math.cos(2 * math.pi * k / seg) + w * math.sin(2 * math.pi * k / seg)) for k in range(seg)])
        for i in range(len(pts) - 1):
            for k in range(seg):
                k2 = (k + 1) % seg; m = (rings[i][k] + rings[i + 1][k2]) / 2 - (pts[i] + pts[i + 1]) / 2
                s.quad(rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2], cell, m)
        for i, sg in ((0, -1), (-1, 1)):
            d = (pts[1] - pts[0]) if i == 0 else (pts[-1] - pts[-2])
            for k in range(seg): s.tri(pts[i], rings[i][k], rings[i][(k + 1) % seg], cell, d * sg)
    def blade(s, top, bot, th, cell, edge):
        """hoja curva: lomo (top) y filo (bot); el centro lleva el grueso y el filo otro tono"""
        n = len(top); top = [np.array([*p, 0.]) for p in top]; bot = [np.array([*p, 0.]) for p in bot]
        z = np.array([0, 0, 1.])
        for sg in (1, -1):
            for i in range(n - 1):
                t0, t1, b0, b1 = top[i], top[i + 1], bot[i], bot[i + 1]; w0 = th * (1 - .75 * i / (n - 1)); w1 = th * (1 - .75 * (i + 1) / (n - 1))
                m0 = t0 * .42 + b0 * .58 + z * sg * w0; m1 = t1 * .42 + b1 * .58 + z * sg * w1
                a0 = t0 + z * sg * w0 * .8; a1 = t1 + z * sg * w1 * .8
                s.quad(a0, a1, m1, m0, cell, z * sg, (.35, .35, .6, .6)); s.quad(m0, m1, b1, b0, edge, z * sg, (.05, .05, .2, .2))
                s.quad(t0, t1, a1, a0, cell, (t0 - b0), (.1, .1, .1, .1))
    def spike(s, a, b, r, cell, seg=5): s.tube([a, np.array(a) * .6 + np.array(b) * .4, b], [r, r * .72, .004], cell, seg)
def load(path, name):
    j = json.load(open('%s/%s/%s.gltf' % (R, path, name))); b = open('%s/%s/%s' % (R, path, j['buffers'][0]['uri']), 'rb').read()
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.frombuffer(b, t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    P = j['meshes'][0]['primitives'][0]; ix = acc(P['indices']).ravel(); return [acc(P['attributes'][k])[ix].astype(float) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0')]
def save(name, parts):
    buf = b''; acc = []; views = []; prims = []; tex = []
    for (p, n, u), t in parts:
        if t not in tex: tex.append(t)
        ids = []
        for arr, ty in ((p, 'VEC3'), (n, 'VEC3'), (u, 'VEC2')):
            arr = np.array(arr, '<f4'); views.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': arr.nbytes, 'target': 34962}); d = {'bufferView': len(views) - 1, 'componentType': 5126, 'count': len(arr), 'type': ty}
            if ty == 'VEC3': d['min'] = arr.min(0).tolist(); d['max'] = arr.max(0).tolist()
            acc.append(d); buf += arr.tobytes(); ids.append(len(acc) - 1)
        prims.append({'attributes': {'POSITION': ids[0], 'NORMAL': ids[1], 'TEXCOORD_0': ids[2]}, 'material': tex.index(t)})
    j = {'asset': {'version': '2.0', 'generator': 'KillZone gen_reaper'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': name}], 'meshes': [{'name': name, 'primitives': prims}],
         'materials': [{'name': 'm%d' % i, 'pbrMetallicRoughness': {'baseColorTexture': {'index': i}, 'metallicFactor': 0, 'roughnessFactor': .9}} for i in range(len(tex))],
         'textures': [{'source': i} for i in range(len(tex))], 'images': [{'uri': t} for t in tex], 'accessors': acc, 'bufferViews': views, 'buffers': [{'uri': name + '.bin', 'byteLength': len(buf)}]}
    json.dump(j, open('%s/%s.gltf' % (OUT, name), 'w')); open('%s/%s.bin' % (OUT, name), 'wb').write(buf); print(name, sum(len(q[0][0]) // 3 for q in parts), 'tri')
SK = 'skeleton_texture_A.png'; HA = 'halloweenbits_texture.png'
def skull(y, s, yaw=40, x=0., z=0.):
    p, n, u = load('halloween', 'skull'); c = (p.max(0) + p.min(0)) / 2; k = s / (p.max(0) - p.min(0)).max(); a = math.radians(yaw); r = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    return ((p - c) * k @ r.T + [x, y, z], n @ r.T, u), HA
def shaft(m, y0, y1, r, cell, bend=.0, wraps=(), wc='leather'):
    ys = np.linspace(y0, y1, 9); pts = [(bend * math.sin((y - y0) / (y1 - y0) * math.pi), y, 0) for y in ys]; m.tube(pts, [r] * 9, cell)
    for w in wraps:
        b = bend * math.sin((w - y0) / (y1 - y0) * math.pi); m.tube([(b, w - .05, 0), (b, w - .03, 0), (b, w + .03, 0), (b, w + .05, 0)], [r * 1.1, r * 1.42, r * 1.42, r * 1.1], wc)
def arc(c, r0, r1, a0, a1, n=12, e=1.0):
    """lomo y filo de una hoja en arco que se afina hacia la punta"""
    top = []; bot = []
    for i in range(n):
        k = i / (n - 1); a = math.radians(a0 + (a1 - a0) * k); w = (r0 - r1) * (1 - k ** 1.7)
        top.append((c[0] + math.cos(a) * r0 * e, c[1] + math.sin(a) * r0)); bot.append((c[0] + math.cos(a) * (r0 - w - .002) * e, c[1] + math.sin(a) * (r0 - w - .002)))
    return top, bot
def g1():     # segadora de acero
    m = M(); shaft(m, -.85, 1.2, .045, 'wood', .05, (-.3, -.15, .25, .4)); m.tube([(0, 1.0, 0), (0, 1.04, 0), (0, 1.3, 0), (0, 1.36, 0)], [.06, .095, .095, .05], 'dark')
    m.blade(*arc((.16, .42), .86, .58, 100, 8), .035, 'metal', 'white'); m.spike((0, 1.18, 0), (-.34, 1.3, 0), .07, 'metal'); m.tube([(0, -.85, 0), (0, -.98, 0)], [.06, .005], 'dark'); save('guadana_1', [((m.p, m.n, m.u), SK)])
def g2():     # columna vertebral con hoja de hueso
    m = M(); n = 15
    for i in range(n):
        y = -.85 + i * .135; m.tube([(0, y, 0), (0, y + .035, 0), (0, y + .085, 0), (0, y + .125, 0)], [.035, .062, .062, .035], 'bone', 6)
        if i % 2 == 0 and i > 7:
            for s in (1, -1): m.spike((0, y + .06, 0), (-.05, y + .15, s * .2), .03, 'bone')
    m.blade(*arc((.12, .42), .98, .6, 102, 0), .05, 'bone', 'white')
    for a in (82, 60, 38): b = math.radians(a); m.spike((.12 + .96 * math.cos(b), .42 + .96 * math.sin(b), 0), (.12 + 1.16 * math.cos(b + .12), .42 + 1.16 * math.sin(b + .12), 0), .05, 'bone')
    m.spike((0, -.82, 0), (0, -1.1, 0), .05, 'bone'); save('guadana_2', [((m.p, m.n, m.u), SK), skull(1.3, .44)])
def g3():     # hoja de almas con alas de oro
    m = M(); shaft(m, -.9, 1.25, .045, 'black', .0, (-.45, -.3, .2, .35, .5), 'gold')
    m.blade(*arc((.1, .36), 1.08, .62, 104, -8, 14), .045, 'black', 'cyan'); t, b = arc((.1, .36), 1.1, 1.0, 103, 10, 14); m.blade(t, b, .055, 'gold', 'gold')
    m.blade(*[[(-x * .72 - .02, y * .72 + .36) for x, y in q] for q in arc((.1, .42), .9, .6, 100, 30)], .035, 'black', 'cyan')
    for s in (1, -1):
        for i, (dx, dy) in enumerate(((.05, .46), (-.1, .4), (-.24, .28))): m.spike((0, 1.28, s * .05), (dx, 1.28 + dy, s * (.16 + .07 * i)), .045, 'gold')
    m.tube([(0, -.9, 0), (0, -.96, 0), (0, -1.04, 0), (0, -1.14, 0)], [.05, .09, .07, .004], 'cyan'); save('guadana_3', [((m.p, m.n, m.u), SK), skull(1.3, .46)])
def b1():     # craneo en vara con cuernos
    m = M(); shaft(m, -.8, 1.0, .05, 'wood', .03, (-.2, -.05, .1), 'purple')
    for s in (1, -1): m.tube([(0, 1.35, s * .13), (.02, 1.45, s * .3), (.02, 1.62, s * .36), (.02, 1.76, s * .3)], [.055, .048, .032, .004], 'bone')
    m.tube([(0, .96, 0), (0, 1.0, 0), (0, 1.06, 0)], [.06, .1, .07], 'leather'); save('baculo_1', [((m.p, m.n, m.u), SK), skull(1.24, .42)])
def b2():     # jaula de costillas con alma dentro
    m = M(); shaft(m, -.8, .95, .05, 'dark', .0, (-.25, -.1, .5, .62), 'purple'); m.tube([(0, .92, 0), (0, .98, 0), (0, 1.03, 0)], [.06, .12, .1], 'dark')
    for k in range(5):
        a = 2 * math.pi * k / 5; f = lambda r, y: (r * math.cos(a), y, r * math.sin(a)); m.tube([f(.09, 1.0), f(.24, 1.14), f(.27, 1.32), f(.2, 1.52), f(.07, 1.66)], [.035, .038, .034, .026, .006], 'bone', 5)
    m.tube([(0, 1.13, 0), (0, 1.19, 0), (0, 1.3, 0), (0, 1.41, 0), (0, 1.48, 0)], [.01, .1, .14, .1, .01], 'cyan', 8); m.spike((0, -.78, 0), (0, -1.0, 0), .05, 'dark'); save('baculo_2', [((m.p, m.n, m.u), SK)])
def b3():     # corona del rey exanime: craneo entre dos medias lunas
    m = M(); shaft(m, -.85, 1.0, .05, 'black', .0, (-.5, -.35, .1, .25, .6, .72), 'gold'); m.tube([(0, .95, 0), (0, 1.02, 0), (0, 1.08, 0)], [.06, .14, .08], 'gold')
    for s in (1, -1):
        t, b = arc((0, 1.32), .5, .3, -62, 78, 11); m.blade([(x * s, y) for x, y in t], [(x * s, y) for x, y in b], .05, 'gold', 'amber')
    for dx, dy in ((0, .36), (-.13, .27), (.13, .27)): m.spike((dx * .8, 1.47, 0), (dx * 1.25, 1.5 + dy, 0), .05, 'cyan')
    m.tube([(0, -.85, 0), (0, -.93, 0), (0, -1.02, 0), (0, -1.14, 0)], [.05, .09, .07, .004], 'cyan'); save('baculo_3', [((m.p, m.n, m.u), SK), skull(1.3, .46, 0)])
if __name__ == '__main__':
    for t, d in ((SK, 'skel'), (HA, 'halloween')): open(OUT + '/' + t, 'wb').write(open('%s/%s/%s' % (R, d, t), 'rb').read())
    for f in (g1, g2, g3, b1, b2, b3): f()
