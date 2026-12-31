#!/usr/bin/env python3
"""Draws assets/textures/smoke_puff.png: one billow of thick smoke, lit from above. Our own work, no source picture."""
import pathlib
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 512
rng = np.random.default_rng(9)
y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1


def noise(first, octaves, billow=False):
    """Soft noise from coarse to fine. Billowed noise has round tops and narrow folds, as smoke does."""
    total, weight, sum_ = np.zeros((N, N)), 1.0, 0.0
    for o in range(octaves):
        cells = first * 2 ** o
        grid = rng.random((cells + 3, cells + 3)) * 2 - 1
        at = [(y + 1) / 2 * cells + 1, (x + 1) / 2 * cells + 1]
        layer = map_coordinates(grid, at, order=3, mode="nearest")
        total += (np.abs(layer) * 2 - 0.6 if billow else layer) * weight
        sum_ += weight
        weight *= 0.52
    return total / sum_


wx, wy = noise(3, 4), noise(3, 4)
rough = noise(3, 4, True)
at = [np.clip((y + wy * 0.16 + 1) / 2 * (N - 1), 0, N - 1), np.clip((x + wx * 0.16 + 1) / 2 * (N - 1), 0, N - 1)]
rough = map_coordinates(rough, at, order=1)
r = np.hypot(x, y)
dome = np.sqrt(np.clip(1 - r * r, 0, 1))
h = gaussian_filter(dome * 0.9 + rough * 0.26, 11.0)
gy, gx = np.gradient(h, 2 / N)
n = np.dstack([-gx, -gy, np.full_like(h, 2.6)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
light = np.array([-0.35, -0.75, 0.6])
shade = 0.70 + 0.28 * np.clip(n @ (light / np.linalg.norm(light)), -0.3, 1) + 0.07 * rough
edge = np.clip((0.80 - r + rough * 0.22 + wx * 0.16) / 0.34, 0, 1)
alpha = edge * edge * (3 - 2 * edge) * np.clip((0.99 - r) / 0.1, 0, 1)
g = np.clip(shade, 0, 1) * 255
out = np.dstack([g, g, g, alpha * 255]).astype(np.uint8)
Image.fromarray(out, "RGBA").save(pathlib.Path(__file__).parents[2] / "assets/textures/smoke_puff.png")
