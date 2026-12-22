#!/usr/bin/env python3
"""
Sintetiza os sons do interrogatório do Projeto ET (tudo gerado por código, sem gravações de terceiros).
Saída: game/resources/[spc-core]/spc_zancudo/html/sounds/*.ogg
Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §7 (tela preta, só áudio)
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', '..', 'game', 'resources', '[spc-core]', 'spc_zancudo', 'html', 'sounds'))
rng = np.random.default_rng(42)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, attack=0.002, decay=0.1):
    x = np.arange(n) / SR
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x / max(decay, 1e-4))


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return lowpass(highpass(x, lo), hi)


def reverb(x, room=0.35, tail=1.2):
    """Reverberação simples (filtros pente) para soar como sala de concreto."""
    out = np.concatenate([x, np.zeros(int(SR * tail))])
    wet = np.zeros_like(out)
    for d, g in ((0.0297, 0.77), (0.0371, 0.74), (0.0411, 0.72), (0.0437, 0.70), (0.0533, 0.62)):
        k = int(SR * d)
        buf = out.copy()
        for i in range(k, len(buf)):
            buf[i] += g * buf[i - k]
        wet += buf
    wet = lowpass(wet / 5, 5000)
    return out * (1 - room) + wet * room


def mix(*parts):
    n = max(len(p) for p in parts)
    y = np.zeros(n)
    for p in parts:
        y[:len(p)] += p
    return y


def place(total_sec, events):
    y = np.zeros(int(SR * total_sec))
    for at, sig in events:
        i = int(SR * at)
        j = min(len(y), i + len(sig))
        y[i:j] += sig[:j - i]
    return y


# ----------------------------------------------------------------------------- sons
def bone_crack(heavy=False):
    """Estalo seco + estilhaço crocante + baque grave (osso quebrando)."""
    dur = 0.9 if heavy else 0.6
    clicks = np.zeros(int(SR * dur))
    for k in range(9 if heavy else 6):
        at = int(SR * (0.004 * k + rng.uniform(0, 0.012)))
        n = int(SR * 0.006)
        burst = highpass(noise(0.006), 1800) * env(n, 0.0002, 0.0015) * rng.uniform(0.6, 1.0)
        clicks[at:at + n] += burst
    crunch = bandpass(noise(dur), 600, 4500) * env(int(SR * dur), 0.001, 0.05 if heavy else 0.035) * 0.8
    if heavy:  # arrasto/rangido de osso
        grind = bandpass(noise(dur), 300, 1500) * (0.25 + 0.25 * np.sin(2 * np.pi * 37 * t(dur))) * env(int(SR * dur), 0.05, 0.25)
        crunch = crunch + grind * 0.6
    thump = np.sin(2 * np.pi * (70 - 30 * t(dur)) * t(dur)) * env(int(SR * dur), 0.001, 0.08) * 0.9
    return reverb(mix(clicks * 1.4, crunch, thump), 0.22, 0.8)


def punch():
    d = 0.5
    body = np.sin(2 * np.pi * (85 - 40 * t(d)) * t(d)) * env(int(SR * d), 0.001, 0.07)
    slap = bandpass(noise(d), 900, 6000) * env(int(SR * d), 0.0005, 0.012) * 0.7
    return reverb(mix(body, slap), 0.2, 0.6)


def drip():
    d = 0.35
    f = 900 + 1400 * np.clip(t(d) / 0.04, 0, 1)
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(int(SR * d), 0.0005, 0.03)
    splash = bandpass(noise(d), 2000, 7000) * env(int(SR * d), 0.0003, 0.008) * 0.25
    return reverb(mix(tone * 0.7, splash), 0.45, 1.4)


def chain():
    d = 1.6
    y = np.zeros(int(SR * d))
    for _ in range(14):
        at = rng.uniform(0, 1.0)
        n = int(SR * 0.4)
        part = sum(np.sin(2 * np.pi * f * t(0.4)) for f in rng.uniform(1800, 5200, 4)) * env(n, 0.0003, 0.05)
        i = int(SR * at)
        y[i:i + n] += part[:len(y) - i] * rng.uniform(0.1, 0.25)
    return reverb(y, 0.3, 0.8)


def door_slam():
    d = 2.0
    hit = np.sin(2 * np.pi * (60 - 20 * t(d)) * t(d)) * env(int(SR * d), 0.001, 0.12)
    ring = sum(np.sin(2 * np.pi * f * t(d)) * env(int(SR * d), 0.001, dec) for f, dec in ((193, 0.6), (311, 0.45), (467, 0.35), (733, 0.25), (911, 0.2))) * 0.18
    latch = bandpass(noise(d), 1500, 6000) * env(int(SR * d), 0.0005, 0.02) * 0.5
    return reverb(mix(hit, ring, latch), 0.4, 1.6)


def heartbeat():
    d = 1.0
    beat = lambda: np.sin(2 * np.pi * 48 * t(0.18)) * env(int(SR * 0.18), 0.005, 0.05)
    return lowpass(place(d, [(0.0, beat()), (0.22, beat() * 0.7)]), 180) * 1.4


def breathing(fast=True, muffled=False):
    d = 4.0
    y = np.zeros(int(SR * d))
    cycle = 0.55 if fast else 1.4
    k = 0.0
    while k < d - cycle:
        inh = bandpass(noise(cycle * 0.45), 300, 2500) * np.sin(np.pi * t(cycle * 0.45) / (cycle * 0.45)) ** 2
        exh = bandpass(noise(cycle * 0.5), 200, 1800) * np.sin(np.pi * t(cycle * 0.5) / (cycle * 0.5)) ** 2 * 1.2
        i = int(SR * k)
        y[i:i + len(inh)] += inh * 0.35
        j = int(SR * (k + cycle * 0.45))
        y[j:j + len(exh)] += exh[:len(y) - j] * 0.4
        k += cycle * rng.uniform(0.9, 1.15)
    if muffled:
        y = lowpass(y, 700) * 1.6
    return y


def hum():
    """Zumbido elétrico da sala (loop de 4 s)."""
    d = 4.0
    base = sum(np.sin(2 * np.pi * 60 * h * t(d)) / h for h in (1, 2, 3, 5, 7)) * 0.08
    buzz = bandpass(noise(d), 100, 900) * 0.03
    return base + buzz


def truck():
    """Motor de caminhão abafado (loop de 4 s)."""
    d = 4.0
    rpm = 32 + 3 * np.sin(2 * np.pi * 0.4 * t(d))
    phase = 2 * np.pi * np.cumsum(rpm) / SR
    engine = (np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.3 * np.sin(3 * phase)) * 0.25
    rumble = lowpass(noise(d), 160) * 0.6
    return lowpass(engine + rumble, 400)


def beam_up():
    """Raio da nave sugando: zumbido que sobe."""
    d = 4.0
    f = 120 * (1 + 6 * (t(d) / d) ** 2)
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.3 + np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR) * 0.15
    shimmer = bandpass(noise(d), 3000, 9000) * 0.05 * (t(d) / d)
    return (tone + shimmer) * np.clip(t(d) / 0.3, 0, 1)


SOUNDS = {
    'crack': lambda: bone_crack(False),
    'crack_heavy': lambda: bone_crack(True),
    'punch': punch,
    'drip': drip,
    'chain': chain,
    'door': door_slam,
    'heart': heartbeat,
    'breath_fast': lambda: breathing(True),
    'breath_bag': lambda: breathing(False, True),
    'hum': hum,
    'truck': truck,
    'beam_up': beam_up,
}


def write(name, y):
    y = y / max(1e-9, np.abs(y).max()) * 0.92
    pcm = (y * 32767).astype(np.int16)
    wav = os.path.join(OUT, name + '.wav')
    with wave.open(wav, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    ogg = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-c:a', 'libvorbis', '-q:a', '4', ogg], check=True)
    os.remove(wav)
    return os.path.getsize(ogg)


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for name, fn in SOUNDS.items():
        size = write(name, fn())
        total += size
        print('%-12s %6.1f KB' % (name, size / 1024))
    print('total %.1f KB em %s' % (total / 1024, OUT))


if __name__ == '__main__':
    main()
