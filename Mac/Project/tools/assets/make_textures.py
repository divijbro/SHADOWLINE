"""Generates every SHADOWLINE surface texture from scratch (numpy + Pillow).

Usage: python3 make_textures.py [output_dir]
All textures tile seamlessly. *_orm packs occlusion (R), roughness (G), metallic (B).
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/textures")


def spectral(n, beta, seed, lo=1.0, hi=None, stretch=(1.0, 1.0)):
    """Tileable noise in 0..1 with a 1/f^beta spectrum between lo and hi cycles per tile."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    ky = np.fft.fftfreq(n)[:, None] * n * stretch[1]
    kx = np.fft.fftfreq(n)[None, :] * n * stretch[0]
    k = np.sqrt(kx * kx + ky * ky)
    k[0, 0] = 1
    amp = k ** (-beta / 2.0)
    amp[k < lo] = 0
    if hi:
        amp *= np.exp(-(k / hi) ** 2)
    amp[0, 0] = 0
    x = np.fft.ifft2(f * amp).real
    x = (x - x.mean()) / (x.std() + 1e-9)
    return np.clip(x / 6.0 + 0.5, 0, 1)


def worley(n, cells, seed):
    """Tileable F1 and F2-F1 distances, plus a random value per cell."""
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, cells, 2))
    val = rng.random((cells, cells))
    y, x = np.mgrid[0:n, 0:n] / n * cells
    cy, cx = y.astype(int), x.astype(int)
    f1 = np.full((n, n), 9.0)
    f2 = np.full((n, n), 9.0)
    v = np.zeros((n, n))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gy, gx = cy + dy, cx + dx
            p = pts[gy % cells, gx % cells]
            d = np.hypot(gy + p[..., 0] - y, gx + p[..., 1] - x)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            v = np.where(near, val[gy % cells, gx % cells], v)
            f1 = np.where(near, d, f1)
    return f1, f2 - f1, v


def blur(a, r):
    n = a.shape[0]
    k = np.fft.fftfreq(n)
    g = np.exp(-2 * (np.pi * r) ** 2 * (k[:, None] ** 2 + k[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def step(a, e0, e1):
    t = np.clip((a - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if isinstance(a, (tuple, list)):
        a = np.array(a, float)
    if isinstance(b, (tuple, list)):
        b = np.array(b, float)
    if np.ndim(a) == 1 or np.ndim(a) == 3 or np.ndim(b) in (1, 3):
        t = t[..., None]
    return a * (1 - t) + b * t


def save(name, rgb, height, rough, metal, strength, ao=1.0, alpha=None):
    n = height.shape[0]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength * n / 1024
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength * n / 1024
    nz = 1 / np.sqrt(dx * dx + dy * dy + 1)
    nor = np.stack([-dx * nz, dy * nz, nz], -1) * 0.5 + 0.5
    occ = np.clip(1 - np.clip(blur(height, n / 128) - height, 0, 1) * 5 * ao, 0, 1)
    orm = np.stack([occ, np.clip(rough, 0.04, 1), np.clip(metal * np.ones_like(height), 0, 1)], -1)
    to8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    if alpha is not None:
        rgb = np.concatenate([rgb, alpha[..., None]], -1)
    Image.fromarray(to8(rgb)).save(f"{OUT}/{name}_albedo.webp", quality=90)
    Image.fromarray(to8(nor)).save(f"{OUT}/{name}_normal.webp", quality=94)
    Image.fromarray(to8(orm)).save(f"{OUT}/{name}_orm.webp", quality=90)
    print(name, flush=True)


def grid_line(n, count, width, axis, offset=0.0):
    c = (np.arange(n) / n * count + offset) % 1.0
    d = np.minimum(c, 1 - c) / count * n
    line = 1 - step(d, width * 0.5, width * 0.5 + 1.5)
    return np.tile(line[None, :], (n, 1)) if axis == 1 else np.tile(line[:, None], (1, n))


def concrete():
    n = 2048
    big, mid, fine = spectral(n, 2.6, 1), spectral(n, 1.8, 2, 8), spectral(n, 0.6, 3, 90)
    f1, _, v = worley(n, 90, 4)
    pits = (1 - step(f1, 0.06, 0.2)) * (v > 0.72)
    boards = grid_line(n, 8, 2, 0) * 0.5
    panel = np.maximum(grid_line(n, 2, 7, 0), grid_line(n, 2, 7, 1))
    _, edge, _ = worley(n, 5, 5)
    warp = spectral(n, 2.0, 6, 4)
    crack = (1 - step(edge + (warp - 0.5) * 0.25, 0.0, 0.012)) * step(big, 0.52, 0.62)
    y, x = np.mgrid[0:n, 0:n] / n
    holes = np.zeros((n, n))
    for hy in (0.125, 0.375, 0.625, 0.875):
        for hx in (0.125, 0.375, 0.625, 0.875):
            holes = np.maximum(holes, 1 - step(np.hypot(x - hx, y - hy), 0.0045, 0.0065))
    streak = spectral(n, 1.8, 7, 2, None, (1.0, 14.0))
    board_tone = np.repeat(np.random.default_rng(8).random(8), n // 8)[:, None] * np.ones((1, n))
    h = 0.5 + (mid - 0.5) * 0.25 + (fine - 0.5) * 0.10 - pits * 0.12 - boards * 0.05 - panel * 0.35 - crack * 0.25 - holes * 0.5
    tone = 0.40 + (big - 0.5) * 0.28 + (mid - 0.5) * 0.16 + (fine - 0.5) * 0.08 + (board_tone - 0.5) * 0.035
    rgb = tone[..., None] * np.array([1.0, 0.985, 0.95])
    rgb = mix(rgb, rgb * np.array([0.58, 0.54, 0.48]), step(streak, 0.53, 0.75) * 0.75)
    dark = np.clip(pits * 0.45 + panel * 0.55 + crack * 0.7 + holes * 0.8 + boards * 0.15, 0, 0.85)
    rgb = rgb * (1 - dark[..., None])
    save("concrete", rgb, h, 0.86 + (mid - 0.5) * 0.25 - step(streak, 0.55, 0.8) * 0.18, 0, 9)


def floor():
    n = 2048
    big, mid, fine = spectral(n, 2.4, 11), spectral(n, 1.7, 12, 8), spectral(n, 0.5, 13, 100)
    seams = np.maximum(grid_line(n, 2, 8, 0), grid_line(n, 2, 8, 1))
    worn = step(big + (mid - 0.5) * 0.7, 0.50, 0.60)
    scr = np.zeros((n, n))
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(14)
    for _ in range(420):
        x, y = r.random(2) * n
        a, l = r.random() * 6.28, r.random() ** 2 * 260 + 20
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.line([x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l], fill=int(r.random() * 120 + 40), width=1)
    scr = np.asarray(im) / 255.0
    paint = np.array([0.23, 0.25, 0.25]) * (0.85 + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.15)[..., None]
    bare = np.array([0.36, 0.345, 0.32]) * (0.8 + (mid - 0.5) * 1.1 + (fine - 0.5) * 0.35)[..., None]
    rgb = mix(paint, bare, worn) * (1 - 0.6 * seams[..., None]) + scr[..., None] * 0.10
    puddle = step(spectral(n, 3.0, 15), 0.56, 0.64)
    rgb = rgb * (1 - 0.38 * puddle[..., None])
    h = 0.5 - worn * 0.10 + (fine - 0.5) * 0.10 * worn + (mid - 0.5) * 0.12 * (1 - puddle) - seams * 0.4 - scr * 0.05
    rough = mix(0.48 + (mid - 0.5) * 0.4, 0.82 + (fine - 0.5) * 0.2, worn)
    save("floor", rgb, h, rough * (1 - puddle) + 0.10 * puddle, 0, 7)


def metal_painted():
    n = 1024
    big, mid, fine = spectral(n, 2.2, 21), spectral(n, 1.5, 22, 10), spectral(n, 0.4, 23, 80)
    chips = step(big * 0.45 + mid * 0.55, 0.635, 0.66)
    rim = np.clip(step(big * 0.45 + mid * 0.55, 0.605, 0.64) - chips, 0, 1)
    streak = spectral(n, 1.6, 24, 3, None, (1.0, 16.0))
    paint = 0.74 + (big - 0.5) * 0.24 + (fine - 0.5) * 0.05
    rgb = paint[..., None] * np.ones(3)
    rgb = mix(rgb, np.array([0.40, 0.24, 0.14]) * np.ones((n, n, 1)), np.clip(rim * 0.8 + step(streak, 0.60, 0.8) * 0.45, 0, 1))
    rgb = mix(rgb, np.array([0.30, 0.27, 0.25]) * (0.7 + mid * 0.6)[..., None], chips)
    h = 0.5 - chips * 0.22 + (fine - 0.5) * 0.08 + (mid - 0.5) * 0.06
    save("metal_painted", rgb, h, mix(0.44 + (big - 0.5) * 0.35, 0.58 + (fine - 0.5) * 0.3, chips) + rim * 0.2, chips * 0.85, 6)


def metal_bare():
    n = 1024
    big, brushed, fine = spectral(n, 2.0, 31), spectral(n, 0.8, 32, 6, None, (0.05, 1.0)), spectral(n, 0.6, 33, 60)
    _, _, v = worley(n, 16, 34)
    tone = 0.56 + (big - 0.5) * 0.25 + (brushed - 0.5) * 0.12 + (v - 0.5) * 0.06
    rgb = tone[..., None] * np.array([0.97, 0.99, 1.0])
    dirt = step(big, 0.54, 0.72)
    rgb = mix(rgb, np.array([0.20, 0.17, 0.14]) * np.ones((n, n, 1)), dirt * 0.65)
    save("metal_bare", rgb, 0.5 + (brushed - 0.5) * 0.12 + (fine - 0.5) * 0.06, 0.34 + (v - 0.5) * 0.12 + (brushed - 0.5) * 0.2 + dirt * 0.35, 1 - dirt * 0.6, 4)


def rust():
    n = 1024
    big, mid, fine = spectral(n, 2.3, 41), spectral(n, 1.4, 42, 6), spectral(n, 0.5, 43, 50)
    t = np.clip(big * 0.5 + mid * 0.5, 0, 1)
    rgb = mix((0.13, 0.075, 0.05), (0.42, 0.21, 0.10), step(t, 0.36, 0.60))
    rgb = mix(rgb, np.array([0.55, 0.33, 0.17]) * np.ones((n, n, 1)), step(t, 0.58, 0.72) * 0.7) * (0.75 + fine * 0.5)[..., None]
    save("rust", rgb, 0.5 + (mid - 0.5) * 0.4 + (fine - 0.5) * 0.25, 0.86 + (fine - 0.5) * 0.2, 0.25 * (1 - step(t, 0.4, 0.55)), 6)


def rock():
    n = 2048
    big, mid, fine = spectral(n, 2.6, 51, 1, None, (1.0, 2.6)), spectral(n, 2.0, 52, 6, None, (1.0, 2.0)), spectral(n, 1.0, 53, 40)
    _, e1, v1 = worley(n, 7, 54)
    _, e2, v2 = worley(n, 21, 55)
    warp = (mid - 0.5) * 1.5 + 0.06
    c1 = 1 - step(e1 + warp, 0.0, 0.09)
    c2 = 1 - step(e2 + warp, 0.0, 0.10)
    ridge = 1 - np.abs(big - 0.5) * 4
    h = 0.45 + (big - 0.5) * 0.9 + (mid - 0.5) * 0.55 + (v1 - 0.5) * 0.08 + (v2 - 0.5) * 0.09 + (fine - 0.5) * 0.13 - c1 * 0.24 - c2 * 0.08 + ridge * 0.03
    tone = 0.27 + (big - 0.5) * 0.26 + (v1 - 0.5) * 0.02 + (v2 - 0.5) * 0.02 + (fine - 0.5) * 0.12
    rgb = mix(tone[..., None] * np.array([1.0, 0.97, 0.93]), tone[..., None] * np.array([0.90, 0.80, 0.68]), step(mid, 0.5, 0.7))
    rgb = rgb * (1 - 0.5 * np.clip(c1 + c2 * 0.4, 0, 1))[..., None]
    save("rock", rgb, h, 0.88 + (fine - 0.5) * 0.2, 0, 12, 0.7)


def snow():
    n = 1024
    big, mid, fine = spectral(n, 2.8, 61, 1, None, (1.0, 1.8)), spectral(n, 2.0, 62, 6), spectral(n, 0.3, 63, 120)
    h = 0.5 + (big - 0.5) * 0.7 + (mid - 0.5) * 0.22 + (fine - 0.5) * 0.05
    rgb = (0.80 + (big - 0.5) * 0.14 + (fine - 0.5) * 0.06)[..., None] * np.array([0.96, 0.985, 1.02])
    save("snow", rgb, h, 0.72 + (fine - 0.5) * 0.45, 0, 7, 0.4)


def ground():
    n = 2048
    big, mid, fine = spectral(n, 2.4, 71), spectral(n, 1.7, 72, 8), spectral(n, 0.6, 73, 80)
    f1, _, v = worley(n, 70, 74)
    f1b, _, vb = worley(n, 34, 75)
    peb = np.clip(1 - f1 / 0.55, 0, 1) ** 0.6 * (v > 0.35)
    pebb = np.clip(1 - f1b / 0.45, 0, 1) ** 0.6 * (vb > 0.72)
    mud = 0.17 + (big - 0.5) * 0.14 + (mid - 0.5) * 0.12 + (fine - 0.5) * 0.06
    rgb = mud[..., None] * np.array([1.0, 0.88, 0.74])
    rgb = mix(rgb, (0.16 + v * 0.26)[..., None] * np.array([1.0, 0.97, 0.92]), step(peb, 0.15, 0.4))
    rgb = mix(rgb, (0.18 + (vb - 0.7) * 0.8)[..., None] * np.array([0.97, 0.98, 1.0]), step(pebb, 0.15, 0.4))
    ice = step(big + (mid - 0.5) * 0.25, 0.57, 0.63)
    rgb = mix(rgb, np.array([0.13, 0.15, 0.17]) * np.ones((n, n, 1)), ice * 0.7)
    h = 0.4 + (mid - 0.5) * 0.3 + np.maximum(peb * 0.12, pebb * 0.24) * (1 - ice * 0.85) + (fine - 0.5) * 0.06 * (1 - ice)
    save("ground", rgb, h, 0.92 * (1 - ice) + 0.12 * ice + (fine - 0.5) * 0.1, 0, 10, 0.8)


def grating():
    n = 1024
    bars = np.maximum(grid_line(n, 32, 7, 1), grid_line(n, 8, 9, 0))
    frame = np.maximum(grid_line(n, 2, 26, 0), grid_line(n, 2, 26, 1))
    a = np.maximum(bars, frame)
    big, fine = spectral(n, 2, 81), spectral(n, 0.5, 82, 60)
    tone = 0.36 + (big - 0.5) * 0.35 + (fine - 0.5) * 0.12
    rgb = mix(tone[..., None] * np.ones(3), np.array([0.32, 0.17, 0.09]) * np.ones((n, n, 1)), step(big, 0.53, 0.66) * 0.7)
    save("grating", rgb, blur(a, 1.2), 0.55 + (fine - 0.5) * 0.3, 0.8, 3, 0.2, a)


def bark():
    n = 512
    big, mid = spectral(n, 1.8, 91, 3, None, (1.0, 5.0)), spectral(n, 1.0, 92, 20)
    rgb = mix((0.07, 0.05, 0.04), (0.27, 0.21, 0.16), step(big + (mid - 0.5) * 0.4, 0.35, 0.68))
    save("bark", rgb, big + (mid - 0.5) * 0.3, 0.92 + (mid - 0.5) * 0.1, 0, 7)


def fabric():
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n * 64 * 2 * np.pi
    weave = 0.5 + 0.25 * np.sin(x) * np.sign(np.sin(y / 2)) + 0.25 * np.sin(y)
    big = spectral(n, 1.8, 95)
    rgb = (0.13 + (big - 0.5) * 0.10 + (weave - 0.5) * 0.05)[..., None] * np.array([0.95, 0.98, 1.0])
    save("fabric", rgb, weave * 0.4 + big * 0.3, 0.82 + (big - 0.5) * 0.3, 0, 3)


def needles():
    """One drooping, snow-dusted fir branch on a transparent card."""
    n, s = 512, 2
    im = Image.new("RGBA", (n * s, n * s), (38, 48, 36, 0))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(101)

    def twig(x, y, a, l, w):
        steps = int(l / 5)
        for i in range(steps):
            t = i / steps
            nx, ny = x + np.cos(a) * 5, y + np.sin(a) * 5
            d.line([x, y, nx, ny], fill=(52, 40, 30, 255), width=max(1, int(w * (1 - t))) + 1)
            for side in (-1, 1):
                for _ in range(2):
                    na = a + side * (0.75 + r.random() * 0.45)
                    nl = (22 + r.random() * 16) * (1 - t * 0.5)
                    g = r.random()
                    c = (int(20 + g * 26), int(36 + g * 34), int(26 + g * 20), 255)
                    if side < 0 and r.random() < 0.42:
                        v = int(176 + r.random() * 60)
                        c = (v - 10, v - 2, v + 6 if v < 249 else 255, 255)
                    d.line([x, y, x + np.cos(na) * nl, y + np.sin(na) * nl], fill=c, width=2)
            x, y, a = nx, ny, a + (r.random() - 0.5) * 0.05

    cx = n * s / 2
    for i in range(15):
        t = i / 15
        y = n * s * (0.02 + t * 0.86)
        l = n * s * 0.47 * (1 - t * 0.72)
        for side in (-1, 1):
            twig(cx, y, np.pi / 2 - side * (1.05 - t * 0.35), l * (0.85 + r.random() * 0.2), 5)
    twig(cx, 0, np.pi / 2, n * s * 0.96, 11)
    im = im.resize((n, n), Image.LANCZOS)
    a = np.asarray(im) / 255.0
    rgb, al = a[..., :3], a[..., 3]
    # Bleed colour outward so mipmaps do not pick up a dark fringe.
    w = al[..., None]
    avg = blur3(rgb * w) / np.maximum(blur3(np.repeat(w, 3, 2)), 1e-3)
    rgb = rgb * w + np.clip(avg, 0, 1) * (1 - w)
    save("needles", rgb, al * 0.5, 0.85 * np.ones((n, n)), 0, 1.5, 0.1, np.clip(al * 1.5, 0, 1))


def blur3(a):
    return np.stack([blur(a[..., i], 12) for i in range(3)], -1)


def macro():
    n = 512
    ch = [spectral(n, 2.4, 111), spectral(n, 1.6, 112, 4), spectral(n, 1.8, 113, 2, None, (1.0, 8.0))]
    a = np.stack([np.clip((c - 0.5) * 1.7 + 0.5, 0, 1) for c in ch], -1)
    Image.fromarray((a * 255).astype(np.uint8)).save(f"{OUT}/macro_noise.png")
    # Soft round particle sprite with a slightly irregular edge.
    y, x = np.mgrid[0:128, 0:128] / 63.5 - 1
    r = np.hypot(x, y)
    a = np.clip(1 - r, 0, 1) ** 1.8
    Image.fromarray((np.stack([np.ones_like(a)] * 3 + [a], -1) * 255).astype(np.uint8)).save(f"{OUT}/soft_dot.png")
    m = np.clip(spectral(256, 2.6, 114) * 1.8 - 0.5, 0, 1)
    y, x = np.mgrid[0:256, 0:256] / 127.5 - 1
    a = m * np.clip(1 - np.hypot(x, y), 0, 1) ** 0.8
    Image.fromarray((np.stack([np.ones_like(a)] * 3 + [a], -1) * 255).astype(np.uint8)).save(f"{OUT}/smoke.png")
    print("macro", flush=True)


SIGNS = {
    "yard": ("KESSRIN", "SWITCHYARD 04", "ok"), "gallery": ("GALLERY", "TURBINES 1 - 3", "ok"),
    "sluice": ("SLUICE", "LOWER LEVELS", "ok"), "array": ("ARRAY", "SUMMIT ACCESS", "ok"),
    "voltage": ("DANGER", "HIGH VOLTAGE", "warn"), "patrol": ("CAUTION", "AUTOMATED PATROL", "warn"),
    "authorised": ("STOP", "LINE CREW ONLY", "stop"), "core": ("WARDEN", "CORE CHAMBER", "stop"),
    "exit": ("EXIT", "KEEP CLEAR", "ok"),
}


def signs():
    for i, (key, (a, b, kind)) in enumerate(SIGNS.items()):
        w, h = 512, 256
        bg = {"ok": (38, 58, 62), "warn": (196, 142, 32), "stop": (132, 34, 26)}[kind]
        fg = (18, 18, 18) if kind == "warn" else (226, 224, 212)
        im = Image.new("RGB", (w, h), bg)
        d = ImageDraw.Draw(im)
        d.rectangle([10, 10, w - 11, h - 11], outline=fg, width=6)
        for text, y, size in ((a, 92, 92), (b, 188, 42)):
            f = ImageFont.load_default(size)
            while d.textlength(text, font=f) > w - 60:
                size -= 2
                f = ImageFont.load_default(size)
            d.text((w / 2, y), text, font=f, fill=fg, anchor="mm")
        n = spectral(512, 1.7, 200 + i, 3)[:h]
        px = np.asarray(im) / 255.0 * (0.72 + n * 0.5)[..., None]
        px = mix(px, np.array([0.28, 0.16, 0.10]) * np.ones((h, w, 1)), step(n, 0.66, 0.70))
        Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/sign_{key}.png")
    print("signs", flush=True)


JOBS = [concrete, floor, metal_painted, metal_bare, rust, rock, snow, ground, grating, bark, fabric, needles, macro, signs]


def run(i):
    JOBS[i]()


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(run, range(len(JOBS))))
