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
| Rebuild and refresh the open simulator | `ciqkit sim reload fr265` (`--no-build` if only settings changed) |
| Save a picture of the face | `ciqkit sim shot test-output/manual/<topic>/<name>.png` |
| Set battery and time format | `ciqkit sim set battery=8 time=12` |
| Set weather | `ciqkit sim weather --avail on --cond Rain --temp 9` |
| Always-on mode, and back | `ciqkit sim display aod`, `ciqkit sim display high` |
| Picture of several states | `ciqkit sim gallery low-battery full twelve-hour rain snow aod` |
| Run the unit tests | `./runtests.cmd unit` (see "Test levels") |

## Workflow for every change

1. **Understand.** Read the files involved. For a visual change, take a "before" picture.
2. **Plan.** Say what will change and why. For a new design, or if it could go more than one
   way, show the options and let Marshall choose before writing code.
3. **Change one thing at a time**, so a bad result has one possible cause.
4. **Run `./runtests.cmd unit`** and nothing larger (see "Test levels"). Fix errors;
   never lower the type-check level.
5. **Look at it.** Take an "after" picture in each state the change affects (table below),
   then open the picture and describe what it shows. A successful build says nothing about
   how the face looks.
6. **Finish.** Report which level you ran and its result, what changed, what you looked at,
   and what you did not test. Attach or link the before and after pictures.

| You changed | Check at least |
| --- | --- |
| Colors, positions, fonts | `./runtests.cmd integration`; add watches if other screens change too, such as `fr265 venux1 fenix7 fr55` |
| Always-on drawing | `fr265` with `display aod`: black background, few lit pixels |
| Weather | `rain`, `snow`, and `--avail off` (weather disappears, nothing else moves) |
| Text formatting or null handling in `Metrics` | A unit test |
| Icons, themes or accent colors (`design/`) | `./runtests.cmd integration` (for an accent, `./runtests.cmd integration -only accents`), and the design page too, see below |
| `manifest.xml`, `monkey.jungle`, resources | `./runtests.cmd unit`, then `./runtests.cmd smoke <watches>` for the ones it affects |

## Keep the design page current

Marshall's [Fine Line Watch Face](https://claude.ai/artifact/DgoxvnWW25AMz9UYsfyYf2) design page
shows every icon, theme and accent color. Update it in the same task as any change to them:

1. Read its `project/` files with the claude-artifacts tools into a scratch folder.
2. Run `python tools/update_design_page.py <that folder>`. It refreshes the tagged icons and
   colors, and names any icon, theme or accent that has no tag on the page.
3. Publish only the files that changed, on the version you read. Marshall edits this page by
   hand, so read it again each time and keep those edits.

If you can't reach the page, say in your report that it is out of date.

## Where output goes

Neither folder is in Git.

- **`bin/` is only for builds.** Put no backups, scripts, drafts or pictures there.
- **`test-output/` is for everything tests produce.** `results.md` there links to every result.
  Each run makes `<level>/<date_time>/<watch>/`: `results.md`, `logs/`, `build/` (a test build,
  never a release) and `pictures/`. Only the newest 10 runs of a level stay (`keep` in
  `tests/tests.yaml`), so keep nothing of your own there. Save pictures that check one
  feature in `manual/<topic>/`, where `ciqkit test` also puts its output.
- Test code stays in `tests/`. Never put output there: the compiler reads that folder as source.

## Simulator pitfalls

- `sim set`, `sim scenario` and `sim gallery` run the last build. Run `ciqkit build` first,
  or the picture shows old code.
- `sim set` closes and reopens the simulator. If Marshall is using it, ask first.
- `sim weather` restarts the app and leaves always-on, so run `sim display` after it.
- Scenarios and galleries use the default watch in `ciqkit.conf`. For another watch in
  Command Prompt, first run `set CIQKIT_DEVICE_DEFAULT=fr55` (PowerShell:
  `$env:CIQKIT_DEVICE_DEFAULT='fr55'`), and clear it afterwards.
- `CIQKIT_WAIT` in `ciqkit.conf` makes `ciqkit` go on once the app is drawn. That needs the
  simulator's window: while it is minimized, each load takes the full 5 seconds.
- The simulator can't show real battery drain or how a screen looks outdoors. Never claim a
  change was tested on a watch unless it was.

## Test levels

`tests/tests.yaml` defines the levels, watches and pictures. `./runtests.cmd <level>` runs one, in
PowerShell and Git Bash alike. In Command Prompt it is `runtests <level>`. GitHub reads the same
file. `./runtests.cmd` alone lists every level, watch name and picture.

| Level | What it runs | Its own watches |
| --- | --- | --- |
| `smoke` | Compiles the app. No simulator | One for each of the 12 screen sizes |
| `unit` | Unit tests. **Agents: the one you run after every change** | `popular`: `fr265`, `vivoactive5`, `fr55` |
| `integration` | Pictures, for a visual change | `fr265` |
| `release` | The store package for every watch | All, always |

- **Other watches:** name them after the level, as in `./runtests.cmd unit fr265, fenix7`. A watch, a
  screen size (`416x416`), or a name from `tests.yaml` (`popular`, `push`, `all`).
- **Other pictures:** `./runtests.cmd integration fr55 -only accents`. Takes groups, single
  pictures or `all`. Without `-only` there are no accents.
- **Run `unit` on its own watches and nothing larger**, unless Marshall asks
  or a table here says so. GitHub runs
  `unit push` on every push to a branch, and `unit all` and `release` when it is merged into main.
  Repeating those here costs time without finding anything new.
- If you changed something those three watches never use, such as the 64-color code or
  resources for another screen, also test one watch that does: `./runtests.cmd unit fenix7`. Otherwise
  `unit` would pass whatever you broke.
- After a failure, re-run only the watches that failed, in the same way.
- Say in your report which watches you tested and which you left to GitHub.
- After a failure, read `results.md` in the watch's folder of that run. Failures are at the top.
- `integration` closes and reopens the simulator. It only saves pictures: open every
  `overview*.png` in the `pictures/` folder of each watch. A new theme or accent is included by
  itself. For something else that has several looks, add a group to `tests/tests.yaml`.
- Don't picture or test the same thing twice. Before adding a state or a test, look for one
  that already covers it.
- A new picture goes in a group in `tests/tests.yaml`: `shows`, `look_for`, and only the state
  that differs from `defaults`. `README.md`, "Take screenshots", lists the fields.
- New logic comes with a `(:test)` function in `tests/`, with a comment above `(:test)` that
  says what it checks. That comment is its text on the results page. Keep reading a
  sensor and formatting its value apart, as `timeText()` and `formatTime()` do, so a test
  can pass in any value.
- Don't change a level, or remove a watch from one, to make a failure go away.

## Design rules

- Fine black outlines, colored icons with black outlines, and a simple layout.
- A theme never changes weather icons. An accent does, but keeps their white. Neither ever
  changes a battery: its color is a warning.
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
- **Every color, icon, theme and accent is a row in a table in `design/`.** Change the table and
  run `tools/build_assets.py` (`... code` when no drawing changed). Never write a color in
  Monkey C. `README.md` lists the tables. `source/Icons.mc`, `source-*/Palette.mc` and
  `settings/` are generated from them.
- Never change the number of an icon, theme or accent: watches in use have it saved.
- Icons are fonts with one character per color, tinted when drawn. Don't add a picture per
  theme. `source/IconColors.mc` decides the colors, and `tools/design_tables.py` repeats its
  rules for the design page, so change both together.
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
- Commit `bin/`, `test-output/`, `.prg` or `.iq` files.
- Commit, push or upload to the store unless Marshall asks.
