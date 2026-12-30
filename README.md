# Fine Line

A Garmin watch face, written in Monkey C.

Runs on 91 Garmin watches. They come in 12 screen sizes, and the screen decides the look:

| Screen | Sizes | Watches | Look |
| --- | --- | --- | --- |
| Full color, round | 360, 390, 416, 454, 466 px | 51, including Forerunner 165, 265 and 965, fēnix 8 and 9, Venu 2 to 4 | Full design |
| Full color, rectangle | 320x360, 448x486 px | Venu Sq 2, Sq 2 Music, Venu X1 | Full design, centered |
| 64 colors, round | 218, 240, 260, 280 px | 36, including fēnix 6 and 7, Forerunner 255 and 955, Enduro | Off-white background made from a fine pattern of white and pale yellow pixels, larger small text |
| 8 colors, round | 208 px | Forerunner 55 | The same, with bright yellow and pure colors |

`manifest.xml` has the full list. It covers every watch on Connect IQ 3.4 or newer except the
black-and-white Instincts, whose screens can't show an off-white. A first
version of their layout and artwork is here (`source-mono/`, `resources-semioctagon-*/`), but on
the Instinct 2 and 2S the ring around the round window covers part of the last time digit. Fix
that before adding them to the manifest.

## From here to the store

1. **Open this folder in VS Code** and install Garmin's *Monkey C* extension.
2. **Create your signing key.** Command palette > `Monkey C: Generate a Developer Key`. Save it *outside* this folder and back it up. Every update must be signed with the same key, so losing it means you can't update the app.
3. **Run it in the simulator.** Press F5 and pick a watch. Check at least `fr265`, `venux1`, `fenix7` and `fr55`, one per kind of screen:
   - the face matches the design, in 12 and 24 hour time
   - always-on (AMOLED watches only): turn on low power mode in the simulator, then `File > View Screen Heat Map` > Start, which simulates 24 hours of burn-in
   - take the store screenshots
4. **Try it on your watch.** `Monkey C: Build for Device`, connect the watch by USB, and copy the `.prg` into its `GARMIN/Apps` folder. Wear it for a day or two and watch battery life.
5. **Export.** `Monkey C: Export Project` creates one `.iq` file holding the builds for every watch.
6. **Submit** at <https://developer.garmin.com/connect-iq/submit-an-app>. Upload the `.iq`, then use the text and images in `store/`. Garmin says most reviews finish within 72 hours.

Optional: to test through the store privately first, upload it as a *Beta App*. A beta needs its own `id` in `manifest.xml`, so put the original back before the real release.

## How it's put together, and why

| Path | What it does |
| --- | --- |
| `manifest.xml` | Identity, supported watches, permissions |
| `source/FineLineApp.mc` | Entry point |
| `source/Metrics.mc` | Reads the time, date, weather and main sensors, returns text |
| `source/EmblemData.mc` | Reads the value for each emblem, returns text |
| `source/Emblems.mc`, `resources/settings/` | Generated: the emblem list and the phone settings menu |
| `source/Spots.mc` | Which emblem each spot shows, saved on the watch |
| `source/SpotMenus.mc` | The Customize menu on the watch |
| `source/Battery.mc` | Which battery level gets which color |
| `source-complications/`, `source-no-complications/` | Values only newer watches share, and a stand-in for older ones |
| `design/emblems.csv` | Every emblem: its saved number, picture, menu group and label |
| `source/FineLineView.mc` | Draws the screen |
| `monkey.jungle` | Which screen gets which layout and launcher icon |
| `source-amoled/`, `source-mip/`, `source-mono/` | `Layout.mc`: colors and positions for each kind of screen |
| `resources-<shape>-<size>/` | Generated fonts and icons for one screen size |
| `launcher-icons/` | Generated menu icons for the few watches that need another size |
| `tests/` | Unit tests, and `levels.conf`: which tests and watches make up each level |
| `scenarios.local` | Simulator states used for pictures, such as low battery or rain |
| `runtests.cmd`, `tools/runtests.ps1` | Runs a test level |
| `.github/workflows/test.yml` | Runs `push` on GitHub for a push, and `full` for a merge into main |
| `resources/` | What every watch shares: the app name |
| `design/`, `tools/build_assets.py` | Artwork, and the script that turns it into those resources |

**Reading and drawing are separate.** Nearly every Garmin sensor value can be null (watch off the wrist, phone away). `Metrics` turns null into `--` in one place, so the view never has to think about it.

**The time is a custom bitmap font.** Monkey C can't outline text. The outline is baked into the font as a transparency mask, which also means one font works in black on cream and in cream on black.

**There is one set of images per screen size.** The build picks the folder matching the watch's screen. Scaling images on the watch would blur 2 px lines, while positions scale cleanly, so `px()` converts them from the 416 px design. On a rectangle, the design fills the largest square that fits and is centered.

**Folders are named by screen, not by watch.** 91 watches share 12 screen sizes, so one folder serves many watches and a new model usually needs no artwork. Watch by watch, the only difference is the launcher icon, which `launcher-icons/` handles.

**Layouts are chosen when building.** Reflective screens like the Forerunner 55 and fēnix 7 have no cream, so their off-white is mixed from white and yellow pixels. Smooth edges don't suit them, and small text would be unreadable. Rather than fill the view with `if` checks, `monkey.jungle` compiles in one `Layout` module. The view doesn't know which one it got. An unlisted screen has no layout at all, so the build fails instead of quietly using the wrong one.

**There are two drawing modes.** With your wrist down, Garmin limits a face to under 10% of the screen's light and one update a minute. A cream background would break that, so always-on inverts the colors and moves the time a few pixels each minute.

**Slow data is cached.** The screen redraws every second while you look at it. Body Battery and weather barely change, so they are read once a minute to save battery.

**The wearer picks the emblems.** 63 kinds of data can't share one screen, so each of the three spots shows any one of them, chosen in the Garmin phone app or in the face's Customize menu on the watch. Both save to the same place (`Spots`), and the watch menu is split into groups because 63 names are too many to scroll with buttons. Only the chosen pictures are loaded, so a long list costs almost no memory. A kind that a watch can't measure shows `--`.

**One table defines the emblems.** The number saved on a watch, the picture and the menu label have to agree. `tools/build_assets.py` writes all three from `design/emblems.csv`, so they can't drift apart. Never reuse or change a number: watches in use have it saved.

**The battery color has three steps, not a gradient.** Green from 20%, yellow from 11 to 19%, red from 0 to 10%. A color that shifts a little each percent is hard to read at a glance, and 8-color screens can't show one. The ranges are in `Battery`, and each `Layout` supplies the shades its screen can show. The fill has a minimum width, because at 5% an exact one would be too thin to see its color.

**It asks for two permissions.** `SensorHistory`, for Body Battery, stress, Pulse Ox and the watch's temperature. `ComplicationSubscriber`, for sleep score, the next calendar event and the training values. Permissions are shown at install, so fewer is better.

**Tests come in three sizes.** The more a mistake would cost, the more is checked. `runtests quick` runs while working, on the Forerunner 265, vívoactive 5 and Forerunner 55: the owner's watch and two best sellers. A push to a branch runs `push` on GitHub, which adds the other kinds of screen. A merge into main runs `full`, which builds every watch. All read `tests/levels.conf`, because a pipeline with its own list slowly drifts from what you run yourself. Pictures are separate levels: a person has to judge them, so they can't pass or fail on GitHub.

**GitHub never gets the signing key.** The compiler needs a signature, but only the store checks whose it is, so test builds there use a throwaway key.

## Changing things

- Colors and positions: `Layout.mc` in `source-amoled/`, `source-mip/` or `source-mono/`
- An emblem: add its SVG to `design/icons/` and a row with a new number to `design/emblems.csv`, run `tools/build_assets.py`, then add its value to `source/EmblemData.mc`.
- An older watch (before Connect IQ 4.2): also list it under `source-no-complications` in `monkey.jungle`. The build fails until you do.
- Icons: edit `design/icons/*.svg` or `design/launcher_icon.svg`, then run `tools/build_assets.py`
- A new watch with a listed screen size: add it to `manifest.xml` and build. If the build warns about the launcher icon size, add a line to the end of `monkey.jungle`.
- A new screen size: add it to `SCREENS` in the script and run the script for that size, then give it a layout in `monkey.jungle` and add the watch to `manifest.xml`.

## Credits

Font: Fredoka, SIL Open Font License (`design/Fredoka-OFL.txt`). The footprints icon is adapted from Lucide (ISC License, `design/Lucide-LICENSE.txt`).
