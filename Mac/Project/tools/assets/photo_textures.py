"""Builds the main surface textures from photographed CC0 materials (ambientCG and Poly Haven).

Usage: python3 photo_textures.py SOURCE_DIR [names]   (one set needs up to 10 GB of memory)
SOURCE_DIR holds one folder per set, as listed in Documentation/THIRD_PARTY_ASSETS.md. Each set is
relit to a neutral tone, combined with a second photograph for close-up detail, and packed like the
generated textures: *_orm is occlusion (R), roughness (G), metallic (B). All results tile.
"""
import glob, os, sys
import numpy as np
from PIL import Image
SRC, NAMES = sys.argv[1], sys.argv[2:]
sys.argv = sys.argv[:1]
import make_textures
from make_textures import OUT, grid_line, spectral, step

# Full size goes to textures_hd, which is only loaded for the high-resolution setting. Everything else
# uses the 1K copies, which need a sixteenth of the memory.
N = 4096
HD = OUT.replace("assets/textures", "assets/textures_hd")


def blur(a, r): return make_textures.blur(a, r * N / 2048)


def load(folder, *keys, n=N, mode="RGB"):
    for k in keys:
        f = [p for p in glob.glob(f"{SRC}/{folder}/*") if k.lower() in os.path.basename(p).lower() and p.endswith((".jpg", ".png")) and "wet" not in p]
        if f:
            return np.asarray(Image.open(sorted(f)[0]).convert(mode).resize((n, n), Image.LANCZOS)) / 255.0
    return None


def lum(a): return a @ np.array([0.3, 0.6, 0.1])
def tile(a, k): return np.tile(np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((N // k, N // k), Image.LANCZOS)) / 255.0, (k, k, 1) if a.ndim == 3 else (k, k))
def blur3(a, r): return np.stack([blur(a[..., i], r) for i in range(3)], -1)


def flatten(a, r=180, keep=0.35):
    """Evens out large light and dark areas, which are what make a repeating photograph obvious."""
    big = blur3(a, r)
    return np.clip(a - big * (1 - keep) + big.mean((0, 1)) * (1 - keep), 0, 1)


def smoothness(folder):
    """Roughness, whichever way the set stores it."""
    r = load(folder, "_rough_", mode="L")
    if r is not None:
        return r
    f = glob.glob(f"{SRC}/{folder}/*MetallicSmoothness.png")
    f = [p for p in f if "wet" not in p]
    if f:
        return 1 - np.asarray(Image.open(f[0]).convert("RGBA").resize((N, N), Image.LANCZOS))[..., 3] / 255.0
    f = glob.glob(f"{SRC}/{folder}/*mask_1k.png")
    return 1 - np.asarray(Image.open(f[0]).convert("RGBA").resize((N, N), Image.LANCZOS))[..., 3] / 255.0


def add_normals(a, b, k=1.0):
    x, y = (a[..., 0] + b[..., 0] * k - 0.5 - 0.5 * k) * 2, (a[..., 1] + b[..., 1] * k - 0.5 - 0.5 * k) * 2
    z = np.clip(a[..., 2] * 2 - 1, 0.05, 1)
    l = np.sqrt(x * x + y * y + z * z)
    return np.stack([x / l, y / l, z / l], -1) * 0.5 + 0.5


def save(name, rgb, nor, ao, rough, metal=0.0):
    to8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    one = np.ones((N, N))
    os.makedirs(HD, exist_ok=True)
    for kind, a, q in [("albedo", rgb, 88), ("normal", nor, 92), ("orm", np.stack([ao * one, rough * one, metal * one], -1), 86)]:
        im = Image.fromarray(to8(a))
        full = N if name in ("concrete", "floor", "rock", "ground") else N // 2
        (im if full == N else im.resize((full, full), Image.LANCZOS)).save(f"{HD}/{name}_{kind}.webp", quality=q)
        im.resize((1024, 1024), Image.LANCZOS).save(f"{OUT}/{name}_{kind}.webp", quality=q + 3)
    print(name, rgb.mean((0, 1)).round(3), "rough %.2f" % (rough * one).mean(), flush=True)


def ao_of(folder, height):
    a = load(folder, "AmbientOcclusion", "_ao_", mode="L")
    return a if a is not None else np.clip(1 - np.clip(blur(height, 14) - height, 0, 1) * 2.5, 0, 1)


def detail(rgb, folder, k, amount):
    """Multiplies in the fine grain of a second photograph, repeated k times."""
    d = lum(tile(load(folder, "Color", "diff"), k))
    d = d / np.maximum(blur(d, 24), 0.02)
    return rgb * (1 + (d - 1) * amount)[..., None]


def concrete():
    # Cast panels with tie holes, with the board marks of a second wall laid over them.
    c = flatten(load("concrete_wall_008", "diff"))
    c = lum(c)[..., None] * np.ones(3) * 0.8 + c * 0.2
    c = detail(c, "concrete_layers_02", 1, 0.8)
    big = spectral(N, 2.4, 201)
    stain = step(spectral(N, 1.8, 202, 2, None, (1.0, 7.0)), 0.55, 0.85)
    c = (c - c.mean()) * 1.3 + 0.40 + ((big - 0.5) * 0.10)[..., None]
    c *= np.array([1.0, 0.985, 0.955]) * (1 - stain[..., None] * np.array([0.13, 0.15, 0.18]))
    n = add_normals(load("concrete_wall_008", "nor_gl"), load("concrete_layers_02", "nor_gl"), 0.6)
    r = smoothness("concrete_wall_008")
    save("concrete", c, n, ao_of("concrete_wall_008", lum(c)), np.clip((r - r.mean()) * 1.2 + 0.72 - stain * 0.12, 0, 1))


def floor():
    c = flatten(load("large_floor_tiles_02", "diff"), keep=0.5)
    c = detail(c, "concrete_layers_02", 2, 0.7)
    c = (c - c.mean()) * 0.95 + 0.30
    n = add_normals(load("large_floor_tiles_02", "nor_gl"), tile(load("concrete_layers_02", "nor_gl"), 2), 0.5)
    r = smoothness("large_floor_tiles_02")
    save("floor", c * np.array([1.0, 0.99, 0.97]), n, ao_of("large_floor_tiles_02", lum(c)), np.clip((r - r.mean()) * 1.3 + 0.56, 0.25, 0.95))


def metal_painted():
    # Paint is stored near white and coloured by each material's tint. Chips show bare steel.
    coat = lum(flatten(load("PaintedPlaster004", "Color"), 120, 0.2))
    coat = coat / coat.mean()
    big, mid = spectral(N, 2.4, 211), spectral(N, 1.7, 212, 10)
    chip = step(big * 0.35 + mid * 0.65, 0.705, 0.722)
    rim = np.clip(blur(chip, 5) * 1.6, 0, 1) * (1 - chip)
    steel = load("Metal009", "Color") * 0.62
    c = np.clip(0.80 * (1 + (coat - 1) * 0.55), 0, 1)[..., None] * np.ones(3)
    c = c * (1 - rim[..., None] * np.array([0.42, 0.52, 0.60]))
    c = c * (1 - chip[..., None]) + steel * chip[..., None]
    peel = 0.5 - 0.5 * chip
    n = load("PaintedPlaster004", "NormalGL")
    n = add_normals(np.array([0.5, 0.5, 1.0]) * np.ones((N, N, 1)), n, 0.35)
    dx, dy = (np.roll(peel, -1, 1) - np.roll(peel, 1, 1)) * 0.8, (np.roll(peel, -1, 0) - np.roll(peel, 1, 0)) * 0.8
    n = add_normals(n, np.stack([-dx, dy, dx * 0], -1) * 0.5 + 0.5, 1.0)
    save("metal_painted", c, n, 1 - rim * 0.3, np.clip(0.47 + (coat - 1) * 0.5 + (big - 0.5) * 0.35 + rim * 0.25, 0.2, 0.95), chip)


def metal_bare():
    c = load("Metal009", "Color")
    smear = spectral(N, 2.2, 221)
    c = c / c.mean() * 0.62 * (1 + (smear - 0.5) * 0.35)[..., None]
    save("metal_bare", c, load("Metal009", "NormalGL"), 1.0, np.clip(0.34 + (smear - 0.5) * 0.55 + (lum(c) - 0.6) * 0.4, 0.15, 0.8), 1.0)


def rock():
    c = flatten(load("rock_face_03", "diff"), 200, 0.45)
    g = lum(c)[..., None]
    c = (g + (c - g) * 0.22) * np.array([0.98, 1.0, 1.04])
    c = (c - c.mean()) * 1.25 + 0.27
    save("rock", detail(c, "Rock020", 4, 0.45), add_normals(load("rock_face_03", "nor_gl"), tile(load("Rock020", "NormalGL"), 4), 0.6), ao_of("rock_face_03", g[..., 0]), smoothness("rock_face_03") * 0.4 + 0.52)


def snow():
    c = lum(load("snow_02", "diff"))
    dunes = spectral(N, 2.0, 231, 3)
    grain = spectral(N, 0.5, 232, 160)
    v = 0.80 + np.clip(c - blur(c, 60), -0.12, 0.08) * 0.35 + (dunes - 0.5) * 0.05 + (grain - 0.5) * 0.05
    save("snow", v[..., None] * np.array([0.965, 0.985, 1.0]), load("snow_02", "nor_gl"), 1.0, np.clip(0.62 + (grain - 0.5) * 0.4, 0, 1))


def ground():
    c = flatten(load("rocky_trail", "diff"), 160, 0.4)
    g = lum(c)[..., None]
    c = (g + (c - g) * 0.22) * np.array([0.98, 0.99, 1.02])
    c = (c - c.mean()) * 1.05 + 0.27
    save("ground", c, load("rocky_trail", "nor_gl"), ao_of("rocky_trail", g[..., 0]), smoothness("rocky_trail") * 0.5 + 0.38)


def fabric():
    c = lum(load("Fabric031", "Color"))
    c = c / c.mean()
    fold = spectral(N, 2.2, 241)
    save("fabric", (0.13 * (1 + (c - 1) * 1.3) * (0.8 + fold * 0.4))[..., None] * np.array([0.97, 0.99, 1.0]), load("Fabric031", "NormalGL"), 1.0, np.clip(0.78 + (c - 1) * 0.3, 0.5, 1))


if __name__ == "__main__":
    for f in [globals()[n] for n in NAMES] or [concrete, floor, metal_painted, metal_bare, rock, snow, ground, fabric]:
        f()
