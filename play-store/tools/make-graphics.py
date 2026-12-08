#!/usr/bin/env python3
"""Makes the Play Store icon (512x512) and feature graphic (1024x500).

    python3 -I play-store/tools/make-graphics.py

Run it after make-screenshots.sh: the feature graphic shows two of the
screenshots. Needs Pillow, and Roboto from a Flutter SDK (FLUTTER_ROOT, or
/opt/fl/flutter). The icon is the app's own launcher icon (iOS 1024x1024 art
is full-bleed, which is what Play wants: it rounds the corners itself).
"""
import os
import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont

repo = pathlib.Path(__file__).resolve().parents[2]
out = repo / "play-store" / "graphics"
shots = repo / "play-store" / "screenshots" / "phone"
out.mkdir(parents=True, exist_ok=True)

sdk = pathlib.Path(os.environ.get("FLUTTER_ROOT", "/opt/fl/flutter"))
fonts = sdk / "bin/cache/artifacts/material_fonts"


def font(weight, size):
    return ImageFont.truetype(str(fonts / f"Roboto-{weight}.ttf"), size)


# --- Icon: the app's launcher icon, 512x512 ---------------------------------
src = repo / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png"
icon = Image.open(src).convert("RGBA").resize((512, 512), Image.LANCZOS)
icon.save(out / "icon-512.png", optimize=True)

# --- Feature graphic, 1024x500 ----------------------------------------------
W, H = 1024, 500
top, bottom = (0x1A, 0x56, 0xDB), (0x0B, 0x2E, 0x86)  # the app's brand blue
bg = Image.new("RGB", (W, H))
px = bg.load()
for y in range(H):
    for x in range(W):
        t = min(1.0, max(0.0, (x * 0.45 + y * 0.9) / (W * 0.45 + H * 0.9)))
        px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(top, bottom))
canvas = bg.convert("RGBA")


def phone(shot_name, size_w):
    shot = Image.open(shots / shot_name).convert("RGB")
    h = round(size_w * shot.height / shot.width)
    shot = shot.resize((size_w, h), Image.LANCZOS)
    bezel, radius = 7, 26
    frame = Image.new("RGBA", (size_w + 2 * bezel, h + 2 * bezel), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle(
        (0, 0, frame.width - 1, frame.height - 1), radius + bezel, fill=(16, 18, 24, 255))
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.width - 1, shot.height - 1), radius, fill=255)
    frame.paste(shot, (bezel, bezel), mask)
    return frame


def place(base, img, xy, shadow=True):
    if shadow:
        sh = Image.new("RGBA", base.size, (0, 0, 0, 0))
        blob = Image.new("RGBA", img.size, (0, 0, 0, 120))
        blob.putalpha(img.getchannel("A").point(lambda a: 120 if a else 0))
        sh.paste(blob, (xy[0] + 6, xy[1] + 14), blob)
        base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))
    base.alpha_composite(img, xy)


a = phone("03-scan-code.png", 214)
b = phone("04-sending.png", 214)
place(canvas, a, (590, 56))
place(canvas, b, (806, 96))

d = ImageDraw.Draw(canvas)
d.text((56, 112), "GeniusTransfer", font=font("Bold", 62), fill="white")
d.text((58, 196), "Send files between phones", font=font("Medium", 28), fill=(225, 234, 255))
d.text((58, 232), "and computers over Wi-Fi.", font=font("Medium", 28), fill=(225, 234, 255))
d.text((58, 290), "No internet. No cloud. No cable.", font=font("Regular", 22), fill=(190, 208, 250))

chips = ["iPhone", "Android", "Mac", "Windows", "Linux"]
x, y = 58, 352
f = font("Medium", 17)
# Drawn on a separate layer and composited: ImageDraw on an RGBA image would
# overwrite the pixels (alpha included) instead of blending translucent fills.
layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
ld = ImageDraw.Draw(layer)
for chip in chips:
    w = d.textlength(chip, font=f) + 26
    ld.rounded_rectangle((x, y, x + w, y + 34), 17, fill=(255, 255, 255, 40), outline=(255, 255, 255, 120))
    x += w + 8
canvas.alpha_composite(layer)
d = ImageDraw.Draw(canvas)
x = 58
for chip in chips:
    w = d.textlength(chip, font=f) + 26
    d.text((x + 13, y + 7), chip, font=f, fill="white")
    x += w + 8

canvas.convert("RGB").save(out / "feature-graphic-1024x500.png", optimize=True)
print("wrote", sorted(p.name for p in out.iterdir()))
