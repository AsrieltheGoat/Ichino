"""Package the same artwork used by IchinoLogo for each platform."""

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ANDROID_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
WINDOWS_SIZES = [16, 24, 32, 48, 64, 128, 256]


def apple_icons(platform):
    folder = ROOT / platform / "Runner/Assets.xcassets/AppIcon.appiconset"
    catalog = json.loads((folder / "Contents.json").read_text(encoding="utf-8"))
    sizes = {}
    for entry in catalog["images"]:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].removesuffix("x"))
        sizes[folder / entry["filename"]] = round(points * scale)
    return sizes


def main():
    android = ROOT / "android/app/src/main/res"
    icons = {
        android / f"mipmap-{density}/ic_launcher.png": size
        for density, size in ANDROID_SIZES.items()
    }
    icons.update(apple_icons("ios"))
    icons.update(apple_icons("macos"))

    with Image.open(ROOT / "assets/icon/ichino_icon.png") as source:
        if source.width != source.height:
            raise ValueError("The app icon must be square")
        artwork = source.convert("RGB")
        for path, size in icons.items():
            artwork.resize((size, size), Image.Resampling.LANCZOS).save(path)
        artwork.convert("RGBA").save(
            ROOT / "windows/runner/resources/app_icon.ico",
            sizes=[(size, size) for size in WINDOWS_SIZES],
        )


if __name__ == "__main__":
    main()
