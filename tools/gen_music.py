"""Compone la musica del juego (assets/sfx/mus_*.ogg). Requiere numpy, scipy y ffmpeg.
Cada pista es un bucle sin corte: lo que resuena al final se suma al principio."""
import numpy as np, os, subprocess, sys, tempfile, wave
from scipy.signal import butter, sosfilt
SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
rng = np.random.default_rng(5)
hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
def T(d): return np.arange(int(SR * d)) / SR
def filt(x, f, kind='low', o=2): return sosfilt(butter(o, min(f, SR * .45) / (SR / 2), kind, output='sos'), x)
def adsr(n, a, d, s, r):
    a, d, r = int(a * SR), int(d * SR), int(r * SR); e = np.ones(n) * s
    a = max(1, min(a, n)); e[:a] = np.linspace(0, 1, a)
    k = min(n - a, d)
    if k > 0: e[a:a + k] = np.linspace(1, s, k)
    r = min(r, n)
    if r > 0: e[-r:] *= np.linspace(1, 0, r)
    return e
def saw(f, t, n=14):
    return sum(np.sin(2 * np.pi * f * k * t) / k for k in range(1, n + 1) if f * k < SR * .45) * .6
# --- instrumentos: f(nota, duracion) -> onda
def harp(m, d):
    t = T(1.6); f = hz(m); return (np.sin(2*np.pi*f*t) + .45*np.sin(4*np.pi*f*t)*np.exp(-t*5) + .2*np.sin(6*np.pi*f*t)*np.exp(-t*9)) * np.exp(-t*3.2) * np.minimum(1, t/.004)
def pluck(m, d):      # cuerda pulsada (Karplus-Strong)
    f = hz(m); p = int(SR / f); n = int(SR * 1.3); b = filt(rng.uniform(-1, 1, p), 5200); out = np.empty(n); prev = 0.0
    buf = b.copy()
    for i in range(0, n, p):
        k = min(p, n - i); out[i:i + k] = buf[:k]; buf = .497 * (buf + np.roll(buf, 1))
    return out * np.minimum(1, np.arange(n) / 60)
def bell(m, d):
    t = T(2.4); f = hz(m); return (np.sin(2*np.pi*f*t + 1.6*np.sin(2*np.pi*f*3.01*t)*np.exp(-t*4))) * np.exp(-t*2.2) * np.minimum(1, t/.002) * .7
def flute(m, d):
    t = T(d + .12); f = hz(m); v = 1 + .006*np.sin(2*np.pi*5.2*t)*np.minimum(1, t/.35)
    ph = 2*np.pi*np.cumsum(f*v)/SR; x = np.sin(ph) + .28*np.sin(2*ph) + .1*np.sin(3*ph) + filt(rng.normal(0, .05, len(t)), 2500)
    return x * adsr(len(t), .05, .1, .82, .12) * .8
def lead(m, d):       # metales suaves
    t = T(d + .1); f = hz(m); v = 1 + .005*np.sin(2*np.pi*5.5*t)*np.minimum(1, t/.3); ph = np.cumsum(f*v)/SR
    x = sum(np.sin(2*np.pi*k*ph)/k**1.15 for k in range(1, 11) if f*k < 9000); return filt(x, 2600) * adsr(len(t), .035, .15, .72, .1) * .6
def strings(m, d):
    t = T(d + .35); f = hz(m); x = sum(saw(f*q, t + .13*i, 9) for i, q in enumerate((.996, 1.0, 1.0045)))/3; return filt(x, 1900) * adsr(len(t), .16, .2, .85, .35) * .75
def stac(m, d):
    t = T(.26); f = hz(m); return filt(saw(f, t, 12) + saw(f*1.004, t, 12), 2800) * np.exp(-t*13) * np.minimum(1, t/.006) * .6
def choir(m, d):
    t = T(d + .4); f = hz(m); v = 1 + .004*np.sin(2*np.pi*4.6*t); ph = np.cumsum(f*v)/SR; x = sum(np.sin(2*np.pi*k*ph)/k for k in range(1, 13) if f*k < 9000)
    return (filt(filt(x, 420, 'high'), 1000) * 1.3 + filt(x, 500) * .5) * adsr(len(t), .2, .2, .85, .4) * .7
def organ(m, d):
    t = T(d + .1); f = hz(m); return sum(a*np.sin(2*np.pi*f*k*t) for k, a in ((.5, .4), (1, 1), (2, .5), (3, .28), (4, .2))) * adsr(len(t), .03, .1, .9, .12) * .5
def bass(m, d):
    t = T(d); f = hz(m); return (filt(saw(f, t, 8), 620) + .7*np.sin(2*np.pi*f*t)) * adsr(len(t), .006, .12, .7, .05) * .8
def grit(m, d):
    t = T(d); f = hz(m); return filt(np.tanh(3.2*(saw(f, t, 12) + saw(f*1.006, t, 12))), 1100) * adsr(len(t), .005, .1, .75, .04) * .6
def kick(): t = T(.32); return np.sin(2*np.pi*(46*t + 9.0*(1 - np.exp(-t*26))/1.0*.55)) * np.exp(-t*10)
def taiko(): t = T(.7); return (np.sin(2*np.pi*(62*t + 3.0*(1 - np.exp(-t*18)))) * np.exp(-t*6) + filt(rng.normal(0, .5, len(t)), 700)*np.exp(-t*26))
def snare(): t = T(.2); return filt(rng.normal(0, 1, len(t)), 1400, 'high')*np.exp(-t*22)*.55 + np.sin(2*np.pi*190*t)*np.exp(-t*28)*.6
def hat(): t = T(.06); return filt(rng.normal(0, 1, len(t)), 7000, 'high')*np.exp(-t*70)*.5
def shaker(): t = T(.09); return filt(rng.normal(0, 1, len(t)), 5000, 'high')*np.sin(np.pi*np.minimum(1, t/.09))**2*.3
def dum(): t = T(.4); return np.sin(2*np.pi*(92*t + 1.2*(1 - np.exp(-t*30))))*np.exp(-t*9)
def tek(): t = T(.12); return filt(rng.normal(0, 1, len(t)), 2600, 'high')*np.exp(-t*55)*.5 + np.sin(2*np.pi*640*t)*np.exp(-t*50)*.4
def crash(): t = T(1.8); return filt(rng.normal(0, 1, len(t)), 3500, 'high')*np.exp(-t*2.6)*.4
class Song:
    def __init__(s, bpm, bars, beats=4):
        s.b = 60 / bpm; s.n = int(SR * s.b * beats * bars); s.beats = beats; s.bars = bars; s.L = np.zeros(s.n); s.R = np.zeros(s.n); s.wet = np.zeros(s.n)
    def put(s, x, beat, vol=1.0, pan=0.0, wet=.0):
        i = int(beat * s.b * SR) % s.n; idx = (i + np.arange(len(x))) % s.n
        np.add.at(s.L, idx, x * vol * (1 - max(0, pan))); np.add.at(s.R, idx, x * vol * (1 + min(0, pan)))
        if wet: np.add.at(s.wet, idx, x * vol * wet)
    def mel(s, ins, notes, start, vol, pan=0.0, wet=.3, tr=0):
        b = start
        for tok in notes.split():
            m, d = tok.split(':'); d = float(d)
            if m != '-': s.put(ins(int(m) + tr, d * s.b * .96), b, vol, pan, wet)
            b += d
        return b
    def drum(s, fn, pat, step, vol, pan=0.0, wet=.05, bars=None):
        for bar in (bars if bars is not None else range(s.bars)):
            for i, c in enumerate(pat):
                if c != '.': s.put(fn(), bar * s.beats + i * step, vol * (1.0 if c == 'X' else .55), pan, wet)
    def save(s, name, rms=.11):
        # sala: ecos repartidos que tambien dan la vuelta al bucle
        r = np.random.default_rng(9)
        for ch in ('L', 'R'):
            y = np.zeros(s.n)
            for k in range(26):
                dl = int(SR * (.018 + .042 * k + r.uniform(0, .02))); y += np.roll(s.wet, dl) * .5 * np.exp(-k * .17) * r.choice([-1, 1])
            y2 = np.concatenate([y, y]); y2 = filt(filt(y2, 3800), 160, 'high'); setattr(s, ch, getattr(s, ch) + y2[s.n:])
        x = np.stack([s.L, s.R], 1); x *= rms / np.sqrt((x ** 2).mean()); x = np.tanh(x * 1.25) / 1.25
        tmp = tempfile.mktemp('.wav')
        with wave.open(tmp, 'w') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32000).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '2.5', '%s/mus_%s.ogg' % (OUT, name)], check=True); os.remove(tmp)
        print(name, '%.1fs' % (s.n / SR), 'pico %.2f' % np.abs(x).max(), 'rms %.3f' % np.sqrt((x ** 2).mean()), 'corte %.4f' % np.abs(x[0] - x[-1]).max(), os.path.getsize('%s/mus_%s.ogg' % (OUT, name)) // 1024, 'KB')
MAJ, MIN = (0, 4, 7), (0, 3, 7)
def chords(s, prog, ins, vol, beats=4, wet=.35, spread=.3):
    for i, (r, q) in enumerate(prog):
        for k, iv in enumerate(q): s.put(ins(r + iv, beats * s.b * .97), i * beats, vol, (k - 1) * spread, wet)
def arp(s, prog, ins, vol, pat, step, beats=4, pan=.25, wet=.3, up=12):
    n = int(beats / step)
    for i, (r, q) in enumerate(prog):
        sc = [r + v for v in q] + [r + 12 + v for v in q]
        for k in range(n):
            p = pat[k % len(pat)]
            if p >= 0: s.put(ins(sc[p] + up, step * s.b), i * beats + k * step, vol * (1.15 if k % 4 == 0 else .85), pan if k % 2 else -pan, wet)
def bassline(s, prog, ins, vol, pat, step, beats=4):
    for i, (r, q) in enumerate(prog):
        for k, c in enumerate(pat):
            if c != '.': s.put(ins(r - 12 + {'0': 0, '5': 7, '8': 12}[c], step * s.b * .92), i * beats + k * step, vol)
def menu():
    s = Song(92, 16); p = [(50, MAJ), (57, MAJ), (59, MIN), (55, MAJ), (50, MAJ), (54, MIN), (55, MAJ), (57, MAJ)] * 2
    chords(s, p, strings, .17); arp(s, p, harp, .26, [0, 2, 3, 4, 5, 4, 3, 2], .5, up=0); bassline(s, p, bass, .26, '0...5...', .5)
    a = '78:1.5 76:.5 74:1 69:1 73:1.5 74:.5 76:2 74:1.5 73:.5 71:1 66:1 67:1 69:1 71:2 '
    b = '78:1.5 81:.5 83:1 81:1 78:1.5 76:.5 73:2 74:1 76:1 78:1 79:1 76:3 -:1 '
    s.mel(flute, a + b, 0, .3); s.mel(flute, a + b, 32, .24); s.mel(strings, '66:4 64:4 62:4 62:4 66:4 69:4 71:4 69:4', 32, .16, .2)
    s.drum(shaker, 'x.x.x.x.', .5, .3, .2, bars=range(8, 16)); s.drum(taiko, 'X.....x.', .5, .22, bars=range(8, 16)); s.save('menu', .095)
def pradera():
    s = Song(126, 16); p = [(48, MAJ), (55, MAJ), (57, MIN), (53, MAJ), (48, MAJ), (55, MAJ), (53, MAJ), (55, MAJ)] * 2
    chords(s, p, strings, .11); arp(s, p, pluck, .3, [0, 2, 1, 2, 3, 2, 1, 2], .5, up=12); bassline(s, p, bass, .34, '0..0..5.', .5)
    a = '76:.5 79:.5 81:1 79:.5 76:.5 74:1 74:.5 76:.5 79:1 74:2 72:.5 74:.5 76:1 79:.5 76:.5 74:1 72:1 69:1 72:2 '
    b = '76:.5 79:.5 84:1 83:.5 81:.5 79:1 81:1 79:.5 76:.5 74:2 77:1 76:.5 74:.5 72:1 69:1 71:1 74:1 79:2 '
    s.mel(lead, a + b, 0, .23, -.1); s.mel(flute, a, 32, .26, .1, tr=0); s.mel(lead, b, 48, .25)
    s.mel(strings, '64:4 62:4 64:4 65:4 67:4 67:4 69:4 71:4', 32, .13, .2)
    s.drum(kick, 'X...x.x.', .5, .6); s.drum(snare, '..X...X.', .5, .34); s.drum(hat, 'xxXxxxXx', .5, .3, .25); s.put(crash(), 0, .2, 0, .2); s.put(crash(), 32, .2, 0, .2); s.save('pradera')
def cementerio():
    s = Song(102, 16); H = (0, 4, 7); p = [(52, MIN), (52, MIN), (48, MAJ), (47, H), (57, MIN), (52, MIN), (54, (0, 3, 6)), (47, H)] * 2
    chords(s, p, organ, .1); chords(s, p, choir, .1, spread=.5); arp(s, p, stac, .2, [0, -1, 2, -1, 3, 2, 1, -1], .5, up=12); bassline(s, p, bass, .32, '0...0.5.', .5)
    a = '76:1.5 75:.5 76:1 71:1 79:1.5 78:.5 76:2 72:1 76:1 79:1 76:1 75:3 -:1 '
    b = '81:1.5 79:.5 76:1 72:1 79:1.5 76:.5 71:2 78:1 76:1 72:1 69:1 71:2 75:2 '
    s.mel(bell, a + b, 0, .27, .15, .5); s.mel(strings, a + b, 32, .22, -.1, .45, -12); s.mel(bell, b, 48, .2, .25, .5)
    s.drum(taiko, 'X.......x.x.....', .25, .42); s.drum(shaker, 'x.xxx.xx', .5, .3, .3); s.drum(tek, '....X...', .5, .3, -.2, .4); s.save('cementerio', .1)
def desierto():
    s = Song(112, 16); D = (0, 7, 12); p = [(52, D), (52, D), (53, MAJ), (52, D), (57, MIN), (53, MAJ), (50, MIN), (52, (0, 4, 7))] * 2
    chords(s, p, strings, .11); arp(s, p, pluck, .2, [0, -1, 1, 0, -1, 1, 0, -1], .5, up=0); bassline(s, p, bass, .3, '0..0..0.', .5)
    a = '76:.75 77:.25 80:.5 77:.5 76:1 74:.5 76:.5 77:.5 76:.5 74:.5 72:.5 71:2 72:.5 74:.5 77:.5 76:.5 74:.5 72:.5 71:.5 72:.5 71:1.5 68:.5 64:2 '
    b = '81:.75 83:.25 84:.5 83:.5 81:1 80:.5 81:.5 81:1 77:1 77:.5 76:.5 77:1 74:1 77:.5 76:.5 74:.5 77:.5 76:1.5 80:.5 76:2 '
    s.mel(pluck, a + b, 0, .55, -.1, .35); s.mel(flute, a + b, 32, .27, .1, .4); s.mel(pluck, a, 32, .2, .3, .3, -12)
    s.drum(dum, 'X..X..X.', .5, .55); s.drum(tek, '..x.x..xx.x.x.x.', .25, .4, .2, .15); s.drum(shaker, 'xxxxxxxx', .5, .3, -.3); s.drum(kick, 'x.......', .5, .3, bars=range(8, 16)); s.save('desierto')
def volcan():
    s = Song(134, 16); p = [(50, MIN), (50, MIN), (46, MAJ), (48, MAJ), (50, MIN), (55, MIN), (46, MAJ), (45, MAJ)] * 2
    chords(s, p, choir, .13, spread=.5); arp(s, p, stac, .24, [0, 0, 3, 0, 2, 0, 1, 0], .5, up=12); bassline(s, p, grit, .3, '0.00.05.', .5)
    a = '74:1 -:.5 72:.5 74:1 77:1 76:1.5 74:.5 69:2 70:1 74:1 77:1 74:1 76:1.5 74:.5 72:2 '
    b = '74:1 77:1 81:1.5 79:.5 77:1 74:1 79:2 77:1 74:1 70:1 74:1 73:2 76:1 69:1 '
    s.mel(lead, a + b, 0, .25); s.mel(lead, a + b, 32, .24, -.15); s.mel(strings, a + b, 32, .2, .2, .4, 12)
    s.drum(taiko, 'X..x..X.x.x.X...', .25, .55); s.drum(kick, 'X.x.X.x.', .5, .5); s.drum(snare, '..X...X.', .5, .36); s.drum(hat, 'xxxxxxxx', .5, .26, .25)
    for b0 in (0, 16, 32, 48): s.put(crash(), b0, .24, 0, .2)
    s.save('volcan', .115)
def cumbres():
    s = Song(96, 16); p = [(57, MIN), (53, MAJ), (48, MAJ), (55, MAJ), (57, MIN), (53, MAJ), (50, MIN), (52, MAJ)] * 2
    chords(s, p, strings, .13); chords(s, p, choir, .08, spread=.5); arp(s, p, bell, .13, [0, 2, 4, 2, 3, 5, 4, 2], .5, up=12, wet=.5); bassline(s, p, bass, .3, '0...5.0.', .5)
    a = '76:2 79:1 81:1 84:1.5 83:.5 81:2 79:1.5 76:.5 72:1 74:1 74:3 76:1 '
    b = '81:2 84:1 88:1 86:1.5 84:.5 81:2 77:1 81:1 84:1 86:1 83:3 80:1 '
    s.mel(flute, a + b, 0, .3, .1, .5); s.mel(strings, a + b, 32, .22, -.1, .45); s.mel(bell, a, 32, .16, .2, .5, 12)
    s.drum(taiko, 'X...x.x.', .5, .42, 0, .25); s.drum(shaker, 'x.xxx.xx', .5, .3, .3, .2); s.drum(tek, '......x.', .5, .2, -.3, .4, bars=range(8, 16)); s.save('cumbres', .1)
def ciudadela():
    s = Song(118, 16); H = (0, 4, 7); p = [(50, MIN), (50, MIN), (46, MAJ), (45, H), (55, MIN), (50, MIN), (52, (0, 3, 6)), (45, H)] * 2
    chords(s, p, organ, .15); chords(s, p, choir, .12, spread=.5); arp(s, p, stac, .2, [0, 2, 3, 2, 4, 2, 3, 2], .5, up=12); bassline(s, p, grit, .24, '0..0.05.', .5)
    a = '74:1.5 76:.5 77:1 74:1 81:2 79:1 77:1 76:1.5 74:.5 70:1 74:1 73:3 -:1 '
    b = '82:1.5 81:.5 79:1 74:1 77:1.5 76:.5 74:2 76:1 79:1 82:1 79:1 81:2 73:2 '
    s.mel(organ, a + b, 0, .22, 0, .5); s.mel(lead, a + b, 32, .22, -.1); s.mel(strings, a + b, 32, .2, .2, .4, 12)
    s.drum(taiko, 'X..x..x.X.x.x...', .25, .5); s.drum(kick, 'X...X...', .5, .45, bars=range(8, 16)); s.drum(snare, '..x...X.', .5, .26, bars=range(8, 16)); s.drum(tek, 'x.x.x.x.', .5, .2, .3)
    for b0 in (0, 32): s.put(crash(), b0, .22, 0, .25)
    s.save('ciudadela', .11)
def jefe():
    s = Song(152, 16); p = [(48, MIN), (48, MIN), (44, MAJ), (46, MAJ), (48, MIN), (53, MIN), (44, MAJ), (43, MAJ)] * 2
    chords(s, p, choir, .16, spread=.5); arp(s, p, stac, .27, [0, 2, 3, 2, 0, 2, 4, 3, 0, 2, 3, 2, 5, 4, 3, 2], .25, up=12); bassline(s, p, grit, .33, '00.00.05', .5)
    a = '72:2 75:1 74:1 72:1.5 70:.5 67:2 68:1 72:1 75:1 72:1 74:2 77:1 74:1 '
    b = '75:1.5 74:.5 72:1 79:1 80:2 77:1 75:1 75:1 74:.5 75:.5 72:1 68:1 71:2 74:1 67:1 '
    s.mel(lead, a + b, 0, .27); s.mel(lead, a + b, 32, .25, -.2); s.mel(strings, a + b, 32, .22, .2, .4, 12)
    s.drum(kick, 'X.xxX.x.', .5, .6); s.drum(snare, '..X...Xx', .5, .4); s.drum(hat, 'Xxxxxxxx', .25 * 2, .3, .25); s.drum(taiko, 'X.....x.X...x.x.', .25, .45)
    for b0 in range(0, 64, 16): s.put(crash(), b0, .28, 0, .2)
    s.save('jefe', .125)
if __name__ == '__main__':
    for n in (sys.argv[1:] or ['menu', 'pradera', 'cementerio', 'desierto', 'volcan', 'cumbres', 'ciudadela', 'jefe']): globals()[n]()
