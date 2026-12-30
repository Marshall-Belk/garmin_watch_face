"""Turns design/ into watch resources: icons to PNG, Fredoka to bitmap fonts.

Only needed if you change the artwork or add a screen size. Setup:
    pip install playwright pillow && playwright install chromium
    python tools/build_assets.py                      # every size
    python tools/build_assets.py round-416x416        # only the sizes you name
"""
import base64, csv, io, os, sys
from pathlib import Path
from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
FONT = base64.b64encode((ROOT / "design/Fredoka.woff2").read_bytes()).decode()
DIGITS = "0123456789"
LETTERS = DIGITS + " ,-°ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
# Everything a number under an emblem can contain. Values with other letters use
# the date font. "tiny" is for whatever is still too long, so it has all characters.
VALUES = DIGITS + ",.:-+/%°h()"
# id: (characters, size, line height, letter spacing, outline width), in 416 px units.
FONTS = {
    "time":  (DIGITS + ":", 142, 150, 3, 5),
    "date":  (LETTERS, 24, 28, 0.5, 0),
    "value": (VALUES, 26, 30, 0, 0),
    "small": (VALUES, 20, 24, 0, 0),
    "tiny": (LETTERS + ".:+/%()", 18, 22, 0, 0),
}
# For screens under 300 px. Small text is larger relative to the screen, to stay readable.
LARGE_TEXT = {
    "time":  FONTS["time"],
    "date":  (LETTERS, 34, 40, 1, 0),
    "value": (VALUES, 38, 44, 1, 0),
    "small": (VALUES, 34, 40, 1, 0),
    "tiny": (LETTERS + ".:+/%()", 24, 28, 0.5, 0),
}
EMBLEM = 46  # size of a data emblem; the wx_ ones are weather and use the style's own size
CREAM = "#FBF5E6"
# The time's digits again, solid, to put a theme's colors behind the outline. The 1 px
# outline makes them reach under the black line, so no background shows between the two.
FILL = (DIGITS + ":", 142, 150, 3, 2)
# The emblems that change with the theme: column in design/themes.csv, icon, its usual color.
THEMED = [("red", "heart", "#EF3E42"), ("blue", "steps", "#5AA9F0"), ("yellow", "bolt", "#FFCB3D")]
# How to draw for each kind of screen. The sizes must match that kind's Layout.mc.
#   fonts:   which table above
#   weather: weather icon size, in 416 px units
#   colors:  what each design color becomes. None keeps the artwork as drawn, with smooth
#            edges. Otherwise every pixel is one of these colors, with hard edges.
#   levels:  the gap between brightness steps the screen can show in each of R, G and B
#   paper:   (color, n) mixes one pixel in n into white, to imitate the cream background
#   theme:   ending of this kind's columns in design/themes.csv. None has no themes.
#   dots:    fills digits with one pixel in n, so that pure colors look like pastels
FULL_COLOR = dict(fonts=FONTS, weather=34, colors=None, levels=1, paper=None, theme="", dots=1)
MIP64 = dict(fonts=LARGE_TEXT, weather=40, levels=85, paper=((255, 255, 170), 5), theme="_64", dots=1, colors={
    "#EF3E42": "#FF0000", "#5AA9F0": "#55AAFF", "#FFCB3D": "#FFAA00", "#FF9F45": "#FFAA55",
    "#6CC47A": "#55AA55", "#B79AF0": "#AA55FF", "#F7A3A8": "#FFAAAA", "#5CC9BD": "#55AAAA", "#CFC9BC": "#AAAAAA",
    "#111111": "#000000", CREAM: "#FFFFFF"})
MIP8 = dict(fonts=LARGE_TEXT, weather=40, levels=255, paper=((255, 255, 0), 8), theme="_8", dots=3, colors={
    "#EF3E42": "#FF0000", "#5AA9F0": "#00FFFF", "#FFCB3D": "#FFFF00", "#FF9F45": "#FFFF00",
    "#6CC47A": "#00FF00", "#B79AF0": "#FF00FF", "#F7A3A8": "#FF00FF", "#5CC9BD": "#00FFFF", "#CFC9BC": "#FFFFFF",
    "#111111": "#000000", CREAM: "#FFFFFF"})
MONO = dict(fonts=LARGE_TEXT, weather=40, levels=255, paper=None, theme=None, dots=1, colors={
    "#EF3E42": "#FFFFFF", "#5AA9F0": "#FFFFFF", "#FFCB3D": "#FFFFFF", "#FF9F45": "#FFFFFF",
    "#6CC47A": "#FFFFFF", "#B79AF0": "#FFFFFF", "#F7A3A8": "#FFFFFF", "#5CC9BD": "#FFFFFF", "#CFC9BC": "#FFFFFF",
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
    page.set_content(f"""<style>@font-face{{font-family:Fredoka;font-weight:300 700;
      src:url(data:font/woff2;base64,{FONT})}}*{{margin:0}}body{{font:500 20px Fredoka}}
      svg{{display:block}}</style>{html}""")
    page.evaluate("document.fonts.load('500 20px Fredoka').then(()=>document.fonts.ready)")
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


def bitmap_font(page, out, name, spec, k, crisp, solid=False, dots=1):
    chars, size, line, spacing, stroke = spec
    size, line, spacing, stroke = size * k, round(line * k), spacing * k, stroke * k
    pad, cell = 10, int(size * 1.3) + 24
    outline = f"color:{'#000' if solid else '#fff'};-webkit-text-stroke:{stroke}px #000;paint-order:stroke fill;" if stroke else ""
    spans = "".join(
        f'<span style="position:absolute;white-space:pre;left:{i * cell + pad}px;top:{pad}px;'
        f'font-size:{size}px;line-height:{line}px;{outline}">{c}</span>' for i, c in enumerate(chars))
    img = ImageOps.invert(shoot(page, spans, cell * len(chars), line + 2 * pad).convert("L"))
    if crisp:
        img = img.point(lambda v: 255 if v > 110 else 0)
    if dots > 1:
        for y in range(img.height):
            for x in range(img.width):
                if (x + y) % dots:
                    img.putpixel((x, y), 0)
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
    font_names = list(style["fonts"])
    themed = style["theme"] is not None
    if themed:
        bitmap_font(page, fonts, "fill", FILL, k, crisp, solid=True, dots=style["dots"])
        font_names.append("fill")
    names = [f.stem for f in sorted((ROOT / "design/icons").glob("*.svg"))]
    for icon in names:
        px = round((style["weather"] if icon.startswith("wx_") else EMBLEM) * k)
        svg = (ROOT / f"design/icons/{icon}.svg").read_text()
        draw_icon(page, svg, px, style).save(drawables / f"{icon}.png", optimize=True)
    for theme in read_themes() if themed else []:
        for column, icon, usual in THEMED:
            shade = theme[column + style["theme"]]
            if shade:
                svg = (ROOT / f"design/icons/{icon}.svg").read_text().replace(usual, shade)
                draw_icon(page, svg, round(EMBLEM * k), style).save(drawables / f"{icon}_{theme['id']}.png", optimize=True)
                names.append(f"{icon}_{theme['id']}")
    if themed:
        write_theme_setting(ROOT / f"resources-{name}/settings")
    if style["paper"]:
        paper_tile(*style["paper"]).save(drawables / "paper.png", optimize=True)
        names.append("paper")
    ids = lambda n: "".join(w.capitalize() for w in n.split("_"))
    (fonts / "fonts.xml").write_text("<fonts>\n" + "".join(
        f'    <font id="{ids(n)}Font" filename="{n}.fnt" antialias="{str(not crisp).lower()}" />\n' for n in font_names) + "</fonts>\n", newline="\n")
    (drawables / "drawables.xml").write_text("<drawables>\n" + "".join(
        f'    <bitmap id="{ids(n)}" filename="{n}.png" dithering="none" />\n' for n in names) + "</drawables>\n", newline="\n")
    write_launcher(page, drawables, launcher, style)


def read_themes():
    return list(csv.DictReader((ROOT / "design/themes.csv").open(encoding="utf-8")))


def write_theme_setting(folder):
    """The theme choice in the phone app. Lives with each screen, so that black-and-white
    watches, which can't show it, don't offer it."""
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "theme.xml").write_text(
        "<resources>\n    <!-- Generated by tools/build_assets.py from design/themes.csv. Don't edit. -->\n"
        "    <settings>\n"
        '        <setting propertyKey="@Properties.Theme" title="@Strings.Theme">\n'
        '            <settingConfig type="list">\n' + "".join(
        f'            <listEntry value="{t["number"]}">@Strings.Theme{t["id"].capitalize()}</listEntry>\n' for t in read_themes())
        + "            </settingConfig>\n        </setting>\n    </settings>\n</resources>\n", newline="\n")


def write_theme_code():
    """ThemeColors for each kind of screen, from design/themes.csv. The first theme is the
    default: the face as it looks without a theme."""
    themes = read_themes()
    note = "Generated by tools/build_assets.py from design/themes.csv. Don't edit."

    def digits(ending, tag=""):
        rows = [(t["number"], t["digits" + ending]) for t in themes if t["digits" + ending]]
        return f"""
    // The time's colors, from the first digit to the last, with the colon in the middle.
    // Null leaves the digits empty.
    {tag}function digits(theme as Number) as Array<Number>? {{
        switch (theme) {{
""" + "".join(f"            case {n}: return [{', '.join(c.replace('#', '0x') for c in v.split())}] as Array<Number>;\n"
                      for n, v in rows) + """            default: return null;
        }
    }
"""

    def module(numbers, body):
        return f"""import Toybox.Lang;

// {note}
module ThemeColors {{

    // What a wearer's watch stores, so a number must never change meaning.
    const NUMBERS = [{', '.join(numbers)}] as Array<Number>;
{body}}}
"""

    label = """
    function label(theme as Number) as ResourceId {
        switch (theme) {
""" + "".join(f"            case {t['number']}: return Rez.Strings.Theme{t['id'].capitalize()};\n" for t in themes[1:]) \
        + f"            default: return Rez.Strings.Theme{themes[0]['id'].capitalize()};" + """
        }
    }
"""
    pictures = """
    function fillFont() as ResourceId? {
        return Rez.Fonts.FillFont;
    }

    // Null for an emblem that looks the same in every theme.
    function picture(theme as Number, kind as Number) as ResourceId? {
        switch (theme) {
""" + "".join(f"            case {t['number']}:\n                switch (kind) {{\n" + "".join(
        f"                    case Emblems.{icon.upper()}: return Rez.Drawables.{icon.capitalize()}{t['id'].capitalize()};\n"
        for column, icon, _ in THEMED if t[column]) + "                    default: return null;\n                }\n"
        for t in themes if any(t[c] for c, _, _ in THEMED)) + """            default: return null;
        }
    }
"""
    none = """
    // One ink, so there is nothing to choose and nothing to color.
    function digits(theme as Number) as Array<Number>? {
        return null;
    }

    function fillFont() as ResourceId? {
        return null;
    }

    function picture(theme as Number, kind as Number) as ResourceId? {
        return null;
    }
"""
    numbers = [t["number"] for t in themes]
    (ROOT / "source-amoled/ThemeColors.mc").write_text(module(numbers, label + digits("") + pictures), newline="\n")
    (ROOT / "source-mip/ThemeColors.mc").write_text(
        module(numbers, label + digits("_64", "(:colors64) ") + digits("_8", "(:colors8) ") + pictures), newline="\n")
    (ROOT / "source-mono/ThemeColors.mc").write_text(module(numbers[:1], label + none), newline="\n")


def write_emblem_code():
    """The lookup code and the settings menu, from design/emblems.csv.

    The number saved on a wearer's watch, the picture and the menu label must agree. Writing
    all three from one table means they can't drift apart.
    """
    rows = list(csv.DictReader((ROOT / "design/emblems.csv").open(encoding="utf-8")))
    note = "Generated by tools/build_assets.py from design/emblems.csv. Don't edit."
    groups = list(dict.fromkeys(r["group"] for r in rows))
    members = lambda g: ("[\n                " + ",\n                ".join(
        r["icon"].upper() for r in sorted(rows, key=lambda r: r["label"].lower()) if r["group"] == g)
        + "\n            ] as Array<Number>")
    camel = lambda n: "".join(w.capitalize() for w in n.split("_"))
    (ROOT / "source/Emblems.mc").write_text(f"""import Toybox.Lang;

// {note}
module Emblems {{

    // The number is what a wearer's watch stores, so it must never change meaning.
    enum Kind {{
""" + ",\n".join(f"        {r['icon'].upper()} = {r['number']}" for r in rows) + """
    }

    // Null for a number that is not an emblem.
    function picture(kind as Number) as ResourceId? {
        switch (kind) {
""" + "".join(f"            case {r['icon'].upper()}: return Rez.Drawables.{camel(r['icon'])};\n" for r in rows) + """            default: return null;
        }
    }

    // The name shown in the menus on the watch and on the phone.
    function label(kind as Number) as ResourceId? {
        switch (kind) {
""" + "".join(f"            case {r['icon'].upper()}: return Rez.Strings.Emblem{camel(r['icon'])};\n" for r in rows) + """            default: return null;
        }
    }

    // The menu on the watch shows one group at a time, because 63 names are too many to
    // scroll through with buttons.
    enum Group {
""" + ",\n".join(f"        GROUP_{g.upper()}" for g in groups) + f"""
    }}
    const GROUP_COUNT = {len(groups)};

    function groupLabel(group as Number) as ResourceId {{
        switch (group) {{
""" + "".join(f"            case GROUP_{g.upper()}: return Rez.Strings.Group{g.capitalize()};\n" for g in groups[:-1])
        + f"            default: return Rez.Strings.Group{groups[-1].capitalize()};" + """
        }
    }

    function inGroup(group as Number) as Array<Number> {
        switch (group) {
""" + "".join(f"            case GROUP_{g.upper()}: return {members(g)};\n" for g in groups[:-1])
        + f"            default: return {members(groups[-1])};" + """
        }
    }
}
""", newline="\n")
    folder = ROOT / "resources/settings"
    folder.mkdir(parents=True, exist_ok=True)
    spots = [("Left", "heart"), ("Middle", "steps"), ("Right", "bolt")]
    number = {r["icon"]: r["number"] for r in rows}
    menu = "".join(f'            <listEntry value="{r["number"]}">@Strings.Emblem{camel(r["icon"])}</listEntry>\n'
                   for r in sorted(rows, key=lambda r: r["label"].lower()))
    (folder / "settings.xml").write_text(f"<resources>\n    <!-- {note} -->\n    <properties>\n" + "".join(
        f'        <property id="{s}Spot" type="number">{number[d]}</property>\n' for s, d in spots)
        + f'        <property id="Theme" type="number">{read_themes()[0]["number"]}</property>\n'
        + "    </properties>\n    <settings>\n" + "".join(
        f'        <setting propertyKey="@Properties.{s}Spot" title="@Strings.{s}Spot">\n'
        f'            <settingConfig type="list">\n{menu}            </settingConfig>\n        </setting>\n'
        for s, _ in spots) + "    </settings>\n    <strings>\n" + "".join(
        f'        <string id="{s}Spot">{s} spot</string>\n' for s, _ in spots) + "".join(
        f'        <string id="Emblem{camel(r["icon"])}">{r["label"]}</string>\n' for r in rows)
        + "".join(f'        <string id="Group{g.capitalize()}">{g.capitalize()}</string>\n' for g in groups)
        + '        <string id="Theme">Color theme</string>\n' + "".join(
        f'        <string id="Theme{t["id"].capitalize()}">{t["label"]}</string>\n' for t in read_themes())
        + "    </strings>\n</resources>\n", newline="\n")


def main():
    wanted = sys.argv[1:] or [*SCREENS, "launcher-icons"]
    unknown = set(wanted) - {*SCREENS, "launcher-icons"}
    if unknown:
        sys.exit(f"Unknown screen: {', '.join(sorted(unknown))}. Known: {', '.join(SCREENS)}, launcher-icons")
    write_emblem_code()
    write_theme_code()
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
