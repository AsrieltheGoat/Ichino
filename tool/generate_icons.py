"""Resize the IchinoLogo artwork for Android launcher densities."""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ANDROID_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def main():
    android = ROOT / "android/app/src/main/res"
    with Image.open(ROOT / "assets/icon/ichino_icon.png") as source:
        if source.width != source.height:
            raise ValueError("The app icon must be square")
        artwork = source.convert("RGB")
        for density, size in ANDROID_SIZES.items():
            path = android / f"mipmap-{density}/ic_launcher.png"
            artwork.resize((size, size), Image.Resampling.LANCZOS).save(path)


if __name__ == "__main__":
    main()
