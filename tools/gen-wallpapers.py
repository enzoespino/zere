#!/usr/bin/env python3
"""Project Zere · procedural wallpaper generator.

Renders soft mesh-gradient wallpapers (blurred color blobs over a dark base,
plus light grain). Fully deterministic: same script, same images.
Usage: python3 tools/gen-wallpapers.py [output_dir]
Needs: pillow, numpy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 2560, 1440
SW, SH = 640, 360  # render small, upscale smoothly (gradients are low-frequency)

# name: (base color, [(x, y, radius, color), ...]) with x,y,radius in 0..1 of width/height
PALETTES = {
    "aurora": ("#07131a", [(0.20, 0.30, 0.55, "#1fd6a0"), (0.75, 0.25, 0.50, "#3b82f6"),
                           (0.55, 0.85, 0.60, "#7c3aed"), (0.05, 0.95, 0.40, "#0ea5a4")]),
    "dusk": ("#140a1f", [(0.15, 0.20, 0.55, "#f97316"), (0.70, 0.35, 0.55, "#db2777"),
                         (0.90, 0.90, 0.60, "#4c1d95"), (0.30, 0.95, 0.45, "#fb7185")]),
    "ocean": ("#04101f", [(0.80, 0.15, 0.50, "#38bdf8"), (0.25, 0.45, 0.60, "#1d4ed8"),
                          (0.60, 0.90, 0.55, "#0891b2"), (0.05, 0.05, 0.40, "#312e81")]),
    "ember": ("#14070a", [(0.25, 0.80, 0.60, "#ef4444"), (0.75, 0.60, 0.55, "#f59e0b"),
                          (0.55, 0.10, 0.50, "#9f1239"), (0.95, 0.05, 0.35, "#7c2d12")]),
    "forest": ("#06140d", [(0.30, 0.25, 0.55, "#16a34a"), (0.80, 0.55, 0.55, "#0f766e"),
                           (0.40, 0.95, 0.55, "#65a30d"), (0.95, 0.05, 0.40, "#134e4a")]),
    "orchid": ("#120a1c", [(0.20, 0.70, 0.55, "#c026d3"), (0.80, 0.25, 0.55, "#6366f1"),
                           (0.60, 0.95, 0.50, "#ec4899"), (0.50, 0.05, 0.40, "#7e22ce")]),
}


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32)


def render(base, blobs, seed):
    yy, xx = np.mgrid[0:SH, 0:SW].astype(np.float32)
    xx /= SW
    yy /= SH
    aspect = SW / SH
    img = np.tile(hex_rgb(base), (SH, SW, 1))
    for (bx, by, r, color) in blobs:
        d2 = ((xx - bx) * aspect) ** 2 + (yy - by) ** 2
        w = np.exp(-d2 / (2 * (r * 0.55) ** 2))[..., None]  # gaussian falloff
        img = img * (1 - 0.85 * w) + hex_rgb(color) * 0.85 * w
    # gentle vignette keeps the edges dark
    v = 1 - 0.35 * (((xx - 0.5) * 1.2) ** 2 + (yy - 0.5) ** 2)
    img *= np.clip(v, 0.5, 1)[..., None]
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    # light grain, which also hides banding
    rng = np.random.default_rng(seed)
    arr = np.asarray(out).astype(np.float32)
    arr += rng.normal(0, 1.6, (H, W, 1)).astype(np.float32)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def main():
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "wallpapers"
    out_dir.mkdir(parents=True, exist_ok=True)
    for i, (name, (base, blobs)) in enumerate(PALETTES.items()):
        path = out_dir / f"{name}.jpg"
        render(base, blobs, seed=i + 1).save(path, quality=88, optimize=True)
        print(f"{path} ({path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
