"""Joins the pictures of tests/bake_outside.gd into one that goes all the way round, with a clear sky.
Usage: python3 outside.py FOLDER OUT.webp"""
import sys
import numpy as np
from PIL import Image

W, H = 4096, 768
LOW, HIGH = np.radians(-12.0), np.radians(48.0)
folder, out = sys.argv[1:3]
views = []
for i in range(8):
    dark, light = (np.asarray(Image.open(f"{folder}/{i}_{k}.png").convert("RGB"), np.float32) / 255 for k in (0, 1))
    alpha = np.clip(1.0 - (light - dark).mean(2), 0, 1)
    views.append(np.dstack([dark, alpha]))
size = views[0].shape[0]
az = (np.arange(W) + 0.5) / W * 2 * np.pi
el = HIGH - (np.arange(H) + 0.5) / H * (HIGH - LOW)
az, el = np.meshgrid(az, el)
total = np.zeros((H, W, 4), np.float32)
weight = np.zeros((H, W, 1), np.float32)
f = size / 2 / np.tan(np.radians(75.0) / 2)
pitch = np.radians(14.0)
for i, v in enumerate(views):
    # Right, up and forward of each camera. Azimuth 0 looks north (-z) and grows to the east.
    a = az - i * np.pi / 4
    x, y, z = np.cos(el) * np.sin(a), np.sin(el), np.cos(el) * np.cos(a)
    up = y * np.cos(pitch) - z * np.sin(pitch)
    fwd = z * np.cos(pitch) + y * np.sin(pitch)
    ok = fwd > 0.2
    px = np.where(ok, size / 2 + f * x / np.where(ok, fwd, 1), -9)
    py = np.where(ok, size / 2 - f * up / np.where(ok, fwd, 1), -9)
    ok &= (px > 1) & (px < size - 2) & (py > 1) & (py < size - 2)
    x0, y0 = np.clip(px.astype(int), 0, size - 2), np.clip(py.astype(int), 0, size - 2)
    fx, fy = (px - x0)[..., None], (py - y0)[..., None]
    s = (v[y0, x0] * (1 - fx) + v[y0, x0 + 1] * fx) * (1 - fy) + (v[y0 + 1, x0] * (1 - fx) + v[y0 + 1, x0 + 1] * fx) * fy
    turn = np.abs((a + np.pi) % (2 * np.pi) - np.pi)
    w = (np.clip((np.radians(27.0) - turn) / np.radians(9.0), 0.0, 1.0) * ok)[..., None]
    total += s * w
    weight += w
assert weight.min() > 0, "a part of the circle was not photographed"
img = total / weight
rgb = np.clip(img[..., :3] / np.maximum(img[..., 3:], 0.05), 0, 1)
# Under the clear sky the colour of the ridge goes on, so that its edge has no dark line.
for x in range(W):
    solid = np.argmax(img[:, x, 3] > 0.9)
    rgb[:solid, x] = rgb[solid, x]
Image.fromarray((np.dstack([rgb, img[..., 3]]) * 255).astype(np.uint8)).save(out, quality=88)
