"""Names and numbers painted on the containers of the port map. All of them are made up.

Usage: python3 cargo_marks.py OUT.webp
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
ROWS = ["NORDVIK LINES", "TARN & WREN", "OSTERMERE", "KESTREL CARGO", "LONGSTRAND", "SALTMARSH", "NVKU 448201 7   22G1", "OSTU 730954 2   22G1"]
S = 1024
R = S // len(ROWS)
sheet = Image.new("L", (S, S))
for i, word in enumerate(ROWS):
    big = Image.new("L", (3000, 400))
    ImageDraw.Draw(big).text((40, 40), word, font=ImageFont.truetype(FONT, 220), fill=255)
    big = big.crop(big.getbbox())
    # Stretched or squeezed to fill its strip, like stencils cut to size.
    w = min(int(big.width * (R - 24) / big.height), S - 24)
    sheet.paste(big.resize((w, R - 24), Image.LANCZOS), ((S - w) // 2, i * R + 12))
a = np.asarray(sheet).astype("f4")
rng = np.random.default_rng(5)
wear = sum(np.asarray(Image.fromarray(rng.random((n, n)).astype("f4")).resize((S, S), Image.BICUBIC)) * k for n, k in [(24, 0.5), (90, 0.3), (300, 0.2)])
a *= np.clip((0.76 - wear) * 9.0, 0, 1)
out = np.full((S, S, 4), 255, "uint8")
out[..., 3] = np.asarray(Image.fromarray(a.astype("uint8")).filter(ImageFilter.GaussianBlur(0.7)))
Image.fromarray(out).save(sys.argv[1], lossless=True, exact=True)
