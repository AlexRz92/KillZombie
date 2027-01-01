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


# disparos: chasquido seco, golpe grave y una cola corta de aire
save('gun', mix(noise(0.05, 2.2, 0.9, 0.0005), [x * 1.1 for x in tone(0.11, 340, 60, 'square', 2.6)], [x * 1.6 for x in noise(0.17, 3.2, 0.22, 0.001)]), 0.6)
save('shotgun', mix(noise(0.07, 1.8, 0.95, 0.0005), [x * 1.3 for x in tone(0.24, 190, 38, 'square', 2.4)], [x * 2.4 for x in noise(0.42, 2.6, 0.14, 0.001)]), 0.8)
