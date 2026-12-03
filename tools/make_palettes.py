# Genera las texturas de colores (trajes) para cada cuerpo base de KayKit y la
# paleta del vestuario para cada combinación de colores.
# Las texturas de KayKit son una rejilla de 8x4 casillas de color (128x256 px),
# así que recolorear = cambiar el color de ciertas casillas conservando su degradado.
import sys, os, colorsys
from PIL import Image

CH = sys.argv[1]       # carpeta assets/characters
WD = sys.argv[2]       # carpeta assets/wardrobe
OUT = os.path.join(WD, "colors")
os.makedirs(OUT, exist_ok=True)

# casillas que hacen de tela principal (P), secundaria (S) y metal (M) en cada base
BASES = {
    "knight": {"file": "knight_texture.png", "P": [8, 18], "S": [15], "M": [3, 7, 9, 16],
               "orig": ("#d3252a", "#4a5155", "#c0cacd")},
    "mage": {"file": "mage_texture.png", "P": [8, 9, 15], "S": [10, 17], "M": [3, 4, 11],
             "orig": ("#484471", "#a41a5a", "#c0cacd")},
    "rogue": {"file": "rogue_texture.png", "P": [8, 9, 17], "S": [21], "M": [3, 10, 11],
              "orig": ("#008353", "#9b5a45", "#c0cacd")},
    "barbarian": {"file": "barbarian_texture.png", "P": [8, 9, 18], "S": [6], "M": [3, 11],
                  "orig": ("#4d6c82", "#9b5a45", "#c0cacd")},
    "skeleton": {"file": "skeletons/skeleton_texture.png", "P": [18, 15, 17], "S": [7], "M": [3, 4],
                 "orig": ("#6c233c", "#6b5c53", "#b0b8bc")},
}
# combinaciones: primario, secundario, metal
PRESETS = {
    "carmesi": ("#b3202a", "#e0a93a", "#c9d1d5"),
    "azur": ("#2f62b8", "#e8e4d8", "#c9d1d5"),
    "bosque": ("#2f8a3e", "#8a5a32", "#a9b2b6"),
    "jade": ("#1f9a8a", "#e8d9a8", "#c9d1d5"),
    "noche": ("#2a2440", "#5a4f6e", "#5f676e"),
    "violeta": ("#6a3ab0", "#f0c040", "#c9d1d5"),
    "nieve": ("#e6eef7", "#69b8e8", "#e4f2fb"),
    "oro": ("#f0f0ea", "#e2b13c", "#f2c443"),
    "ambar": ("#e07a1c", "#7a3e1e", "#c9a46a"),
    "oliva": ("#6b7a32", "#7a4f2a", "#8f969a"),
    "festivo": ("#d02a86", "#f5c62a", "#f2c443"),
    "ceniza": ("#3a3a3a", "#d83a2a", "#3f4448"),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def recolor_cell(im, cell, target, metal=False):
    cx, cy = cell % 8, cell // 8
    box = (cx * 128, cy * 256, cx * 128 + 128, cy * 256 + 256)
    reg = im.crop(box)
    px = reg.load()
    w, h = reg.size
    ls = [lum([v / 255 for v in px[x, y][:3]]) for y in range(h) for x in range(w)]
    lmean = max(1e-3, sum(ls) / len(ls))
    t = rgb(target)
    lt = max(1e-3, lum(t))
    # luminancia final: mezcla entre la del color pedido y la de la casilla original
    goal = lt * 0.75 + lmean * 0.25 if not metal else lt * 0.55 + lmean * 0.45
    base = [min(1.0, c * goal / lt) for c in t]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            k = lum((r / 255, g / 255, b / 255)) / lmean
            px[x, y] = tuple(int(max(0, min(1, c * k)) * 255) for c in base) + (a,)
    im.paste(reg, box)


def body_texture(base, preset):
    info = BASES[base]
    im = Image.open(os.path.join(CH, info["file"])).convert("RGBA")
    P, S, M = PRESETS[preset]
    for c in info["P"]:
        recolor_cell(im, c, P)
    for c in info["S"]:
        recolor_cell(im, c, S)
    for c in info["M"]:
        recolor_cell(im, c, M, metal=True)
    return im


# paleta del vestuario: fila 0 = P claro, P, P oscuro, S claro, S, S oscuro, M claro, M oscuro
def wardrobe_palette(P, S, M):
    im = Image.open(os.path.join(WD, "wardrobe_palette.png")).convert("RGBA")
    shades = [(P, 1.25), (P, 1.0), (P, 0.6), (S, 1.2), (S, 1.0), (S, 0.65), (M, 1.1), (M, 0.6)]
    px = im.load()
    for i, (col, k) in enumerate(shades):
        c = rgb(col)
        for y in range(32):
            g = (1.08 - 0.22 * (y / 31.0)) * k
            for x in range(32):
                px[i * 32 + x, y] = tuple(int(max(0, min(1, v * g)) * 255) for v in c) + (255,)
    return im


SKIN = (246, 192, 156)
BONE = "#eadbc0"


def boneify(im):
    """Para esqueletos con ropa humana: las casillas de piel pasan a color hueso."""
    im = im.copy()
    for cell in range(32):
        cx, cy = cell % 8, cell // 8
        r, g, b, _ = im.getpixel((cx * 128 + 64, cy * 256 + 128))
        if abs(r - SKIN[0]) + abs(g - SKIN[1]) + abs(b - SKIN[2]) < 40:
            recolor_cell(im, cell, BONE)
    return im


for base in BASES:
    for preset in PRESETS:
        im = body_texture(base, preset)
        im.save(os.path.join(OUT, f"{base}_{preset}.png"), optimize=True)
        if base != "skeleton":
            boneify(im).save(os.path.join(OUT, f"{base}_{preset}_esq.png"), optimize=True)
    if base != "skeleton":
        orig = Image.open(os.path.join(CH, BASES[base]["file"])).convert("RGBA")
        boneify(orig).save(os.path.join(OUT, f"{base}_original_esq.png"), optimize=True)
    wardrobe_palette(*BASES[base]["orig"]).save(os.path.join(OUT, f"wardrobe_{base}_original.png"), optimize=True)
for preset, (P, S, M) in PRESETS.items():
    wardrobe_palette(P, S, M).save(os.path.join(OUT, f"wardrobe_{preset}.png"), optimize=True)
print("ok", len(os.listdir(OUT)))
