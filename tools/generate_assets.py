"""Membuat font, ikon, logo dan latar untuk tiap ukuran layar.
Jalankan: python3 tools/generate_assets.py   (butuh Pillow + numpy)"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TTF = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/Fonts/RobotoCondensed-Bold.ttf")
# (bentuk, lebar, tinggi, palet). Folder "resources" = round 260, dipakai bila tak ada yang cocok.
#   color = MIP 14/64 warna, rich = AMOLED/LCD, eight = 8 warna tanpa oranye, mono = hitam putih
TARGETS = [
    ("round", 208, 208, "eight"), ("round", 218, 218, "color"), ("round", 240, 240, "color"),
    ("round", 260, 260, "color"), ("round", 280, 280, "color"), ("round", 360, 360, "rich"),
    ("round", 390, 390, "rich"), ("round", 416, 416, "rich"), ("round", 454, 454, "rich"),
    ("round", 466, 466, "rich"), ("semiround", 215, 180, "color"),
    ("rectangle", 148, 205, "color"), ("rectangle", 205, 148, "color"),
    ("rectangle", 240, 240, "rich"), ("rectangle", 320, 360, "rich"), ("rectangle", 448, 486, "rich"),
    ("semioctagon", 163, 156, "mono"), ("semioctagon", 166, 166, "mono"), ("semioctagon", 176, 176, "mono"),
]
LOGO_COLOR = {"color": (255, 85, 0), "rich": (255, 80, 0), "eight": (255, 0, 0), "mono": (255, 255, 255)}
# Lebar lambang untuk jendela kecil (subscreen) Instinct
EMBLEM = {("semioctagon", 163): 34, ("semioctagon", 166): 33, ("semioctagon", 176): 40,
          ("round", 390): 62, ("round", 416): 62}
TEXT = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-m"


def unit(shape, w, h):
    """Ukuran acuan desain; harus sama dengan onLayout() di MyWatchFaceView.mc."""
    if shape == "rectangle":
        return min(w / .76, h / .90)
    if shape == "semiround":
        return min(w, h / .90)
    return min(w, h)


def write_font(path, name, glyphs, height):
    """glyphs: {char: (gambar L, xoffset, xadvance)}; tinggi semua = height."""
    width = sum(g[0].width + 2 for g in glyphs.values())
    sheet = Image.new("L", (width, height + 2), 0)
    rows, x = [], 0
    for ch, (img, xoff, adv) in glyphs.items():
        sheet.paste(img, (x, 0))
        rows.append(f"char id={ord(ch)} x={x} y=0 width={img.width} height={img.height} "
                    f"xoffset={xoff} yoffset=0 xadvance={adv} page=0 chnl=15")
        x += img.width + 2
    sheet.save(f"{path}/{name}.png")
    head = [f'info face="{name}" size={height} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
            'smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
            f"common lineHeight={height} base={height} scaleW={sheet.width} scaleH={sheet.height} "
            "pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0",
            f'page id=0 file="{name}.png"', f"chars count={len(rows)}"]
    open(f"{path}/{name}.fnt", "w").write("\n".join(head + rows) + "\n")


def text_font(path, name, chars, cap, smooth):
    size = 4
    while True:
        f = ImageFont.truetype(TTF, size + 1)
        b = f.getbbox("H", anchor="ls")
        if -b[1] > cap:
            break
        size += 1
    f = ImageFont.truetype(TTF, size)
    height = cap + 2                      # 1px ruang untuk lengkungan atas/bawah
    glyphs = {}
    for ch in chars:
        l, _, r, _ = f.getbbox(ch, anchor="ls")
        img = Image.new("L", (max(1, r - l), height), 0)
        d = ImageDraw.Draw(img)
        d.fontmode = "L" if smooth else "1"
        d.text((-l, cap + 1), ch, font=f, fill=255, anchor="ls")
        glyphs[ch] = (img, l, round(f.getlength(ch)))
    write_font(path, name, glyphs, height)


def icon(kind, h, smooth):
    S = 800
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    if kind == "H":                       # detak jantung
        d.ellipse((20, 70, 420, 470), fill=255)
        d.ellipse((380, 70, 780, 470), fill=255)
        d.polygon([(66, 390), (400, 270), (734, 390), (400, 760)], fill=255)
    elif kind == "S":                     # langkah: dua tapak kaki
        for x, y in ((130, 20), (450, 170)):
            d.ellipse((x, y, x + 220, y + 330), fill=255)
            d.rounded_rectangle((x + 35, y + 375, x + 185, y + 580), 75, fill=255)
            d.rectangle((x + 35, y + 375, x + 185, y + 440), fill=255)
    elif kind == "B":                     # body battery: orang di dalam busur
        d.arc((30, 30, 770, 770), 130, 410, fill=255, width=75)
        d.ellipse((310, 180, 490, 360), fill=255)
        d.rounded_rectangle((240, 395, 560, 790), 130, fill=255)
    elif kind == "M":                     # ketinggian: gunung
        d.polygon([(10, 700), (300, 150), (590, 700)], fill=255)
        d.polygon([(430, 330), (520, 260), (790, 700), (640, 700)], fill=255)
    elif kind == "L":                     # baterai: petir
        d.polygon([(470, 10), (150, 450), (370, 450), (310, 790), (650, 320), (420, 320)], fill=255)
    elif kind == "V":                     # VO2 max: paru-paru
        d.rounded_rectangle((365, 20, 435, 400), 35, fill=255)
        for m in (lambda x: x, lambda x: 800 - x):
            pts = [(330, 250), (250, 190), (150, 300), (70, 480), (30, 700), (90, 770),
                   (230, 730), (330, 660)]
            d.polygon([(m(x), y) for x, y in pts], fill=255)
            d.line([(m(400), 370), (m(300), 450)], fill=255, width=60)
    im = im.crop(im.getbbox())
    im = im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)
    return im if smooth else im.point(lambda v: 255 if v > 110 else 0)


def logo(path, name, width, palette):
    raw = Image.open(f"{ROOT}/tools/gatra-logo.png").convert("RGBA")
    raw = Image.alpha_composite(Image.new("RGBA", raw.size, "white"), raw)
    src = np.asarray(raw.convert("RGB")).astype(float)
    alpha = np.clip((255 - src[..., 2]) / 250, 0, 1)      # putih -> transparan
    a = Image.fromarray((alpha * 255).astype("uint8"))
    a = a.crop(a.point(lambda v: 255 if v > 40 else 0).getbbox())
    if name == "emblem":                  # hanya gambar gunung/ombak, tanpa tulisan
        a = a.crop((0, 0, round(a.width * .325), a.height))
    a = a.resize((width, round(a.height * width / a.width)), Image.LANCZOS)
    if palette in ("mono", "eight"):
        a = a.point(lambda v: 255 if v > 120 else 0)
    out = Image.new("RGB", a.size, 0)
    out.paste(LOGO_COLOR[palette], (0, 0), a)
    out.save(f"{path}/{name}.png")


def contours(path, w, h, is_round):
    n = max(w, h)
    y, x = np.mgrid[0:h, 0:w] / n
    rng, z = np.random.default_rng(7), 0
    for k in range(14):
        fx, fy = rng.uniform(-3.2, 3.2, 2)
        z = z + np.sin(2 * np.pi * (fx * x + fy * y) + rng.uniform(0, 6.28)) / (1 + np.hypot(fx, fy))
    lv = np.floor(z * 3.2)
    line = np.zeros((h, w), bool)
    line[:, 1:] |= lv[:, 1:] != lv[:, :-1]
    line[1:] |= lv[1:] != lv[:-1]
    if is_round:
        line &= np.hypot(x - .5, y - .5) < .5
    Image.fromarray(np.where(line, 0x24, 0).astype("uint8")).convert("RGB").save(f"{path}/background.png")


def app_icon(path, size):
    """Ikon aplikasi: logo Gatra tegak di atas latar putih, dengan sedikit jarak tepi."""
    src = Image.open(f"{ROOT}/tools/gatra-icon.png").convert("RGBA")
    src = Image.alpha_composite(Image.new("RGBA", src.size, "white"), src).convert("RGB")
    box = src.getchannel("B").point(lambda v: 255 if v < 200 else 0).getbbox()
    src = src.crop(box)
    h = round(size * .88)
    src = src.resize((round(src.width * h / src.height), h), Image.LANCZOS)
    out = Image.new("RGB", (size, size), "white")
    out.paste(src, ((size - src.width) // 2, (size - h) // 2))
    out.save(path)


for shape, w, h, palette in TARGETS:
    base = (shape, w) == ("round", 260)
    folder = f"{ROOT}/resources" + ("" if base else f"-{shape}-{w}x{h}")
    dr, fo = f"{folder}/drawables", f"{folder}/fonts"
    os.makedirs(dr, exist_ok=True)
    os.makedirs(fo, exist_ok=True)
    u = unit(shape, w, h)
    # Layar tanpa dukungan font halus memakai huruf hitam-putih tegas
    smooth = palette not in ("mono", "eight") and (w, h) != (205, 148)
    text_font(fo, "time", "0123456789", round(u * .19), smooth)
    text_font(fo, "data", TEXT, max(10, round(u * .058)), smooth)
    text_font(fo, "gauge", TEXT, max(9, round(u * .042)), smooth)
    size = max(9, round(u * .046))
    write_font(fo, "icons", {k: (i, 0, i.width) for k in "ML" for i in [icon(k, size, smooth)]}, size)
    size = max(9, round(u * .040))
    write_font(fo, "rowicons", {k: (i, 0, i.width) for k in "HBVS" for i in [icon(k, size, smooth)]}, size)
    open(f"{fo}/fonts.xml", "w").write("<fonts>\n" + "".join(
        f'    <font id="{i}Font" filename="{i.lower()}.fnt" antialias="{str(smooth).lower()}"/>\n'
        for i in ("Time", "Data", "Gauge", "Icons", "RowIcons")) + "</fonts>\n")

    logo(dr, "logo", round(u * .31), palette)
    items = ['    <bitmap id="Logo" filename="logo.png" dithering="none"/>\n']
    if base:
        items.insert(0, '    <bitmap id="LauncherIcon" filename="launcher_icon.png"/>\n')
    if (shape, w) in EMBLEM:
        logo(dr, "emblem", EMBLEM[shape, w], palette)
        items.append('    <bitmap id="Emblem" filename="emblem.png" dithering="none"/>\n')
    if palette == "rich":
        contours(dr, w, h, shape == "round")
        items.append("""    <bitmap id="Background" filename="background.png" dithering="none">
        <palette disableTransparency="true">
            <color>000000</color>
            <color>242424</color>
        </palette>
    </bitmap>
""")
    open(f"{dr}/drawables.xml", "w").write("<drawables>\n" + "".join(items) + "</drawables>\n")
    st = f"{folder}/strings"
    os.makedirs(st, exist_ok=True)
    open(f"{st}/palette.xml", "w").write(
        f'<strings>\n    <string id="Palette" translatable="false">{palette}</string>\n</strings>\n')

# SDK mengecilkan ikon ini sesuai jam; ikon 500x500 untuk halaman Connect IQ Store
app_icon(f"{ROOT}/resources/drawables/launcher_icon.png", 128)
os.makedirs(f"{ROOT}/store", exist_ok=True)
app_icon(f"{ROOT}/store/icon-500.png", 500)
