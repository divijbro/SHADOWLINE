"""Repaints Poly Haven's blue barrel_03 (CC0) as the red fuel barrel, with worn hazard stripes round the middle.
Run from Mac/Project: python3 tools/assets/fuel_barrel.py"""
import os
import numpy as np
from PIL import Image

for folder in ("assets/textures", "assets/textures_hd"):
    source = f"{folder}/ph_barrel_03_albedo.webp"
    if not os.path.exists(source):
        continue
    a = np.asarray(Image.open(source).convert("RGB")).astype(np.float32) / 255
    h, w, _ = a.shape
    blue = np.clip((a[..., 2] - a[..., 0] - 0.10) / 0.10, 0, 1)[..., None]
    light = a @ np.array([0.3, 0.59, 0.11])
    # How much lighter or darker than plain paint each spot is: scratches and dirt survive the new colour.
    wear = np.clip(light / np.median(light[blue[..., 0] > 0.9]), 0, 2.2)[..., None]
    rng = np.random.default_rng(3)

    def noise(n):
        spots = Image.fromarray((rng.random((n, n)) * 255).astype("uint8"))
        return np.asarray(spots.resize((w, h), Image.BICUBIC)).astype(np.float32) / 255

    n = noise(6) * 0.4 + noise(18) * 0.35 + noise(60) * 0.25
    red = np.array([0.50, 0.055, 0.04]) * wear**1.5 * (0.78 + 0.44 * n)[..., None]
    # The texture's x runs up the drum, so this strip is a ring round it.
    x, y = np.meshgrid(np.arange(w) / w * 512, np.arange(h) / h * 512)
    band = (x > 88) & (x < 132) & ~((noise(90) * 0.6 + noise(220) * 0.4) > 0.72)
    stripe = ((x + y) % 64 < 32)[..., None]
    hazard = np.where(stripe, np.array([0.80, 0.52, 0.06]), np.array([0.045] * 3)) * np.clip(wear, 0.4, 1.4) * (0.75 + 0.4 * n)[..., None]
    paint = np.where(band[..., None], hazard, red)
    rust = (np.clip((n - 0.60) / 0.06, 0, 1) * np.clip((noise(120) - 0.35) * 3, 0, 1))[..., None] * 0.8
    paint = paint * (1 - rust) + np.array([0.20, 0.095, 0.045]) * (0.7 + 0.6 * noise(200))[..., None] * rust
    out = a * (1 - blue) + paint * blue
    Image.fromarray((np.clip(out, 0, 1) * 255).astype("uint8")).save(f"{folder}/fuel_barrel_albedo.webp", quality=92)
