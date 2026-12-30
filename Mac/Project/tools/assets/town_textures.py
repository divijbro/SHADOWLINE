"""Prepares the Old Town surfaces from photographed Poly Haven materials (CC0), and draws the striped cloth.

Usage: python3 town_textures.py DOWNLOADS [name ...]        needs `pip install pillow numpy`
Missing photographs are downloaded. Writes assets/textures/NAME_{albedo,normal,orm}.webp at 1K, and at 2K
into assets/textures_hd for the ones that fill the screen.
"""
import json, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw

PROJECT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
SRC = sys.argv[1]
# name: (Poly Haven material, brightness, saturation, also in high resolution)
SETS = {
    "plaster_ochre": ("yellow_plaster", 1.55, .85, True),
    "plaster_rose": ("red_plaster_weathered", 1.35, .85, True),
    "plaster_white": ("plastered_wall", 1.22, 1.1, True),
    "plaster_aqua": ("blue_plaster_weathered", 1.05, .8, False),
    "plaster_broken": ("damaged_plaster", 1.15, .9, False),
    "stone_rough": ("yellow_stone_wall", 1.05, .75, True),
    "stone_dressed": ("sandstone_blocks_08", 1.05, .7, True),
    "cobble": ("cobblestone_floor_01", 1.0, .8, True),
    "cobble_fan": ("patterned_cobblestone", 1.5, .9, True),
    "roof_clay": ("clay_roof_tiles_02", 1.05, .72, False),
    "wood_blue": ("blue_painted_planks", 1.15, 1.1, False),
    "wood_green": ("green_rough_planks", 1.0, 1.0, False),
    "wood_door": ("wooden_gate", 1.25, .85, False),
    # Turbine Hall and Switchyard
    "brick_red": ("brick_wall_006", .92, .8, True),
    "floor_check": ("floor_tiles_06", 1.0, 1.1, True),
    "timber_dark": ("weathered_plank_siding", 1.5, 1.0, True),
    "planks_raw": ("raw_plank_wall", .9, .8, True),
    "roof_slate": ("grey_roof_tiles_02", .9, .9, False),
    "tiles_clay": ("terracotta_floor_tiles", 1.7, .75, False),
}


def get(u):
    return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-fetch/1.0"}), timeout=90).read()


def fetch(model):
    d = f"{SRC}/{model}"
    os.makedirs(d, exist_ok=True)
    if len(os.listdir(d)) == 3:
        return
    r = json.loads(get("https://api.polyhaven.com/files/" + model))
    for k, key in [("diff", "Diffuse"), ("nor", "nor_gl"), ("arm", "arm")]:
        open(f"{d}/{k}.jpg", "wb").write(get(r[key]["2k"]["jpg"]["url"]))


def write(name, kind, im, sharp):
    for folder, size in [("textures", 1024)] + ([("textures_hd", 2048)] if sharp else []):
        im.resize((size, size), Image.LANCZOS).save(f"{PROJECT}/assets/{folder}/{name}_{kind}.webp", quality=90, method=4)
        new = f"{PROJECT}/assets/{folder}/{name}_{kind}.webp.import"
        if not os.path.exists(new):
            params = open(f"{PROJECT}/assets/{folder}/metal_painted_{kind}.webp.import").read().split("[params]")[1]
            open(new, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + params)


def make(name):
    model, gain, colour, sharp = SETS[name]
    a = np.asarray(Image.open(f"{SRC}/{model}/diff.jpg").convert("RGB")) / 255.0
    grey = (a @ np.array([.3, .6, .1]))[..., None]
    a = np.clip((grey + (a - grey) * colour) * gain, 0, 1)
    a = np.where(a > .85, .85 + (a - .85) * .4, a)
    write(name, "albedo", Image.fromarray((a * 255).astype(np.uint8)), sharp)
    write(name, "normal", Image.open(f"{SRC}/{model}/nor.jpg").convert("RGB"), sharp)
    write(name, "orm", Image.open(f"{SRC}/{model}/arm.jpg").convert("RGB"), sharp)
    print(name, a.mean((0, 1)).round(2), flush=True)


def cloth():
    """Eight bands, top to bottom: four striped ones for awnings, then four plain ones for flags and washing."""
    n = 1024
    weave = np.asarray(Image.open(f"{PROJECT}/assets/textures/fabric_albedo.webp").convert("L").resize((n, n))) / 255.0
    weave = 1 + (weave / weave.mean() - 1) * .35
    cream, red, blue = np.array([.86, .80, .68]), np.array([.62, .10, .07]), np.array([.08, .24, .44])
    green, ochre, white = np.array([.10, .34, .20]), np.array([.84, .52, .10]), np.array([.84, .84, .82])
    out = np.zeros((n, n, 3))
    stripe = (np.arange(n) * 8 // n) % 2
    for i, (p, q) in enumerate([(red, cream), (blue, cream), (green, cream), (ochre, cream), (red, red), (blue, blue), (ochre, ochre), (white, white)]):
        out[i * n // 8:(i + 1) * n // 8] = np.where(stripe[None, :, None] == 0, p, q)
    fade = np.asarray(Image.open(f"{PROJECT}/assets/textures/macro_noise.png").convert("RGB").resize((n, n))) / 255.0
    out = out * weave[..., None] * (.86 + .28 * fade[..., :1])
    write("cloth_town", "albedo", Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)), False)
    for k in ("normal", "orm"):
        write("cloth_town", k, Image.open(f"{PROJECT}/assets/textures/fabric_{k}.webp").convert("RGB"), False)


def vine():
    """Climbing plants for walls: green leaves on the left half, a flowering bougainvillea on the right."""
    n, rng = 2048, np.random.default_rng(5)
    im = Image.new("RGBA", (n, n), (70, 92, 40, 0))
    for half, (cx, count) in enumerate([(n // 4, 900), (3 * n // 4, 1100)]):
        for i in range(count):
            r = (rng.random() ** .6) * n * .23
            a = rng.random() * 6.283
            x, y = cx + np.cos(a) * r, n / 2 + np.sin(a) * r * 2.05
            flower = half == 1 and rng.random() < .68 and i > 250
            size = rng.uniform(26, 46) * (.9 if flower else 1.15)
            shade = rng.uniform(.55, 1.15) * (.55 + .6 * i / count)
            base = np.array([196, 28, 108] if flower and rng.random() < .8 else [214, 70, 140] if flower else [92, 122, 48] if rng.random() < .7 else [124, 142, 62])
            leaf = Image.new("RGBA", (int(size * 2.4),) * 2, tuple(int(v) for v in np.clip(base * shade, 0, 255)) + (0,))
            d = ImageDraw.Draw(leaf)
            m = leaf.width / 2
            pts = [(m + np.sin(t * np.pi) * size * (.62 if flower else .48) * k, m + (t * 2 - 1) * size) for k, ts in ((1, np.linspace(0, 1, 9)), (-1, np.linspace(1, 0, 9))) for t in ts]
            d.polygon(pts, fill=tuple(int(v) for v in np.clip(base * shade, 0, 255)) + (255,))
            d.polygon(pts[:9], fill=tuple(int(v) for v in np.clip(base * shade * .84, 0, 255)) + (255,))
            d.line([(m, m - size), (m, m + size)], fill=tuple(int(v) for v in np.clip(base * shade * 1.25, 0, 255)) + (255,), width=3)
            leaf = leaf.rotate(rng.uniform(0, 360), Image.BICUBIC)
            im.alpha_composite(leaf, (int(np.clip(x - m, 0, n - leaf.width)), int(np.clip(y - m, 0, n - leaf.width))))
    im = im.resize((1024, 1024), Image.LANCZOS)
    a = np.asarray(im).copy()
    a[..., :3][a[..., 3] < 8] = [84, 84, 50]
    Image.fromarray(a).save(f"{PROJECT}/assets/textures/vine_albedo.webp", quality=90, method=4, exact=True)
    Image.new("RGB", (64, 64), (128, 128, 255)).save(f"{PROJECT}/assets/textures/vine_normal.webp")
    Image.new("RGB", (64, 64), (255, 165, 0)).save(f"{PROJECT}/assets/textures/vine_orm.webp")
    for k in ("albedo", "normal", "orm"):
        params = open(f"{PROJECT}/assets/textures/fern_{k}.webp.import").read().split("[params]")[1]
        open(f"{PROJECT}/assets/textures/vine_{k}.webp.import", "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + params)


ONLY = sys.argv[2:] or list(SETS) + ["cloth", "vine"]
list(ThreadPoolExecutor(8).map(fetch, [SETS[n][0] for n in ONLY if n in SETS]))
for n in ONLY:
    make(n) if n in SETS else globals()[n]()
