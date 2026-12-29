"""Turns design/ into watch resources: icons to PNG, Fredoka to bitmap fonts.

Only needed if you change the artwork or add a screen size. Setup:
    pip install playwright pillow && playwright install chromium
    python tools/build_assets.py                      # every size
    python tools/build_assets.py round-416x416        # only the sizes you name
"""
import base64, io, os, sys
from pathlib import Path
from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
FONT = base64.b64encode((ROOT / "design/Fredoka.woff2").read_bytes()).decode()
DIGITS = "0123456789"
LETTERS = DIGITS + " ,-°ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
# id: (characters, size, line height, letter spacing, outline width), in 416 px units.
FONTS = {
    "time":  (DIGITS + ":", 142, 150, 3, 5),
    "date":  (LETTERS, 24, 28, 0.5, 0),
    "value": (DIGITS + ",-", 26, 30, 0, 0),
    "small": (DIGITS + "%", 20, 24, 0, 0),
}
# For screens under 300 px. Small text is larger relative to the screen, to stay readable.
LARGE_TEXT = {
    "time":  FONTS["time"],
    "date":  (LETTERS, 34, 40, 1, 0),
    "value": (DIGITS + ",-", 38, 44, 1, 0),
    "small": (DIGITS + "%", 34, 40, 1, 0),
}
ICONS = {"heart": 46, "steps": 46, "bolt": 46}
CREAM = "#FBF5E6"
# How to draw for each kind of screen. The sizes must match that kind's Layout.mc.
#   fonts:   which table above
#   weather: weather icon size, in 416 px units
#   colors:  what each design color becomes. None keeps the artwork as drawn, with smooth
#            edges. Otherwise every pixel is one of these colors, with hard edges.
#   levels:  the gap between brightness steps the screen can show in each of R, G and B
#   paper:   (color, n) mixes one pixel in n into white, to imitate the cream background
FULL_COLOR = dict(fonts=FONTS, weather=34, colors=None, levels=1, paper=None)
MIP64 = dict(fonts=LARGE_TEXT, weather=40, levels=85, paper=((255, 255, 170), 5), colors={
    "#EF3E42": "#FF0000", "#5AA9F0": "#55AAFF", "#FFCB3D": "#FFAA00", "#FF9F45": "#FFAA55",
    "#111111": "#000000", CREAM: "#FFFFFF"})
MIP8 = dict(fonts=LARGE_TEXT, weather=40, levels=255, paper=((255, 255, 0), 8), colors={
    "#EF3E42": "#FF0000", "#5AA9F0": "#00FFFF", "#FFCB3D": "#FFFF00", "#FF9F45": "#FFFF00",
    "#111111": "#000000", CREAM: "#FFFFFF"})
MONO = dict(fonts=LARGE_TEXT, weather=40, levels=255, paper=None, colors={
    "#EF3E42": "#FFFFFF", "#5AA9F0": "#FFFFFF", "#FFCB3D": "#FFFFFF", "#FF9F45": "#FFFFFF",
    "#111111": "#000000", CREAM: "#FFFFFF"})
# Every supported screen: (kind, launcher icon size most of its watches use). The key is the
# folder suffix Garmin's compiler matches, so a new watch with a listed screen needs nothing.
SCREENS = {
    "round-466x466": (FULL_COLOR, 65),
    "round-454x454": (FULL_COLOR, 65),
    "round-416x416": (FULL_COLOR, 60),
    "round-390x390": (FULL_COLOR, 54),
    "round-360x360": (FULL_COLOR, 60),
    "rectangle-448x486": (FULL_COLOR, 65),
    "rectangle-320x360": (FULL_COLOR, 40),
    "round-280x280": (MIP64, 40),
    "round-260x260": (MIP64, 40),
    "round-240x240": (MIP64, 40),
    "round-218x218": (MIP64, 40),
    "round-208x208": (MIP8, 35),
    "semioctagon-176x176": (MONO, 62),
    "semioctagon-166x166": (MONO, 52),
    "semioctagon-163x156": (MONO, 54),
}
# Launcher icon sizes for watches that differ from the rest of their screen size.
# monkey.jungle says which watch uses which.
ODD_LAUNCHERS = {26: MONO, 38: FULL_COLOR, 56: FULL_COLOR, 60: FULL_COLOR, 61: FULL_COLOR, 70: FULL_COLOR}
SUPERSAMPLE = 8
# Must be a multiple of 8 and 5, the paper patterns, so the dots line up between tiles.
PAPER_TILE = 40


def paper_tile(color, n):
    """Off-white for screens without a cream: one tinted pixel in n, on white."""
    # Shifting each row spreads the dots evenly. A shift that shares a factor with n would
    # line them up in columns, which look like stripes.
    shift = 3 if n == 8 else 2
    tile = Image.new("RGB", (PAPER_TILE, PAPER_TILE), (255, 255, 255))
    for y in range(PAPER_TILE):
        for x in range(PAPER_TILE):
            if (x + shift * y) % n == 0:
                tile.putpixel((x, y), color)
    return tile


def shoot(page, html, w, h, clear=False):
    page.set_viewport_size({"width": w, "height": h})
    page.set_content(f"""<style>@font-face{{font-family:F;font-weight:300 700;
      src:url(data:font/woff2;base64,{FONT})}}*{{margin:0}}body{{font:500 20px F}}
      svg{{display:block}}</style>{html}""")
    page.evaluate("document.fonts.load('500 20px F').then(()=>document.fonts.ready)")
    return Image.open(io.BytesIO(page.screenshot(omit_background=clear)))


def pixel_icon(page, svg, px, style):
    """Pick one screen color per pixel from a large render, favoring the outline."""
    step = style["levels"]
    for soft, pure in style["colors"].items():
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
                    key = tuple((v + step // 2) // step * step for v in (r, g, b))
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


def draw_icon(page, svg, px, style):
    if style["colors"]:
        return pixel_icon(page, svg, px, style)
    return shoot(page, svg.replace("<svg ", f'<svg width="{px}" height="{px}" '), px, px, clear=True)


def write_launcher(page, folder, px, style):
    """The icon shown in the watch's menus. Its own XML file, so a folder can hold only this."""
    folder.mkdir(parents=True, exist_ok=True)
    svg = (ROOT / "design/launcher_icon.svg").read_text()
    icon = draw_icon(page, svg, px, style)
    if style["paper"]:
        # Give the icon the same off-white pattern as the face.
        paper = paper_tile(*style["paper"])
        for y in range(px):
            for x in range(px):
                if icon.getpixel((x, y)) == (255, 255, 255, 255):
                    icon.putpixel((x, y), paper.getpixel((x % PAPER_TILE, y % PAPER_TILE)) + (255,))
    icon.save(folder / "launcher_icon.png", optimize=True)
    (folder / "launcher.xml").write_text(
        '<drawables>\n    <bitmap id="LauncherIcon" filename="launcher_icon.png" dithering="none" />\n</drawables>\n',
        newline="\n")


def build_screen(page, name, style, launcher):
    width, height = map(int, name.split("-")[1].split("x"))
    # The design is square. On other shapes it fills the largest square that fits.
    k = min(width, height) / 416
    crisp = style["colors"] is not None
    fonts, drawables = ROOT / f"resources-{name}/fonts", ROOT / f"resources-{name}/drawables"
    fonts.mkdir(parents=True, exist_ok=True)
    drawables.mkdir(parents=True, exist_ok=True)
    for font, spec in style["fonts"].items():
        bitmap_font(page, fonts, font, spec, k, crisp)
    names = [f.stem for f in sorted((ROOT / "design/icons").glob("*.svg"))]
    for icon in names:
        px = round(ICONS.get(icon, style["weather"]) * k)
        svg = (ROOT / f"design/icons/{icon}.svg").read_text()
        draw_icon(page, svg, px, style).save(drawables / f"{icon}.png", optimize=True)
    if style["paper"]:
        paper_tile(*style["paper"]).save(drawables / "paper.png", optimize=True)
        names.append("paper")
    ids = lambda n: "".join(w.capitalize() for w in n.split("_"))
    (fonts / "fonts.xml").write_text("<fonts>\n" + "".join(
        f'    <font id="{ids(n)}Font" filename="{n}.fnt" antialias="{str(not crisp).lower()}" />\n' for n in FONTS) + "</fonts>\n", newline="\n")
    (drawables / "drawables.xml").write_text("<drawables>\n" + "".join(
        f'    <bitmap id="{ids(n)}" filename="{n}.png" dithering="none" />\n' for n in names) + "</drawables>\n", newline="\n")
    write_launcher(page, drawables, launcher, style)


def main():
    wanted = sys.argv[1:] or [*SCREENS, "launcher-icons"]
    unknown = set(wanted) - {*SCREENS, "launcher-icons"}
    if unknown:
        sys.exit(f"Unknown screen: {', '.join(sorted(unknown))}. Known: {', '.join(SCREENS)}, launcher-icons")
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=os.environ.get("CHROME"))
        page = browser.new_page()
        for name in wanted:
            if name == "launcher-icons":
                for px, style in ODD_LAUNCHERS.items():
                    write_launcher(page, ROOT / f"launcher-icons/{px}px", px, style)
            else:
                build_screen(page, name, *SCREENS[name])
        browser.close()


if __name__ == "__main__":
    main()
