"""Turns design/ into watch resources: icons to PNG, Fredoka to bitmap fonts.

Only needed if you change the artwork. Setup:
    pip install playwright pillow && playwright install chromium
    python tools/build_assets.py
"""
import base64, io, os
from pathlib import Path
from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
FONT = base64.b64encode((ROOT / "design/Fredoka.woff2").read_bytes()).decode()
SCREENS = [416, 390, 360, 208]
# Eight-color screens: no blended edges, and only pure colors.
LOW_COLOR = {208}
DIGITS = "0123456789"
# id: (characters, size, line height, letter spacing, outline width), in 416 px units.
FONTS = {
    "time":  (DIGITS + ":", 142, 150, 3, 5),
    "date":  (DIGITS + " ,-°ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", 24, 28, 0.5, 0),
    "value": (DIGITS + ",-", 26, 30, 0, 0),
    "small": (DIGITS + "%", 20, 24, 0, 0),
}
# Sizes for the 208 px screen, still in 416 px units. Small text is relatively larger.
SMALL_SCREEN_FONTS = {
    "time":  (DIGITS + ":", 142, 150, 3, 5),
    "date":  (FONTS["date"][0], 34, 40, 1, 0),
    "value": (DIGITS + ",-", 38, 44, 1, 0),
    "small": (DIGITS + "%", 34, 40, 1, 0),
}
ICONS = {"heart": 46, "steps": 46, "bolt": 46}
WEATHER = 34
SMALL_SCREEN_WEATHER = 40
PURE = {"#EF3E42": "#FF0000", "#5AA9F0": "#00FFFF", "#FFCB3D": "#FFFF00", "#FF9F45": "#FFFF00", "#111111": "#000000"}
SUPERSAMPLE = 8
# Must be a multiple of 8 so the dots line up between tiles.
PAPER_TILE = 40


def paper_tile():
    """Off-white for eight-color screens: one yellow pixel in eight, on white."""
    tile = Image.new("RGB", (PAPER_TILE, PAPER_TILE), (255, 255, 255))
    for y in range(PAPER_TILE):
        for x in range(PAPER_TILE):
            if (x + 3 * y) % 8 == 0:
                tile.putpixel((x, y), (255, 255, 0))
    return tile


def shoot(page, html, w, h, clear=False):
    page.set_viewport_size({"width": w, "height": h})
    page.set_content(f"""<style>@font-face{{font-family:F;font-weight:300 700;
      src:url(data:font/woff2;base64,{FONT})}}*{{margin:0}}body{{font:500 20px F}}
      svg{{display:block}}</style>{html}""")
    page.evaluate("document.fonts.load('500 20px F').then(()=>document.fonts.ready)")
    return Image.open(io.BytesIO(page.screenshot(omit_background=clear)))


def pixel_icon(page, svg, px):
    """Pick one pure color per pixel from a large render, favoring the outline."""
    for soft, pure in PURE.items():
        svg = svg.replace(soft, pure)
    n = SUPERSAMPLE
    svg = svg.replace("<svg ", f'<svg width="{px * n}" height="{px * n}" ')
    big = shoot(page, svg, px * n, px * n, clear=True).convert("RGBA")
    out = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    for y in range(px):
        for x in range(px):
            cell = big.crop((x * n, y * n, (x + 1) * n, (y + 1) * n)).getcolors(n * n)
            solid = {}
            for count, (r, g, b, a) in cell:
                if a > 127:
                    key = tuple(255 if v > 127 else 0 for v in (r, g, b))
                    solid[key] = solid.get(key, 0) + count
            if sum(solid.values()) < n * n * 0.45:
                continue
            ink = solid.get((0, 0, 0), 0)
            color = (0, 0, 0) if ink > n * n * 0.42 else max(solid, key=solid.get)
            out.putpixel((x, y), color + (255,))
    return out


def bitmap_font(page, out, name, spec, k, crisp):
    chars, size, line, spacing, stroke = spec
    size, line, spacing, stroke = size * k, round(line * k), spacing * k, stroke * k
    pad, cell = 10, int(size * 1.3) + 24
    outline = f"color:#fff;-webkit-text-stroke:{stroke}px #000;paint-order:stroke fill;" if stroke else ""
    spans = "".join(
        f'<span style="position:absolute;white-space:pre;left:{i * cell + pad}px;top:{pad}px;'
        f'font-size:{size}px;line-height:{line}px;{outline}">{c}</span>' for i, c in enumerate(chars))
    img = ImageOps.invert(shoot(page, spans, cell * len(chars), line + 2 * pad).convert("L"))
    if crisp:
        img = img.point(lambda v: 255 if v > 110 else 0)
    widths = page.evaluate("[...document.querySelectorAll('span')].map(s=>s.getBoundingClientRect().width)")
    atlas_w = 512 if stroke else 256
    x = y = row = 0
    placed, rows = [], []
    for i, c in enumerate(chars):
        g = img.crop((i * cell, 0, (i + 1) * cell, img.height))
        box = g.getbbox() or (pad, pad, pad + 1, pad + 1)
        g = g.crop(box)
        if x + g.width + 1 > atlas_w:
            x, y, row = 0, y + row + 1, 0
        placed.append((g, x, y))
        rows.append(f"char id={ord(c)} x={x} y={y} width={g.width} height={g.height} "
                    f"xoffset={box[0] - pad} yoffset={box[1] - pad} "
                    f"xadvance={round(widths[i] + spacing)} page=0 chnl=15")
        x, row = x + g.width + 1, max(row, g.height)
    atlas = Image.new("L", (atlas_w, y + row), 0)
    for g, gx, gy in placed:
        atlas.paste(g, (gx, gy))
    atlas.save(out / f"{name}.png", optimize=True)
    (out / f"{name}.fnt").write_text("\n".join([
        f'info face="{name}" size={round(size)} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
        'smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight={line} base={round(line * .78)} scaleW={atlas_w} scaleH={atlas.height} "
        "pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{name}.png"', f"chars count={len(rows)}", *rows]) + "\n", newline="\n")


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=os.environ.get("CHROME"))
        page = browser.new_page()
        for screen in SCREENS:
            k = screen / 416
            low = screen in LOW_COLOR
            base = ROOT / f"resources-round-{screen}x{screen}"
            (base / "fonts").mkdir(parents=True, exist_ok=True)
            (base / "drawables").mkdir(parents=True, exist_ok=True)
            for name, spec in (SMALL_SCREEN_FONTS if low else FONTS).items():
                bitmap_font(page, base / "fonts", name, spec, k, low)
            icons = {f.stem: ICONS.get(f.stem, SMALL_SCREEN_WEATHER if low else WEATHER) for f in sorted((ROOT / "design/icons").glob("*.svg"))}
            for name, px in icons.items():
                px = round(px * k)
                svg = (ROOT / f"design/icons/{name}.svg").read_text()
                if low:
                    icon = pixel_icon(page, svg, px)
                else:
                    icon = shoot(page, svg.replace("<svg ", f'<svg width="{px}" height="{px}" '), px, px, clear=True)
                icon.save(base / "drawables" / f"{name}.png", optimize=True)
            names = list(icons)
            if low:
                paper_tile().save(base / "drawables/paper.png", optimize=True)
                names.append("paper")
            ids = lambda n: "".join(w.capitalize() for w in n.split("_"))
            (base / "fonts/fonts.xml").write_text("<fonts>\n" + "".join(
                f'    <font id="{ids(n)}Font" filename="{n}.fnt" antialias="{str(not low).lower()}" />\n' for n in FONTS) + "</fonts>\n", newline="\n")
            (base / "drawables/drawables.xml").write_text("<drawables>\n" + "".join(
                f'    <bitmap id="{ids(n)}" filename="{n}.png" dithering="none" />\n' for n in names) + "</drawables>\n", newline="\n")
        browser.close()


if __name__ == "__main__":
    main()
