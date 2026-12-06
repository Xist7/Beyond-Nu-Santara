# Generator X-banner pameran "Beyond Nu-Santara" (60 x 160 cm)
# Semua gambar diambil dari aset game asli (sprite, tile, background, judul Kenzie).
# Jalankan dari folder project:  python banner_pameran/buat_banner.py
#
# Ubah teks di bawah kalau perlu, lalu jalankan ulang.

NAMA_KELOMPOK = "KODIGA STDio"
SUBJUDUL = "PAMERAN GAME IF"
AJAKAN = "MAINKAN SEKARANG DI BOOTH"

import os, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.dirname(os.path.abspath(__file__))
A = lambda p: os.path.join(ROOT, "asset", p)

# 60 x 160 cm, ~100 dpi (cukup untuk banner yang dilihat dari jauh)
W, H = 2400, 6400
DPI = (102, 102)

PIXEL_FONT = A("fonts/PressStart2P-Regular.ttf")
SANS_FONT = "C:/Windows/Fonts/segoeuib.ttf"

# warna dari banner STAGE Kenzie (StageBanner.gd)
BAR = (61, 43, 110)
BORDER = (9, 5, 23)
TEXT = (220, 217, 229)
GOLD = (245, 184, 60)


# ---------- bantuan ----------
def load(path):
    return Image.open(A(path)).convert("RGBA")


def frame(path, cell):
    """ambil 1 frame dari sprite sheet, dipotong rapat ke isinya"""
    im = load(path).crop(cell)
    return im.crop(im.getbbox())


def px(im, scale=None, height=None, width=None):
    """perbesar pixel art tanpa blur"""
    if height:
        scale = height / im.height
    if width:
        scale = width / im.width
    return im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.NEAREST)


def flip(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def paste(canvas, im, x, y, anchor="mm"):
    """anchor: m = tengah, b = bawah (kaki), t = atas"""
    ax = {"l": 0, "m": im.width // 2, "r": im.width}[anchor[0]]
    ay = {"t": 0, "m": im.height // 2, "b": im.height}[anchor[1]]
    canvas.alpha_composite(im, (int(x - ax), int(y - ay)))


def glow(im, color, radius, strength=2):
    """cahaya lembut di belakang sprite"""
    pad = radius * 3
    g = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
    solid = Image.new("RGBA", im.size, color + (255,))
    g.paste(solid, (pad, pad), im.split()[3])
    g = g.filter(ImageFilter.GaussianBlur(radius))
    out = g.copy()
    for _ in range(strength - 1):
        out.alpha_composite(g)
    out.alpha_composite(im, (pad, pad))
    return out


def shadow(im, offset=16, alpha=150):
    sh = Image.new("RGBA", (im.width + offset, im.height + offset), (0, 0, 0, 0))
    black = Image.new("RGBA", im.size, (0, 0, 0, alpha))
    sh.paste(black, (offset, offset), im.split()[3])
    sh.alpha_composite(im, (0, 0))
    return sh


def vgradient(w, h, stops):
    """gradasi vertikal: stops = [(posisi 0-1, (r,g,b)), ...]"""
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / (h - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0) if p1 > p0 else 0
                c = tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(3))
                break
        d.line([(0, y), (w, y)], fill=c + (255,))
    return im


def stars(canvas, y0, y1, n, seed=7):
    rnd = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(n):
        x, y = rnd.randrange(W), rnd.randrange(y0, y1)
        s = rnd.choice([6, 6, 6, 12, 12, 18])
        a = rnd.randrange(120, 255)
        d.rectangle([x, y, x + s, y + s], fill=(255, 245, 220, a))
        if s == 18:  # bintang besar berbentuk plus
            d.rectangle([x - 12, y + 6, x + 30, y + 12], fill=(255, 245, 220, a // 2))
            d.rectangle([x + 6, y - 12, x + 12, y + 30], fill=(255, 245, 220, a // 2))


def fade_edges(im, top=0, bottom=0, left=0, right=0):
    """pinggir gambar memudar ke transparan"""
    a = im.split()[3]
    mask = Image.new("L", im.size, 255)
    d = ImageDraw.Draw(mask)
    w, h = im.size
    for i in range(top):
        d.line([(0, i), (w, i)], fill=int(255 * i / top))
    for i in range(bottom):
        d.line([(0, h - 1 - i), (w, h - 1 - i)], fill=int(255 * i / bottom))
    for i in range(left):
        d.line([(i, 0), (i, h)], fill=min(255, int(255 * i / left)))
    for i in range(right):
        d.line([(w - 1 - i, 0), (w - 1 - i, h)], fill=min(255, int(255 * i / right)))
    from PIL import ImageChops
    im.putalpha(ImageChops.multiply(a, mask))
    return im


def font(path, size):
    return ImageFont.truetype(path, size)


def text(canvas, s, cx, y, f, fill=TEXT, outline=BORDER, ow=10, shadow_off=0, anchor="mt"):
    d = ImageDraw.Draw(canvas)
    if shadow_off:
        d.text((cx + shadow_off, y + shadow_off), s, font=f, fill=(0, 0, 0, 200), anchor=anchor,
               stroke_width=ow, stroke_fill=(0, 0, 0, 200))
    d.text((cx, y), s, font=f, fill=fill, anchor=anchor, stroke_width=ow, stroke_fill=outline)


def fit_font(path, s, max_w, start):
    size = start
    while size > 10:
        f = font(path, size)
        if f.getlength(s) <= max_w:
            return f
        size -= 4
    return font(path, size)


def stage_strip(canvas, s, cy, h=300, f=None, opacity=1.0):
    """pita gaya banner STAGE Kenzie: border - bar ungu - border"""
    layer = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    b = h // 8
    a = int(255 * opacity)
    d.rectangle([0, 0, W, b], fill=BORDER + (a,))
    d.rectangle([0, b, W, h - b], fill=BAR + (a,))
    d.rectangle([0, h - b, W, h], fill=BORDER + (a,))
    canvas.alpha_composite(layer, (0, int(cy - h / 2)))
    f = f or fit_font(PIXEL_FONT, s, W - 260, 96)
    text(canvas, s, W // 2, cy, f, fill=TEXT, outline=BORDER, ow=8, anchor="mm")


def cta_badge(canvas, s, cy, w=2100, h=330):
    """tombol ajakan: kotak emas bergaya tombol pixel"""
    x0, y0 = (W - w) // 2, int(cy - h / 2)
    d = ImageDraw.Draw(canvas)
    step = 24  # sudut bertangga ala pixel
    def box(x0, y0, x1, y1, col):
        d.rectangle([x0 + step, y0, x1 - step, y1], fill=col)
        d.rectangle([x0, y0 + step, x1, y1 - step], fill=col)
    box(x0 - 18, y0 - 18, x0 + w + 18, y0 + h + 18, BORDER)
    box(x0, y0, x0 + w, y0 + h, (198, 120, 24))
    box(x0, y0, x0 + w, y0 + h - 30, GOLD)
    d.rectangle([x0 + 40, y0 + 24, x0 + w - 40, y0 + 42], fill=(255, 226, 140))
    f = fit_font(PIXEL_FONT, s, w - 160, 84)
    text(canvas, s, W // 2, cy - 12, f, fill=(255, 255, 255), outline=(90, 40, 8), ow=8, anchor="mm")


def title(canvas, cy, width=2150):
    t = load("menu button/TITLE.png")
    t = t.crop(t.getbbox())
    t = t.resize((width, round(t.height * width / t.width)), Image.LANCZOS)
    t = glow(t, (255, 170, 40), 40, 2)
    paste(canvas, t, W // 2, cy)
    return t.height


def tile_row(canvas, tile, x0, x1, y, size):
    t = px(tile, width=size)
    x = x0
    while x < x1:
        canvas.alpha_composite(t, (int(x), int(y)))
        x += size


def save(canvas, name):
    path = os.path.join(OUT, name)
    canvas.convert("RGB").save(path, dpi=DPI)
    print("tersimpan:", path)


# ---------- aset ----------
PLAYER_IDLE = frame("sprites/Navara Ucup idle.png", (0, 0, 256, 256))
PLAYER_ATTACK = frame("sprites/Navara Ucup attack.png", (512, 0, 768, 256))
PLAYER_JUMP = frame("sprites/Navara Ucup-jump.png", (1050, 90, 1260, 370))
GOLEM = frame("sprites/Boss/Blue_Golem/Golem_1_idle.png", (0, 0, 90, 64))
NAGA = frame("sprites/Boss/Dragon/dragon-idle1.png", (0, 0, 214, 328))
ALIF = frame("sprites/Boss/alifmagoto/Alif Magoto-idle-v1.png", (0, 0, 256, 256))
SLIME = frame("sprites/slime_purple.png", (0, 0, 24, 24))
PORTAL = load("sprites/Portal/Portal5.png")
PORTAL = PORTAL.crop(PORTAL.getbbox())
TILE_BRICK = load("sprites/platform1_test.png").crop((2, 24, 18, 40))
TILE_DARK_TOP = load("sprites/platform1_test.png").crop((89, 2, 105, 18))
TILE_S3_TOP = load("sprites/platform1_test.png").crop((31, 2, 47, 18))     # platform stage 3 (es)
TILE_S3 = load("sprites/platform1_test.png").crop((31, 24, 47, 40))
TILE_S5_TOP = load("sprites/platform1_test.png").crop((118, 2, 134, 18))   # platform stage 5
TILE_S5 = load("sprites/platform1_test.png").crop((118, 24, 134, 40))
TILE_DARK = load("sprites/platform1_test.png").crop((89, 24, 105, 40))
MENU_BG = load("menu button/MenuBG.png")
HP_BACK = load("sprites/HP_Back.png")
HP_FRONT = load("sprites/HP_Front.png")


def name_tag(canvas, s, cx, y, size=56):
    text(canvas, s, cx, y, font(PIXEL_FONT, size), fill=(255, 255, 255), outline=(0, 0, 0), ow=8, anchor="mb")


def hp_bar(canvas, cx, y, width=520, fill=1.0):
    back = px(HP_BACK, width=width)
    front = px(HP_FRONT, width=width)
    # area merah HP_Front ada di px 15-49 dari 64 (lihat Game.gd)
    keep = int(width * (15 + 34 * fill) / 64)
    front = front.crop((0, 0, keep, front.height))
    x = cx - width // 2
    canvas.alpha_composite(back, (int(x), int(y)))
    canvas.alpha_composite(front, (int(x), int(y)))


# ================= DESAIN 1: KEY ART =================
# langit malam + judul, gambar menu Kenzie besar di tengah, barisan boss, tombol ajakan
def desain_1():
    c = vgradient(W, H, [(0, (10, 8, 30)), (0.35, (30, 20, 62)), (0.6, (22, 12, 40)), (1, (8, 5, 18))])
    stars(c, 0, 2300, 140)

    title(c, 720)
    stage_strip(c, SUBJUDUL, 1430, h=240, opacity=0.85)

    # gambar menu (Kenzie) utuh selebar banner, karakter ikut kelihatan
    art = px(MENU_BG, width=W)
    art = fade_edges(art, top=260)
    c.alpha_composite(art, (0, 1640))
    y = 1640 + art.height
    tile_row(c, TILE_DARK_TOP, 0, W, y, 160)   # stage 4, selaras ungu banner
    tile_row(c, TILE_DARK, 0, W, y + 160, 160)

    # barisan boss
    stage_strip(c, "KALAHKAN PARA BOSS!", 3650, h=220, opacity=0.9)
    y_floor = 5150
    for cx, im, nm, h in [(420, GOLEM, "GOLEM", 520), (1200, NAGA, "NAGA", 1000), (1980, ALIF, "ALIF MAGOTO", 820)]:
        s = glow(px(im, height=h), (170, 90, 255), 34)
        paste(c, s, cx, y_floor + 34, "mb")
        name_tag(c, nm, cx, y_floor - h - 30, size=52)
    tile_row(c, TILE_DARK_TOP, 0, W, y_floor - 4, 120)
    tile_row(c, TILE_DARK, 0, W, y_floor + 116, 120)

    cta_badge(c, AJAKAN, 5780)
    text(c, NAMA_KELOMPOK, W // 2, 6150, font(PIXEL_FONT, 64), fill=TEXT, outline=BORDER, ow=8, anchor="mm")
    save(c, "banner_1_key_art.png")


if __name__ == "__main__":
    desain_1()
