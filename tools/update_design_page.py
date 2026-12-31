"""Refresh the icons and theme colors on the "Fine Line Watch Face" design page.

The page is a Claude Design canvas: https://claude.ai/artifact/DgoxvnWW25AMz9UYsfyYf2
Its artboards are .dc.html files. Download them, run this on their folder, then publish the
files it lists. Only tagged parts change, so edits made by hand on the page are kept:

    <svg data-icon="heart">                      drawing from design/icons/heart.svg
    <svg data-icon="heart" data-theme="sorbet">  the same in that theme's color
    <span data-digit="0" data-theme="sorbet">    that theme's color for the time's 1st character

    python tools/update_design_page.py <folder>          update the files
    python tools/update_design_page.py <folder> --check  only list what is out of date
"""
import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# As in tools/build_assets.py: column in design/themes.csv, icon, its usual color.
THEMED = {"heart": ("red", "#EF3E42"), "steps": ("blue", "#5AA9F0"), "bolt": ("yellow", "#FFCB3D")}


def attribute(tag, name):
    found = re.search(rf'\s{name}="([^"]*)"', tag)
    return found and found.group(1)


def drawing(icon, theme):
    svg = (ROOT / f"design/icons/{icon}.svg").read_text(encoding="utf-8")
    body = re.search(r"<svg[^>]*>(.*)</svg>", svg, re.S).group(1).strip()
    if theme and icon in THEMED:
        column, usual = THEMED[icon]
        body = body.replace(usual, theme[column] or usual)
    # The page needs a closing tag on every element, and a fallback for the font.
    body = re.sub(r"<(\w+)([^<>]*?)\s*/>", r"<\1\2></\1>", body)
    return body.replace('font-family="Fredoka"', 'font-family="Fredoka, sans-serif"')


def update(text, themes, used):
    def icon(match):
        name = attribute(match.group(1), "data-icon")
        used.add(name)
        return match.group(1) + drawing(name, themes.get(attribute(match.group(1), "data-theme"))) + "</svg>"

    def digit(match):
        tag = match.group(0)
        colors = themes[attribute(tag, "data-theme")]["digits"].split()
        return re.sub(r"(?<![-\w])color: #\w{6}", f"color: {colors[int(attribute(tag, 'data-digit'))]}", tag)

    text = re.sub(r'(<svg[^>]*\sdata-icon="[^>]*>)(.*?)</svg>', icon, text, flags=re.S)
    return re.sub(r'<span[^>]*\sdata-digit="[^>]*>', digit, text)


def main():
    folder, check = Path(sys.argv[1]), "--check" in sys.argv
    themes = {t["id"]: t for t in csv.DictReader((ROOT / "design/themes.csv").open(encoding="utf-8"))}
    used, shown_themes, stale = set(), set(), []
    for path in sorted(folder.glob("*.dc.html")):
        old = path.read_bytes().decode("utf-8")
        new = update(old, themes, used)
        shown_themes |= set(re.findall(r'data-theme="([^"]*)"', new))
        if new != old:
            stale.append(path.name)
            if not check:
                path.write_bytes(new.encode("utf-8"))
    if not used:
        sys.exit(f"No tagged icons in {folder}. Is it the folder with the .dc.html files?")
    print(("Out of date: " if check else "Updated: ") + (", ".join(stale) or "nothing, all current"))
    # New artwork has no place on the page until someone adds one.
    missing = sorted({p.stem for p in (ROOT / "design/icons").glob("*.svg")} - used)
    missing += [f"theme {t}" for t in list(themes)[1:] if t not in shown_themes]
    if missing:
        print("Not on the page yet: " + ", ".join(missing))


if __name__ == "__main__":
    main()
