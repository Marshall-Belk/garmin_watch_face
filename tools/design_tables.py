"""Reads and checks the tables in design/. Used by build_assets.py and update_design_page.py.

    icons.csv         every drawing in design/icons/, and how a theme or accent colors it
    themes.csv        the themes, and the colors of the time's digits
    theme_colors.csv  what each theme makes of the eight colors used in the drawings
    accents.csv       the accent colors
    fixed_colors.csv  ink, white, gray and the background, which no theme changes

Columns ending in _64, _8 and _mono hold the version for screens with that many colors.
A mistake stops the program with a message that names the table and the row.
"""
import csv, re, sys
from pathlib import Path

DESIGN = Path(__file__).resolve().parent.parent / "design"
# The eight colors a drawing may use, next to ink, white and gray. The letter names that
# color's layer in an icon's font. See layers().
SLOTS = {"red": "r", "orange": "o", "yellow": "y", "green": "g", "teal": "t", "blue": "b", "purple": "v", "pink": "p"}
LETTERS = {**SLOTS, "white": "w", "gray": "s", "ink": "k"}
COLORINGS = ("themed", "weather", "status")
HEX = re.compile(r"#[0-9A-F]{6}")
# How much white an accent's lighter shades hold: a second color, gray areas, white areas.
SECOND_WHITE, GRAY_WHITE, WHITE_WHITE = 0.62, 0.75, 0.80


def stop(table, problem):
    sys.exit(f"design/{table}: {problem}")


def read(table):
    with (DESIGN / table).open(encoding="utf-8-sig", newline="") as file:
        return list(csv.DictReader(file))


def check_color(table, row, column, ending="", blank=False):
    """A color must be written as #RRGGBB and be one that the kind of screen can show."""
    value = row[column]
    where = f"{' '.join(v for v in list(row.values())[:2] if v)}, {column}"
    if value == "" and blank:
        return
    if not HEX.fullmatch(value):
        stop(table, f"{where} is '{value}'. Write a color as #RRGGBB, in capitals.")
    step = {"_64": 85, "_8": 255, "_mono": 255}.get(ending, 1)
    if any(int(value[i:i + 2], 16) % step for i in (1, 3, 5)):
        stop(table, f"{where} is {value}, which that screen can't show. Use steps of {step:02X}.")


def check_list(table, rows, key):
    """Numbers are what a watch has saved, so each needs its own, and 0 is the default."""
    numbers = [r["number"] for r in rows if r["number"]]
    for number in numbers:
        if not number.isdigit():
            stop(table, f"number '{number}' is not a whole number.")
    for values, name in ((numbers, "number"), ([r[key] for r in rows], key)):
        twice = {v for v in values if values.count(v) > 1}
        if twice:
            stop(table, f"{name} {', '.join(sorted(twice))} is used twice.")
    for r in rows:
        if not re.fullmatch(r"[a-z][a-z0-9_]*", r[key]):
            stop(table, f"'{r[key]}' can't be a name. Use small letters, digits and _.")


def known_colors():
    """The colors that drawings are made of, each with its name."""
    colors = {r["color"]: r["slot"] for r in read("theme_colors.csv") if r["theme"] == "vanilla"}
    return {**colors, **{f["color"]: f["id"] for f in read("fixed_colors.csv") if f["id"] in LETTERS}}


def colors_in(svg):
    """Every color of a drawing, in the order they first appear."""
    return list(dict.fromkeys(c.upper() for c in re.findall(r'(?:fill|stroke)="(?!none")([^"]*)"', svg)))


def icon_svg(name):
    return (DESIGN / f"icons/{name}.svg").read_text(encoding="utf-8")


def layers(name, known=None):
    """The names of a drawing's colors without ink, in the order they first appear."""
    known = known or known_colors()
    return [known[c] for c in colors_in(icon_svg(name)) if known[c] != "ink"]


def load():
    """All tables, checked. The themes get their colors: theme["colors"][slot]."""
    fixed = {r["id"]: r for r in read("fixed_colors.csv")}
    for name in ("ink", "white", "gray", "paper", "dim"):
        if name not in fixed:
            stop("fixed_colors.csv", f"the row {name} is missing.")
        for ending in ("", "_64", "_8", "_mono"):
            check_color("fixed_colors.csv", fixed[name], "color" + ending, ending)

    themes, accents, icons = read("themes.csv"), read("accents.csv"), read("icons.csv")
    for table, rows, key in (("themes.csv", themes, "id"), ("accents.csv", accents, "id"), ("icons.csv", icons, "icon")):
        check_list(table, rows, key)
    for table, rows in (("themes.csv", themes), ("accents.csv", accents)):
        if any(not r["number"] or not r["label"] for r in rows) or rows[0]["number"] != "0":
            stop(table, "every row needs a number and a label, and the first row must be number 0, the default.")

    shades = read("theme_colors.csv")
    names = [t["id"] for t in themes]
    for r in shades:
        if r["theme"] not in names or r["slot"] not in SLOTS:
            stop("theme_colors.csv", f"'{r['theme']} {r['slot']}' is not a theme in themes.csv with a slot: {', '.join(SLOTS)}.")
        for ending in ("", "_64", "_8"):
            check_color("theme_colors.csv", r, "color" + ending, ending)
            check_color("theme_colors.csv", r, "pale" + ending, ending)
    for t in themes:
        rows = [r for r in shades if r["theme"] == t["id"]]
        if sorted(r["slot"] for r in rows) != sorted(SLOTS):
            stop("theme_colors.csv", f"{t['id']} needs each of these slots exactly once: {', '.join(SLOTS)}.")
        t["colors"] = {r["slot"]: r for r in rows}
        for ending in ("", "_64", "_8"):
            digits = t["digits" + ending].split()
            if len(digits) not in (0, 5) or bool(digits) != bool(t["digits"]):
                stop("themes.csv", f"{t['id']}, digits{ending} needs five colors, or none in all three columns.")
            for d in digits:
                check_color("themes.csv", {"id": t["id"], "digits" + ending: d}, "digits" + ending, ending)
        if not (DESIGN / f"theme_icons/{t['id']}.svg").exists():
            stop("themes.csv", f"{t['id']} has no drawing for the menu, design/theme_icons/{t['id']}.svg.")
    if themes[0]["id"] != "vanilla" or any(r["pale" + e] != "#FFFFFF" for r in themes[0]["colors"].values() for e in ("", "_64", "_8")):
        stop("theme_colors.csv", "vanilla is the look of the drawings themselves, so it stays first and its pale colors stay white.")

    for a in accents[1:]:
        check_color("accents.csv", a, "color")
        for ending in ("_64", "_8"):
            check_color("accents.csv", a, "color" + ending, ending, blank=True)
            check_color("accents.csv", a, "second" + ending, ending, blank=not a["color" + ending])

    drawings = {f.stem for f in (DESIGN / "icons").glob("*.svg")}
    rows = {r["icon"] for r in icons}
    if drawings - rows:
        stop("icons.csv", f"no row for the drawing {', '.join(sorted(drawings - rows))}.")
    if rows - drawings:
        stop("icons.csv", f"no drawing in design/icons/ for {', '.join(sorted(rows - drawings))}.")
    known = known_colors()
    for r in icons:
        if r["coloring"] not in COLORINGS:
            stop("icons.csv", f"{r['icon']}: coloring is '{r['coloring']}', not {', '.join(COLORINGS)}.")
        if bool(r["number"]) != bool(r["label"]) or bool(r["number"]) != bool(r["group"]):
            stop("icons.csv", f"{r['icon']} needs a number, a group and a label, or none of them if it can't be picked.")
        strange = [c for c in colors_in(icon_svg(r["icon"])) if c not in known]
        if strange:
            stop(f"icons/{r['icon']}.svg", f"uses {', '.join(strange)}. Allowed: {', '.join(f'{c} {n}' for c, n in known.items())}.")
        r["layers"] = layers(r["icon"], known)
    return dict(icons=icons, themes=themes, accents=accents, fixed=fixed)


def lighter(color, white):
    """The color with this share of white mixed in."""
    return "#" + "".join(f"{round(int(color[i:i + 2], 16) * (1 - white) + 255 * white):02X}" for i in (1, 3, 5))


def accent_shades(accent, ending=""):
    """An accent's main color, second color, gray areas and white areas. Screens with few
    colors have no such fine steps, so there the second color comes from the table."""
    main = accent["color" + ending]
    if not ending:
        return [main, lighter(main, SECOND_WHITE), lighter(main, GRAY_WHITE), lighter(main, WHITE_WHITE)]
    second = accent["second" + ending]
    return [main, second, second, "#FFFFFF"]


def icon_colors(icon, theme, accent, tables):
    """Full-color version of what IconColors.mc does on the watch: layer name to color."""
    fixed, names = tables["fixed"], icon["layers"]
    slots = [n for n in names if n in SLOTS]
    if icon["coloring"] == "status":
        accent = None
    if accent and accent["number"] != "0":
        main, second, gray, white = accent_shades(accent)
        if icon["coloring"] == "weather":
            white = fixed["white"]["color"]
        return {n: white if n == "white" else gray if n == "gray" else main if n == slots[0] else second for n in names}
    # The default theme is the drawing's own colors, which weather and battery keep.
    colors = (theme if icon["coloring"] == "themed" else tables["themes"][0])["colors"]
    pale = colors[slots[0]]["pale"] if slots else fixed["white"]["color"]
    return {n: pale if n == "white" else fixed["gray"]["color"] if n == "gray" else colors[n]["color"] for n in names}
