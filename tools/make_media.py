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

# ---- other lands
def ground(name, colors, blades, count=260, tall=(3, 8)):
    img = rgb(ramp(noise(S, 5), colors))
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = rng.integers(0, S, 2)
        d.line([(x, y), (x + rng.integers(-3, 4), y - rng.integers(*tall))], fill=blades[rng.integers(len(blades))])
    save(name, img)


ground("sand", [(168, 134, 82), (196, 162, 104), (214, 184, 126)], [(150, 118, 72), (226, 200, 146)], 60, (1, 3))
ground("snow", [(176, 192, 210), (212, 224, 236), (240, 246, 250)], [(150, 170, 196), (252, 254, 255)], 50, (1, 3))
ground("felgrass", [(44, 50, 24), (70, 76, 30), (96, 104, 36), (130, 138, 48)], [(120, 168, 40), (70, 60, 30), (150, 190, 60)])
ground("blight", [(66, 52, 34), (96, 76, 46), (122, 98, 58)], [(146, 118, 62), (82, 62, 38), (112, 126, 58)])

img, d = canvas()
d.ellipse([150, 462, 362, 510], fill=(0, 0, 0, 90))
d.polygon([(238, 492), (274, 492), (266, 330), (246, 330)], fill=(92, 64, 38, 255), outline=(44, 28, 16, 255))
for i in range(6):
    top, wide, y = 22 + i * 62, 46 + i * 24, 118 + i * 62
    shade = [(38, 82, 50), (32, 72, 44)][i % 2]
    pts = [(256, top)]
    for k2 in range(5):
        pts += [(256 + wide * (k2 + 1) / 5, y - 14 * (k2 % 2))]
    pts += [(256 + wide * .6, y + 18), (256, y + 8), (256 - wide * .6, y + 18)]
    pts += [(256 - wide * (5 - k2) / 5, y - 14 * ((4 - k2) % 2)) for k2 in range(5)]
    d.polygon(pts, fill=shade + (255,))
    d.line([(256, top + 8), (256 - wide * .7, y - 4)], fill=(70, 122, 72, 255), width=6)
finish("pine", img, outline=4)

img, d = canvas()
d.ellipse([160, 466, 352, 508], fill=(0, 0, 0, 90))


def branch(x, y, angle, length, width, depth):
    x2, y2 = x + np.cos(angle) * length, y - np.sin(angle) * length
    d.line([(x, y), (x2, y2)], fill=(84, 70, 58, 255), width=int(width))
    d.line([(x - width * .25, y), (x2 - width * .2, y2)], fill=(122, 104, 84, 255), width=max(2, int(width * .28)))
    d.ellipse([x2 - width / 2, y2 - width / 2, x2 + width / 2, y2 + width / 2], fill=(84, 70, 58, 255))
    if depth:
        for turn in (0.55, -0.5) + ((0.05,) if depth > 2 else ()):
            branch(x2, y2, angle + turn + rng.uniform(-.14, .14), length * rng.uniform(.62, .78), width * .62, depth - 1)


branch(256, 490, np.pi / 2 + .05, 168, 46, 4)
finish("deadtree", img, outline=3)

# ---- campaign map
img, d = canvas(128)
d.ellipse([14, 44, 242, 138], fill=(150, 60, 40, 255), outline=(40, 18, 12, 255), width=5)
for x in (62, 104, 150, 192):
    d.arc([x - 16, 44, x + 16, 138], 90, 270, fill=(206, 164, 92, 255), width=5)
d.polygon([(224, 74), (252, 50), (252, 132), (224, 108)], fill=(190, 140, 70, 255), outline=(40, 18, 12, 255))
for x in (84, 168):
    d.line([(x, 132), (x + (6 if x < 128 else -6), 172)], fill=(60, 44, 28, 255), width=5)
d.polygon([(66, 166), (190, 166), (172, 206), (84, 206)], fill=(122, 82, 44, 255), outline=(40, 24, 12, 255))
d.rectangle([98, 174, 112, 188], fill=(255, 214, 110, 255))
d.rectangle([140, 174, 154, 188], fill=(255, 214, 110, 255))
finish("zeppelin", img, 128, outline=3)
img, d = canvas(64)
d.polygon([(64, 6), (122, 64), (64, 122), (6, 64)], fill=(255, 255, 255, 255), outline=(20, 10, 8, 255))
d.polygon([(64, 24), (104, 64), (64, 104), (24, 64)], fill=(60, 10, 8, 255))
d.rounded_rectangle([57, 38, 71, 74], 5, fill=(255, 255, 255, 255))
d.ellipse([56, 80, 72, 96], fill=(255, 255, 255, 255))
finish("threat", img, 64, outline=2)
# parchment stand-in for when the client gives no world map
k = 512
paper = ramp(np.asarray(Image.fromarray((noise(S, 4) * 255).astype("uint8")).resize((k, k), Image.BICUBIC)) / 255,
             [(150, 122, 80), (186, 156, 108), (208, 180, 132)])
coast = np.asarray(Image.fromarray((noise(S, 4) * 255).astype("uint8")).resize((k, k), Image.BICUBIC)) / 255
yy, xx = np.mgrid[0:k, 0:k] / k
land = np.minimum(np.hypot((xx - .24) / .15, (yy - .52) / .42), np.hypot((xx - .84) / .13, (yy - .54) / .44)) + (coast - .5) * .5
paper[land > 1] = paper[land > 1] * (0.55, 0.62, 0.66)
paper[np.abs(land - 1) < .03] = (70, 48, 28)
save("parchment", rgb(paper))
# ---- the guild hall
k = 512
def boards(colors, count, upright=False, gap=6):
    grain = np.asarray(Image.fromarray((noise(S, 6) * 255).astype("uint8")).resize((k, k // 10)).resize((k, k))) / 255
    img = rgb(ramp(grain, colors))
    d = ImageDraw.Draw(img, "RGBA")
    for i in range(count):
        y0, y1 = i * k // count, (i + 1) * k // count
        d.rectangle([0, y0, k, y1], fill=(0, 0, 0, int(rng.integers(0, 54))))
        d.line([(0, y0), (k, y0)], fill=(26, 15, 8, 255), width=gap)
        x = int(rng.integers(60, k - 60))
        d.line([(x, y0), (x, y1)], fill=(26, 15, 8, 255), width=gap)
        for dx in (-14, 14):
            d.ellipse([x + dx - 4, (y0 + y1) // 2 - 4, x + dx + 4, (y0 + y1) // 2 + 4], fill=(30, 22, 16, 255))
    return img.rotate(90) if upright else img


save("planks", boards([(84, 54, 30), (116, 78, 44), (140, 98, 58)], 4).resize((S, S), Image.LANCZOS))
wall = boards([(62, 40, 24), (88, 58, 34), (108, 74, 44)], 6, True)
d = ImageDraw.Draw(wall, "RGBA")
for y in (0, k - 70):
    d.rectangle([0, y, k, y + 70], fill=(64, 40, 22, 255), outline=(24, 14, 8, 255), width=8)
d.rectangle([0, 0, 38, k], fill=(74, 46, 26, 255), outline=(24, 14, 8, 255), width=6)
save("timber", wall.resize((S, S), Image.LANCZOS))
bed = Image.new("RGB", (k, k), (150, 40, 34))
d = ImageDraw.Draw(bed)
d.rectangle([0, 0, k, 150], fill=(226, 216, 196))
d.rectangle([60, 26, k - 60, 122], fill=(246, 240, 226), outline=(150, 138, 116), width=6)
d.rectangle([0, 150, k, 188], fill=(232, 196, 110))
d.rectangle([0, 0, k - 1, k - 1], outline=(70, 24, 18), width=12)
save("bed", bed.resize((S, S), Image.LANCZOS))
table = rgb(paper).resize((k, k))
d = ImageDraw.Draw(table)
d.line([(70, 420), (160, 330), (250, 350), (330, 220), (430, 130)], fill=(150, 30, 22), width=14)
d.line([(400, 100), (460, 160)], fill=(150, 30, 22), width=16)
d.line([(460, 100), (400, 160)], fill=(150, 30, 22), width=16)
d.rectangle([0, 0, k - 1, k - 1], outline=(70, 44, 24), width=34)
save("wartable", table.resize((S, S), Image.LANCZOS))

INK = (30, 20, 12, 255)
img, d = canvas()  # treasure chest
d.ellipse([70, 430, 442, 506], fill=(0, 0, 0, 90))
d.rectangle([90, 300, 422, 484], fill=(122, 76, 36, 255), outline=INK, width=6)
d.pieslice([90, 130, 422, 400], 180, 360, fill=(98, 60, 28, 255), outline=INK, width=6)
d.ellipse([104, 236, 408, 326], fill=(232, 178, 48, 255), outline=INK, width=6)
for i in range(26):
    x, y = 126 + int(rng.integers(0, 260)), 226 + int(rng.integers(0, 62))
    d.ellipse([x - 16, y - 10, x + 16, y + 10], fill=(255, 214, 92, 255), outline=(150, 100, 20, 255), width=3)
for x in (118, 372):
    d.rectangle([x, 316, x + 24, 484], fill=(196, 156, 60, 255), outline=INK, width=4)
d.rectangle([232, 318, 280, 384], fill=(212, 172, 70, 255), outline=INK, width=5)
finish("chest", img, outline=5)
img, d = canvas()  # anvil on a stump
d.ellipse([90, 430, 422, 506], fill=(0, 0, 0, 90))
d.rectangle([168, 370, 344, 486], fill=(110, 74, 42, 255), outline=INK, width=6)
d.polygon([(206, 300), (306, 300), (336, 372), (176, 372)], fill=(74, 78, 86, 255), outline=INK, width=6)
d.polygon([(72, 214), (420, 214), (420, 286), (320, 306), (190, 306), (150, 270)], fill=(106, 112, 122, 255), outline=INK, width=6)
d.line([(86, 224), (412, 224)], fill=(190, 198, 208, 255), width=10)
d.line([(286, 196), (396, 104)], fill=(128, 84, 44, 255), width=20)
d.polygon([(252, 160), (306, 226), (270, 250), (214, 186)], fill=(88, 92, 100, 255), outline=INK, width=6)
finish("anvil", img, outline=5)
img, d = canvas()  # totem, tinted in game
d.ellipse([140, 436, 372, 506], fill=(0, 0, 0, 90))
for i, (y, w) in enumerate(((370, 84), (254, 76), (138, 68))):
    d.rounded_rectangle([256 - w, y, 256 + w, y + 118], 20, fill=[(176, 150, 118, 255), (206, 182, 148, 255)][i % 2], outline=INK, width=6)
    for sx in (-1, 1):
        cx = 256 + sx * w * .48
        d.polygon([(cx - 20, y + 32), (cx + 20, y + 32 - sx * -8), (cx + 14, y + 56), (cx - 14, y + 56)], fill=(255, 255, 255, 255), outline=INK, width=5)
    d.rectangle([256 - w * .5, y + 78, 256 + w * .5, y + 98], fill=INK)
for sx in (-1, 1):
    d.polygon([(256 + sx * 62, 168), (256 + sx * 190, 96), (256 + sx * 160, 176), (256 + sx * 66, 232)], fill=(190, 166, 132, 255), outline=INK, width=6)
d.polygon([(196, 140), (256, 40), (316, 140)], fill=(220, 198, 166, 255), outline=INK, width=6)
finish("totem", img, outline=5)
img, d = canvas()  # soulwell
glow = Image.new("RGBA", img.size)
ImageDraw.Draw(glow).ellipse([96, 40, 416, 380], fill=(170, 60, 255, 170))
img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
d.ellipse([90, 400, 422, 506], fill=(70, 62, 84, 255), outline=INK, width=6)
d.ellipse([120, 396, 392, 468], fill=(128, 40, 196, 255), outline=(40, 22, 60, 255), width=6)
d.polygon([(256, 70), (326, 190), (256, 390), (186, 190)], fill=(176, 84, 246, 255), outline=(50, 14, 84, 255), width=6)
d.polygon([(256, 70), (286, 196), (256, 390), (186, 190)], fill=(222, 160, 255, 255))
finish("soulwell", img, outline=4)
img, d = canvas()  # scrying orb
d.ellipse([130, 430, 382, 506], fill=(0, 0, 0, 90))
d.polygon([(196, 484), (316, 484), (286, 320), (226, 320)], fill=(150, 120, 60, 255), outline=INK, width=6)
d.polygon([(170, 300), (342, 300), (300, 346), (212, 346)], fill=(196, 160, 84, 255), outline=INK, width=6)
d.ellipse([146, 96, 366, 316], fill=(62, 116, 214, 255), outline=(16, 26, 70, 255), width=6)
d.ellipse([172, 116, 322, 262], fill=(110, 176, 250, 255))
d.ellipse([196, 132, 254, 184], fill=(226, 244, 255, 255))
finish("orb", img, outline=5)
img, d = canvas()  # ale barrel on its side
d.ellipse([80, 436, 432, 506], fill=(0, 0, 0, 90))
d.polygon([(110, 486), (160, 400), (352, 400), (402, 486)], fill=(84, 54, 28, 255), outline=INK, width=6)
d.ellipse([110, 130, 402, 430], fill=(112, 70, 34, 255), outline=(66, 68, 74, 255), width=24)
for x in range(170, 360, 44):
    d.line([(x, 168), (x, 394)], fill=(66, 40, 20, 255), width=6)
d.rectangle([238, 330, 274, 402], fill=(206, 168, 70, 255), outline=INK, width=5)
d.ellipse([212, 226, 300, 306], fill=(226, 184, 84, 255), outline=INK, width=5)
finish("barrel", img, outline=5)
for name, cloth, trim in (("banner_horde", (150, 26, 20, 255), (40, 20, 16, 255)), ("banner_alliance", (28, 62, 140, 255), (222, 184, 82, 255))):
    img, d = canvas()
    d.line([(110, 50), (402, 50)], fill=(120, 84, 44, 255), width=20)
    d.polygon([(136, 56), (376, 56), (376, 420), (256, 490), (136, 420)], fill=cloth, outline=trim, width=18)
    emblem = Image.open(OUT / "zeppelin.tga").resize((210, 210), Image.LANCZOS)
    img.alpha_composite(emblem, (151, 150))
    finish(name, img, outline=4)

# ---- burnt land
a = ramp(noise(S, 5), [(34, 30, 30), (54, 47, 45), (78, 68, 62)])
crack = np.abs(noise(S, 4) - 0.5)
a[crack < 0.012] = (150, 62, 24)
img = rgb(a)
d = ImageDraw.Draw(img)
for _ in range(40):
    x, y, r = *rng.integers(0, S, 2), rng.integers(1, 3)
    d.ellipse([x, y, x + r * 2, y + r], fill=(96, 86, 80), outline=(28, 24, 24))
save("ash", img)
n = noise(S, 4)
l = ramp(n, [(140, 22, 6), (224, 74, 12), (255, 158, 40)])
l[np.abs(n - 0.45) < 0.03] = (255, 226, 120)
l[n < 0.22] = (62, 20, 14)
save("lava", rgb(l).filter(ImageFilter.GaussianBlur(0.8)))
# ---- what grows and lies about in the wild (its own dice, so nothing above changes)
rng = np.random.default_rng(11)
save("masonry", stone(4, 2, (132, 124, 110), (50, 46, 40)).resize((S, S), Image.LANCZOS))


def shadow(d, x0=110, x1=402):
    d.ellipse([x0, 446, x1, 508], fill=(0, 0, 0, 90))


def boulder(d, pts, base):
    d.polygon(pts, fill=base + (255,), outline=(38, 34, 30, 255))
    cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    top = min(pts, key=lambda p: p[1])
    for a, b in zip(pts, pts[1:] + pts[:1]):
        mid = (a[0] + b[0]) / 2
        light = 1.32 if mid < cx and min(a[1], b[1]) < cy else 0.68 if mid > cx + 20 else 0.95
        d.polygon([a, b, (cx + (top[0] - cx) * .3, cy - 22)], fill=tuple(min(255, int(c * light)) for c in base) + (255,))


img, d = canvas()  # boulder, nearly white so that each land can tint it
shadow(d, 56, 456)
boulder(d, [(70, 484), (52, 380), (106, 250), (196, 156), (300, 142), (392, 226), (452, 360), (440, 484)], (176, 170, 160))
boulder(d, [(40, 494), (54, 430), (110, 400), (164, 440), (170, 494)], (160, 154, 146))
for _ in range(26):
    x, y = rng.integers(110, 400), rng.integers(250, 470)
    d.line([(x, y), (x + rng.integers(-24, 24), y + rng.integers(8, 34))], fill=(92, 86, 80, 190), width=4)
finish("rock", img, outline=5)
img, d = canvas()  # fallen log
shadow(d, 20, 492)
d.polygon([(66, 344), (440, 300), (470, 420), (84, 482)], fill=(104, 72, 42, 255), outline=(44, 28, 16, 255))
for i in range(6):
    d.line([(90, 366 + i * 18), (450, 318 + i * 17)], fill=[(78, 52, 30, 255), (136, 98, 58, 255)][i % 2], width=7)
d.ellipse([28, 336, 126, 486], fill=(190, 146, 92, 255), outline=(60, 38, 20, 255), width=9)
for r in (34, 20, 8):
    d.ellipse([77 - r, 411 - r * 1.5, 77 + r, 411 + r * 1.5], outline=(130, 90, 50, 255), width=5)
d.polygon([(286, 322), (320, 232), (346, 238), (330, 318)], fill=(104, 72, 42, 255), outline=(44, 28, 16, 255))
for x in range(150, 430, 46):
    d.ellipse([x, 306 - (x - 150) * .1, x + 50, 334 - (x - 150) * .1], fill=(84, 112, 48, 255))
finish("log", img, outline=5)
img, d = canvas()  # thick bush
shadow(d, 50, 462)
for tone, count, spread in (((40, 66, 30), 26, 1.0), ((62, 96, 40), 30, .86), ((92, 130, 54), 24, .68)):
    for _ in range(count):
        a, r = rng.uniform(0, np.pi), rng.uniform(.2, 1) * spread
        x, y, w = 256 + np.cos(a) * 180 * r, 456 - np.sin(a) * 210 * r, rng.integers(30, 58)
        d.ellipse([x - w, y - w * .8, x + w, y + w * .8], fill=tone + (255,))
for _ in range(16):
    x, y = rng.integers(120, 390), rng.integers(280, 450)
    d.ellipse([x, y, x + 15, y + 15], fill=(170, 48, 40, 255))
finish("bush", img, outline=5)
img, d = canvas()  # gravestone
shadow(d)
d.polygon([(118, 492), (394, 492), (372, 440), (140, 440)], fill=(74, 66, 54, 255), outline=(30, 26, 22, 255))
d.polygon([(168, 470), (160, 236), (190, 168), (252, 140), (318, 160), (352, 226), (348, 470)], fill=(136, 134, 128, 255), outline=(40, 38, 36, 255))
d.polygon([(168, 470), (160, 236), (190, 168), (214, 164), (200, 470)], fill=(168, 166, 158, 255))
d.rectangle([244, 212, 266, 340], fill=(76, 74, 72, 255))
d.rectangle([212, 246, 298, 268], fill=(76, 74, 72, 255))
d.line([(330, 190), (300, 280), (322, 330), (296, 420)], fill=(66, 64, 62, 255), width=6)
d.polygon([(170, 470), (190, 420), (240, 452), (280, 430), (346, 470)], fill=(84, 104, 56, 255))
finish("grave", img, outline=5)
img, d = canvas()  # fence
shadow(d, 14, 498)
for y in (300, 392):
    d.polygon([(6, y + 6), (506, y - 10), (506, y + 26), (6, y + 40)], fill=(122, 86, 50, 255), outline=(46, 30, 16, 255))
for i, x in enumerate((46, 156, 266, 376, 466)):
    top = 236 + int(rng.integers(0, 50))
    d.polygon([(x - 22, 486), (x - 20, top + 30), (x, top), (x + 20, top + 30), (x + 22, 486)], fill=[(144, 104, 62, 255), (116, 82, 48, 255)][i % 2], outline=(46, 30, 16, 255))
    for y in (316, 408):
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(40, 36, 34, 255))
finish("fence", img, outline=5)
img, d = canvas()  # broken pillar
shadow(d, 120, 392)
d.polygon([(136, 494), (376, 494), (360, 440), (152, 440)], fill=(150, 142, 124, 255), outline=(46, 42, 36, 255))
d.polygon([(176, 446), (176, 90), (214, 124), (240, 46), (288, 96), (336, 62), (336, 446)], fill=(168, 158, 138, 255), outline=(46, 42, 36, 255))
for i, x in enumerate(range(186, 330, 24)):
    d.line([(x, 130), (x, 440)], fill=[(206, 196, 172, 255), (120, 112, 98, 255)][i % 2], width=9)
for y in (206, 322):
    d.line([(176, y), (336, y + 6)], fill=(70, 64, 56, 255), width=7)
d.polygon([(176, 400), (210, 360), (236, 446), (176, 446)], fill=(84, 108, 54, 255))
finish("pillar", img, outline=5)
img, d = canvas()  # hide tent
shadow(d, 16, 496)
d.polygon([(256, 70), (30, 486), (482, 486)], fill=(150, 110, 70, 255), outline=(48, 30, 18, 255))
d.polygon([(256, 70), (30, 486), (190, 486)], fill=(182, 140, 92, 255))
d.polygon([(256, 70), (360, 486), (482, 486)], fill=(112, 80, 50, 255))
d.polygon([(256, 196), (200, 486), (316, 486)], fill=(30, 20, 14, 255), outline=(48, 30, 18, 255))
for a, b in (((256, 78), (220, 14)), ((256, 78), (292, 10)), ((256, 78), (250, 4))):
    d.line([a, b], fill=(96, 66, 36, 255), width=12)
for x, y in ((130, 380), (160, 320), (390, 400), (350, 330)):
    d.ellipse([x - 15, y - 15, x + 15, y + 15], outline=(164, 44, 30, 255), width=8)
finish("tent", img, outline=5)
img, d = canvas()  # crystals, tinted by the land
shadow(d, 70, 442)
for x, w, top, lean in ((150, 42, 250, -46), (372, 46, 218, 52), (256, 66, 50, 10), (206, 34, 320, -16), (322, 32, 346, 24)):
    d.polygon([(x - w, 486), (x - w + lean, top + w), (x + lean, top), (x + w + lean, top + w), (x + w, 486)], fill=(196, 196, 204, 255), outline=(60, 60, 72, 255))
    d.polygon([(x - w, 486), (x - w + lean, top + w), (x + lean, top), (x - w * .2 + lean * .6, 486)], fill=(246, 246, 252, 255))
    d.polygon([(x + w * .4, 486), (x + lean, top), (x + w + lean, top + w), (x + w, 486)], fill=(138, 138, 152, 255))
finish("crystal", img, outline=5)
img, d = canvas()  # cactus
shadow(d, 130, 382)
for box in ([212, 120, 300, 492], [100, 250, 160, 380], [352, 200, 412, 340]):
    d.rounded_rectangle(box, 40, fill=(76, 122, 62, 255), outline=(28, 52, 26, 255), width=6)
d.rounded_rectangle([110, 340, 240, 394], 26, fill=(76, 122, 62, 255), outline=(28, 52, 26, 255), width=6)
d.rounded_rectangle([272, 300, 404, 354], 26, fill=(76, 122, 62, 255), outline=(28, 52, 26, 255), width=6)
d.rectangle([220, 330, 292, 400], fill=(76, 122, 62, 255))
for x in (232, 256, 280):
    d.line([(x, 150), (x, 484)], fill=(112, 160, 84, 255), width=5)
for _ in range(60):
    x, y = rng.integers(216, 296), rng.integers(140, 480)
    d.line([(x, y), (x + 9, y - 7)], fill=(232, 226, 190, 255), width=3)
d.ellipse([232, 98, 280, 138], fill=(224, 92, 130, 255), outline=(110, 30, 56, 255), width=4)
finish("cactus", img, outline=5)
img, d = canvas()  # old bones
shadow(d, 30, 482)
for i in range(6):
    x, h = 96 + i * 62, 236 - abs(i - 2.5) * 36
    d.arc([x - 50, 470 - h, x + 60, 470 + h * .7], 176, 292, fill=(228, 218, 190, 255), width=22)
d.line([(60, 300), (440, 262)], fill=(206, 196, 168, 255), width=24)
d.ellipse([354, 356, 484, 470], fill=(232, 224, 198, 255), outline=(90, 80, 62, 255), width=6)
d.polygon([(372, 442), (466, 442), (450, 496), (388, 496)], fill=(222, 212, 184, 255), outline=(90, 80, 62, 255))
for x in (390, 434):
    d.ellipse([x - 15, 396, x + 15, 430], fill=(44, 34, 28, 255))
finish("bones", img, outline=5)
print(sorted(p.name for p in OUT.iterdir()), sum(p.stat().st_size for p in OUT.iterdir()) // 1024, "KB")
