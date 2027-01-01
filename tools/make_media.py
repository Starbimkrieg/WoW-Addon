"""Paints every texture the addon ships (pip install numpy pillow). Usage: python3 tools/make_media.py"""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = pathlib.Path(__file__).resolve().parent.parent / "ZeppelinCommand" / "Media"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(7)


def noise(size, cells, octaves=4):
    total = np.zeros((size, size))
    for o in range(octaves):
        n = cells * 2 ** o
        grid = rng.random((n, n))
        grid = np.pad(grid, 1, mode="wrap")
        big = Image.fromarray((grid * 255).astype("uint8")).resize(
            (size * (n + 2) // n,) * 2, Image.BICUBIC)
        start = big.size[0] // (n + 2)
        total += np.asarray(big)[start:start + size, start:start + size] / 255 / 2 ** o
    total -= total.min()
    return total / total.max()


def ramp(values, colors):
    stops = np.linspace(0, 1, len(colors))
    return np.stack([np.interp(values, stops, [c[i] for c in colors]) for i in range(3)], -1)


def save(name, image):
    image.convert("RGBA").save(OUT / f"{name}.tga")  # uncompressed 32-bit


def rgb(array):
    return Image.fromarray(np.clip(array, 0, 255).astype("uint8"), "RGB")


def canvas(size=256):
    image = Image.new("RGBA", (size * 2, size * 2))
    return image, ImageDraw.Draw(image)


def finish(name, image, size=256, outline=0):
    if outline:
        alpha = image.split()[3].filter(ImageFilter.MaxFilter(outline * 2 + 1))
        back = Image.new("RGBA", image.size, (18, 14, 10, 255))
        back.putalpha(alpha)
        image = Image.alpha_composite(back, image)
    save(name, image.resize((size, size), Image.LANCZOS))


S = 128
# ---- ground
g = ramp(noise(S, 5), [(38, 58, 22), (58, 84, 30), (82, 108, 38), (112, 130, 52)])
img = rgb(g)
d = ImageDraw.Draw(img)
for _ in range(260):
    x, y = rng.integers(0, S, 2)
    c = [(96, 128, 44), (50, 78, 26), (128, 146, 62)][rng.integers(3)]
    d.line([(x, y), (x + rng.integers(-3, 4), y - rng.integers(3, 8))], fill=c)
save("grass", img)
img = rgb(ramp(noise(S, 4), [(74, 54, 32), (104, 78, 46), (130, 100, 62)]))
d = ImageDraw.Draw(img)
for _ in range(45):
    x, y, r = *rng.integers(0, S, 2), rng.integers(1, 4)
    d.ellipse([x, y, x + r * 2, y + r], fill=(146, 122, 88), outline=(70, 50, 32))
save("dirt", img)
n = noise(S, 4)
w = ramp(n, [(18, 62, 72), (26, 92, 98), (44, 126, 124)])
w[np.abs(n - 0.55) < 0.018] = (132, 196, 184)
save("water", rgb(w).filter(ImageFilter.GaussianBlur(0.7)))


def stone(rows, cols, base, mortar, moss=True):
    k = S * 4
    big = Image.fromarray((noise(S, 6) * 255).astype("uint8")).resize((k, k), Image.BICUBIC)
    tone = np.asarray(big) / 255
    img = rgb(ramp(tone, [tuple(int(c * .7) for c in base), base, tuple(min(255, int(c * 1.25)) for c in base)]))
    d = ImageDraw.Draw(img, "RGBA")
    h = k // rows
    for r in range(rows):
        off = (k // cols // 2) if r % 2 else 0
        for c in range(-1, cols + 1):
            x0, y0 = c * k // cols + off, r * h
            x1, y1 = x0 + k // cols, y0 + h
            shade = int(rng.integers(0, 46))
            d.rectangle([x0, y0, x1, y1], fill=(0, 0, 0, shade))
            d.rectangle([x0, y0, x1, y1], outline=mortar + (255,), width=10)
            d.line([(x0 + 10, y1 - 12), (x0 + 10, y0 + 10), (x1 - 12, y0 + 10)], fill=(255, 245, 210, 70), width=6)
    if moss:
        m = np.asarray(Image.fromarray((noise(S, 4) * 255).astype("uint8")).resize((k, k))) > 176
        green = Image.new("RGB", (k, k), (70, 92, 40))
        img.paste(green, mask=Image.fromarray((m * 110).astype("uint8")).filter(ImageFilter.GaussianBlur(6)))
    return img


save("stone", stone(2, 2, (136, 126, 104), (62, 56, 44)).resize((S, S), Image.LANCZOS))
save("cliff", stone(3, 2, (118, 106, 86), (48, 42, 34)).resize((S, S), Image.LANCZOS))
ruin = stone(4, 2, (142, 130, 106), (54, 48, 38))
d = ImageDraw.Draw(ruin, "RGBA")  # carved troll face: eyes, nose, tusks
dark, light = (44, 36, 28, 230), (196, 182, 146, 160)
for sx in (-1, 1):
    cx = 256 + sx * 84
    d.polygon([(cx - 46, 150), (cx + 46, 150 + sx * -24), (cx + 36, 212), (cx - 36, 212)], fill=dark)
    d.ellipse([cx - 14, 168, cx + 14, 196], fill=(206, 96, 38, 255))
    d.polygon([(256 + sx * 56, 330), (256 + sx * 96, 330), (256 + sx * 132, 226)], fill=light, outline=dark)
d.polygon([(256, 196), (222, 288), (290, 288)], outline=dark, width=10)
d.rectangle([168, 316, 344, 366], fill=dark)
for i in range(5):
    d.polygon([(178 + i * 34, 318), (204 + i * 34, 318), (191 + i * 34, 346)], fill=light)
save("ruin", ruin.resize((S, S), Image.LANCZOS))
save("earth", rgb(ramp(noise(S, 5), [(38, 28, 18), (62, 46, 28), (86, 64, 40)])))
# crate
k = 512
grain = np.asarray(Image.fromarray((noise(S, 6) * 255).astype("uint8")).resize((k, k // 8)).resize((k, k))) / 255
img = rgb(ramp(grain, [(96, 62, 30), (138, 94, 48), (168, 120, 66)]))
d = ImageDraw.Draw(img, "RGBA")
for i in range(1, 5):
    d.line([(0, i * k // 5), (k, i * k // 5)], fill=(44, 26, 12, 255), width=8)
for poly in ([(0, 70), (70, 0), (k, k - 70), (k - 70, k)],):
    d.polygon(poly, fill=(150, 104, 56, 255), outline=(52, 32, 14, 255), width=8)
for box in ([0, 0, k, 64], [0, k - 64, k, k], [0, 0, 64, k], [k - 64, 0, k, k]):
    d.rectangle(box, fill=(122, 80, 40, 255), outline=(48, 30, 14, 255), width=8)
for x in (32, k - 32):
    for y in (32, k - 32):
        d.ellipse([x - 12, y - 12, x + 12, y + 12], fill=(70, 66, 60, 255), outline=(20, 20, 20, 255))
save("crate", img.resize((S, S), Image.LANCZOS))

# ---- sprites (bottom centre of the image stands on the tile)
img, d = canvas()
d.ellipse([120, 430, 392, 506], fill=(0, 0, 0, 90))
d.rounded_rectangle([136, 170, 376, 486], 60, fill=(128, 78, 36, 255))
for i, x in enumerate(range(146, 370, 38)):
    d.rectangle([x, 196, x + 30, 470], fill=[(146, 92, 44, 255), (112, 68, 32, 255)][i % 2])
for y in (212, 318, 430):
    d.rectangle([128, y, 384, y + 24], fill=(86, 88, 92, 255), outline=(36, 36, 40, 255), width=4)
d.ellipse([146, 142, 366, 206], fill=(96, 58, 28, 255), outline=(52, 32, 16, 255), width=6)
d.polygon([(256, 246), (196, 346), (316, 346)], fill=(222, 62, 30, 255), outline=(60, 12, 6, 255), width=6)
d.text((256, 318), "!", fill=(255, 226, 120, 255), anchor="mm", font_size=72)
d.line([(256, 172), (286, 120), (330, 110)], fill=(214, 190, 140, 255), width=10)
d.ellipse([318, 94, 346, 122], fill=(255, 190, 60, 255))
finish("keg", img, outline=5)
img, d = canvas()
d.ellipse([150, 462, 362, 510], fill=(0, 0, 0, 90))
for i in range(13):
    y0, x = 484 - i * 25, 256 + 22 * np.sin(i / 5)
    w = 31 - i
    d.polygon([(x - w, y0), (x + w, y0), (x + w - 5, y0 - 27), (x - w + 5, y0 - 27)],
              fill=[(122, 88, 50, 255), (98, 70, 40, 255)][i % 2], outline=(52, 36, 20, 255))
for step, (shade, count, length) in enumerate([((34, 66, 26), 9, 236), ((54, 96, 34), 8, 210), ((88, 132, 48), 6, 160)]):
    for i in range(count):
        a = np.pi * (i + 0.5 * (step % 2)) / (count - 1) * 1.16 - 0.25
        pts = [(268 + np.cos(a) * length * t, 168 - np.sin(a) * length * t * 0.62 + 170 * t * t) for t in np.linspace(0, 1, 9)]
        pts = [(x, max(4, y)) for x, y in pts]
        wid = [3, 18, 26, 29, 28, 24, 18, 10, 1]
        d.polygon([(x, y - w) for (x, y), w in zip(pts, wid)] + [(x, y + w) for (x, y), w in reversed(list(zip(pts, wid)))],
                  fill=shade + (255,))
        d.line(pts, fill=tuple(c + 34 for c in shade) + (255,), width=5)
for x, y in ((246, 178), (284, 184), (264, 200)):
    d.ellipse([x - 17, y - 17, x + 17, y + 17], fill=(104, 66, 32, 255), outline=(46, 28, 14, 255), width=4)
finish("palm", img, outline=4)
for f in (1, 2):
    img, d = canvas(128)
    for color, scale in (((214, 62, 14, 210), 1.0), ((250, 138, 26, 235), 0.72), ((255, 224, 116, 255), 0.42)):
        for i, (x, h) in enumerate(((62, 120), (108, 190), (150, 226), (196, 150))):
            h = h * scale * (1.12 if (i + f) % 2 else 0.84)
            w, lean = 40 * scale + 4, 14 * (1 if (i + f) % 2 else -1)
            d.polygon([(x - w, 244), (x - w * .8, 244 - h * .35), (x + lean, 244 - h), (x + w * .8, 244 - h * .35), (x + w, 244)], fill=color)
            d.ellipse([x - w, 222, x + w, 254], fill=color)
    finish(f"fire{f}", img.filter(ImageFilter.GaussianBlur(3)), 128)

# ---- overlays: white, tinted in game
def radial(size, fn):
    y, x = np.mgrid[0:size, 0:size]
    r = np.hypot(x - size / 2 + .5, y - size / 2 + .5) / (size / 2)
    a = np.clip(fn(r), 0, 1) * 255
    return Image.fromarray(np.dstack([np.full((size, size, 3), 255), a]).astype("uint8"), "RGBA")


save("glow", radial(128, lambda r: np.clip(1 - r, 0, 1) ** 1.8))
save("ring", radial(128, lambda r: np.exp(-((r - .8) / .07) ** 2) + .18 * (r < .8)))
save("dot", radial(64, lambda r: (1 - r) * 8 * (r < 1)))
y, x = np.mgrid[0:128, 0:128]
edge = np.minimum.reduce([x, y, 127 - x, 127 - y])
a = np.where(edge < 4, 30, np.where(edge < 9, 255, 60 + 70 * np.exp(-(edge - 9) / 14)))
save("tile", Image.fromarray(np.dstack([np.full((128, 128, 3), 255), a]).astype("uint8"), "RGBA"))
img, d = canvas(128)
d.ellipse([16, 16, 240, 240], outline=(255, 255, 255, 255), width=10)
d.ellipse([56, 56, 200, 200], outline=(255, 255, 255, 220), width=6)
p = [(128 + 104 * np.sin(i * 2.5133), 128 - 104 * np.cos(i * 2.5133)) for i in range(5)]
d.polygon(p, outline=(255, 255, 255, 255), width=8)
finish("rune", img, 128)
for name, full in (("shield_half", False), ("shield_full", True)):
    img, d = canvas(64)
    shape = [(64, 6), (114, 22), (108, 78), (64, 122), (20, 78), (14, 22)]
    d.polygon(shape, fill=(20, 26, 34, 225))
    inner = [(64, 18), (103, 30), (98, 73), (64, 108), (30, 73), (25, 30)]
    d.polygon(inner if full else [(64, 18), (64, 108), (30, 73), (25, 30)], fill=(255, 255, 255, 255))
    d.polygon(shape, outline=(255, 255, 255, 255), width=6)
    finish(name, img, 64)
img, d = canvas(64)
d.rectangle([8, 58, 96, 70], fill=(224, 200, 150, 255))
d.polygon([(124, 64), (88, 44), (88, 84)], fill=(230, 232, 236, 255))
d.polygon([(4, 40), (30, 58), (30, 70), (4, 88)], fill=(196, 60, 44, 255))
finish("arrow", img, 64, outline=2)
# backdrop: dusk over the jungle
k = 512
yy, xx = np.mgrid[0:k, 0:k] / k
sky = ramp(yy, [(16, 30, 40), (26, 46, 48), (22, 36, 28), (8, 14, 10)])
v = 1 - 0.65 * np.clip(np.hypot(xx - .5, yy - .5) * 1.3, 0, 1) ** 2
mist = np.asarray(Image.fromarray((noise(S, 3) * 255).astype("uint8")).resize((k, k), Image.BICUBIC)) / 255
save("backdrop", rgb(sky * v[..., None] * (0.75 + 0.5 * mist[..., None])))
print(sorted(p.name for p in OUT.iterdir()), sum(p.stat().st_size for p in OUT.iterdir()) // 1024, "KB")
