"""Refresh the icons, theme colors and accent colors on the "Fine Line Watch Face" design page.

The page is a Claude Design canvas: https://claude.ai/artifact/DgoxvnWW25AMz9UYsfyYf2
Its artboards are .dc.html files. Download them, run this on their folder, then publish the
files it lists. Only tagged parts change, so edits made by hand on the page are kept:

    <svg data-icon="heart">                        drawing from design/icons/heart.svg
    <svg data-icon="heart" data-theme="sherbet">   the same as that theme colors it
    <svg data-icon="heart" data-accent="teal">     the same as that accent colors it
    <svg data-theme-icon="sherbet">                the theme's drawing in the menu
    <span data-digit="0" data-theme="sherbet">     color of the time's 1st character
    <span data-digit="0" data-accent="teal">       the same with that accent
    <span data-accent-dot="teal">                  the accent's dot in the menu

    python tools/update_design_page.py <folder>          update the files
    python tools/update_design_page.py <folder> --check  only list what is out of date
"""
import re
import sys
from pathlib import Path

import design_tables as tables

DATA = tables.load()
ICONS = {i["icon"]: i for i in DATA["icons"]}
THEMES = {t["id"]: t for t in DATA["themes"]}
ACCENTS = {a["id"]: a for a in DATA["accents"]}
# Names the page used before the themes were renamed.
OLD_NAMES = {"original": "vanilla", "sorbet": "sherbet"}


def attribute(tag, name):
    found = re.search(rf'\s{name}="([^"]*)"', tag)
    return found and found.group(1)


def look(tag):
    """The theme and accent that a tag names. Without either, the default theme."""
    theme = attribute(tag, "data-theme") or DATA["themes"][0]["id"]
    accent = attribute(tag, "data-accent")
    theme = OLD_NAMES.get(theme, theme)
    for name, known in ((theme, THEMES), (accent, ACCENTS)):
        if name and name not in known:
            sys.exit(f"{tag} names '{name}'. Known: {', '.join(known)}.")
    return THEMES[theme], ACCENTS.get(accent)


def inside(svg):
    """What is between the svg tags, in the form the page needs."""
    body = re.search(r"<svg[^>]*>(.*)</svg>", svg, re.S).group(1).strip()
    # The page needs a closing tag on every element, and a fallback for the font.
    body = re.sub(r"<(\w+)([^<>]*?)\s*/>", r"<\1\2></\1>", body)
    return body.replace('font-family="Fredoka"', 'font-family="Fredoka, sans-serif"')


def drawing(name, theme, accent):
    if name not in ICONS:
        sys.exit(f"The page shows an icon '{name}', which design/icons.csv doesn't have.")
    known = tables.known_colors()
    colors = tables.icon_colors(ICONS[name], theme, accent, DATA)
    return re.sub(r"#[0-9A-Fa-f]{6}", lambda m: colors.get(known.get(m[0].upper()), m[0]), inside(tables.icon_svg(name)))


def update(text, used):
    def icon(match):
        name = attribute(match.group(1), "data-icon")
        used.add(name)
        return match.group(1) + drawing(name, *look(match.group(1))) + "</svg>"

    def theme_icon(match):
        name = attribute(match.group(1), "data-theme-icon")
        return match.group(1) + inside((tables.DESIGN / f"theme_icons/{name}.svg").read_text(encoding="utf-8")) + "</svg>"

    def digit(match):
        tag = match.group(0)
        theme, accent = look(tag)
        if accent and accent["color"]:
            color = accent["color"]
        elif theme["digits"]:
            color = theme["digits"].split()[int(attribute(tag, "data-digit"))]
        else:
            return tag
        return re.sub(r"(?<![-\w])color: #\w{6}", f"color: {color}", tag)

    def dot(match):
        name = attribute(match.group(0), "data-accent-dot")
        if name not in ACCENTS:
            sys.exit(f"The page shows an accent '{name}', which design/accents.csv doesn't have.")
        return re.sub(r"(?<![-\w])background: #\w{6}", f"background: {ACCENTS[name]['color']}", match.group(0))

    text = re.sub(r'(<svg[^>]*\sdata-icon="[^>]*>)(.*?)</svg>', icon, text, flags=re.S)
    text = re.sub(r'(<svg[^>]*\sdata-theme-icon="[^>]*>)(.*?)</svg>', theme_icon, text, flags=re.S)
    text = re.sub(r'<span[^>]*\sdata-accent-dot="[^>]*>', dot, text)
    return re.sub(r'<span[^>]*\sdata-digit="[^>]*>', digit, text)


def main():
    folder, check = Path(sys.argv[1]), "--check" in sys.argv
    used, shown, stale = set(), set(), []
    for path in sorted(folder.glob("*.dc.html")):
        old = path.read_bytes().decode("utf-8")
        new = update(old, used)
        shown |= {OLD_NAMES.get(n, n) for n in re.findall(r'data-(?:theme|accent)="([^"]*)"', new)}
        if new != old:
            stale.append(path.name)
            if not check:
                path.write_bytes(new.encode("utf-8"))
    if not used:
        sys.exit(f"No tagged icons in {folder}. Is it the folder with the .dc.html files?")
    print(("Out of date: " if check else "Updated: ") + (", ".join(stale) or "nothing, all current"))
    # New artwork has no place on the page until someone adds one.
    missing = sorted(set(ICONS) - used)
    missing += [f"theme {t}" for t in list(THEMES)[1:] if t not in shown]
    missing += [f"accent {a}" for a in list(ACCENTS)[1:] if a not in shown]
    if missing:
        print("Not tagged on the page yet: " + ", ".join(missing))


if __name__ == "__main__":
    main()
