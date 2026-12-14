#!/usr/bin/env python3
"""生成套件图标：ui/images/app_{size}.png 与 SPK 根目录的 PACKAGE_ICON*.PNG

图标来自仓库根目录的 icon-source.png，构建时会按各尺寸重采样生成。
"""
import os
from PIL import Image

SIZES = [16, 24, 32, 48, 64, 72, 120, 256]
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "pkg", "ui", "images")
SOURCE = os.path.join(ROOT, "icon-source.png")

os.makedirs(OUT, exist_ok=True)


def make_base():
    img = Image.open(SOURCE).convert("RGBA")
    # 补成正方形，保持比例，四周透明，避免非等比拉伸
    side = max(img.size)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(img, ((side - img.width) // 2, (side - img.height) // 2), img)
    return canvas


base = make_base()
for s in SIZES:
    base.resize((s, s), Image.LANCZOS).save(os.path.join(OUT, f"app_{s}.png"))
base.resize((72, 72), Image.LANCZOS).save(os.path.join(ROOT, "PACKAGE_ICON.PNG"))
base.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "PACKAGE_ICON_256.PNG"))
print("图标已生成:", OUT)
