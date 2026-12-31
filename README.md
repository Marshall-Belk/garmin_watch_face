<p align="center">
  <img src="store/hero-1440x720.png" alt="Fine Line on a cream watch screen, showing the weather, date, time, heart rate, steps, Body Battery and watch battery, with the black always-on version beside it">
</p>

<h1 align="center"><img src="store/icon-500.png" width="44" alt="" align="center"> Fine Line</h1>

<p align="center">
  A simple, hand-inked watch face for 91 Garmin watches.<br>
  Big outlined numbers, small colored icons and an off-white background.
</p>

<p align="center">
  <a href="#what-it-is">What it is</a> ·
  <a href="#use-it">Use it</a> ·
  <a href="#add-to-it">Add to it</a> ·
  <a href="#test-it">Test it</a> ·
  <a href="#publish-it">Publish it</a> ·
  <a href="#why-its-built-this-way">Why it's built this way</a>
</p>

## What it is

Fine Line is written in Monkey C, Garmin's language for watch apps.

- **Three spots you choose yourself.** Each one shows any of 63 kinds of data, from heart rate and steps to weather, training and race times. They start as heart rate, steps and Body Battery.
- **A battery that changes color.** Green from 20%, yellow from 11 to 19%, red at 10% and below.
- **Weather and the date** at the top. The temperature follows your watch's own units.
- **An always-on version** for AMOLED watches: the same outlines in cream on black, to save power.

### Watches it runs on

The 91 watches come in 12 screen sizes, and the screen decides the look:

| Screen | Sizes | Watches | Look |
| --- | --- | --- | --- |
| Full color, round | 360, 390, 416, 454, 466 px | 51, including Forerunner 165, 265 and 965, fēnix 8 and 9, Venu 2 to 4 | Full design |
| Full color, rectangle | 320x360, 448x486 px | Venu Sq 2, Sq 2 Music, Venu X1 | Full design, centered |
| 64 colors, round | 218, 240, 260, 280 px | 36, including fēnix 6 and 7, Forerunner 255 and 955, Enduro | Off-white background made from a fine pattern of white and pale yellow pixels, larger small text |
| 8 colors, round | 208 px | Forerunner 55 | The same, with bright yellow and pure colors |

`manifest.xml` has the full list. It covers every watch on Connect IQ 3.4 or newer, except the black-and-white Instincts.

<details>
<summary><b>Why not the Instincts?</b></summary>

Their screens can't show an off-white. A first version of their layout and artwork is here (`source-mono/`, `resources-semioctagon-*/`), but on the Instinct 2 and 2S the ring around the round window covers part of the last time digit. Fix that before adding them to the manifest.

</details>

## Use it

Fine Line isn't in Garmin's store yet, so you build it on a Windows PC and copy it to your watch over USB. The commands are for Command Prompt, and use a Forerunner 265 (`fr265`) as the example.

### 1. Set up your PC, once

1. **Get this project and `ciqkit`**, the command that builds and tests it. You need Git for Windows.

   ```bat
   git clone https://github.com/Marshall-Belk/garmin_watch_face
   git clone -b windows-update https://github.com/Marshall-Belk/garmin-connectiq-devkit
   garmin-connectiq-devkit\install.cmd
   ```

2. **Already have a Garmin signing key?** Copy it to `%USERPROFILE%\.garmin\keys\developer_key.der` now. The next step creates a new one if it finds none there.
3. **Open a new Command Prompt** and run `ciqkit setup`. It checks Java, the key and Garmin's SDK, and tells you what is missing.
4. **Install Garmin's SDK and your watch's files** with the [SDK Manager](https://developer.garmin.com/connect-iq/sdk/), which needs a free Garmin account. Your watch is on its Devices tab.

Back up the key. The store only accepts updates to an app that are signed with the same one.

### 2. Put it on your watch

1. **Find your watch's id** in `manifest.xml`, such as `fr265`, `venu3` or `fenix7`. A build only runs on the model it was made for.
2. **Build it:**

   ```bat
   cd garmin_watch_face
   ciqkit build fr265 --release
   ```

   This creates `bin\garmin_watch_face-fr265.prg`.

3. **Close Garmin Express** if it's running, including its icon near the clock. It can keep the watch from showing up.
4. **Connect the watch** by USB, and unlock it if it has a passcode.
5. **Copy the `.prg` file into the watch's `GARMIN\Apps` folder** in File Explorer. On many models you open `Internal Storage` first. If an older copy is there, replace it.
6. **Unplug the watch.** It installs the face when you disconnect. The file may then disappear from the folder, because some watches hide installed apps.
7. **Choose the face.** On a Forerunner 265, hold **Up**, open **Watch Face** and pick Fine Line. Other models word this differently.

<details>
<summary><b>Something not working?</b></summary>

| Problem | Try |
| --- | --- |
| The watch isn't in File Explorer | Use another cable, since some only charge. Then look for **USB Mode** in the watch's System settings (under Advanced on some models) and set it to **MTP**. |
| The face isn't in the watch's list | Check that the id in the file name is your exact model: `fr265` and `fr265s` are different watches. |
| `developer key not found` | Run `ciqkit setup`, or copy your key into place as in step 2 of the setup. |
| The build can't find the device | See step 4 of the setup. |

</details>

<details>
<summary><b>Why <code>--release</code>?</b></summary>

It leaves out debugging information and optimizes the code, so you test what a wearer would get. A plain `ciqkit build fr265` also runs on the watch, but it writes to the *same file name*, and so do `ciqkit sim launch` and the screenshot levels. Copy the file right after building it.

</details>

### 3. Choose your data

In the watch face menu, pick **Customize**, then a spot, a group and an emblem:

| Group | Examples |
| --- | --- |
| Health | Heart rate, Body Battery, stress, sleep score, recovery time |
| Activity | Steps, distance, calories, floors, intensity minutes |
| Training | VO2 max, training status, race times and paces, weekly distance |
| Weather | Temperature, rain chance, wind, UV index, sunrise and sunset |
| Watch | Battery, notifications, alarms, date, next calendar event |

`--` means your watch doesn't measure that, or has no reading yet. Older watches (before Connect IQ 4.2) can't show the training values, sleep score or next event.

**Press and hold an emblem** to open the watch's own app for it, such as heart rate or steps. The weather at the top and the battery at the bottom work too. An emblem without an app of its own opens the closest one: wind opens the weather, for example. It needs a touchscreen and Connect IQ 4.2 or newer, and which apps exist depends on the watch.

These open nothing, because Garmin has no app to offer for them: move bar, watch sensor temperature, alarms, phone connection, do not disturb, Wi-Fi, LTE, tones, vibration and night mode.

The phone app's settings normally work only for faces installed from the store, so set up a USB copy on the watch.

## Add to it

### How a change goes in

1. **Make a branch**, or fork the project if you don't have write access.
2. **Change one thing** and see it in the simulator: `ciqkit sim launch fr265`, then `ciqkit sim reload fr265` after each edit.
3. **Test it** with `runtests quick`. If the look changed, also run `runtests look` and open the pictures.
4. **Push it and open a pull request into `main`.** GitHub tests every push to a branch here. In a fork, turn on Actions first.

Three rules keep the design consistent: fine black outlines, colored icons, and an off-white background on every watch, never plain white. `AGENTS.md` has the detailed rules, for people and AI agents alike.

### Where to change what

| To change | Edit |
| --- | --- |
| Colors and positions | `Layout.mc` in `source-amoled/` (full color) or `source-mip/` (64 and 8 colors) |
| What a value says | `source/EmblemData.mc`, or `source/Metrics.mc` for the time, date and main sensors |
| When the battery changes color | `source/Battery.mc` |
| An icon, or add a new emblem | `design/icons/`, then [run the script](#icons-one-drawing-every-screen-size) |
| The launcher icon | `design/launcher_icon.svg`, then run the script |
| Which watches are tested, and when | `tests/levels.conf` |

<details>
<summary><b>Add a watch or a screen size</b></summary>

- **A new watch with a listed screen size:** add it to `manifest.xml` and build. If the build warns about the launcher icon size, add a line to the end of `monkey.jungle`.
- **An older watch (before Connect IQ 4.2):** also list it under `source-no-complications` in `monkey.jungle`. The build fails until you do.
- **A new screen size:** add it to `SCREENS` in `tools/build_assets.py` and run the script for that size. Then give it a layout in `monkey.jungle` and add the watch to `manifest.xml`.

</details>

### Folders and files

| Folder | What's in it |
| --- | --- |
| `source*/` | The code. The `source-...` folders hold what differs between screens and watches. |
| `design/` | The artwork you edit: icons, font and the list of emblems |
| `resources-<shape>-<size>/` | Images and fonts for one screen size, **generated** from `design/` |
| `tools/` | The script that generates them, and the test runner |
| `tests/` | The unit tests and the test levels |
| `store/` | Text and images for Garmin's store |
| `bin/` | Builds. Not in Git, recreated as needed. |
| `test-output/` | Everything tests produce: test builds, results and pictures. Not in Git. |

Don't edit generated files, because the next run of `build_assets.py` overwrites them.

<details>
<summary><b>See every file</b></summary>

```text
garmin_watch_face\
├── manifest.xml                  app identity, the 91 supported watches, permissions
├── monkey.jungle                 build rules: which screen gets which layout and launcher icon
├── ciqkit.conf                   the watch used when a command names none (fr265), and the test-output folder
├── scenarios.local               simulator states for pictures, such as low battery or rain
├── runtests.cmd                  runs a test level
├── AGENTS.md                     rules for AI agents working here
│
├── source\                       code every watch shares
│   ├── FineLineApp.mc            entry point
│   ├── FineLineView.mc           draws the screen
│   ├── FineLineDelegate.mc       opens the matching app when an icon is held
│   ├── Metrics.mc                time, date, weather and main sensors, as text
│   ├── EmblemData.mc             the value under each emblem, as text
│   ├── Emblems.mc                GENERATED: the list of emblems
│   ├── Spots.mc                  which emblem each of the three spots shows
│   ├── SpotText.mc               fits a value into its spot
│   ├── SpotMenus.mc              the Customize menu on the watch
│   └── Battery.mc                which battery level gets which color
├── source-amoled\Layout.mc       colors and positions: full-color screens
├── source-mip\Layout.mc          the same for 64 and 8-color screens
├── source-mono\Layout.mc         the same for black and white (not in use yet)
├── source-complications\         training values, sleep score and next event, on newer watches
├── source-no-complications\      a stand-in for watches before Connect IQ 4.2
│
├── design\                       THE ARTWORK YOU EDIT
│   ├── icons\*.svg               87 drawings, one per icon
│   ├── emblems.csv               every emblem: saved number, picture, menu group, label
│   ├── launcher_icon.svg         the icon in the watch's own menus
│   └── Fredoka.woff2             the font
├── tools\
│   ├── build_assets.py           turns design\ into the generated files
│   ├── runtests.ps1              does the work for runtests.cmd
│   └── garmin-linux.sh           runs one test step on GitHub
├── resources-<shape>-<size>\     GENERATED: one folder per screen size, 15 in total
│   ├── drawables\                every icon as a PNG
│   └── fonts\                    the fonts as pictures
├── launcher-icons\<N>px\         GENERATED: launcher icons for watches that need another size
├── resources\
│   ├── strings\                  the app name
│   └── settings\                 GENERATED: the settings menu in the phone app
│
├── tests\                        34 unit tests, and levels.conf, which defines the test levels
├── .github\workflows\test.yml    runs push and full on GitHub
├── store\                        store text and images
├── bin\                          builds, not in Git, recreated as needed
└── test-output\                  what tests produce, not in Git
    ├── builds\                   test builds
    ├── results\                  the text of each test run
    └── pictures\                 screenshots
```

Three of the 15 screen folders, `resources-semioctagon-*`, are for the Instincts, which aren't supported yet.

</details>

### Icons: one drawing, every screen size

Each icon is drawn once, as an SVG in `design/icons/`. One command turns it into a PNG for every screen size:

```bat
python tools\build_assets.py
```

```mermaid
flowchart LR
    svg["design/icons/heart.svg<br/><b>one drawing</b>"] --> script["tools/build_assets.py"]
    script --> full["<b>Full color</b>: 7 sizes, 35 to 52 px<br/>as drawn, smooth edges"]
    script --> mip["<b>64 and 8 colors</b>: 5 sizes, 23 to 31 px<br/>nearest screen colors, hard edges"]
    script --> mono["<b>Black and white</b>: 3 sizes, 17 to 19 px<br/>not in use yet"]
```

<details>
<summary><b>Set up the script, once</b></summary>

You need Python 3. The script draws with the Chromium browser, through a tool called Playwright:

```bat
pip install playwright pillow
python -m playwright install chromium
```

You don't need this to build the face, because the generated files are in Git.

</details>

<details>
<summary><b>Change an icon, step by step</b></summary>

Using the heart as the example, from this project's folder:

1. **Edit `design\icons\heart.svg`.**
2. **Try it on one screen size.** This takes a few seconds:

   ```bat
   python tools\build_assets.py round-416x416
   ciqkit sim launch fr265
   ```

3. **Generate every size.** This takes about a minute:

   ```bat
   python tools\build_assets.py
   ```

   The script always redraws every icon and font for the sizes it runs, since it has no option for a single icon.

4. **Keep only your icon.** Another version of Chromium can redraw a few other files with differences too small to see. Stage yours, then undo the rest:

   ```bat
   git add design\icons\heart.svg "resources-*/drawables/heart.png"
   git restore "resources-*"
   ```

   `git restore` discards every change in those folders that you haven't staged. That's safe if you never edit them by hand.

5. **Check it:** run `runtests quick`, then `runtests look-full` to see it on each kind of screen.

</details>

<details>
<summary><b>Add a new emblem, step by step</b></summary>

1. **Save the drawing** as `design\icons\cadence.svg`, for example. Copy an existing icon as a starting point: a 24 x 24 `viewBox`, `#111111` outlines, and only colors listed under `MIP64` in the script. Other colors have no planned match on simpler screens.
2. **Add a row to `design\emblems.csv`** with the next unused number, such as `63,cadence,activity,Cadence`. The second column is the file name without `.svg`. Never reuse or change a number, because watches in use have it saved.
3. **Run `python tools\build_assets.py`.** Besides the PNGs, it updates `source\Emblems.mc` and the phone settings menu.
4. **Read its value** in `source\EmblemData.mc`. Until you do, it won't show the right data.
5. **Update the emblem counts** in `tests\EmblemTests.mc` and `tests\SpotTests.mc`, then run `runtests quick`.
6. **Stage the new files.** If you undo stray changes with `git restore`, as in "Change an icon", first stage the new PNGs *and* the lists that name them:

   ```bat
   git add design source tests resources "resources-*/drawables/cadence.png" "resources-*/drawables/drawables.xml"
   ```

</details>

<details>
<summary><b>Why a script, and how sizes are chosen</b></summary>

**Why not scale one image on the watch?** The outlines are only about 2 pixels wide, so scaling would blur them. Drawing each size from the SVG keeps them sharp.

**Why a script instead of exporting by hand?** Size isn't the only difference. Screens with few colors need each color swapped for one they can show, and a black outline that survives without smooth edges. Doing that by hand 15 times per icon would soon go wrong.

**How the size is chosen:** the design is 416 px wide and an emblem takes 46 px of it. On a 208 px screen, half as wide, it becomes 23 px. Weather icons (`wx_...`) take 34 px of the design, or 40 on screens under 300 px so they stay readable.

</details>

## Test it

There are 34 unit tests. Each level runs all 34 on more watches than the one before, because most mistakes that tests can catch here depend on the screen: text that fits one watch can be cut on another.

```mermaid
flowchart TD
    work["You or an agent<br/>change something"] --> quick
    quick["<b>quick</b>, on your PC<br/>34 tests x 3 watches = <b>102 test runs</b><br/>about 25 seconds"]
    quick -->|"push to a branch"| push
    push["<b>push</b>, on GitHub<br/>34 tests x 6 watches = <b>204 test runs</b><br/>about 3 minutes"]
    push -->|"merge into main"| full
    full["<b>full</b>, on GitHub<br/>34 tests x 12 watches = <b>408 test runs</b><br/>+ release build of all <b>91 watches</b><br/>about 6 to 7 minutes"]
    work -.->|"only if the look changed"| look
    look["<b>look</b> or <b>look-full</b>, on your PC<br/><b>4 or 21 pictures</b><br/>a person checks them"]
```

| Level | Starts when | Watches | Test runs | Release builds | Pictures | Time |
| --- | --- | --- | --- | --- | --- | --- |
| `quick` | You run it | 3: `fr265` `vivoactive5` `fr55` | 93 | none | none | About 25 s |
| `push` | GitHub, on every push to a branch | 6: those, plus `fenix7` `venux1` `fenix9pro51mm` | 186 | none | none | About 3 min |
| `full` | GitHub, on every merge or push to `main` | 12: one per screen size | 372 | All 91 | none | About 6 to 7 min |
| `look` | You run it | 1: `fr265` | none | none | 4 | Not timed |
| `look-full` | You run it | 4: one per kind of screen | none | none | 21 | Not timed |

### Run the tests

From this project's folder:

| Command | What it does |
| --- | --- |
| `runtests` | Lists the levels |
| `runtests quick` | Runs a level |
| `runtests quick fenix7` | Runs the 34 tests on one other watch instead |

In PowerShell or Git Bash, write `./runtests.cmd quick`. To run `full` before merging, open Tests on GitHub's Actions page, choose **Run workflow** and pick the branch. That's worth doing for a risky change, because `full` otherwise runs only once the change is on main.

On your PC, the text of each run is saved in `test-output\results\`, one file per watch and run, such as `fr265-20261230-143000.log`. Failed runs are saved too.

<details>
<summary><b>What the 34 tests check</b></summary>

| File | Tests | What they check |
| --- | --- | --- |
| `tests/EmblemTests.mc` | 8 | All 63 kinds of data have a picture and a value, units, wind direction, race times, forecast days, weather conditions, missing readings, bad settings |
| `tests/LayoutTests.mc` | 5 | The longest values fit in every spot without being cut, touching each other or leaving the screen |
| `tests/MetricsTests.mc` | 5 | How the time, date, steps and temperature are written |
| `tests/BatteryTests.mc` | 4 | The color changes at exactly the right percentages, and the fill stays visible |
| `tests/SpotTests.mc` | 6 | The Customize menu offers the right emblems and saves the choice, every emblem opens the right app, and holding something reacts only there |
| `tests/ThemeTests.mc` | 6 | The original look stays the default, Sorbet has all its colors and pictures, and the theme choice is saved |

</details>

<details>
<summary><b>Where the times come from</b></summary>

`push` took 2 min 49 s on December 30, 2026, or about 23 s per watch. `quick` and `full` are estimates. `quick` comes from the times of its builds on one PC. `full` last took 5 min 50 s, when there were only 7 tests.

</details>

### Take screenshots

Unit tests save no pictures. The two `look` levels do, and only on your PC. The simulator closes and reopens while they run.

| Command | What it saves |
| --- | --- |
| `runtests look` | 4 pictures of the Forerunner 265 |
| `runtests look-full` | 21 pictures: `fr265`, `venux1`, `fenix7` and `fr55` |
| `runtests look-full fr55` | Only the pictures of one of those watches |

They are saved in **`test-output\pictures\<level>\<watch>\gallery-<date>-<time>\`**.

- **Open the pictures.** A level that says "ok" only means they were saved, not that they look right.
- **`test-output\` is not in Git**, and deleting it deletes the pictures. Copy any you want to keep somewhere else.
- The states, such as `face-rain`, are defined in `scenarios.local`. `tests/levels.conf` says which level uses which.

<details>
<summary><b>See the screenshot folders</b></summary>

```text
test-output\pictures\
├── look\
│   └── fr265\
│       └── gallery-20261230-143000\      one folder per run, named by date and time
│           ├── face-low-24h.png          battery 8%, 24 hour time
│           ├── face-battery-15.png       battery 15%
│           ├── face-full-12h.png         battery 100%, 12 hour time
│           ├── face-always-on.png        always-on mode
│           └── index.md                  all the pictures on one page
├── look-full\
│   ├── fr265\gallery-...\                8 pictures
│   ├── venux1\gallery-...\               5 pictures
│   ├── fenix7\gallery-...\               4 pictures
│   └── fr55\gallery-...\                 4 pictures
└── shot-20261230-143000.png              from "ciqkit sim shot", one picture of the open simulator
```

</details>

## Publish it

<details>
<summary><b>Steps to get it into the Connect IQ store</b></summary>

1. **Open this folder in VS Code** and install Garmin's *Monkey C* extension.
2. **Point the extension at your signing key.** Set its developer key path to the key from [the setup](#1-set-up-your-pc-once), `%USERPROFILE%\.garmin\keys\developer_key.der`. Don't generate a second one: every update must be signed with the same key, so losing it means you can't update the app.
3. **Run it in the simulator.** Press F5 and pick a watch. Check at least `fr265`, `venux1`, `fenix7` and `fr55`, one per kind of screen:
   - the face matches the design, in 12 and 24 hour time
   - always-on (AMOLED watches only): turn on low power mode in the simulator, then `File > View Screen Heat Map` > Start, which simulates 24 hours of burn-in
   - take the store screenshots
4. **Try it on your watch.** Follow [Put it on your watch](#2-put-it-on-your-watch) and wear it for a day or two.
5. **Export.** `Monkey C: Export Project` creates one `.iq` file holding the builds for every watch.
6. **Submit** at <https://developer.garmin.com/connect-iq/submit-an-app>. Upload the `.iq`, then use the text and images in `store/`. Garmin says most reviews finish within 72 hours.

Optional: to test through the store privately first, upload it as a *Beta App*. A beta needs its own `id` in `manifest.xml`, so put the original back before the real release.

</details>

The store images are in `store/`, next to the text for the listing:

| <img src="store/hero-1440x720.png" width="360" alt="Banner with the name and the watch face"> | <img src="store/icon-500.png" width="180" alt="Red heart icon in a cream circle"> | <img src="store/device-icon-128.png" width="96" alt="The same heart icon, smaller"> |
| :---: | :---: | :---: |
| **Banner**<br>`hero-1440x720.png` | **Store icon**<br>`icon-500.png` | **Icon for the store on the watch**<br>`device-icon-128.png` |

## Why it's built this way

<details>
<summary><b>Code: reading, drawing and saving battery</b></summary>

**Reading and drawing are separate.** Nearly every Garmin sensor value can be null (watch off the wrist, phone away). `Metrics` turns null into `--` in one place, so the view never has to think about it.

**Slow data is cached.** The screen redraws every second while you look at it. Body Battery and weather barely change, so they are read once a minute to save battery.

**There are two drawing modes.** With your wrist down, Garmin limits a face to under 10% of the screen's light and one update a minute. A cream background would break that, so always-on inverts the colors and moves the time a few pixels each minute.

</details>

<details>
<summary><b>Screens: one design on 12 sizes</b></summary>

**There is one set of images per screen size.** The build picks the folder matching the watch's screen. Scaling images on the watch would blur 2 px lines, while positions scale cleanly, so `px()` converts them from the 416 px design. On a rectangle, the design fills the largest square that fits and is centered.

**Folders are named by screen, not by watch.** 91 watches share 12 screen sizes, so one folder serves many watches and a new model usually needs no artwork. Watch by watch, the only difference is the launcher icon, which `launcher-icons/` handles.

**Layouts are chosen when building.** Reflective screens like the Forerunner 55 and fēnix 7 have no cream, so their off-white is mixed from white and yellow pixels. Smooth edges don't suit them, and small text would be unreadable. Rather than fill the view with `if` checks, `monkey.jungle` compiles in one `Layout` module. The view doesn't know which one it got. An unlisted screen has no layout at all, so the build fails instead of quietly using the wrong one.

**The time is a custom bitmap font.** Monkey C can't outline text. The outline is baked into the font as a transparency mask, which also means one font works in black on cream and in cream on black.

</details>

<details>
<summary><b>Data: emblems, battery colors and permissions</b></summary>

**The wearer picks the emblems.** 63 kinds of data can't share one screen, so each of the three spots shows any one of them, chosen in the Garmin phone app or in the face's Customize menu on the watch. Both save to the same place (`Spots`), and the watch menu is split into groups because 63 names are too many to scroll with buttons. Only the chosen pictures are loaded, so a long list costs almost no memory. A kind that a watch can't measure shows `--`.

**One table defines the emblems.** The number saved on a watch, the picture and the menu label have to agree. `tools/build_assets.py` writes all three from `design/emblems.csv`, so they can't drift apart. Never reuse or change a number: watches in use have it saved.

**The battery color has three steps, not a gradient.** Green from 20%, yellow from 11 to 19%, red from 0 to 10%. A color that shifts a little each percent is hard to read at a glance, and 8-color screens can't show one. The ranges are in `Battery`, and each `Layout` supplies the shades its screen can show. The fill has a minimum width, because at 5% an exact one would be too thin to see its color.

**It asks for two permissions.** `SensorHistory`, for Body Battery, stress, Pulse Ox and the watch's temperature. `ComplicationSubscriber`, for sleep score, the next calendar event and the training values. Permissions are shown at install, so fewer is better.

</details>

<details>
<summary><b>Tests: three sizes, and no signing key on GitHub</b></summary>

**Tests come in three sizes.** The more a mistake would cost, the more is checked, so a small change gets an answer in seconds and main gets everything. All levels read `tests/levels.conf`, because a pipeline with its own list slowly drifts from what you run yourself. Pictures are separate levels: a person has to judge them, so they can't pass or fail on GitHub.

**GitHub never gets the signing key.** The compiler needs a signature, but only the store checks whose it is, so test builds there use a throwaway key.

</details>

## Credits

Font: Fredoka, SIL Open Font License (`design/Fredoka-OFL.txt`). The footprints icon is adapted from Lucide (ISC License, `design/Lucide-LICENSE.txt`).
