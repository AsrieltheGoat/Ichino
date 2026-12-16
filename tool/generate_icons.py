from PIL import Image, ImageDraw

S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
px = img.load()
for y in range(S):
    for x in range(S):
        t = (x + y) / (2 * S)
        r = int(31 + (92 - 31) * t)
        g = int(75 + (130 - 75) * t)
        b = 255
        px[x, y] = (r, g, b, 255)
draw = ImageDraw.Draw(img)
ink = (29, 25, 22, 255)
def rr(x0, y0, x1, y1, radius):
    draw.rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=ink)
rr(205, 276, 635, 420, 70)
rr(205, 460, 820, 604, 70)
rr(205, 644, 535, 788, 70)
draw.ellipse([637, 641, 812, 816], fill=ink)

out = r"E:\projects\Ichino\assets\icon\ichino_icon.png"
import os
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out)

# Windows ICO
ico = r"E:\projects\Ichino\windows\runner\resources\app_icon.ico"
img.save(ico, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

# Android mipmaps
sizes = {"mipmap-mdpi": 48, "mipmap-hdpi": 72, "mipmap-xhdpi": 96, "mipmap-xxhdpi": 144, "mipmap-xxxhdpi": 192}
base = r"E:\projects\Ichino\android\app\src\main\res"
for folder, size in sizes.items():
    p = os.path.join(base, folder, "ic_launcher.png")
    if os.path.exists(p):
        img.resize((size, size), Image.Resampling.LANCZOS).save(p)

# iOS app icon set
ios = r"E:\projects\Ichino\ios\Runner\Assets.xcassets\AppIcon.appiconset"
if os.path.isdir(ios):
    for name in os.listdir(ios):
        if name.startswith("Icon-App-") and name.endswith(".png"):
            try:
                dim = int(name.split("-")[2].split("x")[0])
            except Exception:
                continue
            img.resize((dim, dim), Image.Resampling.LANCZOS).save(os.path.join(ios, name))
print("icons written")
