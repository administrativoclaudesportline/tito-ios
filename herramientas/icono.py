"""Dibuja el icono de Tito (1024x1024) durante la compilación."""
import os
from PIL import Image, ImageDraw, ImageFilter

S = 1024; k = 4; W = S * k
img = Image.new("RGB", (W, W))
d = ImageDraw.Draw(img)
for y in range(W):
    t = y / W
    d.line([(0, y), (W, y)], fill=(int(10 + 18 * t), int(16 + 30 * t), int(34 + 40 * t)))
halo = Image.new("L", (W, W), 0)
ImageDraw.Draw(halo).ellipse([W * 0.12, W * 0.14, W * 0.88, W * 0.92], fill=120)
halo = halo.filter(ImageFilter.GaussianBlur(W * 0.08))
menta = Image.new("RGB", (W, W), (94, 242, 219))
img = Image.composite(menta, img, halo.point(lambda v: int(v * 0.45)))
sh = Image.new("L", (W, W), 0)
ImageDraw.Draw(sh).rounded_rectangle([W * 0.2, W * 0.24, W * 0.8, W * 0.86], radius=W * 0.17, fill=170)
sh = sh.filter(ImageFilter.GaussianBlur(W * 0.03))
img = Image.composite(Image.new("RGB", (W, W), (0, 0, 0)), img, sh.point(lambda v: int(v * 0.6)))
cuerpo = Image.new("RGB", (W, W)); cd = ImageDraw.Draw(cuerpo)
for y in range(W):
    v = int(255 - 38 * y / W); cd.line([(0, y), (W, y)], fill=(v, v, min(255, v + 4)))
m = Image.new("L", (W, W), 0)
ImageDraw.Draw(m).rounded_rectangle([W * 0.19, W * 0.2, W * 0.81, W * 0.82], radius=W * 0.18, fill=255)
img.paste(cuerpo, (0, 0), m)
pant = Image.new("RGB", (W, W)); pd = ImageDraw.Draw(pant)
for y in range(W):
    t = y / W; pd.line([(0, y), (W, y)], fill=(int(12 + 10 * t), int(22 + 22 * t), int(34 + 28 * t)))
m2 = Image.new("L", (W, W), 0)
ImageDraw.Draw(m2).rounded_rectangle([W * 0.26, W * 0.29, W * 0.74, W * 0.64], radius=W * 0.1, fill=255)
img.paste(pant, (0, 0), m2)
glow = Image.new("L", (W, W), 0); g = ImageDraw.Draw(glow)
for (x, y) in [(W * 0.395, W * 0.445), (W * 0.605, W * 0.445)]:
    g.rounded_rectangle([x - W * 0.032, y - W * 0.062, x + W * 0.032, y + W * 0.062], radius=W * 0.032, fill=255)
g.chord([W * 0.44, W * 0.50, W * 0.56, W * 0.60], 0, 180, fill=255)
gb = glow.filter(ImageFilter.GaussianBlur(W * 0.02))
img = Image.composite(menta, img, gb.point(lambda v: int(v * 0.7)))
img = Image.composite(menta, img, glow)
d = ImageDraw.Draw(img)
for x in (W * 0.31, W * 0.69):
    d.ellipse([x - W * 0.035, W * 0.651, x + W * 0.035, W * 0.679], fill=(250, 190, 205))
d.ellipse([W * 0.27, W * 0.225, W * 0.42, W * 0.26], fill=(255, 255, 255))
img = img.resize((S, S), Image.LANCZOS)
destino = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Tito", "Assets.xcassets", "AppIcon.appiconset", "icono.png")
img.save(destino)
print("Icono listo:", destino)
