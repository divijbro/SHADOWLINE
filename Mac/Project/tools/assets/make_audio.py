"""Synthesises every SHADOWLINE sound and music layer (numpy only). Usage: python3 make_audio.py [output_dir]"""
import os, sys, wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio")
SR = 44100


def t(d): return np.arange(int(d * SR)) / SR
def env(x, a, d): return np.clip(x / max(a, 1e-5), 0, 1) * np.exp(-np.maximum(x - a, 0) / d)


def noise(n, seed, lo=20, hi=18000, beta=0.0):
    """Band-limited noise. Built in the frequency domain, so it loops without a click."""
    r = np.random.default_rng(seed)
    f = np.fft.rfftfreq(n, 1 / SR)
    s = r.standard_normal(len(f)) + 1j * r.standard_normal(len(f))
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4) * np.maximum(f, 20) ** (-beta / 2)
    x = np.fft.irfft(s * g, n)
    return x / np.abs(x).max()


def slow(n, seed, cycles):
    r = np.random.default_rng(seed)
    p = np.arange(n) / n * 2 * np.pi
    x = sum(np.sin(p * k + r.random() * 6.28) / k ** 0.5 for k in range(1, cycles + 1))
    return (x - x.min()) / (x.max() - x.min())


def reverb(x, seed, length=1.6, wet=0.35, loop=False):
    m = int(length * SR)
    ir = np.random.default_rng(seed).standard_normal(m) * np.exp(-np.arange(m) / SR / (length / 5))
    ir = np.convolve(ir, np.ones(6) / 6, "same")
    ir /= np.sqrt((ir ** 2).sum())
    n = len(x) if loop else len(x) + m
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    d = np.zeros(n); d[:len(x)] = x
    return d * (1 - wet) + y * wet


def save(name, x, peak=0.85, fade=0.0):
    x = np.asarray(x, float)
    if fade:
        k = int(fade * SR)
        x[-k:] *= np.linspace(1, 0, k)[(slice(None),) + (None,) * (x.ndim - 1)]
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else x.shape[1]); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, flush=True)


def footsteps():
    for i in range(4):
        x = t(0.32)
        r = np.random.default_rng(300 + i)
        heel, toe = env(x, .002, .022), env(np.maximum(x - .07 - r.random() * .02, 0), .004, .03) * (x > .07)
        n = len(x)
        save(f"step_concrete_{i}", noise(n, 310 + i, 90, 2200) * (heel + toe * .6) + np.sin(x * 2 * np.pi * (74 + i * 5)) * env(x, .002, .035) * .8, .6, .05)
        ring = sum(np.sin(x * 2 * np.pi * f * (1 + i * .02)) * np.exp(-x * d) for f, d in ((312, 16), (747, 22), (1290, 30), (2210, 42)))
        save(f"step_metal_{i}", noise(n, 320 + i, 200, 5000) * (heel + toe * .5) + ring * .22 * env(x, .001, .12), .6, .05)
        crunch = np.random.default_rng(330 + i).random(n) ** 14
        save(f"step_snow_{i}", noise(n, 340 + i, 500, 5200) * crunch * (env(x, .03, .07) + env(np.maximum(x - .1, 0), .02, .06) * (x > .1)) * 5 + noise(n, 350 + i, 120, 900) * env(x, .02, .06) * .4, .5, .05)
        # Boards over a hollow: a low knock with two short overtones, and the rub of the sole.
        knock = sum(np.sin(x * 2 * np.pi * f * (1 + i * .035)) * np.exp(-x * d) * g for f, d, g in ((128, 26, 1.0), (241, 38, .55), (415, 60, .28)))
        save(f"step_wood_{i}", knock * env(x, .002, .06) + noise(n, 370 + i, 150, 1900) * (heel * .7 + toe * .45), .6, .05)
        # Grass: soft and dull, with blades brushing past.
        blades = np.random.default_rng(380 + i).random(n) ** 5
        save(f"step_grass_{i}", noise(n, 385 + i, 700, 3200) * blades * env(x, .05, .07) * 1.1 + noise(n, 390 + i, 60, 500) * env(x, .012, .045) * .9, .42, .05)
        save(f"step_water_{i}", noise(n, 360 + i, 300, 3200) * env(x, .02, .08) + np.sin(2 * np.pi * (500 * x + 900 * x * x * (1 + i * .2))) * env(x, .03, .04) * .25, .55, .05)


def effects():
    x = t(0.9)
    f = 90 + 900 * np.exp(-x * 16)
    save("pulse_fire", reverb(np.tanh(2.5 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env(x, .002, .13)) + noise(len(x), 1, 900, 9000) * env(x, .001, .04) * .7, 2, 1.0, .28), .9, .1)
    # Guns: a crack of noise, a low thump and a tail in the room. Each gun mixes them differently.
    def gun(name, seed, crack, thump, freq, body, tail, length, peak=.92):
        x = t(length)
        n = noise(len(x), seed, 500, 13000) * env(x, .0004, crack)
        n = n + noise(len(x), seed + 1, 120, 2600) * env(x, .001, body) * .9
        f = freq * (1 + 2.6 * np.exp(-x * 60))
        n = n + np.sin(2 * np.pi * np.cumsum(f) / SR) * env(x, .001, thump) * 1.1
        save(name, np.tanh(2.2 * reverb(np.tanh(1.8 * n), seed + 2, tail, .24)), peak, .12)
    gun("gun_pistol", 300, .016, .045, 120, .035, .6, .55)
    gun("gun_smg", 310, .012, .030, 145, .026, .4, .38, .8)
    gun("gun_rifle", 320, .018, .055, 96, .042, .7, .6)
    gun("gun_lmg", 330, .020, .070, 78, .050, .7, .6)
    gun("gun_dmr", 340, .026, .085, 72, .060, 1.1, .95)
    gun("gun_shotgun", 350, .034, .110, 58, .085, 1.0, .95, .95)
    gun("gun_sniper", 360, .040, .130, 52, .095, 1.7, 1.5, .97)
    x = t(.9)
    save("gun_rocket", reverb(noise(len(x), 370, 90, 4200) * env(x, .02, .22) + np.sin(2 * np.pi * 62 * x) * env(x, .002, .09), 371, .8, .25), .85, .15)
    x = t(1.9)
    save("gun_blast", np.tanh(2.4 * reverb(noise(len(x), 372, 28, 1500, .8) * env(x, .002, .34) * 1.4 + noise(len(x), 373, 700, 9000) * env(x, .001, .05) * .7 + np.sin(2 * np.pi * np.cumsum(70 * np.exp(-x * 3) + 26) / SR) * env(x, .002, .3), 374, 1.5, .3)), .97, .4)
    x = t(.14)
    save("gun_beam", (np.sign(np.sin(2 * np.pi * 220 * x)) * .3 + np.sin(2 * np.pi * 1760 * x) * .25 + noise(len(x), 375, 1500, 11000) * .5) * env(x, .004, .05), .5, .04)
    x = t(.09)
    save("gun_hit", (np.sin(2 * np.pi * 1900 * x) + .5 * np.sin(2 * np.pi * 2850 * x)) * env(x, .0008, .016), .5, .02)
    x = t(.4)
    save("gun_head", (np.sin(2 * np.pi * 2350 * x) + .7 * np.sin(2 * np.pi * 3740 * x) + .4 * np.sin(2 * np.pi * 6120 * x)) * env(x, .0006, .11), .55, .12)
    save("gun_kill", np.sin(2 * np.pi * 880 * x) * env(x, .001, .05) + np.sin(2 * np.pi * 1320 * x) * env(np.maximum(x - .07, 0), .001, .09) * (x > .07), .6, .08)
    x = t(1.0)
    clicks = sum(noise(len(x), 380 + i, 900, 8000) * env(np.maximum(x - at, 0), .0008, d) * (x >= at) * g for i, (at, d, g) in enumerate([(.03, .010, .7), (.14, .018, .5), (.56, .014, 1.0), (.60, .03, .4), (.82, .012, .8), (.87, .02, .9)]))
    save("gun_reload", reverb(clicks, 386, .3, .12), .6, .05)
    x = t(.22)
    save("gun_swap", noise(len(x), 387, 400, 5000) * env(x, .02, .03) + noise(len(x), 388, 1500, 9000) * env(np.maximum(x - .09, 0), .0008, .012) * (x > .09), .45, .04)
    x = t(0.35)
    save("pulse_empty", np.sin(2 * np.pi * 190 * x) * env(x, .001, .025) + noise(len(x), 3, 1500, 7000) * env(x, .0005, .008), .4, .05)
    x = t(1.4)
    crack = (np.random.default_rng(4).random(len(x)) > .9965) * 1.0
    crack = np.convolve(crack, np.exp(-np.arange(500) / 60), "same")
    save("stun", reverb(noise(len(x), 5, 700, 11000) * crack * np.exp(-x * 2.6) * 1.5 + np.sign(np.sin(2 * np.pi * 100 * x)) * np.exp(-x * 5) * .16, 6, .8, .2), .75, .2)
    x = t(1.8)
    f = 420 * np.exp(-x * 1.7) + 34
    save("shutdown", reverb(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 1.3) * .8 + noise(len(x), 7, 60, 600) * env(x, .01, .4) * .5, 8, 1.2, .3), .8, .3)
    x = t(1.5)
    motor = np.sin(2 * np.pi * np.cumsum(70 + 26 * np.clip(x * 5, 0, 1) - 24 * np.clip((x - 1.0) * 5, 0, 1)) / SR)
    save("door", reverb((np.tanh(motor * 2) * .35 + noise(len(x), 9, 120, 1800) * .35) * np.clip(x * 12, 0, 1) * np.clip((1.15 - x) * 12, 0, 1) + np.sin(2 * np.pi * 52 * x) * env(np.maximum(x - 1.1, 0), .002, .09) * (x > 1.1) * 1.4, 10, 1.4, .3), .75, .2)
    x = t(0.8)
    save("breaker", reverb(noise(len(x), 11, 100, 4200) * env(x, .001, .03) + np.sin(2 * np.pi * 64 * x) * env(x, .001, .1) + noise(len(x), 12, 200, 6000) * env(np.maximum(x - .09, 0), .001, .02) * (x > .09), 13, 1.6, .33), .85, .1)
    x = t(2.4)
    save("power_up", reverb(np.sin(2 * np.pi * np.cumsum(38 + 82 * np.clip(x / 1.7, 0, 1) ** 2) / SR) * np.clip(x * 2, 0, 1) * np.clip((2.4 - x) * 2, 0, 1) + .25 * np.sin(2 * np.pi * np.cumsum(110 + 430 * np.clip(x / 1.7, 0, 1) ** 2) / SR) * np.clip(x, 0, 1) * np.clip((2.4 - x) * 2, 0, 1), 14, 1.6, .3), .8, .3)
    x = t(0.7)
    save("pickup", reverb(sum(np.sin(2 * np.pi * f * x) * env(np.maximum(x - d, 0), .004, .09) * (x > d) for f, d in ((587, 0), (880, .08))), 15, 1.0, .3), .45, .1)
    x = t(1.6)
    save("checkpoint", reverb(sum(np.sin(2 * np.pi * f * x) * env(np.maximum(x - d, 0), .02, .32) * (x > d) for f, d in ((293.7, 0), (440, .12), (587.3, .24))), 16, 1.8, .4), .42, .3)
    save("objective", reverb(sum(np.sin(2 * np.pi * f * x) * env(np.maximum(x - d, 0), .01, .22) * (x > d) for f, d in ((220, 0), (329.6, .1))), 17, 1.8, .4), .42, .3)
    x = t(0.12)
    save("ui_hover", np.sin(2 * np.pi * 1150 * x) * env(x, .002, .012), .14, .03)
    save("ui_click", np.sin(2 * np.pi * 620 * x) * env(x, .001, .018) + noise(len(x), 18, 1500, 8000) * env(x, .0005, .004) * .4, .32, .03)
    x = t(0.6)
    save("hurt", reverb(noise(len(x), 19, 60, 900) * env(x, .002, .08) + np.sin(2 * np.pi * np.cumsum(120 * np.exp(-x * 4) + 35) / SR) * env(x, .002, .14), 20, .7, .2), .8, .1)
    x = t(1.1)
    save("alert", reverb(np.tanh(1.8 * (np.sin(2 * np.pi * 311 * x) + np.sin(2 * np.pi * 329.6 * x))) * (env(x, .004, .16) + env(np.maximum(x - .2, 0), .004, .25) * (x > .2)), 21, 1.3, .35), .6, .2)
    x = t(.42)
    save("decoy", reverb(np.sign(np.sin(2 * np.pi * np.cumsum(1500 + 700 * np.sign(np.sin(2 * np.pi * 14 * x))) / SR)) * env(x, .004, .16) * .4 + noise(len(x), 60, 900, 6000) * env(x, .002, .05) * .3, 61, .9, .25), .55, .08)
    x = t(0.5)
    save("notice", np.sin(2 * np.pi * np.cumsum(520 + 380 * x) / SR) * env(x, .02, .1), .35, .08)
    x = t(0.55)
    save("bolt", np.tanh(3 * np.sin(2 * np.pi * np.cumsum(1300 * np.exp(-x * 11) + 90) / SR)) * env(x, .001, .1) + noise(len(x), 22, 800, 9000) * env(x, .001, .03) * .5, .7, .08)
    x = t(0.5)
    save("sentinel_step", reverb(np.sin(2 * np.pi * 58 * x) * env(x, .002, .06) + noise(len(x), 23, 180, 2600) * env(x, .001, .025) * .7 + np.sin(2 * np.pi * 487 * x) * env(x, .001, .05) * .15, 24, .9, .22), .8, .1)
    x = t(0.45)
    save("jump", noise(len(x), 25, 150, 1300) * env(x, .03, .06), .3, .08)
    save("land", noise(len(x), 26, 60, 900) * env(x, .002, .05) + np.sin(2 * np.pi * 60 * x) * env(x, .002, .06), .6, .08)
    x = t(1.0)
    save("valve", reverb(noise(len(x), 27, 700, 4200) * (.4 + .6 * np.sin(2 * np.pi * 7 * x) ** 2) * np.sin(np.pi * x) + np.sin(2 * np.pi * np.cumsum(740 + 60 * np.sin(2 * np.pi * 3 * x)) / SR) * np.sin(np.pi * x) * .12, 28, 1.2, .3), .5, .1)


def loops():
    n = SR * 12
    gust = slow(n, 40, 7)
    w = noise(n, 41, 90, 700, 1.0) * (.35 + .65 * gust) + noise(n, 42, 600, 2400, .5) * gust ** 2 * .45
    w2 = noise(n, 43, 90, 700, 1.0) * (.35 + .65 * np.roll(gust, SR // 3)) + noise(n, 44, 600, 2400, .5) * np.roll(gust, SR // 3) ** 2 * .45
    save("amb_wind", np.stack([w, w2], 1), .7)
    n = SR * 8
    x = np.arange(n) / SR
    hum = sum(np.sin(2 * np.pi * f * x + f) * a for f, a in ((50, 1), (100, .7), (150, .22), (200, .3), (300, .1), (400, .06)))
    save("amb_hum", hum * (.88 + .12 * np.sin(2 * np.pi * x / 4)) + noise(n, 45, 100, 900, 1) * .25, .5)
    room = noise(n, 46, 40, 260, 1.4) + noise(n, 47, 400, 1500, 1) * .1
    save("amb_interior", np.stack([room, np.roll(room, SR * 3)], 1), .5)
    n = SR * 12
    r = np.random.default_rng(48)
    d = np.zeros(n)
    for _ in range(26):
        p, f = r.integers(0, n), 700 + r.random() * 1500
        k = np.arange(int(.18 * SR)) / SR
        d[(p + np.arange(len(k))) % n] += np.sin(2 * np.pi * (f * k + 1500 * k * k)) * np.exp(-k * 38) * (.3 + r.random() * .7)
    water = noise(n, 49, 200, 1500, 1.2) * (.6 + .4 * slow(n, 50, 9))
    save("amb_water", reverb(d, 51, 2.2, .5, True) * .7 + water * .45, .6)
    n = SR * 6
    x = np.arange(n) / SR
    turb = sum(np.sin(2 * np.pi * f * x + f * 1.7) * a for f, a in ((36, 1), (72, .6), (108, .5), (216, .25), (432, .14), (648, .08)))
    save("turbine_loop", turb * (.9 + .1 * np.sin(2 * np.pi * 3 * x)) + noise(n, 52, 200, 2600, .8) * .5, .7)
    n = SR * 4
    x = np.arange(n) / SR
    save("sentinel_loop", np.tanh(1.5 * np.sin(2 * np.pi * 84 * x + 2 * np.sin(2 * np.pi * 3 * x))) * .4 + np.sin(2 * np.pi * 630 * x + 3 * np.sin(2 * np.pi * 1.5 * x)) * .08 + noise(n, 53, 300, 2200) * .12, .5)


def pad(n, notes, seed, bright=5):
    r = np.random.default_rng(seed)
    x = np.arange(n) / SR
    dur = n / SR
    out = np.zeros((n, 2))
    for start, length, f, amp in notes:
        for det in (-.0021, 0, .0019):
            fr = round(f * (1 + det) * dur) / dur
            rel = (x - start) % dur
            e = np.clip(rel / 2.6, 0, 1) * np.clip((length + 2.6 - rel) / 2.6, 0, 1)
            e = e * e * (3 - 2 * e)
            s = sum(np.sin(2 * np.pi * fr * h * x + r.random() * 6.28) / h ** 1.7 for h in range(1, bright + 1) if fr * h < 6000)
            p = r.random() * .6 + .2
            out += (s * e * amp)[:, None] * np.array([1 - p, p])
    return out


def music(kind):
    beat = 60 / 72
    n = int(beat * 48 * SR)
    d2, a2, bb2, f3, g3, a3, d4, e4, f4, a4, c4, bb3 = 73.42, 110, 116.54, 174.61, 196, 220, 293.66, 329.63, 349.23, 440, 261.63, 233.08
    q = beat * 12
    x = np.arange(n) / SR
    if kind == "calm":
        out = pad(n, [(0, q, d2, 1), (0, q, f3, .5), (0, q, a3, .45), (q, q, bb2, .9), (q, q, f3, .5), (q, q, d4, .35),
                      (2 * q, q, g3 / 2, .9), (2 * q, q, bb3, .4), (2 * q, q, d4, .4), (3 * q, q, a2, .9), (3 * q, q, e4, .35), (3 * q, q, c4, .35)], 60, 4)
        for k, f in ((3, a4), (9, f4), (17, e4), (22, d4), (27, a4), (34, d4), (40, e4), (45, c4)):
            rel = (x - k * beat) % (n / SR)
            out += ((np.sin(2 * np.pi * f * rel) + .3 * np.sin(2 * np.pi * f * 2.01 * rel)) * np.exp(-rel * 1.5) * np.clip(rel * 200, 0, 1) * .75)[:, None] * np.array([.6, .45])
    elif kind == "tension":
        out = pad(n, [(0, 2 * q, d2, 1), (0, 2 * q, 77.78, .35), (2 * q, 2 * q, d2, 1), (q, q, 155.56, .3), (3 * q, q, 207.65, .3)], 61, 6)
        for k in range(48 * 2):
            rel = (x - k * beat / 2) % (n / SR)
            f = 36.7 if k % 8 else 41.2
            out += (np.sin(2 * np.pi * f * 2 * rel) * np.exp(-rel * 7) * np.clip(rel * 300, 0, 1) * (1.5 if k % 4 == 0 else .7))[:, None]
    else:
        out = pad(n, [(0, q, d2, 1), (0, q, d4, .5), (0, q, f4, .45), (q, q, bb2, 1), (q, q, f4, .5), (q, q, a4, .35),
                      (2 * q, q, 87.31, 1), (2 * q, q, c4, .5), (2 * q, q, a4, .45), (3 * q, q, 65.41, 1), (3 * q, q, e4, .5), (3 * q, q, g3 * 2, .4)], 62, 7)
        arp = [d4, f4, a4, d4 * 2, a4, f4]
        for k in range(96):
            rel = (x - k * beat / 2) % (n / SR)
            out += (np.sin(2 * np.pi * arp[k % 6] * rel) * np.exp(-rel * 5) * np.clip(rel * 300, 0, 1) * .55)[:, None] * np.array([.3 + .5 * (k % 2), .8 - .5 * (k % 2)])
            if k % 4 == 0:
                out += (np.sin(2 * np.pi * (48 * rel + 3 * (1 - np.exp(-rel * 30)))) * np.exp(-rel * 7) * 1.7)[:, None]
    out = np.stack([reverb(out[:, c], 70 + c, 2.6, .38, True) for c in (0, 1)], 1)
    save(f"music_{kind}", np.tanh(out / np.abs(out).max() * 1.4), .6)


def weather():
    n = SR * 9
    # Rain: a wash of far drops under thousands of near ones.
    out = []
    for ch in range(2):
        r = np.random.default_rng(500 + ch)
        d = np.zeros(n)
        for _ in range(5200):
            p, m = r.integers(0, n), int(r.uniform(.001, .006) * SR)
            d[(p + np.arange(m)) % n] += r.standard_normal(m) * np.exp(-np.arange(m) / m * 4) * r.random() ** 3
        out.append(noise(n, 510 + ch, 700, 9000, .8) * (.8 + .2 * slow(n, 512, 5)) + d * .55 + noise(n, 514 + ch, 90, 500, 1) * .25)
    save("amb_rain", np.stack(out, 1), .6)
    # Birds: a few short phrases, each a run of quick falling or rising whistles, a long way off.
    n = SR * 16
    r = np.random.default_rng(520)
    d = np.zeros(n)
    for _ in range(15):
        at, f, rate, up = r.integers(0, n), r.uniform(2300, 4600), r.uniform(.07, .16), r.choice([-1, 1])
        for j in range(r.integers(2, 7)):
            k = np.arange(int(rate * .7 * SR)) / SR
            w = np.sin(np.pi * k / k[-1]) ** 2
            d[(at + int(j * rate * SR) + np.arange(len(k))) % n] += np.sin(2 * np.pi * (f * k + up * 4200 * k * k + 14 * np.sin(2 * np.pi * 38 * k) / 38)) * w * r.uniform(.25, 1)
    save("amb_birds", np.stack([reverb(d, 521, 1.8, .45, True), reverb(np.roll(d, 190), 522, 1.8, .5, True)], 1) + noise(n, 523, 300, 2500, 1)[:, None] * .05, .5)
    n = SR * 8
    x = np.arange(n) / SR
    d = sum(np.sin(2 * np.pi * f * x) * np.clip(np.sin(2 * np.pi * p * x + q), 0, 1) ** 3 * np.clip(np.sin(2 * np.pi * g * x + q), 0, 1) ** .5 for f, p, g, q in ((4150, 26, .5, 0), (4480, 29, .375, 2), (3900, 24, .625, 4)))
    save("amb_crickets", d + noise(n, 530, 200, 1500, 1) * .12, .35)
    n = SR * 12
    lap = slow(n, 540, 14) ** 2
    s = noise(n, 541, 250, 2600, 1.0) * (.15 + lap) + noise(n, 542, 1500, 7000, .5) * lap ** 2 * .4
    save("amb_shore", np.stack([s, np.roll(s, SR * 2)], 1), .5)
    n = SR * 8
    x = np.arange(n) / SR
    s = noise(n, 550, 30, 240, 1.2)
    r = np.random.default_rng(551)
    for _ in range(40):
        p, f = r.integers(0, n), r.uniform(180, 520)
        k = np.arange(int(.09 * SR)) / SR
        s[(p + np.arange(len(k))) % n] += np.sin(2 * np.pi * (f * k + 2400 * k * k)) * np.sin(np.pi * k / k[-1]) * r.uniform(.05, .25)
    save("amb_under", s, .6)
    for i in range(2):
        x = t(6.0)
        n = len(x)
        r = np.random.default_rng(560 + i)
        roll = sum(env(np.maximum(x - a, 0), .02 + a * .08, .35 + a * .35) * (x >= a) * g for a, g in [(0, 1.0)] + [(r.uniform(.2, 2.6), r.uniform(.25, .7)) for _ in range(7)])
        s = noise(n, 562 + i, 24, 210, 1.1) * roll + noise(n, 564 + i, 300, 2800, .8) * env(x, .004, .18) * (.7 if i == 0 else .2)
        save(f"thunder_{i}", np.tanh(1.8 * reverb(s, 566 + i, 2.5, .35)), .9, 1.2)


def calm(): music("calm")
def tension(): music("tension")
def finale(): music("finale")


def harbour():
    # Gulls: runs of short falling cries, rich in overtones, near and far.
    n = SR * 20
    r = np.random.default_rng(600)
    near, far = np.zeros(n), np.zeros(n)
    for c in range(11):
        at, f, much = r.integers(0, n), r.uniform(880, 1250), r.uniform(.3, 1)
        d = near if c % 3 == 0 else far
        for j in range(r.integers(2, 8)):
            long = r.uniform(.20, .34) * (1.5 if j == 0 else 1)
            k = np.arange(int(long * SR)) / SR
            p = k / k[-1]
            pitch = f * (1 + .38 * np.sin(np.pi * p ** .55)) * (1 - .10 * p) * (1 - .015 * j)
            a = 2 * np.pi * np.cumsum(pitch) / SR
            cry = sum(np.sin(a * h) * g for h, g in ((1, .5), (2, 1), (3, .75), (4, .35), (5, .2)))
            cry *= np.clip(p / .08, 0, 1) * (1 - p) ** .7 * (1 + .25 * np.sin(2 * np.pi * 62 * k))
            d[(at + int(j * .36 * SR) + np.arange(len(k))) % n] += cry * much * (1 - .06 * j)
    dry = near * .8 + reverb(far, 601, 2.2, .75, True) * .8
    save("amb_gulls", np.stack([reverb(dry, 602, 1.6, .4, True), reverb(np.roll(dry, 260), 603, 1.6, .45, True)], 1), .5)
    # A working port: a ship's engine idling, and steel put down on steel a long way off.
    n = SR * 24
    x = np.arange(n) / SR
    hum = sum(np.sin(2 * np.pi * f * x + q) * g for f, g, q in ((42, 1, 0), (84, .7, 1), (126, .4, 2), (63, .35, .5), (168, .2, 3))) * (.8 + .2 * np.sin(2 * np.pi * 7 * x))
    hit = np.zeros(n)
    for c in range(9):
        k = np.arange(int(1.6 * SR)) / SR
        f = r.uniform(140, 330)
        ring = sum(np.sin(2 * np.pi * f * m * k) * np.exp(-k * q) * g for m, q, g in ((1, 5, 1), (1.72, 7, .7), (2.61, 10, .5), (4.15, 16, .3))) + r.standard_normal(len(k)) * np.exp(-k * 45) * .8
        hit[(r.integers(0, n) + np.arange(len(k))) % n] += ring * r.uniform(.2, 1)
    save("amb_port", np.stack([hum * .22 + reverb(hit, 610 + c, 3.0, .85, True) * .55 + noise(n, 612 + c, 60, 500, 1) * .25 for c in range(2)], 1), .45)


JOBS = [harbour, footsteps, effects, loops, weather, calm, tension, finale]
def run(i): JOBS[i]()

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        list(ex.map(run, range(len(JOBS))))
