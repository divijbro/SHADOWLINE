"""Draws the sawn end of a log: growth rings, drying cracks and a rim of bark. Usage: python3 log_end.py OUT.webp"""
import sys
import numpy as np
from PIL import Image, ImageFilter

N = 512
rng = np.random.default_rng(5)
y, x = np.mgrid[0:N, 0:N] / (N / 2) - 1
x, y = x + 0.05, y - 0.04  # The heart of a tree is never quite in the middle.
r0 = np.hypot(x - 0.05, y + 0.04)
a = np.arctan2(y, x)
wob = sum(rng.normal() * 0.02 / k * np.sin(k * a + rng.uniform(0, 6.3)) for k in range(1, 7))
r = np.hypot(x, y) * (1 + wob)
steps = np.cumsum(rng.uniform(0.018, 0.045, 60))
ring = np.interp(r, np.r_[0, steps], np.arange(61))
late = (ring % 1) ** 3
wood = np.array([0.78, 0.60, 0.39]) * (1 - 0.30 * late[..., None])
wood = wood * (1 - 0.22 * np.clip(1 - r / 0.45, 0, 1)[..., None] * np.array([0.6, 1.0, 1.3]))
def soft(scale):
    im = Image.fromarray((rng.random((N // scale, N // scale)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
    return np.asarray(im, float) / 255 - 0.5
wood *= (1 + 0.10 * soft(4) + 0.22 * soft(48))[..., None]
# Marks of the saw run straight across.
wood *= (1 + 0.05 * np.sin((x * 0.3 + y) * 90 + 3 * soft(32)))[..., None]
for _ in range(9):
    at, reach = rng.uniform(-np.pi, np.pi), rng.uniform(0.35, 0.95)
    off = np.abs((a - at + 0.05 * np.sin(r * 14) + np.pi) % (2 * np.pi) - np.pi) * r
    crack = np.clip(1 - off / (0.012 * np.clip(1 - r / reach, 0, 1) ** 0.6 + 1e-4), 0, 1) * (r < reach)
    wood *= (1 - 0.75 * crack)[..., None]
bark = np.clip((r0 - 0.885 + 0.03 * soft(16)) * 40, 0, 1)[..., None]
wood = wood * (1 - bark) + np.array([0.20, 0.145, 0.105]) * (1 + 0.8 * soft(6))[..., None] * bark
Image.fromarray((np.clip(wood, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)).save(sys.argv[1], quality=88)
