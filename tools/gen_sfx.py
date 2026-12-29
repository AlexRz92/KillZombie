"""Genera efectos de sonido y musica (sintesis simple, sin dependencias)."""
import math, os, random, struct, wave

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sfx')
os.makedirs(OUT, exist_ok=True)
SR = 22050
rnd = random.Random(3)


def save(name, data, vol=0.8):
    peak = max(1e-6, max(abs(x) for x in data))
    with wave.open(os.path.join(OUT, name + '.wav'), 'w') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, x / peak * vol)) * 32000)) for x in data))


def env(i, n, a=0.005, power=2.0):
    t = i / n
    at = min(1.0, (i / SR) / a) if a > 0 else 1.0
    return at * (1 - t) ** power


def tone(dur, f0, f1=None, wave_='sine', power=2.0, noise=0.0, a=0.004):
    n = int(SR * dur); f1 = f1 or f0; ph = 0.0; out = []
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** t
        ph += f / SR
        if wave_ == 'sine': s = math.sin(ph * 2 * math.pi)
        elif wave_ == 'square': s = 1.0 if (ph % 1) < 0.5 else -1.0
        elif wave_ == 'saw': s = 2 * (ph % 1) - 1
        else: s = 1 - 4 * abs((ph % 1) - 0.5)
        s = s * (1 - noise) + (rnd.random() * 2 - 1) * noise
        out.append(s * env(i, n, a, power))
    return out


def noise(dur, power=2.0, lp=0.5, a=0.002):
    n = int(SR * dur); out = []; y = 0.0
    for i in range(n):
        y += (rnd.random() * 2 - 1 - y) * lp
        out.append(y * env(i, n, a, power))
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def seq(notes, step, wave_='square', vol=1.0, power=1.5):
    out = []
    for f in notes:
        seg = tone(step, f, wave_=wave_, power=power) if f else [0.0] * int(SR * step)
        out += [x * vol for x in seg]
    return out


save('slash', mix(noise(0.16, 2.5, 0.35), tone(0.12, 900, 300, 'tri')), 0.6)
save('hit', mix(noise(0.08, 3, 0.6), tone(0.08, 220, 90, 'square')), 0.55)
save('kunai', tone(0.09, 1800, 700, 'tri', noise=0.2), 0.4)
save('bolt', mix(noise(0.28, 1.5, 0.9), tone(0.25, 1200, 200, 'saw', noise=0.4)), 0.55)
save('frost', mix(tone(0.5, 1600, 500, 'sine', 1.2), tone(0.5, 2400, 800, 'tri', 1.6), noise(0.4, 2, 0.2)), 0.5)
save('boom', mix(noise(0.6, 1.6, 0.12, 0.001), tone(0.5, 120, 40, 'sine', 1.5)), 0.85)
save('gem', tone(0.08, 1400, 2200, 'sine', 1.5), 0.35)
save('coin', seq([1318, 1976], 0.06, 'square', 1.0, 1.2), 0.3)
save('levelup', seq([523, 659, 784, 1046, 1318], 0.08, 'square', 1.0, 1.0), 0.45)
save('hurt', mix(tone(0.2, 300, 120, 'square', 1.6), noise(0.15, 2, 0.4)), 0.55)
save('die', mix(tone(0.25, 260, 80, 'saw', 2), noise(0.2, 2, 0.3)), 0.4)
save('roar', mix(tone(1.0, 110, 60, 'saw', 1.2, noise=0.3), tone(1.0, 165, 80, 'square', 1.5), noise(1.0, 1.2, 0.15)), 0.9)
save('click', tone(0.05, 900, 700, 'square', 2), 0.3)
save('upgrade', seq([784, 988, 1175, 1568], 0.07, 'tri', 1.0, 1.2), 0.5)
save('chest', seq([523, 659, 784, 1046, 784, 1046, 1318], 0.09, 'square', 1.0, 1.0), 0.45)
save('gameover', seq([392, 370, 349, 262], 0.22, 'tri', 1.0, 0.8), 0.5)
save('spit', mix(noise(0.15, 2, 0.5), tone(0.12, 500, 200, 'sine')), 0.4)

save('whoosh', mix(noise(0.7, 0.8, 0.12, 0.15), tone(0.7, 220, 520, 'sine', 0.6, noise=0.5)), 0.5)
save('rumble', mix(noise(0.7, 1.4, 0.06, 0.01), tone(0.7, 70, 38, 'sine', 1.2), tone(0.5, 110, 50, 'saw', 2.5, noise=0.2)), 0.85)
save('fire', mix(noise(0.9, 0.9, 0.35, 0.05), tone(0.8, 180, 120, 'saw', 1.0, noise=0.6)), 0.55)
save('tab', tone(0.06, 520, 760, 'tri', 2), 0.35)
save('open', seq([392, 523, 659], 0.07, 'tri', 1.0, 1.2), 0.4)
save('epic', seq([523, 659, 784, 1046, 1318, 1568], 0.07, 'square', 1.0, 1.0), 0.5)
save('legend', seq([392, 523, 659, 784, 1046, 1318, 1568, 2093], 0.075, 'square', 1.0, 0.9), 0.55)

# musica: bucle de 8 compases, aventura alegre
bpm = 132; st = 60 / bpm / 2
N = {'C3':131,'D3':147,'E3':165,'F3':175,'G3':196,'A3':220,'B3':247,'C4':262,'D4':294,'E4':330,'F4':349,'G4':392,'A4':440,'B4':494,'C5':523,'D5':587,'E5':659,'G5':784}
mel = ('E4 G4 A4 G4 E4 0 D4 E4 C4 D4 E4 G4 A4 0 G4 0 '
       'A4 C5 D5 C5 A4 0 G4 A4 E4 G4 A4 C5 D5 0 E5 0 '
       'E5 D5 C5 A4 G4 0 A4 C5 D5 C5 A4 G4 E4 0 D4 0 '
       'C4 D4 E4 G4 A4 G4 E4 D4 C4 0 E4 0 C4 0 0 0').split()
bass = ('A3 0 A3 0 F3 0 F3 0 C3 0 C3 0 G3 0 G3 0 ' * 4).split()
m = seq([N.get(x, 0) for x in mel], st, 'square', 0.35, 1.2)
b = seq([N.get(x, 0) / 2 for x in bass], st, 'tri', 0.7, 0.6)
drum = []
for i in range(len(mel)):
    if i % 4 == 0: seg = mix(tone(st, 120, 45, 'sine', 3), [0.0])
    elif i % 4 == 2: seg = noise(st, 4, 0.8)
    else: seg = [x * 0.3 for x in noise(st * 0.4, 5, 0.95)] + [0.0] * int(SR * st * 0.6)
    seg = (seg + [0.0] * int(SR * st))[:int(SR * st)]
    drum += [x * 0.5 for x in seg]
save('music', mix(m, b, drum), 0.6)
