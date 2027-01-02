"""Sonidos grandes del juego (assets/sfx/*.wav): jefes, habilidades y poderes. Requiere numpy y scipy.
Cada uno suma capas: golpe grave, cuerpo, brillo y la cola de una sala. Uso: python3 tools/gen_epic.py [nombre ...]"""
import numpy as np, os, sys, wave
from scipy.signal import butter, sosfilt, fftconvolve
import gen_music as gm
SR = gm.SR; OUT = gm.OUT; rng = np.random.default_rng(11)
T = lambda d: np.arange(int(SR * d)) / SR
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo / (SR / 2), min(hi, SR * .46) / (SR / 2)], 'band', output='sos'), x)
def lp(x, f, o=2): return gm.filt(x, f, 'low', o)
def hp(x, f, o=2): return gm.filt(x, f, 'high', o)
def nz(d): return rng.normal(0, 1, int(SR * d))
def sweep(x, f0, f1, q=1.0, steps=60):
    """ruido filtrado cuya frecuencia viaja de f0 a f1"""
    n = len(x); out = np.zeros(n); w = n // steps + 1; win = np.hanning(2 * w)
    for i in range(0, n, w):
        k = i / n; f = f0 * (f1 / f0) ** k; a, b = max(0, i - w), min(n, i + w); y = bp(x[max(0, a - 400):b], f / (1 + .5 * q), f * (1 + .5 * q))[-(b - a):]; out[a:b] += y * win[w - (i - a):w + (b - i)]
    return out
def room(x, size=1.0, wet=.35, bright=3600):
    n = int(SR * size); t = np.arange(n) / SR; ir = rng.normal(0, 1, n) * np.exp(-t * 5.5 / size); ir = lp(ir, bright); ir[:int(.012 * SR)] = 0; ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(n)]); w = fftconvolve(x, ir); y[:len(w)] += wet * w[:len(y)]; return y
def sub(d, f0=90, f1=34, k=3.2):    # golpe grave que cae de tono
    t = T(d); f = f1 + (f0 - f1) * np.exp(-t * 16); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * k) * np.minimum(1, t / .002)
def drum(d=1.1, f=58):              # tambor de guerra
    t = T(d); x = np.sin(2 * np.pi * np.cumsum(f + 90 * np.exp(-t * 32)) / SR) * np.exp(-t * 4.6) + .5 * np.sin(2 * np.pi * np.cumsum(f * 1.6 + 60 * np.exp(-t * 30)) / SR) * np.exp(-t * 8)
    return np.tanh(1.5 * (x + lp(nz(d), 900) * np.exp(-t * 30) * 1.4 + hp(nz(d), 2500) * np.exp(-t * 90) * .25))
def brass(m, d, swell=.06, edge=2400):    # metales: el filtro se abre con la fuerza
    t = T(d); out = np.zeros(len(t)); e = np.minimum(1, t / swell) * np.minimum(1, (d - t) / .25)
    for det, pan in ((.994, 0), (1.0, 0), (1.006, 0)):
        v = 1 + .004 * np.sin(2 * np.pi * 5.1 * t + det * 9) * np.minimum(1, t / .5); ph = np.cumsum(gm.hz(m) * det * v) / SR; out += 2 * (ph % 1) - 1
    dark = lp(out, 520); open_ = lp(out, edge); return np.tanh(.7 * (dark * (1 - e * .8) + open_ * e * .9)) * e * .6
def choir(m, d, swell=.25):
    t = T(d); out = np.zeros(len(t)); e = np.minimum(1, t / swell) ** 1.3 * np.minimum(1, (d - t) / .5)
    for det in (.992, .997, 1.003, 1.008):
        v = 1 + .005 * np.sin(2 * np.pi * (4.4 + det) * t + det * 40); ph = np.cumsum(gm.hz(m) * det * v) / SR; out += 2 * ((ph + det * 7) % 1) - 1
    return (bp(out, 480, 760) * 1.2 + bp(out, 900, 1250) * .9 + bp(out, 2300, 2900) * .28 + lp(out, 300) * .3) * e * .5
def growl(d, f=62, rough=24, bite=1.0):   # bestia: cuerdas vocales graves con carraspera y garganta que se abre
    t = T(d); k = t / d; f0 = f * (1 + .55 * np.sin(np.pi * np.minimum(1, k * 1.5)) ) * (1 + .03 * np.cumsum(rng.normal(0, 1, len(t))) / np.sqrt(len(t)))
    ph = np.cumsum(f0) / SR; x = np.sign(np.sin(2 * np.pi * ph)) * np.abs(np.sin(2 * np.pi * ph)) ** .4 + .7 * (2 * ((ph * .5) % 1) - 1)
    am = .55 + .45 * np.sin(2 * np.pi * np.cumsum(rough * (1 + .3 * np.sin(2 * np.pi * 1.7 * t))) / SR); x = (x + .55 * bite * lp(nz(d), 2600)) * am
    a = np.sin(np.pi * np.minimum(1, k * 1.15)) ** .6; y = bp(x, 110, 330) * 1.5 + bp(x, 430 , 900) * (.5 + a) + bp(x, 1300, 2500) * .35 * bite + lp(x, 120)
    return np.tanh(1.3 * y) * np.minimum(1, t / .07) * np.minimum(1, (d - t) / (d * .4)) ** 1.2
def metal(d, f=520, n=9, k=5.0):    # choque de acero
    t = T(d); return sum(np.sin(2 * np.pi * f * r * t + r) * np.exp(-t * k * (1 + .35 * i)) / (1 + .25 * i) for i, r in enumerate((1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.2, 6.1, 7.3)[:n])) * np.minimum(1, t / .001)
def crackle(d, rate=90, lo=1500, hi=8000):
    n = int(SR * d); x = np.zeros(n); i = rng.integers(0, n, int(rate * d)); x[i] = rng.normal(0, 1, len(i)) * 6; return bp(x, lo, hi)
def crash(d=1.6): t = T(d); return hp(nz(d), 3600) * np.exp(-t * 2.6) * .5
def rev(x): return x[::-1]
def mix(*q):
    """(onda, segundo en que entra, volumen)"""
    n = max(int(s * SR) + len(x) for x, s, v in q); y = np.zeros(n)
    for x, s, v in q:
        i = int(s * SR); x = np.array(x, float); k = min(len(x) // 3, int(.02 * SR)); x[-k:] *= np.linspace(1, 0, k); y[i:i + len(x)] += x * v
    return y
def phone(x):
    """el altavoz de un telefono no da graves: se doblan sus armonicos para que el golpe se oiga igual"""
    low = lp(x, 170, 3); m = np.abs(low).max() + 1e-9; h = bp(np.tanh(4.5 * low / m) + .5 * np.abs(low / m), 190, 1100); body = x - .62 * low
    return body / (np.sqrt((body ** 2).mean()) + 1e-9) * .8 + h / (np.sqrt((h ** 2).mean()) + 1e-9) * .8 * min(1.3, np.sqrt((low ** 2).mean()) / (np.sqrt((body ** 2).mean()) + 1e-9) * .55) + low * .25 / m
def dec(d, k): return np.exp(-T(d) * k)
S = {}
def snd(name, vol=.85):
    def w(f): S[name] = (f, vol); return f
    return w
# ------------------------------------------------------------------ jefes
@snd('boss_in', .95)
def _():    # tres golpes de guerra y acorde menor de metales con coro
    c = [(brass(m, 2.1, .05), .62, v) for m, v in ((36, .8), (43, .6), (48, .6), (51, .5), (55, .45))] + [(choir(m, 2.5, .3), .62, .42) for m in (60, 63, 67, 72)]
    return room(mix((drum(), 0, .8), (drum(), .3, .85), (sub(1.6, 130, 30, 2.0), .6, 1.3), (drum(1.3, 46), .6, 1.2), (crash(2.2), .6, .5), (brass(36, .26), 0, .5), (brass(39, .28), .3, .55), (growl(1.5, 48, 20), .75, .5), *c), 1.9, .4)
@snd('boss_rage', .95)
def _():    # crecida al reves, silencio, y estalla con acorde tenso
    up = rev(crash(.8)) * 1.0; c = [(brass(m, 1.7, .03, 3000), .86, v) for m, v in ((34, .9), (41, .6), (46, .6), (52, .55), (58, .5))] + [(choir(m, 1.9, .1), .86, .5) for m in (58, 64, 70)]
    return room(mix((up, 0, .9), (growl(.9, 55, 30, 1.3), 0, .8), (rev(sub(.7, 70, 40, 3)), .1, .6), (sub(1.8, 150, 28, 1.7), .84, 1.5), (drum(1.3, 44), .84, 1.3), (drum(), 1.12, .8), (drum(), 1.32, .9), (drum(1.2, 50), 1.52, 1.1), (crash(2.0), .84, .7), (growl(1.6, 40, 17, 1.2), .95, .85), *c), 1.7, .4)
@snd('boss_die', .95)
def _():    # derrumbe y acorde mayor que se abre
    c = [(brass(m, 2.4, .35), .35, v) for m, v in ((36, .6), (48, .5), (52, .5), (55, .5), (60, .45))] + [(choir(m, 2.8, .5), .35, .5) for m in (60, 64, 67, 72)]
    return room(mix((sub(2.2, 160, 26, 1.5), 0, 1.5), (lp(nz(2.0), 700) * dec(2.0, 2.2), 0, 1.3), (crash(2.4), 0, .8), (growl(1.4, 58, 15), 0, .6), (drum(1.3, 44), 0, 1.2), (drum(1.2, 50), .3, .7), *c), 2.2, .45)
@snd('roar', .9)
def _(): return room(mix((growl(1.25, 58, 23, 1.1), 0, 1), (sub(.9, 90, 36, 3), .04, .5)), .9, .3)
@snd('horn', .8)
def _(): return room(mix((brass(43, 1.0, .12), 0, .8), (brass(50, 1.0, .12), 0, .6), (brass(55, .9, .15), .05, .4), (drum(), 0, .7)), 1.5, .45)    # empieza la oleada
# ------------------------------------------------------------------ habilidad de cada clase
@snd('ab_knight', .9)
def _(): return room(mix((metal(1.3, 410, 9, 3.4), .0, .5), (metal(.9, 690, 6, 5), .03, .3), (sub(1.1, 120, 38, 2.8), 0, 1.1), (drum(), 0, .9), *[(choir(m, 1.6, .1), .05, .5) for m in (57, 64, 69, 73)], (brass(45, 1.1, .05), .02, .5), (brass(57, 1.0, .06), .02, .35)), 1.5, .42)
@snd('ab_barbarian', .9)
def _(): return room(mix((growl(1.3, 84, 27, 1.5), 0, 1.1), (growl(1.2, 57, 21, 1.2), .03, .8), (drum(1.2, 50), 0, 1.1), (drum(), .22, .9), (drum(1.2, 46), .44, 1.2), (sub(1.2, 130, 34, 2.4), .44, 1.0), (brass(38, .8, .04), .44, .6)), 1.1, .32)
@snd('ab_rogue', .85)
def _():
    q = [(sweep(nz(.22), 900 + 260 * i, 5200, 1.2) * np.sin(np.pi * T(.22) / .22) ** 2, .09 * i, .9) for i in range(6)] + [(metal(.5, 1500 + 210 * i, 5, 9), .09 * i + .1, .13) for i in range(6)]
    return room(mix((rev(crash(.35)), 0, .5), (sub(.7, 110, 40, 4), .5, .8), (metal(1.2, 980, 7, 4), .56, .32), (choir(50, 1.1, .05), .1, .35), (choir(56, 1.1, .05), .1, .3), *q), 1.1, .38)
@snd('ab_mage', .9)
def _():
    notes = [(gm.bell(m, .4), .055 * i, .3) for i, m in enumerate((69, 72, 76, 81, 84, 88, 93))]
    return room(mix((sweep(nz(.55), 300, 6000, .9) * np.linspace(0, 1, int(SR * .55)) ** 1.5, 0, 1.3), *notes, (sub(1.5, 150, 30, 2.1), .5, 1.4), (crash(1.8), .5, .6), (crackle(1.2) * dec(1.2, 2.5), .5, .8), *[(choir(m, 1.7, .06), .48, .45) for m in (57, 60, 64, 69)]), 1.7, .42)
@snd('ab_ranger', .85)
def _():
    clk = lambda f: metal(.08, f, 5, 45)
    return room(mix(*[(clk(2100 + 90 * i), .045 * i, .5) for i in range(7)], (metal(.25, 1250, 6, 16), .36, .6), (sub(.8, 170, 42, 3.6), .44, 1.3), (lp(nz(.5), 3000) * dec(.5, 11), .44, 1.3), (hp(nz(.12), 3000) * dec(.12, 40), .44, 1.1), (brass(45, .9, .03), .46, .5), (brass(52, .9, .03), .46, .4)), 1.2, .36)
@snd('ab_necro', .9)
def _():
    return room(mix(*[(choir(m, 2.0, .35), 0, .6) for m in (45, 51, 57, 60)], (gm.bell(45, 2), .0, .7), (gm.bell(51, 2), .55, .5), (sweep(nz(1.1), 260, 1500, .5) * np.sin(np.pi * T(1.1) / 1.1), .1, 1.1), (growl(1.2, 50, 13, .7), .35, .6), (sub(1.4, 90, 30, 2), .5, 1.2), (drum(1.2, 44), .5, .9), (crackle(.9, 60, 700, 3000) * dec(.9, 3), .55, .8)), 2.0, .5)
# ------------------------------------------------------------------ poderes
@snd('boom', .9)
def _(): return room(mix((sub(.9, 150, 34, 3.4), 0, 1.3), (lp(nz(.8), 1500) * dec(.8, 6.5), 0, 1.2), (lp(nz(1.0), 420) * dec(1.0, 3.8), .02, 1.2), (hp(nz(.1), 2500) * dec(.1, 45), 0, .7)), .7, .25)
@snd('bolt', .8)
def _():    # trueno seco: chasquido, desgarro y retumbo
    return room(mix((hp(nz(.05), 2200) * dec(.05, 60), 0, 1.6), (crackle(.35, 400, 1200, 9000) * dec(.35, 8), 0, 1.3), (sweep(nz(.28), 5200, 700, 1.1) * dec(.28, 9), .01, 1.5), (sub(.5, 140, 48, 6), .01, .8)), .6, .28)
@snd('frost', .75)
def _():    # cristal que crece y se parte
    q = [(metal(.7, f, 4, 7), .018 * i, .16) for i, f in enumerate((1900, 2350, 2840, 3300, 3900, 4600, 5300))]
    return room(mix((sweep(nz(.5), 1400, 7000, .7) * dec(.5, 5), 0, .9), *q, (crackle(.4, 160, 2500, 9000) * dec(.4, 7), .05, 1.0), (sub(.4, 110, 55, 7), 0, .5)), .9, .35, 7000)
@snd('fire', .8)
def _(): d = 1.0; t = T(d); return room(mix((bp(nz(d), 120, 900) * np.sin(np.pi * np.minimum(1, t / d * 1.02)) ** .7 * (1 + .4 * lp(nz(d), 14) * 8), 0, 1.3), (sweep(nz(.4), 300, 2200, .8) * np.sin(np.pi * T(.4) / .4), 0, 1.1), (crackle(d, 70) * (1 - t / d), 0, .7), (sub(.5, 90, 45, 6), 0, .6)), .5, .2)
@snd('rumble', .9)
def _(): d = 1.0; t = T(d); return mix((lp(nz(d), 190, 3) * np.exp(-t * 3.2) * (1 + .6 * np.sin(2 * np.pi * 13 * t)), 0, 2.2), (sub(d, 75, 33, 3), 0, 1.0), (bp(nz(d), 300, 1300) * np.exp(-t * 7), 0, .5), (crackle(.7, 45, 300, 1800) * dec(.7, 4), .05, .8))
@snd('whoosh', .6)
def _(): d = .42; t = T(d); return room(mix((sweep(nz(d), 380, 2600, .9) * np.sin(np.pi * t / d) ** 1.6, 0, 1.2), (lp(nz(d), 300) * np.sin(np.pi * t / d) ** 2, 0, .7)), .3, .15)
@snd('slash', .62)
def _(): d = .2; t = T(d); return room(mix((sweep(nz(d), 4800, 1300, 1.1) * np.sin(np.pi * t / d) ** 1.1, 0, 1.3), (metal(.16, 1750, 4, 26), .035, .1), (lp(nz(.1), 500) * dec(.1, 30), .04, .5)), .22, .15)
@snd('kunai', .45)
def _(): d = .13; return mix((sweep(nz(d), 2200, 6000, .8) * np.sin(np.pi * T(d) / d), 0, 1.2), (metal(.1, 2600, 3, 40), .0, .12))
@snd('hit', .6)
def _(): return mix((sub(.13, 210, 70, 22), 0, 1.2), (lp(nz(.09), 1900) * dec(.09, 42), 0, 1.2), (hp(nz(.03), 3000) * dec(.03, 120), 0, .5))
@snd('spit', .5)
def _(): return mix((sweep(nz(.22), 1500, 350, 1.0) * dec(.22, 10), 0, 1.3), (sub(.18, 260, 110, 14), .01, .7))
@snd('vortex', .8)
def _():    # el aire se hunde hacia dentro
    d = 1.5; t = T(d); w = np.sin(2 * np.pi * np.cumsum(38 + 50 * (t / d) ** 2) / SR); return room(mix((w * np.sin(np.pi * t / d) ** .8, 0, 1.1), (sweep(nz(d), 1700, 160, .8) * np.sin(np.pi * t / d), 0, 1.2), (choir(40, d, .5), 0, .5), (choir(46, d, .6), 0, .4)), .9, .35)
@snd('saw', .6)
def _():    # sierra que arranca
    d = .7; t = T(d); f = 90 + 210 * np.minimum(1, t / .25); ph = np.cumsum(f) / SR; x = (2 * (ph % 1) - 1) * .5 + bp(nz(d), 1500, 6000) * (.5 + .5 * np.sign(np.sin(2 * np.pi * ph))); return room(mix((bp(x, 400, 6500) * np.minimum(1, t / .05) * np.minimum(1, (d - t) / .35), 0, 1), (metal(.4, 1900, 6, 9), .0, .25)), .3, .15)
@snd('meteor', .85)
def _(): d = .75; t = T(d); return room(mix((sweep(nz(d), 2600, 240, .7) * (t / d) ** .6 * np.minimum(1, (d - t) / .06), 0, 1.3), (lp(nz(d), 260) * (t / d), 0, 1.0), (crackle(d, 60) * t, 0, .6)), .4, .2)
@snd('holy', .75)
def _(): return room(mix(*[(gm.bell(m, .5), .04 * i, .3) for i, m in enumerate((72, 79, 84, 88))], *[(choir(m, 1.3, .12), 0, .55) for m in (60, 67, 72, 76)], (sub(.6, 100, 50, 5), 0, .5)), 1.5, .45, 6000)
@snd('dark', .8)
def _(): return room(mix(*[(choir(m, 1.1, .15), 0, .6) for m in (48, 54, 59)], (sweep(nz(.9), 900, 200, .6) * np.sin(np.pi * T(.9) / .9), 0, .9), (sub(.8, 85, 36, 3.4), .05, .9)), 1.3, .45)
@snd('shield', .7)
def _(): return room(mix((metal(.9, 620, 7, 5.5), 0, .5), (sub(.35, 150, 70, 8), 0, .8), (sweep(nz(.35), 700, 3000, .8) * dec(.35, 8), 0, .5)), .9, .3)
@snd('splash', .5)
def _(): d = .3; return mix((sweep(nz(d), 700, 2600, .9) * dec(d, 9), 0, 1.1), (lp(nz(d), 500) * dec(d, 12), 0, .6))
if __name__ == '__main__':
    for n in (sys.argv[1:] or S):
        f, vol = S[n]; x = phone(hp(f(), 28)); x = x / np.abs(x).max(); x = np.tanh(x * 1.5) / np.tanh(1.5)
        e = np.abs(x); last = np.nonzero(e > .004)[0][-1]; x = x[:last + 1]; k = min(len(x), int(.03 * SR)); x[-k:] *= np.linspace(1, 0, k)
        with wave.open('%s/%s.wav' % (OUT, n), 'w') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * vol * 32000).astype('<i2').tobytes())
        sp = np.abs(np.fft.rfft(x)) ** 2; fr = np.fft.rfftfreq(len(x), 1 / SR); print('%-13s %.2fs  centro %5d Hz  graves %2d%%  medios %2d%%  brillo %2d%%  rms %.2f' % (n, len(x) / SR, (sp * fr).sum() / sp.sum(), 100 * sp[fr < 150].sum() / sp.sum(), 100 * sp[(fr >= 150) & (fr < 2000)].sum() / sp.sum(), 100 * sp[fr >= 2000].sum() / sp.sum(), np.sqrt((x ** 2).mean())))
