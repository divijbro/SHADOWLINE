"""Survey charts for the walls of the lodge and the boathouses, drawn from the real ground of their maps.

Usage: python3 charts.py LAKE.bin YARD.bin OUT.webp
Each .bin holds heights as 32-bit floats: 161 rows (z from -44, every 0.5 m) of 201 (x from -50).
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 1024
M = 52                     # margin
W = S - 2 * M              # picture width for 100 m
K = W / 100.0
H = int(80 * K)
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"


def px(x, z):
    return M + (x + 50) * K, M + (z + 44) * K


def chart(path, title, note, water, step, seed):
    h = np.fromfile(path, "<f4").reshape(161, 201)
    img = Image.fromarray(h).resize((W, H), Image.BICUBIC)
    h = np.asarray(img)
    rng = np.random.default_rng(seed)
    paper = np.ones((S, S, 3)) * [226, 213, 182]
    blot = np.asarray(Image.fromarray(rng.random((9, 9)).astype("f4")).resize((S, S), Image.BICUBIC))
    paper *= (0.90 + 0.14 * blot)[..., None]
    paper += rng.normal(0, 2.5, (S, S, 1))
    area = paper[M:M + H, M:M + W]
    gz, gx = np.gradient(h)
    area *= np.clip(1.0 - (gx + gz) * 1.2, 0.86, 1.06)[..., None]
    if water is not None:
        wet = h < water
        deep = np.clip((water - h) / 2.5, 0, 1)
        area[wet] = (area * (np.array([0.70, 0.86, 0.93]) - 0.22 * deep[..., None]))[wet]
    levels = np.concatenate([np.arange(np.floor(h.min() / step) * step, 1.0, step), np.arange(1.0, h.max(), 1.0)])
    for i, lv in enumerate(levels):
        up = h > lv
        edge = (up != np.roll(up, 1, 0)) | (up != np.roll(up, 1, 1))
        edge[0] = edge[:, 0] = False
        if i % 5 == 0:
            edge |= np.roll(edge, 1, 0)
        area[edge] = area[edge] * 0.45 + np.array([120, 78, 44]) * 0.55
    if water is not None:
        edge = wet != np.roll(wet, 1, 0)
        edge |= wet != np.roll(wet, 1, 1)
        edge[0] = edge[:, 0] = False
        edge |= np.roll(edge, 1, 0) | np.roll(edge, 1, 1)
        area[edge] = [40, 78, 104]
    im = Image.fromarray(np.clip(paper, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    ink = (52, 40, 32)
    for g in range(-40, 50, 20):
        d.line([px(g, -44), px(g, 36)], fill=(150, 130, 102), width=1)
        if g < 36:
            d.line([px(-50, g), px(50, g)], fill=(150, 130, 102), width=1)
    dz = 6 if water is not None else 0
    for x in (-28, 16):
        d.rectangle([px(x, -10 + dz), px(x + 12, 10 + dz)], fill=(158, 62, 44), outline=ink, width=3)
    d.rectangle([M, M, M + W, M + H], outline=ink, width=4)
    d.rectangle([M - 12, M - 12, M + W + 12, S - 26], outline=ink, width=2)
    d.text((M + 8, M + H + 22), title, font=ImageFont.truetype(SERIF, 54), fill=ink)
    d.text((M + 10, M + H + 90), note, font=ImageFont.truetype(SERIF, 26), fill=ink)
    # Scale bar of twenty metres, and north.
    x0, y0 = M + W - 20 * K - 90, M + H + 70
    for i in range(4):
        d.rectangle([x0 + i * 5 * K, y0, x0 + (i + 1) * 5 * K, y0 + 14], fill=ink if i % 2 == 0 else None, outline=ink, width=2)
    d.text((x0, y0 + 24), "20 m", font=ImageFont.truetype(SERIF, 24), fill=ink)
    nx, ny = M + W - 36, M + H + 28
    d.polygon([(nx, ny), (nx - 16, ny + 62), (nx, ny + 46), (nx + 16, ny + 62)], fill=ink)
    d.text((nx - 11, ny + 66), "N", font=ImageFont.truetype(SERIF, 28), fill=ink)
    # Folds.
    a = np.asarray(im).astype("f4")
    for f in (S // 3, 2 * S // 3):
        a[:, f - 1:f + 1] *= 0.86
        a[:, f + 1:f + 3] *= 1.06
    a[S // 2 - 1:S // 2 + 1] *= 0.86
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.6))


if __name__ == "__main__":
    lake, yard, out = sys.argv[1:4]
    sheet = Image.new("RGB", (2 * S, S))
    level = float(sys.argv[4]) if len(sys.argv) > 4 else -0.35
    sheet.paste(chart(lake, "STILLWATER", "Depths and landings", level, 0.25, 3), (0, 0))
    sheet.paste(chart(yard, "SWITCHYARD", "Station and approaches", None, 0.25, 7), (S, 0))
    sheet.save(out, quality=88)
