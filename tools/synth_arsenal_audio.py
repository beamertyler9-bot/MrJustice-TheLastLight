"""Synthesizes the arsenal's one-shot sounds into assets/audio/arsenal/*.wav.

Everything is built from noise, sines, saws and simple filters so the sounds are original
and small. Run from the project root:  python3 tools/synth_arsenal_audio.py
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "arsenal")
rng = np.random.default_rng(1207)


def t(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(seconds):
    return rng.uniform(-1, 1, int(SR * seconds))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a scalar or a per-sample array."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return lowpass(highpass(x, lo), hi)


def env(n, attack, release, curve=2.0):
    e = np.ones(n)
    a = int(SR * attack)
    r = int(SR * release)
    if a > 0:
        e[:a] = np.linspace(0, 1, a) ** 1.5
    if r > 0:
        e[-r:] *= np.linspace(1, 0, r) ** curve
    return e


def decay(seconds, rate):
    return np.exp(-t(seconds) * rate)


def sweep(f0, f1, seconds, shape=1.0):
    k = np.linspace(0, 1, int(SR * seconds)) ** shape
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def saw(freq, seconds):
    ph = np.cumsum(np.broadcast_to(np.asarray(freq, dtype=float), (int(SR * seconds),))) / SR
    return 2 * (ph % 1.0) - 1


def crackle(seconds, density, decay_rate=60.0):
    x = np.zeros(int(SR * seconds))
    hits = rng.random(len(x)) < density / SR
    for i in np.nonzero(hits)[0]:
        length = min(len(x) - i, int(SR * 0.02))
        x[i:i + length] += rng.uniform(-1, 1, length) * np.exp(-np.arange(length) / SR * decay_rate * 10)
    return x


def echo(x, delay, feedback, taps=4):
    y = np.copy(x)
    d = int(SR * delay)
    for k in range(1, taps + 1):
        if d * k >= len(y):
            break
        y[d * k:] += x[:len(x) - d * k] * (feedback ** k)
    return y


def pad(x, seconds):
    n = int(SR * seconds)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n] if n > len(x) else x


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def boom(seconds, f0=70.0, f1=28.0, rate=3.0):
    return sweep(f0, f1, seconds, 0.5) * decay(seconds, rate)


def choir(freqs, seconds, vowel=(700, 1150)):
    out = np.zeros(int(SR * seconds))
    for f in freqs:
        for detune in (-0.006, 0.0, 0.007):
            vib = 1 + 0.004 * np.sin(2 * np.pi * (5.0 + detune * 100) * t(seconds))
            out += saw(f * (1 + detune) * vib, seconds)
    formant = bandpass(out, vowel[0] * 0.6, vowel[0] * 1.4) + 0.6 * bandpass(out, vowel[1] * 0.7, vowel[1] * 1.3)
    return formant / max(1e-6, np.max(np.abs(formant)))


def bell(freq, seconds, rate=2.0):
    partials = [1.0, 2.76, 5.40, 8.93]
    out = np.zeros(int(SR * seconds))
    for i, p in enumerate(partials):
        out += np.sin(2 * np.pi * freq * p * t(seconds)) * decay(seconds, rate * (1 + i * 0.8)) / (1 + i)
    return out


def write(name, x, gain=0.9):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x))
    if peak > 0:
        x = x / peak * gain
    fade = min(len(x), int(SR * 0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(x) / SR, 2), "s")


def whoosh(seconds, f_from, f_to):
    n = noise(seconds)
    cut = np.linspace(f_from, f_to, len(n))
    return lowpass(highpass(n, 200), cut) * env(len(n), seconds * 0.3, seconds * 0.6)


# --- weapon specials -------------------------------------------------------------------
def arc_slash():
    s = 0.9
    shimmer = sum(np.sin(2 * np.pi * f * t(s) * (1 + 0.01 * np.sin(2 * np.pi * 7 * t(s)))) for f in (1175, 1568, 2349)) * decay(s, 4.0)
    return mix(whoosh(0.5, 6000, 900) * 1.4, shimmer * 0.35)


def flame_x():
    a = whoosh(0.35, 3500, 600)
    b = pad(np.zeros(int(SR * 0.12)), 0.12)
    b = np.concatenate([b, whoosh(0.35, 3500, 600)])
    roar = lowpass(noise(0.9), 500) * env(int(SR * 0.9), 0.05, 0.6)
    return mix(a, b, roar * 1.5, crackle(0.9, 60) * 0.4)


def phoenix_cry():
    s = 1.5
    tt = t(s)
    pitch = np.interp(tt, [0, 0.25, 0.7, 1.5], [900, 1700, 1300, 650])
    vib = 1 + 0.03 * np.sin(2 * np.pi * 28 * tt)
    phase = 2 * np.pi * np.cumsum(pitch * vib) / SR
    voice = np.sin(phase + 2.2 * np.sin(phase * 2.01)) + 0.4 * np.sin(phase * 3)
    voice *= env(len(tt), 0.05, 0.7)
    return echo(mix(voice, lowpass(noise(s), 2500) * 0.15 * env(len(tt), 0.1, 0.8)), 0.13, 0.35)


def phoenix_impact():
    s = 2.2
    return mix(boom(s, 80, 30, 2.2) * 1.6, lowpass(noise(s), np.linspace(4000, 300, int(SR * s))) * decay(s, 2.5), crackle(s, 90) * 0.5 * decay(s, 1.0))


def judgement_choir():
    s = 2.6
    c = choir([220, 277.2, 329.6, 440], s, (800, 1200)) * env(int(SR * s), 1.4, 0.8)
    return mix(c, bell(880, s, 1.5) * 0.25)


def judgement_strike():
    s = 3.5
    return mix(boom(s, 90, 26, 1.6) * 1.6, lowpass(noise(s), np.linspace(6000, 200, int(SR * s))) * decay(s, 2.0) * 0.8,
               bell(660, s, 0.8) * 0.4, choir([330, 415.3, 494, 660], s, (900, 1300)) * decay(s, 1.0) * 0.5)


# --- fire staff ------------------------------------------------------------------------
def flamethrower():
    s = 2.7
    tt = t(s)
    flutter = 0.7 + 0.3 * np.sin(2 * np.pi * 13 * tt) * np.sin(2 * np.pi * 3.1 * tt)
    roar = lowpass(highpass(noise(s), 80), 1400) * flutter * env(len(tt), 0.12, 0.5)
    return mix(roar * 1.4, crackle(s, 140) * 0.35)


def plasma_beam():
    s = 1.3
    tt = t(s)
    whine = sweep(2800, 5600, s, 0.5) * 0.3
    buzz = lowpass(saw(90 + 6 * np.sin(2 * np.pi * 47 * tt), s), 2500)
    zap = highpass(noise(s), 3000) * decay(s, 6.0)
    return mix(whine, buzz * 0.7, zap * 0.6) * env(len(tt), 0.01, 0.4)


def meteor_call():
    s = 1.4
    return lowpass(noise(s), 180) * env(int(SR * s), 0.8, 0.5) * 2 + sweep(50, 35, s) * env(int(SR * s), 0.8, 0.5)


def meteor_impact():
    s = 0.9
    return mix(boom(s, 110, 40, 5.0), lowpass(noise(s), np.linspace(5000, 400, int(SR * s))) * decay(s, 7.0))


# --- sunsteel orb ----------------------------------------------------------------------
def black_hole():
    s = 5.6
    tt = t(s)
    sub = np.sin(2 * np.pi * np.cumsum(np.linspace(55, 32, len(tt))) / SR) * (1 + 0.3 * np.sin(2 * np.pi * 0.7 * tt))
    warble = lowpass(noise(s), 300 + 200 * np.sin(2 * np.pi * 0.5 * tt) ** 2)
    suck = whoosh(s, 400, 3000)[::-1] * 0.5
    return mix(sub * 1.2, warble * 1.5, suck) * env(len(tt), 0.6, 1.2)


def void_burst():
    s = 1.6
    rev = (lowpass(noise(0.6), 3000) * np.linspace(0, 1, int(SR * 0.6)) ** 3)
    pop = boom(1.0, 120, 30, 4.0)
    return np.concatenate([rev, pop * 1.4])


def erase():
    s = 1.8
    tt = t(s)
    whisper = bandpass(noise(s), 1200, 5000) * np.linspace(0.1, 1.0, len(tt)) ** 2
    glide = np.sin(2 * np.pi * np.cumsum(np.linspace(300, 60, len(tt))) / SR) * 0.6
    ring = np.sin(2 * np.pi * 523 * tt) * np.sin(2 * np.pi * 37 * tt) * 0.3
    return mix(whisper, glide, ring) * env(len(tt), 0.2, 0.5)


def sun_bomb_charge():
    s = 2.3
    tt = t(s)
    rise = sum(np.sin(2 * np.pi * np.cumsum(np.linspace(180, 900, len(tt)) * k) / SR) / k for k in (1, 2, 3, 4))
    shimmer = highpass(noise(s), 5000) * np.linspace(0, 0.5, len(tt))
    return mix(rise * np.linspace(0.2, 1.0, len(tt)), shimmer, choir([440, 554, 659], s) * np.linspace(0, 0.6, len(tt)))


def sun_bomb_throw():
    return whoosh(1.0, 300, 2500) * 1.5


def sun_bomb_impact():
    s = 4.0
    return mix(boom(s, 70, 22, 1.2) * 2.0, lowpass(noise(s), np.linspace(7000, 150, int(SR * s))) * decay(s, 1.4),
               bell(440, s, 0.6) * 0.3, choir([220, 330, 440], s) * decay(s, 0.8) * 0.4)


# --- seraph rift -----------------------------------------------------------------------
def storm_gather():
    s = 3.2
    tt = t(s)
    wind = bandpass(noise(s), 200, 900 + 500 * np.sin(2 * np.pi * 0.4 * tt) ** 2)
    rumble = lowpass(noise(s), 90) * 3
    return mix(wind, rumble) * env(len(tt), 1.5, 1.0)


def thunder():
    s = 3.0
    crack = highpass(noise(0.12), 1500) * decay(0.12, 25)
    roll = lowpass(noise(s), np.linspace(1200, 120, int(SR * s))) * (decay(s, 1.2) * (1 + 0.5 * np.sin(2 * np.pi * 3 * t(s))))
    return mix(crack * 0.8, roll * 2.0)


def rift_crack():
    s = 3.8
    tt = t(s)
    glass = crackle(s, 40, 120) * np.linspace(0.3, 1.0, len(tt))
    tinkle = sum(np.sin(2 * np.pi * f * tt) * (rng.random(len(tt)) < 0.0004).cumsum() % 2 for f in (2093, 2637)) * 0.05
    groan = lowpass(saw(np.linspace(38, 30, len(tt)), s), 220) * env(len(tt), 1.0, 1.0)
    return mix(glass * 0.9, tinkle, groan * 1.2)


def rift_open():
    s = 2.6
    tear = lowpass(noise(s), np.linspace(800, 6000, int(SR * s))) * env(int(SR * s), 0.4, 1.2)
    return mix(tear * 1.2, choir([196, 247, 294, 392, 494], s, (750, 1150)) * env(int(SR * s), 0.6, 1.2), boom(s, 60, 30, 1.5))


def holy_beam():
    s = 3.4
    return mix(choir([261.6, 329.6, 392, 523.3, 659.3], s, (850, 1250)) * env(int(SR * s), 0.8, 1.2) * 1.2,
               sum(bell(f, s, 0.9) for f in (1046.5, 1318.5, 1568)) * 0.25)


def seraph_call():
    """Unearthly and strange: a choir that slides apart into beating dissonance, ringing
    metal, a brass blast of many voices, a reversed swell and high bird-like glissandi."""
    s = 4.2
    tt = t(s)
    n = len(tt)
    spread = np.interp(tt, [0, 1.5, 3.0, 4.2], [0.0, 0.0, 0.035, 0.06])
    voices = np.zeros(n)
    for f in (110, 164.8, 220, 277.2, 330, 415.3):
        for side in (-1, 1):
            voices += saw(f * (1 + side * spread), s)
    choirish = bandpass(voices, 500, 1400) + 0.5 * bandpass(voices, 2200, 3200)
    choirish /= np.max(np.abs(choirish))
    metal = (np.sin(2 * np.pi * 731 * tt) * np.sin(2 * np.pi * 1093 * tt) + np.sin(2 * np.pi * 1499 * tt) * np.sin(2 * np.pi * 89 * tt)) * decay(s, 0.7)
    brass = lowpass(sum(saw(f, s) for f in (55, 82.4, 110, 146.8)), np.interp(tt, [0, 0.3, 2.5, 4.2], [300, 2400, 1200, 400]))
    brass /= np.max(np.abs(brass))
    swell = lowpass(noise(1.4), 4000) * np.linspace(0, 1, int(SR * 1.4)) ** 4
    chirps = np.zeros(n)
    for start in (1.2, 1.7, 2.3, 2.9, 3.3):
        length = int(SR * 0.35)
        i = int(SR * start)
        f = np.linspace(rng.uniform(2500, 3500), rng.uniform(4500, 6500), length)
        chirps[i:i + length] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(length)
    growl = lowpass(saw(41 + 3 * np.sin(2 * np.pi * 9 * tt), s), 300)
    body = mix(choirish * env(n, 0.5, 1.2) * 1.0, metal * 0.35, brass * env(n, 0.15, 1.5) * 0.9, pad(swell, 0) * 0.6,
               chirps * 0.25, growl * env(n, 1.0, 1.0) * 0.5)
    return echo(body, 0.21, 0.4, 5)


def judgement_rain():
    s = 3.2
    return mix(thunder() * 0.8, choir([293.7, 370, 440, 587.3], s, (800, 1200)) * env(int(SR * s), 0.3, 1.5) * 0.7)


def smite():
    s = 0.7
    zap = highpass(noise(s), 2500) * decay(s, 14)
    return mix(zap, boom(s, 130, 50, 6.0) * 0.9, bell(1318.5, s, 4.0) * 0.2)


# --- solar railgun ----------------------------------------------------------------------
def rail_spinup():
    """A turbine whine climbing in pitch, with metal ticking faster and faster."""
    s = 1.1
    tt = t(s)
    f = np.interp(tt, [0, 1.1], [220, 1900]) ** 1.0
    phase = 2 * np.pi * np.cumsum(f) / SR
    whine = np.sin(phase) + 0.4 * np.sin(phase * 2.01) + 0.2 * np.sin(phase * 3.02)
    ticks = np.zeros(len(tt))
    rate = np.interp(tt, [0, 1.1], [8, 60])
    pos = np.cumsum(rate) / SR
    edges = np.nonzero(np.diff(np.floor(pos)) > 0)[0]
    for e in edges:
        n = min(len(ticks) - e, int(SR * 0.008))
        ticks[e:e + n] += rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / SR * 600)
    return mix(whine * np.linspace(0.2, 1.0, len(tt)) * 0.6, highpass(ticks, 2000) * 0.8, lowpass(noise(s), 600) * 0.3) * env(len(tt), 0.05, 0.05)


def rail_unlock():
    """Four heavy clamps releasing at once: a metal clank and a pressurised hiss."""
    s = 0.9
    clank = sum(bell(f, s, 9.0) for f in (310, 465, 1240)) + boom(s, 140, 60, 12.0)
    hiss = bandpass(noise(s), 2500, 9000) * decay(s, 5.0)
    return mix(clank * 1.2, hiss * 0.8)


def rail_charge():
    """A rising electric hum with crackling arcs and a choir swelling underneath."""
    s = 1.7
    tt = t(s)
    f = np.interp(tt, [0, 1.7], [90, 260])
    hum = lowpass(saw(f, s), 1400) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 4) / SR)
    zaps = highpass(crackle(s, 80, 90), 1500) * np.linspace(0.3, 1.2, len(tt))
    whine = np.sin(2 * np.pi * np.cumsum(np.interp(tt, [0, 1.7], [1800, 5200])) / SR) * np.linspace(0.0, 0.25, len(tt))
    c = choir([220, 277.2, 329.6, 440], s) * np.linspace(0.0, 0.6, len(tt))
    return mix(hum * 0.7, zaps, whine, c) * env(len(tt), 0.1, 0.02)


def rail_fire():
    """The release: a hard crack, a massive boom and a long screaming beam tail."""
    s = 2.6
    tt = t(s)
    crack = highpass(noise(0.08), 1200) * decay(0.08, 30)
    tail = bandpass(noise(s), 800, 6000) * np.exp(-tt * 1.4)
    scream = np.sin(2 * np.pi * np.cumsum(np.interp(tt, [0, 2.6], [1400, 700])) / SR) * np.exp(-tt * 1.2) * 0.35
    return mix(pad(crack, 0) * 1.4, boom(s, 95, 24, 1.3) * 2.2, tail * 0.9, scream, choir([293.7, 370, 440, 587.3], s) * np.exp(-tt * 1.5) * 0.5)


SOUNDS = {
    "arc_slash": arc_slash, "flame_x": flame_x, "phoenix_cry": phoenix_cry, "phoenix_impact": phoenix_impact,
    "judgement_choir": judgement_choir, "judgement_strike": judgement_strike,
    "flamethrower": flamethrower, "plasma_beam": plasma_beam, "meteor_call": meteor_call, "meteor_impact": meteor_impact,
    "black_hole": black_hole, "void_burst": void_burst, "erase": erase,
    "sun_bomb_charge": sun_bomb_charge, "sun_bomb_throw": sun_bomb_throw, "sun_bomb_impact": sun_bomb_impact,
    "storm_gather": storm_gather, "thunder": thunder, "rift_crack": rift_crack, "rift_open": rift_open,
    "holy_beam": holy_beam, "seraph_call": seraph_call, "judgement_rain": judgement_rain, "smite": smite,
    "rail_spinup": rail_spinup, "rail_unlock": rail_unlock, "rail_charge": rail_charge, "rail_fire": rail_fire,
}

if __name__ == "__main__":
    import sys
    only = set(sys.argv[1:])
    for key, make in SOUNDS.items():
        sound = make()
        if not only or key in only:
            write(key, sound)
