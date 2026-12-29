# AGENTS.md - Fine Line (Garmin watch face)

Fine Line is a Connect IQ watch face in Monkey C for 91 Garmin watches with 12 screen sizes.
`README.md` explains the architecture and the reasons behind it; read it before changing
structure.

## Tools: use `ciqkit`

Build, test and view through the `ciqkit` command (Windows). Don't call `monkeyc` or
`monkeydo` directly: `ciqkit` finds the SDK and signing key and turns on strict checks.
Run it from this folder. If it isn't found, use `..\garmin-connectiq-devkit\ciqkit.cmd`.
Command list: `ciqkit help` and `ciqkit sim help`. More detail is in the `ciq-dev` and
`ciq-sim-control` skills in `.claude/skills/`.

| Goal | Command |
| --- | --- |
| Compile for one watch | `ciqkit build fr265` |
| Open it in the simulator | `ciqkit sim launch fr265` |
| Rebuild and refresh the open simulator | `ciqkit sim reload fr265` |
| Save a picture of the face | `ciqkit sim shot bin/screenshots/<name>.png` |
| Set battery and time format | `ciqkit sim set battery=8 time=12` |
| Set weather | `ciqkit sim weather --avail on --cond Rain --temp 9` |
| Always-on mode, and back | `ciqkit sim display aod`, `ciqkit sim display high` |
| Picture of several states | `ciqkit sim gallery low-battery full twelve-hour rain snow aod` |
| Run unit tests | `ciqkit test fr265` |
| Build for all watches, test, export | `ciqkit check` |

## Workflow for every change

1. **Understand.** Read the files involved. For a visual change, take a "before" picture.
2. **Plan.** Say what will change and why. For a new design, or if it could go more than one
   way, show the options and let Marshall choose before writing code.
3. **Change one thing at a time**, so a bad result has one possible cause.
4. **Build `fr265`, `fenix7` and `fr55`.** They compile different layout code, so one can
   break while the others work. Fix errors; never lower the type-check level.
5. **Look at it.** Take an "after" picture in each state the change affects (table below),
   then open the picture and describe what it shows. A successful build says nothing about
   how the face looks.
6. **Finish.** Build one watch per screen size (list below), or run `ciqkit export` for all.
   Report what changed, what you looked at, and what you did not test. Attach or link the before and after pictures.

| You changed | Check at least |
| --- | --- |
| Colors, positions, fonts | `fr265`, `venux1`, `fenix7` and `fr55`, with battery at 8% and 100%, 12 and 24 hour |
| Always-on drawing | `fr265` with `display aod`: black background, few lit pixels |
| Weather | `rain`, `snow`, and `--avail off` (weather disappears, nothing else moves) |
| Text formatting or null handling in `Metrics` | A unit test |
| `manifest.xml`, `monkey.jungle`, resources | `ciqkit export`, which builds every watch |

One watch per screen size: `fenix9pro51mm` (466), `fr965` (454), `fr265` (416), `fr165` (390),
`fr265s` (360), `venux1` (448x486), `venusq2` (320x360), `fenix7x` (280), `fenix7` (260),
`fenix7s` (240), `fr255s` (218), `fr55` (208).

## Simulator pitfalls

- `sim set`, `sim scenario` and `sim gallery` run the last build. Run `ciqkit build` first,
  or the picture shows old code.
- `sim set` closes and reopens the simulator. If Marshall is using it, ask first.
- `sim weather` restarts the app and leaves always-on, so run `sim display` after it.
- Scenarios and galleries use the default watch in `ciqkit.conf`. For another watch in
  Command Prompt, first run `set CIQKIT_DEVICE_DEFAULT=fr55` (PowerShell:
  `$env:CIQKIT_DEVICE_DEFAULT='fr55'`), and clear it afterwards.
- The simulator can't show real battery drain or how a screen looks outdoors. Never claim a
  change was tested on a watch unless it was.

## Tests

There are no unit tests yet, so `ciqkit test` and `ciqkit check` fail at the test step. Until
there are, build each watch and run `ciqkit export` instead. New pure logic should come with a
`(:test)` function. To make existing logic testable, split formatting from sensor reading, for
example `formatSteps(steps)` called by `stepsText()`.

## Design rules

- Fine black outlines, colored icons with black outlines, and a simple layout.
- The off-white background stays on **every** watch. If a screen can't show it, find a
  workaround or ask. Never switch to plain white.
- Always-on mode is cream outlines on black. Garmin allows under 10% of the screen's light.

## Code rules

- Monkey C only, compiled with strict type checking. Annotate fields and function signatures.
- `source/Metrics.mc` reads data and `source/FineLineView.mc` draws it. Drawing code never
  calls a sensor. Missing values show `--`, except weather, which is hidden.
- Differences between screens belong in `Layout.mc` (`source-amoled/`, `source-mip/`,
  `source-mono/`), not in `if` checks in the view. `monkey.jungle` assigns one to each screen
  size and has no default, so an unlisted size fails to build.
- Name folders by screen, never by watch. Launcher icon size is the only per-watch difference;
  `launcher-icons/` and the end of `monkey.jungle` handle it.
- Don't load resources or do slow work on every `onUpdate()`; it runs each second.
- Fonts and icons in `resources-<shape>-<size>/` and `launcher-icons/` are generated.
  Edit `design/` and run `tools/build_assets.py`; never edit the generated files by hand.
- Ask for no new permission in `manifest.xml` without Marshall's agreement.

## Never

- Open, print, copy, move or commit the signing key, or run `ciqkit setup`, which can create
  a second key. The store only accepts updates signed with the original.
- Change the app `id` in `manifest.xml` after the first store upload.
- Commit `bin/`, `.prg` or `.iq` files.
- Commit, push or upload to the store unless Marshall asks.
