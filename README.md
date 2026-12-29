# Fine Line

A Garmin watch face, written in Monkey C.

| Watch | Product id | Screen | Look |
| --- | --- | --- | --- |
| Forerunner 265 | `fr265` | 416 px AMOLED | Full design |
| Forerunner 265S | `fr265s` | 360 px AMOLED | Full design |
| Forerunner 165, 165 Music | `fr165`, `fr165m` | 390 px AMOLED | Full design |
| vívoactive 5 | `vivoactive5` | 390 px AMOLED | Full design |
| Venu 3S | `venu3s` | 390 px AMOLED | Full design |
| Instinct 3 AMOLED 45mm | `instinct3amoled45mm` | 390 px AMOLED | Full design |
| Forerunner 55 | `fr55` | 208 px, 8 colors | Off-white background made from a fine pattern of white and yellow pixels, pure colors, larger small text |

## From here to the store

1. **Open this folder in VS Code** and install Garmin's *Monkey C* extension.
2. **Create your signing key.** Command palette > `Monkey C: Generate a Developer Key`. Save it *outside* this folder and back it up. Every update must be signed with the same key, so losing it means you can't update the app.
3. **Run it in the simulator.** Press F5 and pick a watch. Check at least `fr265`, `fr165` and `fr55`, one per kind of screen that differs most:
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
| `source/Metrics.mc` | Reads sensors, returns text |
| `source/FineLineView.mc` | Draws the screen |
| `source-amoled/`, `source-mip/` | `Layout.mc`: colors and positions for each kind of screen |
| `resources-round-*/` | Fonts and icons for each screen size |
| `design/`, `tools/build_assets.py` | Artwork, and the script that turns it into those resources |

**Reading and drawing are separate.** Nearly every Garmin sensor value can be null (watch off the wrist, phone away). `Metrics` turns null into `--` in one place, so the view never has to think about it.

**The time is a custom bitmap font.** Monkey C can't outline text. The outline is baked into the font as a transparency mask, which also means one font works in black on cream and in cream on black.

**There is one set of images per screen size.** The build picks the folder matching the watch's screen. Scaling images on the watch would blur 2 px lines, while positions scale cleanly, so `px()` converts them from the 416 px design.

**There are two layouts, chosen when building.** The Forerunner 55 shows only eight colors, so its off-white is made from a fine pattern of white and yellow pixels. It also can't show smooth edges, and half-size text would be unreadable. Rather than fill the view with `if` checks, `monkey.jungle` compiles in one of two `Layout` modules. The view doesn't know which one it got.

**There are two drawing modes.** With your wrist down, Garmin limits a face to under 10% of the screen's light and one update a minute. A cream background would break that, so always-on inverts the colors and moves the time a few pixels each minute.

**Slow data is cached.** The screen redraws every second while you look at it. Body Battery and weather barely change, so they are read once a minute to save battery.

**It asks for one permission.** `SensorHistory`, for Body Battery. Permissions are shown at install, so fewer is better.

## Changing things

- Colors and positions: `Layout.mc` in `source-amoled/` or `source-mip/`
- Icons: edit `design/icons/*.svg`, then run `tools/build_assets.py`
- More watches: add the product to `manifest.xml`. If its screen size is new, also add it to `SCREENS` in the script and run it. Low-color screens need the `source-mip` line in `monkey.jungle` too.

## Credits

Font: Fredoka, SIL Open Font License (`design/Fredoka-OFL.txt`). The footprints icon is adapted from Lucide (ISC License, `design/Lucide-LICENSE.txt`).
