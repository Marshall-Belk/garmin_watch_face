"""Turns design/ into watch resources: icons and Fredoka to bitmap fonts, tables to code.

Only needed if you change the artwork or a table, or add a screen size. Setup:
    pip install playwright pillow && playwright install chromium
    python tools/build_assets.py                      # everything
    python tools/build_assets.py round-416x416        # only the sizes you name
    python tools/build_assets.py code                 # only the tables: colors, names, menus
"""
import base64, io, os, re, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageFilter, ImageOps
import design_tables as tables
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
FONT = base64.b64encode((ROOT / "design/Fredoka.woff2").read_bytes()).decode()
DIGITS = "0123456789"
LETTERS = DIGITS + " ,-°ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
# Everything a number under an icon can contain. Values with other letters use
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
ICON = 46  # size of a data icon; the wx_ ones are weather and use the style's own size
# The time's digits again, solid, to put colors behind the outline. The 1 px outline makes
# them reach under the black line, so no background shows between the two.
FILL = (DIGITS + ":", 142, 150, 3, 2)
MENU_ICON = 56  # size of a theme's drawing in the Customize menu
DATA = tables.load()
ICONS, THEMES, ACCENTS, FIXED = DATA["icons"], DATA["themes"], DATA["accents"], DATA["fixed"]


def screen_colors(ending):
    """What a screen with few colors makes of each color in the drawings."""
    swap = {f["color"]: f["color" + ending] for f in FIXED.values()}
    swap[FIXED["paper"]["color"]] = FIXED["white"]["color"]
    for slot in THEMES[0]["colors"].values():
        swap[slot["color"]] = FIXED["white"]["color"] if ending == "_mono" else slot["color" + ending]
    return swap


# How to draw for each kind of screen. The sizes must match that kind's Layout.mc.
#   fonts:   which table above
#   weather: weather icon size, in 416 px units
#   ending:  ending of this kind's columns in the color tables
#   colors:  what each design color becomes. None keeps smooth edges. Otherwise every pixel
#            is one color, with hard edges.
#   levels:  the gap between brightness steps the screen can show in each of R, G and B
#   paper:   mixes one dot in this many into white, to imitate the cream background
#   dots:    fills digits with one pixel in n, so that pure colors look like pastels
FULL_COLOR = dict(fonts=FONTS, weather=34, ending="", colors=None, levels=1, paper=None, dots=1)
MIP64 = dict(fonts=LARGE_TEXT, weather=40, ending="_64", colors=screen_colors("_64"), levels=85, paper=5, dots=1)
MIP8 = dict(fonts=LARGE_TEXT, weather=40, ending="_8", colors=screen_colors("_8"), levels=255, paper=8, dots=3)
MONO = dict(fonts=LARGE_TEXT, weather=40, ending="_mono", colors=screen_colors("_mono"), levels=255, paper=None, dots=1)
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


def paper_tile(style):
    """Off-white for screens without a cream: one tinted pixel in n, on white."""
    n, color = style["paper"], tuple(bytes.fromhex(FIXED["paper"]["color" + style["ending"]][1:]))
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
    write_fnt(out / f"{name}.fnt", f"{name}.png", size, line, round(line * .78), atlas, rows)


def coverage(page, svg, colors, px, n, back="#000", front="#fff"):
    """For each of these colors, how much of every pixel it fills, drawn n times as large."""
    size = px * n
    cells = ""
    for i, color in enumerate(colors):
        # White on black, so that brightness is coverage.
        one = re.sub(r'(fill|stroke)="(#\w{6})"',
                     lambda m: f'{m[1]}="{front if m[2].upper() == color else back}"', svg)
        one = one.replace("<svg ", f'<svg width="{size}" height="{size}" ')
        cells += f'<div style="position:absolute;top:0;left:{i * size}px">{one}</div>'
    sheet = shoot(page, f'<div style="position:absolute;inset:0;background:{back}"></div>{cells}', size * len(colors), size).convert("L")
    return [sheet.crop((i * size, 0, (i + 1) * size, size)) for i in range(len(colors))]


def smooth_layers(page, svg, colors, ink, px):
    """Masks with soft edges. Each color reaches halfway under the ink next to it, so the
    background never shows between the two, nor the color outside the ink. Each also lies
    under the colors after it, for the same reason."""
    n = SUPERSAMPLE
    masks = [m.point(lambda v: 255 if v > 127 else 0) for m in coverage(page, svg, [*colors, ink], px, n)]
    line = masks.pop()
    filled = line
    for m in masks:
        filled = ImageChops.lighter(filled, m)
    areas = [*masks, ImageChops.invert(filled)]  # the last one is outside the drawing
    for _ in range(n * 3 // 2):
        free = line
        for i, area in enumerate(areas):
            grown = ImageChops.darker(area.filter(ImageFilter.MaxFilter(3)), line)
            areas[i] = ImageChops.lighter(area, ImageChops.darker(grown, free))
            free = ImageChops.subtract(free, grown)
        line = free
    result, above = [], None
    for area in reversed(areas[:-1]):
        above = area if above is None else ImageChops.lighter(above, area)
        result.insert(0, above.resize((px, px), Image.BOX))
    # Chrome draws dark text on light a little heavier than light on dark, so ask for it that way.
    return result + [ImageOps.invert(m) for m in coverage(page, svg, [ink], px, 1, "#fff", "#000")]


def pixel_layers(page, svg, colors, ink, px, step):
    """Masks with hard edges: every pixel belongs to one color, and the outline is favored."""
    big = coverage(page, svg, [*colors, ink], px, SUPERSAMPLE)
    areas = None
    for m in big[:-1]:
        areas = m if areas is None else ImageChops.add(areas, m)
    # On the soft edge between ink and a color, ink is what the screen would round to black.
    # Otherwise lines would grow thicker than they are drawn.
    half = lambda m: m.point(lambda v: 255 if v > 127 else 0)
    whole = half(ImageChops.add(areas, big[-1]))
    masks = [half(m) for m in big[:-1]]
    masks.append(ImageChops.darker(half(big[-1]), areas.point(lambda v: 255 if v < (step + 1) // 2 else 0)))
    shares = [m.resize((px, px), Image.BOX) for m in [*masks, whole]]
    result = [Image.new("L", (px, px), 0) for _ in masks]
    for y in range(px):
        for x in range(px):
            *cell, filled = [m.getpixel((x, y)) / 255 for m in shares]
            if filled < 0.45:
                continue
            others = cell[:-1]
            best = len(others) if cell[-1] > 0.42 or cell[-1] >= sum(others) else others.index(max(others))
            result[best].putpixel((x, y), 255)
    return result


def icon_fonts(page, folder, style, k):
    """One small font per icon, with one character per color, named by the letters in
    design_tables.py. The watch draws them on top of each other, each in the color that the
    theme or accent gives it. All share one picture; the compiler takes out what each needs."""
    folder.mkdir(parents=True, exist_ok=True)
    hex_of = {name: color for color, name in tables.known_colors().items()}
    atlas_w, x, y, row, placed = 512, 0, 0, 0, []
    for icon in ICONS:
        px = round((style["weather"] if icon["icon"].startswith("wx_") else ICON) * k)
        drawing = page, tables.icon_svg(icon["icon"]), [hex_of[n] for n in icon["layers"]], hex_of["ink"], px
        masks = pixel_layers(*drawing, style["levels"]) if style["colors"] else smooth_layers(*drawing)
        rows = []
        for layer, mask in zip([*icon["layers"], "ink"], masks):
            box = mask.getbbox() or (0, 0, 1, 1)
            glyph = mask.crop(box)
            if x + glyph.width + 1 > atlas_w:
                x, y, row = 0, y + row + 1, 0
            placed.append((glyph, x, y))
            rows.append(f"char id={ord(tables.LETTERS[layer])} x={x} y={y} width={glyph.width} height={glyph.height} "
                        f"xoffset={box[0]} yoffset={box[1]} xadvance={px} page=0 chnl=15")
            x, row = x + glyph.width + 1, max(row, glyph.height)
        icon["font"] = (px, rows)
    atlas = Image.new("L", (atlas_w, y + row), 0)
    for glyph, gx, gy in placed:
        atlas.paste(glyph, (gx, gy))
    atlas.save(folder / "icons.png", optimize=True)
    for icon in ICONS:
        px, rows = icon["font"]
        write_fnt(folder / f"{icon['icon']}.fnt", "icons.png", px, px, px, atlas, rows)
    (folder / "icons.xml").write_text("<fonts>\n" + "".join(
        f'    <font id="{camel(i["icon"])}Icon" filename="{i["icon"]}.fnt" antialias="{str(not style["colors"]).lower()}" />\n'
        for i in ICONS) + "</fonts>\n", newline="\n")


def write_fnt(path, picture, size, line, base, atlas, rows):
    path.write_text("\n".join([
        f'info face="{path.stem}" size={round(size)} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
        'smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight={line} base={base} scaleW={atlas.width} scaleH={atlas.height} "
        "pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{picture}"', f"chars count={len(rows)}", *rows]) + "\n", newline="\n")


def camel(name):
    return "".join(w.capitalize() for w in name.split("_"))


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
        paper = paper_tile(style)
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
    names = []
    icon_fonts(page, ROOT / f"resources-{name}/icons", style, k)
    if style is not MONO:
        bitmap_font(page, fonts, "fill", FILL, k, crisp, solid=True, dots=style["dots"])
        font_names.append("fill")
        for theme in THEMES:
            names.append(f"theme_{theme['id']}")
            theme_icon(page, theme, round(MENU_ICON * k), style).save(drawables / f"{names[-1]}.png", optimize=True)
        write_color_settings(ROOT / f"resources-{name}/settings", style)
    if style["paper"]:
        paper_tile(style).save(drawables / "paper.png", optimize=True)
        names.append("paper")
    # Everything in this folder is generated, so what is no longer made has no use.
    for old in drawables.glob("*.png"):
        if old.stem not in [*names, "launcher_icon"]:
            old.unlink()
    (fonts / "fonts.xml").write_text("<fonts>\n" + "".join(
        f'    <font id="{camel(n)}Font" filename="{n}.fnt" antialias="{str(not crisp).lower()}" />\n' for n in font_names) + "</fonts>\n", newline="\n")
    (drawables / "drawables.xml").write_text("<drawables>\n" + "".join(
        f'    <bitmap id="{camel(n)}" filename="{n}.png" dithering="none" />\n' for n in names) + "</drawables>\n", newline="\n")
    write_launcher(page, drawables, launcher, style)


def theme_icon(page, theme, px, style):
    """A theme's drawing for the Customize menu. It is made of the theme's own colors. Screens
    with few colors can't show the pale ones, so there each becomes its full color."""
    svg = (ROOT / f"design/theme_icons/{theme['id']}.svg").read_text(encoding="utf-8")
    if style["colors"]:
        swap = {}
        for t in [*THEMES, theme]:
            for slot in t["colors"].values():
                if slot["pale"] != FIXED["white"]["color"]:
                    swap[slot["pale"]] = slot["color" + style["ending"]]
                swap[slot["color"]] = slot["color" + style["ending"]]
        style = {**style, "colors": {**swap, **{f: c for f, c in style["colors"].items() if f not in swap}}}
    return draw_icon(page, svg, px, style)


def offered_accents(ending):
    """The accents this kind of screen can show. The first one means no accent."""
    return [a for a in ACCENTS if a["number"] == "0" or a["color" + ending]]


NOTE = "Generated by tools/build_assets.py from design/{}. Don't edit."


def write_color_settings(folder, style):
    """The theme and accent choices in the phone app. They live with each screen, because
    black-and-white watches offer neither and the others don't all offer every accent."""
    folder.mkdir(parents=True, exist_ok=True)
    setting = lambda key, rows: (
        f'        <setting propertyKey="@Properties.{key}" title="@Strings.{key}">\n'
        '            <settingConfig type="list">\n' + "".join(
        f'            <listEntry value="{r["number"]}">@Strings.{key}{camel(r["id"])}</listEntry>\n' for r in rows)
        + "            </settingConfig>\n        </setting>\n")
    (folder / "colors.xml").write_text(
        f"<resources>\n    <!-- {NOTE.format('themes.csv and accents.csv')} -->\n    <settings>\n"
        + setting("Theme", THEMES) + setting("Accent", offered_accents(style["ending"]))
        + "    </settings>\n</resources>\n", newline="\n")


def write_palettes():
    """Palette.mc for each kind of screen: every color the face draws with."""
    number = lambda color: color.replace("#", "0x")
    array = lambda colors: f"[{', '.join(number(c) for c in colors)}] as Array<Number>"

    def choose(name, rows, default, tag, about, result="Array<Number>?", argument=None):
        cases = "".join(f"            case {n}: return {v};\n" for n, v in rows)
        return (f"\n{about}    {tag}function {name}({argument or name} as Number) as {result} {{\n"
                f"        switch ({argument or name}) {{\n{cases}            default: return {default};\n        }}\n    }}\n")

    def colors(ending, tag=""):
        usual = THEMES[0]["colors"]
        ink = FIXED["ink"]["color" + ending]
        mono = ending == "_mono"
        constants = {"INK": ink, "PAPER": FIXED["paper"]["color" + ending], "DIM": FIXED["dim"]["color" + ending],
                     "WHITE": FIXED["white"]["color" + ending], "GRAY": FIXED["gray"]["color" + ending],
                     **{f"BATTERY_{s.upper()}": ink if mono else usual[s]["color" + ending] for s in ("green", "yellow", "red")}}
        text = "\n" + "".join(f"    {tag}const {n} = {number(c)};\n" for n, c in constants.items())
        shades = lambda t: [FIXED["white"]["color"]] * 16 if mono else [
            t["colors"][s][c + ending] for s in tables.SLOTS for c in ("color", "pale")]
        text += choose("theme", [] if mono else [(t["number"], array(shades(t))) for t in THEMES[1:]], array(shades(THEMES[0])), tag,
            "    // Two colors for each letter of Icons.SLOTS: the theme's own, and a pale one for white\n"
            "    // areas next to it.\n", "Array<Number>", "number")
        text += choose("digits", [] if mono else [(t["number"], array(t["digits" + ending].split())) for t in THEMES if t["digits"]],
            "null", tag, "    // The time's colors, from the first digit to the last, with the colon in the middle.\n"
            "    // Null leaves the digits empty.\n", argument="theme")
        accents = [] if mono else offered_accents(ending)[1:]
        text += choose("accent", [(a["number"], array(tables.accent_shades(a, ending))) for a in accents], "null", tag,
            "    // An accent's color for an icon's first color, other colors, gray areas and white areas.\n"
            "    // Null for no accent.\n", argument="number")
        text += f"\n    {tag}const ACCENTS = [{', '.join(a['number'] for a in [ACCENTS[0], *accents])}] as Array<Number>;\n"
        return text

    def module(themes, bodies):
        fill = "Rez.Fonts.FillFont" if len(themes) > 1 else "null"
        rows = lambda key, items, kind="Strings", ending="": [(r["number"], f"Rez.{kind}.{key}{camel(r['id'])}") for r in items]
        def names(name, key, items, kind, about):
            r = rows(key, items, kind)
            return choose(name, r[1:], r[0][1], "", about, "ResourceId", "number")
        text = names("themeLabel", "Theme", themes, "Strings", "") + names("accentLabel", "Accent", ACCENTS, "Strings", "")
        if len(themes) > 1:
            text += names("themeIcon", "Theme", themes, "Drawables", "    // The drawing next to a theme's name in the menu.\n")
        else:
            text += "\n    // Never shown: a watch with one theme has no theme menu.\n    function themeIcon(number as Number) as ResourceId {\n        return Rez.Drawables.LauncherIcon;\n    }\n"
        return (f"import Toybox.Lang;\n\n// Generated by tools/build_assets.py from themes.csv, theme_colors.csv, accents.csv and\n"
                "// fixed_colors.csv in design/. Don't edit.\nmodule Palette {\n\n"
                "    // What a wearer's watch stores, so a number must never change meaning. First the default.\n"
                f"    const THEMES = [{', '.join(t['number'] for t in themes)}] as Array<Number>;\n"
                + text + "\n    // The digits without an outline, for the colors behind them.\n"
                f"    function fillFont() as ResourceId? {{\n        return {fill};\n    }}\n" + "".join(bodies) + "}\n")

    for folder, themes, bodies in (
            ("source-amoled", THEMES, [colors("")]),
            ("source-mip", THEMES, [colors("_64", "(:colors64) "), colors("_8", "(:colors8) ")]),
            ("source-mono", THEMES[:1], [colors("_mono")])):
        (ROOT / folder / "Palette.mc").write_text(module(themes, bodies), newline="\n")


def write_icon_code():
    """Icons.mc, from design/icons.csv: the number saved on a wearer's watch, the drawing, the
    name in the menus and how it is colored. One table means they can't drift apart."""
    chosen = [i for i in ICONS if i["number"]]
    # Drawings nobody can pick still need a number in the code. It is never saved.
    for spare, icon in enumerate((i for i in ICONS if not i["number"]), 1000):
        icon["code"] = spare
    for icon in chosen:
        icon["code"] = icon["number"]
    name = lambda i: i["icon"].upper()
    groups = list(dict.fromkeys(i["group"] for i in chosen))
    members = lambda g: ("[\n                " + ",\n                ".join(
        name(i) for i in sorted(chosen, key=lambda i: i["label"].lower()) if i["group"] == g)
        + "\n            ] as Array<Number>")

    def grouped(key, default):
        """One return for all icons with the same value, which keeps the code small."""
        values = dict.fromkeys(key(i) for i in ICONS if key(i) != default)
        return "".join("".join(f"            case {name(i)}:\n" for i in ICONS if key(i) == v)
                       + f"                return {v};\n" for v in values) + f"            default: return {default};"

    letters = lambda i: '"' + "".join(tables.LETTERS[n] for n in i["layers"]) + '"'
    (ROOT / "source/Icons.mc").write_text(f"""import Toybox.Lang;

// {NOTE.format('icons.csv')}
module Icons {{

    // The number is what a wearer's watch stores, so it must never change meaning. From 1000
    // on are drawings that can't be picked. Those numbers are never stored.
    enum Kind {{
""" + ",\n".join(f"        {name(i)} = {i['code']}" for i in ICONS) + f"""
    }}

    // Every color a drawing can have, by the letter of its layer in the icon's font. The eight
    // slots come in the order of Palette.theme().
    const SLOTS = "{''.join(tables.SLOTS.values())}";
    const WHITE_LAYER = "{tables.LETTERS['white']}";
    const GRAY_LAYER = "{tables.LETTERS['gray']}";
    const INK_LAYER = "{tables.LETTERS['ink']}";

    // THEMED follows the theme and the accent, WEATHER only the accent, STATUS neither.
    enum Coloring {{
        THEMED,
        WEATHER,
        STATUS
    }}

    function font(icon as Number) as ResourceId {{
        switch (icon) {{
""" + "".join(f"            case {name(i)}: return Rez.Fonts.{camel(i['icon'])}Icon;\n" for i in ICONS) + """            default: return Rez.Fonts.WxUnknownIcon;
        }
    }

    // The layers under the ink, from the bottom up.
    function layers(icon as Number) as String {
        switch (icon) {
""" + grouped(letters, '"w"') + """
        }
    }

    function coloring(icon as Number) as Number {
        switch (icon) {
""" + grouped(lambda i: i["coloring"].upper(), "THEMED") + """
        }
    }

    // The name shown in the menus on the watch and on the phone. Null for a number that
    // can't be picked.
    function label(kind as Number) as ResourceId? {
        switch (kind) {
""" + "".join(f"            case {name(i)}: return Rez.Strings.Icon{camel(i['icon'])};\n" for i in chosen) + f"""            default: return null;
        }}
    }}

    // The menu on the watch shows one group at a time, because {len(chosen)} names are too many to
    // scroll through with buttons.
    enum Group {{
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


def write_settings():
    """What every watch shares: the stored choices, the spots' menus in the phone app, and
    all names."""
    chosen = [i for i in ICONS if i["number"]]
    folder = ROOT / "resources/settings"
    folder.mkdir(parents=True, exist_ok=True)
    spots = [("Left", "heart"), ("Middle", "steps"), ("Right", "bolt")]
    number = {i["icon"]: i["number"] for i in chosen}
    menu = "".join(f'            <listEntry value="{i["number"]}">@Strings.Icon{camel(i["icon"])}</listEntry>\n'
                   for i in sorted(chosen, key=lambda i: i["label"].lower()))
    groups = dict.fromkeys(i["group"] for i in chosen)
    names = [(f"{s}Spot", f"{s} spot") for s, _ in spots]
    names += [(f"Icon{camel(i['icon'])}", i["label"]) for i in chosen]
    names += [(f"Group{g.capitalize()}", g.capitalize()) for g in groups]
    names += [("Theme", "Theme"), ("Accent", "Accent color")]
    names += [(f"Theme{camel(t['id'])}", t["label"]) for t in THEMES] + [(f"Accent{camel(a['id'])}", a["label"]) for a in ACCENTS]
    stored = [(f"{s}Spot", number[d]) for s, d in spots] + [("Theme", 0), ("Accent", 0)]
    (folder / "settings.xml").write_text(
        f"<resources>\n    <!-- {NOTE.format('icons.csv, themes.csv and accents.csv')} -->\n    <properties>\n" + "".join(
        f'        <property id="{key}" type="number">{value}</property>\n' for key, value in stored)
        + "    </properties>\n    <settings>\n" + "".join(
        f'        <setting propertyKey="@Properties.{s}Spot" title="@Strings.{s}Spot">\n'
        f'            <settingConfig type="list">\n{menu}            </settingConfig>\n        </setting>\n'
        for s, _ in spots) + "    </settings>\n    <strings>\n" + "".join(
        f'        <string id="{key}">{label}</string>\n' for key, label in names)
        + "    </strings>\n</resources>\n", newline="\n")


def main():
    wanted = sys.argv[1:] or [*SCREENS, "launcher-icons"]
    unknown = set(wanted) - {*SCREENS, "launcher-icons", "code"}
    if unknown:
        sys.exit(f"Unknown screen: {', '.join(sorted(unknown))}. Known: {', '.join(SCREENS)}, launcher-icons, code")
    write_icon_code()
    write_palettes()
    write_settings()
    if wanted == ["code"]:
        for name, (style, _) in SCREENS.items():
            if style is not MONO:
                write_color_settings(ROOT / f"resources-{name}/settings", style)
        return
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
