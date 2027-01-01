"""Draws the addon's screen without WoW (pip install lupa pillow). Models appear as simple figures.
Usage: python3 tools/preview.py out.png ["lua to run once the battle is open"]"""
import math, pathlib, sys
from lupa import lua51
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
W, H, K = 1365, 768, 1
lua = lua51.LuaRuntime(unpack_returned_tuples=True)
lua.globals().ROOT = str(ROOT)
lua.execute('dofile(ROOT .. "/tests/mock_wow.lua") ZC = MOCK.load(ROOT) math.randomseed(4) print = function() end '
            'SlashCmdList.ZEPPELINCOMMAND("") MOCK.tick(ZC, 1)')
lua.execute(sys.argv[2] if len(sys.argv) > 2 else "")
screen = Image.new("RGB", (W, H), (70, 90, 110))
cache = {}


def texture(name):
    if name not in cache:
        path = ROOT / (name.replace("Interface\\AddOns\\", "").replace("\\", "/") + ".tga")
        cache[name] = Image.open(path).convert("RGBA") if path.exists() else None
    return cache[name]


def coeffs(dst, src):
    # affine map for one triangle, destination to source
    (x0, y0), (x1, y1), (x2, y2) = dst
    det = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(det) < 1e-6:
        return None
    out = []
    for i in (0, 1):
        s0, s1, s2 = (s[i] for s in src)
        a = ((s1 - s0) * (y2 - y0) - (s2 - s0) * (y1 - y0)) / det
        b = ((s2 - s0) * (x1 - x0) - (s1 - s0) * (x2 - x0)) / det
        out += [a, b, s0 - a * x0 - b * y0]
    return out


def quad(name, blend, tint, alpha, pts):
    pts = [(x, H - y) for x, y in pts]
    x0, y0 = math.floor(min(p[0] for p in pts)), math.floor(min(p[1] for p in pts))
    x1, y1 = math.ceil(max(p[0] for p in pts)), math.ceil(max(p[1] for p in pts))
    if x1 <= x0 or y1 <= y0 or x1 < 0 or y1 < 0 or x0 > W or y0 > H or x1 - x0 > 3000:
        return
    size = (x1 - x0, y1 - y0)
    local = [(x - x0, y - y0) for x, y in pts]
    img = texture(name) if name != "solid" else None
    layer = Image.new("RGBA", size)
    if img is None:
        color = (255, 255, 255, 255) if name == "solid" else (120, 120, 140, 255)
        ImageDraw.Draw(layer).polygon([local[0], local[1], local[3], local[2]], fill=color)
    else:
        w, h = img.size
        src = [(0, 0), (0, h), (w, 0), (w, h)]
        for tri in ((0, 1, 2), (1, 3, 2)):
            c = coeffs([local[i] for i in tri], [src[i] for i in tri])
            if not c:
                continue
            part = img.transform(size, Image.AFFINE, c, Image.BILINEAR)
            mask = Image.new("L", size)
            ImageDraw.Draw(mask).polygon([local[i] for i in tri], fill=255)
            layer.paste(part, mask=mask)
    r, g, b, a = layer.split()
    bands = [band.point(lambda v, t=t: int(min(255, v * t))) for band, t in zip((r, g, b, a), (*tint, alpha))]
    if blend == "ADD":
        black = Image.new("RGB", size)
        black.paste(Image.merge("RGB", bands[:3]), mask=bands[3])
        box = (x0, y0, x1, y1)
        screen.paste(ImageChops.add(screen.crop(box), black), box)
    else:
        screen.paste(Image.merge("RGB", bands[:3]), (x0, y0), bands[3])


def shape(draw):
    over = Image.new("RGBA", (W, H))
    draw(ImageDraw.Draw(over))
    screen.paste(over, mask=over.split()[3])


for line in lua.eval("MOCK.dump()").split("\n"):
    kind, *f = line.split("\t")
    if kind == "quad":
        n = [float(v) for v in f[2:]]
        quad(f[0], f[1], n[:3], n[3], [(n[i], n[i + 1]) for i in (4, 6, 8, 10)])
    elif kind in ("panel", "rect"):
        l, b, w, h, r, g, bl, a = map(float, f)
        c = tuple(int(v * 255) for v in (r, g, bl))
        if kind == "panel":
            shape(lambda d: d.rounded_rectangle([l, H - b - h, l + w, H - b], 5, fill=(14, 16, 14, int(215 * a)), outline=c + (255,), width=2))
        else:
            shape(lambda d: d.rectangle([l, H - b - h, l + w, H - b], fill=c + (255,)))
    elif kind == "actor":
        x, y, y2, fx, fy = map(float, f[:5])
        troll = f[5] in ("4572", "4574", "4579", "4581")
        h = y2 - y
        c = (74, 126, 128) if troll else (196, 160, 90)
        def figure(d):
            d.ellipse([x - h * .28, H - y - h * .12, x + h * .28, H - y + h * .12], fill=(0, 0, 0, 90))
            d.line([(x, H - y), (fx, H - fy)], fill=(255, 255, 255, 200), width=2)
            d.rounded_rectangle([x - h * .2, H - y - h * .78, x + h * .2, H - y], h * .1, fill=c + (255,), outline=(10, 10, 10, 255), width=2)
            d.ellipse([x - h * .15, H - y2 - h * .02, x + h * .15, H - y2 + h * .26], fill=c + (255,), outline=(10, 10, 10, 255), width=2)
        shape(figure)
    elif kind == "text":
        l, b, w, h, r, g, bl, a, size = map(float, f[:9])
        import re
        value = re.sub(r"\|c\w{8}|\|r", "", "\t".join(f[10:])).replace("\\n", "\n")
        tint = re.search(r"\|cff(\w{6})", "\t".join(f[10:]))
        c = tuple(bytes.fromhex(tint[1])) if tint else tuple(int(v * 255) for v in (r, g, bl))
        font = ImageFont.load_default(size)
        anchor, px = {"l": ("la", l), "r": ("ra", l + w), "m": ("ma", l + w / 2)}[f[9]]
        if w and "\n" not in value:  # wrap like a font string with a fixed width
            words, lines = value.split(" "), [""]
            for word in words:
                trial = (lines[-1] + " " + word).strip()
                if lines[-1] and font.getlength(trial) > w + 30: lines.append(word)
                else: lines[-1] = trial
            value = "\n".join(lines)
        align = {"l": "left", "r": "right", "m": "center"}[f[9]]
        shape(lambda d: d.multiline_text((px, H - b - h), value, fill=c + (int(255 * min(1, a)),), font=font, anchor=anchor,
                                         align=align, stroke_width=1, stroke_fill=(0, 0, 0, int(220 * min(1, a)))))
screen.save(sys.argv[1])
