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
- **Themes and accent colors.** Pick an ice cream theme (Vanilla, Sherbet or Blueberry Swirl), or one of eight accent colors for the time and every icon.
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
   git clone https://github.com/Marshall-Belk/garmin-connectiq-devkit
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

It leaves out debugging information and optimizes the code, so you test what a wearer would get. A plain `ciqkit build fr265` also runs on the watch, but it writes to the *same file name*, and so does `ciqkit sim launch`. Copy the file right after building it.

</details>

### 3. Choose your data

In the watch face menu, pick **Customize**, then a spot, a group and an icon. **Theme** and **Accent color** are [further down](#4-choose-your-colors).

| Group | Examples |
| --- | --- |
| Health | Heart rate, Body Battery, stress, sleep score, recovery time |
| Activity | Steps, distance, calories, floors, intensity minutes |
| Training | VO2 max, training status, race times and paces, weekly distance |
| Weather | Temperature, rain chance, wind, UV index, sunrise and sunset |
| Watch | Battery, notifications, alarms, date, next calendar event |

`--` means your watch doesn't measure that, or has no reading yet. Older watches (before Connect IQ 4.2) can't show the training values, sleep score or next event.

**Press and hold an icon** to open the watch's own app for it, such as heart rate or steps. The weather at the top and the battery at the bottom work too. An icon without an app of its own opens the closest one: wind opens the weather, for example. It needs a touchscreen and Connect IQ 4.2 or newer, and which apps exist depends on the watch.

These open nothing, because Garmin has no app to offer for them: move bar, watch sensor temperature, alarms, phone connection, do not disturb, Wi-Fi, LTE, tones, vibration and night mode.

The phone app's settings normally work only for faces installed from the store, so set up a USB copy on the watch.

### 4. Choose your colors

**Customize** also has:

- **Theme:** Vanilla (the original look, with empty digits), Sherbet or Blueberry Swirl. A theme colors the digits and the three icons. The weather at the top keeps its own colors.
- **Accent color:** one color for the digits and every icon, including the weather. It goes over the theme, and picking a theme takes it off again. **Theme colors** means no accent.

The battery never changes with either, because its color is a warning. The Forerunner 55 offers five of the eight accents, because its screen can't tell the others apart.

## Add to it

### How a change goes in

1. **Make a branch**, or fork the project if you don't have write access.
2. **Change one thing** and see it in the simulator: `ciqkit sim launch fr265`, then `ciqkit sim reload fr265` after each edit.
3. **Test it** with `runtests unit`. If the look changed, also run `runtests integration` and open the pictures.
4. **Push it and open a pull request into `main`.** GitHub tests every push to a branch here. In a fork, turn on Actions first.

Three rules keep the design consistent: fine black outlines, colored icons, and an off-white background on every watch, never plain white. `AGENTS.md` has the detailed rules, for people and AI agents alike.

### Where to change what

| To change | Edit |
| --- | --- |
| Positions and sizes | `Layout.mc` in `source-amoled/` (full color) or `source-mip/` (64 and 8 colors) |
| What a value says | `source/IconData.mc`, or `source/Metrics.mc` for the time, date, weather and heart rate |
| When the battery changes color | `source/Battery.mc` |
| An icon, or add one | `design/icons/` and `design/icons.csv`, then [run the script](#icons-one-drawing-every-screen-size) |
| A theme, an accent or any color, or add one | The [tables in `design/`](#colors-five-tables), then run the script |
| The launcher icon | `design/launcher_icon.svg`, then run the script |
| What the tests run, on which watches, and the pictures | `tests/tests.yaml` |

<details>
<summary><b>Add a watch or a screen size</b></summary>

- **A new watch with a listed screen size:** add it to `manifest.xml` and build. If the build warns about the launcher icon size, add a line to the end of `monkey.jungle`.
- **An older watch (before Connect IQ 4.2):** also list it under `source-no-complications` in `monkey.jungle`. The build fails until you do.
- **A new screen size:** add it to `SCREENS` in `tools/build_assets.py` and run the script for that size. Then give it a layout in `monkey.jungle`, add the watch to `manifest.xml`, and add the size to `screens` in `tests/tests.yaml`.

</details>

### Folders and files

| Folder | What's in it |
| --- | --- |
| `source*/` | The code. The `source-...` folders hold what differs between screens and watches. |
| `design/` | The artwork you edit: icons, font, and the tables of icons, themes and colors |
| `resources-<shape>-<size>/` | Images and fonts for one screen size, **generated** from `design/` |
| `tools/` | The script that generates them, and the test runner |
| `tests/` | The unit tests, and `tests.yaml`: what each test level runs |
| `store/` | Text and images for Garmin's store |
| `bin/` | Builds. Not in Git, recreated as needed. |
| `test-output/` | Everything tests produce, in one folder per level and run. Start at its `results.md`. Not in Git. |

Don't edit generated files, because the next run of `build_assets.py` overwrites them.

<details>
<summary><b>See every file</b></summary>

```text
garmin_watch_face\
├── manifest.xml                  app identity, the 91 supported watches, permissions
├── monkey.jungle                 build rules: which screen gets which layout and launcher icon
├── ciqkit.conf                   the watch used when a command names none (fr265), the test-output folder, and how to wait
├── runtests.cmd                  runs a test level
├── AGENTS.md                     rules for AI agents working here
│
├── source\                       code every watch shares
│   ├── FineLineApp.mc            entry point
│   ├── FineLineView.mc           draws the screen
│   ├── FineLineDelegate.mc       opens the matching app when an icon is held
│   ├── Metrics.mc                time, date, weather, heart rate and watch battery, as text
│   ├── IconData.mc               the value under each icon, as text
│   ├── Icons.mc                  GENERATED: the list of icons and their layers
│   ├── IconPicture.mc            one icon, loaded, colored and ready to draw
│   ├── IconColors.mc             which color each part of an icon gets
│   ├── Themes.mc                 the chosen theme and accent color
│   ├── Spots.mc                  which icon each of the three spots shows
│   ├── SpotText.mc               fits a value into its spot
│   ├── SpotMenus.mc              the Customize menu on the watch
│   └── Battery.mc                which battery level gets which color
├── source-amoled\                full-color screens
│   ├── Layout.mc                 positions and sizes
│   └── Palette.mc                GENERATED: every color these screens use
├── source-mip\                   the same two files for 64 and 8-color screens
├── source-mono\                  the same for black and white (not in use yet)
├── source-complications\         training values, sleep score and next event, on newer watches
├── source-no-complications\      a stand-in for watches before Connect IQ 4.2
│
├── design\                       THE ARTWORK YOU EDIT
│   ├── icons\*.svg               87 drawings, one per icon
│   ├── theme_icons\*.svg         the ice creams in the Theme menu
│   ├── icons.csv                 every icon: saved number, drawing, menu group, label, coloring
│   ├── themes.csv                the themes: saved number, name, digit colors
│   ├── theme_colors.csv          each theme's version of the eight drawing colors
│   ├── accents.csv               the accent colors
│   ├── fixed_colors.csv          ink, white, gray and the background
│   ├── launcher_icon.svg         the icon in the watch's own menus
│   └── Fredoka.woff2             the font
├── tools\
│   ├── build_assets.py           turns design\ into the generated files
│   ├── design_tables.py          reads and checks the tables in design\
│   ├── update_design_page.py     brings Marshall's design page up to date
│   ├── runtests.ps1              does the work for runtests.cmd
│   ├── pictures.ps1              takes the pictures and joins them
│   ├── report.ps1                writes the results.md pages in test-output\
│   ├── test-config.ps1           reads tests\tests.yaml and checks it
│   └── garmin-linux.sh           runs one test step on GitHub
├── resources-<shape>-<size>\     GENERATED: one folder per screen size, 15 in total
│   ├── icons\                    every icon as a small font
│   ├── fonts\                    the text fonts as pictures
│   ├── drawables\                the Theme menu's drawings and the launcher icon
│   └── settings\                 the theme and accent lists in the phone app
├── launcher-icons\<N>px\         GENERATED: launcher icons for watches that need another size
├── resources\
│   ├── strings\                  the app name
│   └── settings\                 GENERATED: the phone app's settings menu, and all names
│
├── tests\                        39 unit tests, plus:
│   └── tests.yaml                the watches, what each test level runs, and every picture
├── .github\workflows\test.yml    runs the tests on GitHub
├── store\                        store text and images
├── bin\                          builds, not in Git, recreated as needed
└── test-output\                  what tests produce, not in Git
    ├── results.md                start here: the newest run of every level
    ├── <level>\<date_time>\      one run: its results, and a folder for each watch
    ├── ciqkit-states.txt         copy of the pictures in tests.yaml, for ciqkit sim scenario
    └── manual\                   pictures and test runs you make without a level
```

Three of the 15 screen folders, `resources-semioctagon-*`, are for the Instincts, which aren't supported yet.

</details>

### Icons: one drawing, every screen size

Each icon is drawn once, as an SVG in `design/icons/`. One command turns it into a small font for every screen size, with one character per color, so the watch can [color it itself](#colors-five-tables):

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

3. **Generate every size.** This takes one to two minutes:

   ```bat
   python tools\build_assets.py
   ```

   The script always redraws every icon and font for the sizes it runs, since it has no option for a single icon.

4. **Keep only the icons.** Another version of Chromium can redraw the text fonts and launcher icons with differences too small to see. Stage the icons, then undo the rest:

   ```bat
   git add design\icons "resources-*/icons/*"
   git restore "resources-*" "launcher-icons/*"
   ```

   `git restore` discards every change in those folders that you haven't staged. That's safe if you never edit them by hand.

5. **Check it:** run `runtests unit`, then `runtests integration fr265 venux1 fenix7 fr55` to see it on each kind of screen.

</details>

<details>
<summary><b>Add a new icon, step by step</b></summary>

1. **Save the drawing** as `design\icons\cadence.svg`, for example. Copy an existing icon as a starting point: a 24 x 24 `viewBox`, `#111111` outlines, and only the colors in `vanilla`'s rows of `design\theme_colors.csv`, white and the gray in `fixed_colors.csv`. The script stops if it finds another.
2. **Add a row to `design\icons.csv`** with the next unused number, such as `63,cadence,activity,Cadence,themed`. The second column is the file name without `.svg`. The last says how it is colored: `themed`, `weather` (only an accent changes it) or `status` (nothing does). Never reuse or change a number, because watches in use have it saved.
3. **Run `python tools\build_assets.py`.** It also updates `source\Icons.mc` and the phone settings menu.
4. **Read its value** in `source\IconData.mc`. Until you do, it won't show the right data.
5. **Raise `COUNT`** in `tests\IconTests.mc`. If only the watch itself can calculate the value, also raise the 16 in `tests\SpotTests.mc`. Then run `runtests unit`.
6. **Stage the new files** before undoing stray changes, as in "Change an icon":

   ```bat
   git add design source tests resources "resources-*/icons/*"
   ```

</details>

<details>
<summary><b>Why a script, and how sizes are chosen</b></summary>

**Why not scale one image on the watch?** The outlines are only about 2 pixels wide, so scaling would blur them. Drawing each size from the SVG keeps them sharp.

**Why a script instead of exporting by hand?** Size isn't the only difference. Screens with few colors need each color swapped for one they can show, and a black outline that survives without smooth edges. Doing that by hand 15 times per icon would soon go wrong.

**Why fonts instead of pictures?** A watch can't recolor a picture, but it can draw text in any color. One picture per look would be 11 looks x 87 icons x 15 screen sizes, over 14,000 files. As a font, each color of an icon is a character, drawn on top of each other with the outline last. Each color reaches a little under the outline, so no background shows in between.

**How the size is chosen:** the design is 416 px wide and an icon takes 46 px of it. On a 208 px screen, half as wide, it becomes 23 px. Weather icons (`wx_...`) take 34 px of the design, or 40 on screens under 300 px so they stay readable.

</details>

### Colors: five tables

Every color is in a table in `design/`, and nowhere in the code. Each fact is in one place, and the script writes the rest: `Palette.mc`, `Icons.mc`, and the menus on the watch and the phone.

| Table | One row for each | Columns |
| --- | --- | --- |
| `icons.csv` | Drawing | `number`, `icon` (its file), `group`, `label`, `coloring`. Without a number it can't be picked, like the rain icon. |
| `themes.csv` | Theme | `number`, `id`, `label`, `digits` (five colors, or none for empty digits) |
| `theme_colors.csv` | Theme and drawing color | `theme`, `slot` (`red`, `blue`...), `color`, `pale`. `vanilla` has the colors used in the drawings themselves. |
| `accents.csv` | Accent color | `number`, `id`, `label`, `color`, `second` |
| `fixed_colors.csv` | Color that no theme changes | `id`, `color`, `use` |

Columns ending in `_64`, `_8` and `_mono` hold the version for screens with that many colors. The script checks all tables first and says which row is wrong.

**How an icon gets its colors** (`source/IconColors.mc`):

| | First color in the drawing | Other colors | White | Gray |
| --- | --- | --- | --- | --- |
| Theme | The theme's version | The theme's version | Pale version of the first color | Stays |
| Accent | The accent | 62% white mixed in | 80% white, but pure white in weather icons | 75% white |

On 64 and 8 colors an accent's other colors and gray use `second` from the table, and white stays white.

<details>
<summary><b>Add a theme, step by step</b></summary>

1. **Add a row to `design\themes.csv`** with the next unused number, such as `3,mint,Mint Chip,...`, and the colors of the time: first digit, second digit, colon, third, fourth.
2. **Add its eight rows to `design\theme_colors.csv`**, one per slot. For 64 colors, use only `00`, `55`, `AA` and `FF` in each part. For 8 colors, only `00` and `FF`.
3. **Draw its ice cream** as `design\theme_icons\mint.svg`. Copy another one. It has a cream rim, because the menu is black.
4. **Run `python tools\build_assets.py`**, and undo stray changes as in "Change an icon". Stage `"resources-*/drawables/*"` and `"resources-*/settings/*"` too.
5. **Look at it** with `runtests integration fr265 fenix7 fr55 -only themes`. Pale colors that look different on a PC can be the same on 64 colors.

No code changes.

</details>

<details>
<summary><b>Add an accent color, or change any color</b></summary>

1. **Edit the table.** A new accent is a row in `design\accents.csv` with the next unused number. Leave its `_64` or `_8` columns empty to leave it out on those screens, if it would look like another one.
2. **Run `python tools\build_assets.py code`.** It takes a second and draws nothing. A color used in the drawings or the ice creams needs the full run, without `code`.
3. **Run `runtests unit`.** It fails if two accents have the same color on a screen.

</details>

## Test it

There are four levels. Each is one kind of test, and runs on its own watches unless you name others:

| Command | What it does | Its own watches | Time on a PC |
| --- | --- | --- | --- |
| `runtests smoke` | Compiles the app. No simulator | 12: one per screen size | 30 to 45 s |
| `runtests unit` | Runs the 39 unit tests in the simulator | 3: `fr265` `vivoactive5` `fr55` | 25 to 45 s |
| `runtests integration` | Runs the whole face in the simulator and saves 10 pictures, for a person to check | 1: `fr265` | About 1 min 30 s |
| `runtests release` | Builds the store package | All 91, always | About 5 min |

In PowerShell or Git Bash, write `./runtests.cmd unit`. `runtests` alone lists every level, watch name and picture.

### Choose watches and pictures

Name the watches after the level. Most mistakes that tests can catch here depend on the screen, because text that fits one can be cut on another.

| You write | It runs on |
| --- | --- |
| `runtests unit fr265, fr55` | These watches. Commas or spaces both work |
| `runtests unit 416x416` | The watch that stands for this screen size. `416` is enough if only one size has it |
| `runtests unit popular` | The Forerunner 265 and the two best sellers |
| `runtests unit push` | 6 watches: one per kind of screen, and the largest |
| `runtests smoke all` | 12 watches: one per screen size |

`-only` chooses pictures, by group or by name:

| You write | It saves |
| --- | --- |
| `runtests integration -only accents` | Every accent color |
| `runtests integration fr55 -only battery-20, rain` | These two pictures |
| `runtests integration fr265 venux1 fenix7 fr55 -only all` | Everything, on each kind of screen. About 14 minutes |

The lists of watches, and what each level runs by itself, are at the top of `tests/tests.yaml`. Any watch in `manifest.xml` works.

### When to run what

```mermaid
flowchart TD
    work["You or an agent<br/>change something"] --> unit
    unit["<b>unit</b>, on your PC<br/>39 tests x 3 watches"]
    unit -->|"push to a branch"| push
    push["<b>unit push</b>, on GitHub<br/>39 tests x 6 watches<br/>about 3 minutes"]
    push -->|"merge into main"| main
    main["<b>unit all</b> and <b>release</b>, on GitHub<br/>39 tests x 12 watches<br/>+ release build of all <b>91 watches</b><br/>about 6 to 7 minutes"]
    work -.->|"only if the look changed"| integration
    integration["<b>integration</b>, on your PC<br/>pictures, joined into overviews<br/>a person checks them"]
    work -.->|"only if it might not<br/>compile for some screens"| smoke
    smoke["<b>smoke</b>, on your PC<br/>builds for 12 watches"]
```

`unit` also compiles the app for its watches first, so after `unit all`, `smoke` finds little new.

To run the checks of main before merging, open Tests on GitHub's Actions page, choose **Run workflow** and pick the branch. That's worth doing for a risky change, because they otherwise run only once the change is on main.

<details>
<summary><b>What the 39 tests check</b></summary>

| File | Tests | What they check |
| --- | --- | --- |
| `tests/IconTests.mc` | 8 | All 63 kinds of data have a picture and a value, units, wind direction, race times, forecast days, weather conditions, missing readings, bad settings |
| `tests/LayoutTests.mc` | 5 | The longest values fit in every spot without being cut, touching each other or leaving the screen |
| `tests/MetricsTests.mc` | 5 | How the time, date, steps and temperature are written |
| `tests/BatteryTests.mc` | 4 | The color changes at exactly the right percentages, and the fill stays visible |
| `tests/SpotTests.mc` | 6 | The Customize menu offers the right icons and saves the choice, every icon opens the right app, and holding something reacts only there |
| `tests/ThemeTests.mc` | 11 | Vanilla stays the default, every theme and accent is complete, what each may and may not color, the menus, saved choices, and a new theme taking the accent off |

</details>

<details>
<summary><b>Where the times come from</b></summary>

All on one PC, on January 1, 2027. The same test can take twice as long when the PC is busy.

| One watch, `runtests unit` | Seconds |
| --- | --- |
| Building the app | 7 |
| Starting the simulator, only for the first watch | 4 |
| Loading the app and running the 39 tests | 3, of which the tests are about 1 |

So fewer tests would hardly save time, but fewer watches do.

| One picture, `runtests integration` | Seconds |
| --- | --- |
| Another battery level, clock or unit: the simulator restarts, because it only reads these when it starts | 9 to 10 |
| Other weather: a restart, then its Weather Editor | 12 to 13 |
| Another theme or accent: only the app restarts | 8 |

- **The app is compiled once per watch**, at the start of the run. Every picture shows that build.
- **`ciqkit` goes on as soon as the app is on the simulator's screen** (`CIQKIT_WAIT` in `ciqkit.conf`). While the simulator is minimized it can't see that, and waits 5 seconds each time.
- **`smoke` compiles for up to 4 watches at once.** More would save only a few seconds, because one compiler already uses several processors.
- **Pictures and unit tests run one watch at a time**, because they share one simulator.
- **An older `ciqkit` also works**, but takes about 1.5 times as long for pictures. `runtests` says so when it finds one.

On GitHub, `unit push` took 2 min 49 s on December 30, 2026, or about 23 s per watch. The checks of main are an estimate: they last took 5 min 50 s, when there were only 7 tests.

</details>

### Read the results

Every run gets its own folder, named after its date and time, with pages you can open in VS Code. **Start at `test-output\results.md`** and press Ctrl+Shift+V. It links to the newest run of each level.

```text
test-output\
├── results.md                        the newest run of each level
├── unit\                             one folder per level
│   ├── 2027-01-01_18-05-10\          one folder per run: year-month-day_hour-minute-second
│   │   ├── results.md                every watch: ✅ or ❌, and time taken
│   │   ├── run.json                  the same result, for the page above
│   │   ├── fr265\                    one folder per watch
│   │   │   ├── results.md            every test: result, what it checks, link to its code. Failures first
│   │   │   ├── logs\                 build.log: the compiler. tests.log: the tests
│   │   │   └── build\                the test app that ran
│   │   ├── vivoactive5\
│   │   └── fr55\
│   └── 2027-01-01_17-48-05\
├── integration\
│   └── 2027-01-01_18-12-30\
│       ├── results.md
│       └── fr265\
│           ├── results.md            the overviews, then every picture with its text
│           ├── pictures\
│           │   ├── overview-battery.png      all pictures of a group in one
│           │   ├── overview-themes.png
│           │   ├── battery\          battery-20.png, battery-19.png, ...
│           │   ├── screens\          what no other group shows: always-on.png
│           │   └── themes\           vanilla.png, sherbet.png, ...
│           ├── logs\                 build.log, pictures.log
│           └── build\                the app in the pictures
├── smoke\                            the same, with only a build for each watch
├── release\                          has package\ instead of watches: the release build (.iq)
└── manual\                           what you make yourself with "ciqkit test" and "ciqkit sim shot"
```

- **Only the newest 10 runs of each level stay.** Older ones are deleted after a run. Change `keep` in `tests/tests.yaml` to keep more, and copy anything you want to keep for good somewhere else.
- **Failed runs get a page too**, also when the build fails. A run that was stopped says DID NOT FINISH.
- **Each test needs a comment above it** that says what it checks. That comment is the text on the page.

**Test builds and release builds are different things.** A watch can't run source code, so every level first compiles an app to test. Those are test builds, in each `build\` folder. They hold extra code for finding mistakes and are never published. A release build is the finished package for the store, for all 91 watches. Only `release` makes one.

### Take screenshots

Unit tests save no pictures. `runtests integration` does, and only on your PC. The simulator closes and reopens while it runs. It takes about 8 to 12 seconds per picture.

Without other words it saves 10 pictures of the Forerunner 265: battery levels, themes and always-on. It leaves out the accent colors, to keep it quick. After changing one, run `runtests integration -only accents`.

**Open the `results.md` in the watch's folder of that run** and press Ctrl+Shift+V in VS Code. It starts with the overviews, which join several pictures into one. Below them is every picture with its own text:

- **Shows:** what the picture is
- **Look for:** what must be right in it
- **Made by:** a link to its entry in `tests/tests.yaml` or its table row, and who asked for it
- **Related unit test:** a link to the test of the same thing, if there is one. Unit tests don't take pictures themselves.

| Overview | What it shows |
| --- | --- |
| `overview-battery.png` | 100, 20, 19, 11, 10 and 0%: both sides of each color change. In 12-hour time |
| `overview-themes.png` | Every theme, in 24-hour time |
| `overview-accents.png` | Every accent color that watch offers. Only with `-only` |
| `overview-screens.png` | What no other overview shows, such as rain and always-on. Only if there is more than one such picture |

- **Look at the pictures.** "Passed" only means they were saved, not that they look right.
- **If a picture is missing**, its overview isn't made and the run says FAILED.
- **A watch without an always-on mode** leaves that picture out.
- **The pictures use the default spots, theme and accent** unless they show another one. Your own choices in the simulator are put back afterwards, and the simulator is left closed.
- **For one picture of the open simulator**, run `ciqkit sim shot`. It goes to `test-output\manual\`.

<details>
<summary><b>Change what the pictures show</b></summary>

- **A new theme or accent** is included by itself, because the list comes from the build.
- **A new picture**, such as fog, is an entry in `tests/tests.yaml`, unless another picture already shows the same thing. Add it below `pictures:` of the `screens` group:

  ```yaml
        fog:
          shows: Fog at 4 degrees.
          look_for: The fog cloud, and 4 degrees.
          weather:
            condition: Fog
            temperature: 4
  ```

  Take it with `runtests integration -only fog`. To take it every time, add `fog` to the `pictures` of `integration`, at the top of the file.
- **A new group** is a new name below `pictures:` at the left, with its own `pictures:`. Its pictures get a folder and an overview with that name.

Every picture starts from `defaults` and lists only what is different, so the order never matters. It can have these fields:

| Field | What it is |
| --- | --- |
| `shows`, `look_for` | The two lines of text on the results page. Always needed |
| `tests` | Unit tests of the same thing, to link to. A group's tests count for all its pictures |
| `battery` | 0 to 100 |
| `charging`, `always_on` | `true` or `false` |
| `clock` | `12` or `24` |
| `units` | `metric` or `fahrenheit` |
| `weather` | `none`, or a `condition` and a `temperature` in Celsius below it. Without it, the simulator's own weather |
| `setting`, `table`, `skip` | Only for a group, instead of `pictures:`. It gets a picture of every choice the watch offers for that setting, except the numbers in `skip` |

A run stops before the first picture, with the line number, if a field is missing, misspelled or has a wrong value, or if a named test doesn't exist. Write text on one line, without quotes.

To see one of these states yourself, run `ciqkit sim scenario battery-20` after any `runtests integration`. A state that changes both the weather and something else needs two commands. They are in `test-output\ciqkit-states.txt`.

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
<summary><b>Data: icons, colors and permissions</b></summary>

**The wearer picks the icons.** 63 kinds of data can't share one screen, so each of the three spots shows any one of them, chosen in the Garmin phone app or in the face's Customize menu on the watch. Both save to the same place (`Spots`), and the watch menu is split into groups because 63 names are too many to scroll with buttons. Only the chosen icons are loaded, so a long list costs little memory. A kind that a watch can't measure shows `--`.

**One table defines the icons.** The number saved on a watch, the drawing and the menu label have to agree. `tools/build_assets.py` writes all three from `design/icons.csv`, so they can't drift apart. Themes and accents work the same way. Never reuse or change a number: watches in use have it saved.

**The battery color has three steps, not a gradient.** Green from 20%, yellow from 11 to 19%, red from 0 to 10%. A color that shifts a little each percent is hard to read at a glance, and 8-color screens can't show one. The ranges are in `Battery`, and the shades are vanilla's green, yellow and red. The fill has a minimum width, because at 5% an exact one would be too thin to see its color.

**An accent goes over the theme, and a new theme takes it off.** Otherwise picking a theme would seem to do nothing. The phone app changes settings without running our code, so the face remembers what it last drew and compares (`Themes.settle`).

**It asks for two permissions.** `SensorHistory`, for Body Battery, stress, Pulse Ox and the watch's temperature. `ComplicationSubscriber`, for sleep score, the next calendar event and the training values. Permissions are shown at install, so fewer is better.

</details>

<details>
<summary><b>Tests: one file, and no signing key on GitHub</b></summary>

**Each kind of test is a level, and its watches are a separate choice.** So any test can run on any watch. The more a mistake would cost, the more watches are checked: a small change gets an answer in seconds, and main gets every screen size. GitHub reads the same `tests/tests.yaml` as you do, because a pipeline with its own list slowly drifts from what you run yourself. Pictures never run there: a person has to judge them.

**Watches are chosen by screen size.** Fonts and positions depend only on the size, so 12 watches cover all 91. Each size has one watch that stands for it. Adding a watch with a new size stops every test on a PC until the size has one too.

**GitHub never gets the signing key.** The compiler needs a signature, but only the store checks whose it is, so test builds there use a throwaway key.

</details>

## Credits

Font: Fredoka, SIL Open Font License (`design/Fredoka-OFL.txt`). The footprints icon is adapted from Lucide (ISC License, `design/Lucide-LICENSE.txt`).
