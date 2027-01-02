---
name: ciq-sim-control
description: Drive the Garmin Connect IQ simulator for any Monkey C project — set device state (battery, charging, DND, notifications, color-shift, sleep, units, time), switch weather and AOD/display mode, run reusable scenario configs, build a screenshot gallery, and capture store screenshots. Use whenever asked to launch/run the simulator, reproduce a device condition, test how code renders under some state, screenshot a watch face/app, or run simulator test automation. File-first and deterministic; AI only orchestrates.
---

# Connect IQ simulator control

> **Uses the `ciqkit` command** from the garmin-connectiq-devkit toolkit (Windows fork). If
> `ciqkit` isn't on PATH: clone https://github.com/Marshall-Belk/garmin-connectiq-devkit (branch
> `windows-update`), run `install.cmd` once and open a new terminal, or call the repo's
> `ciqkit.cmd` by full path. Run commands from your Monkey C project dir, or set
> `$env:CIQKIT_PROJECT`.

Prefer `ciqkit sim` over clicking menus.

**Mental model:** device state lives in `simulator.ini`, read only at sim startup — so it
gets set by *stop → patch → relaunch* (deterministic, no UI). Only **weather** and
**display-mode/AOD** have no file; those send window messages to the simulator's menus and
dialogs (no permission or window focus needed) and print `[UI]`.

## Cheat sheet

```powershell
ciqkit sim launch | reload                 # run in fresh sim | repush to running sim
ciqkit sim set battery=15 charging=on dnd=on notify=3   # batch state (one relaunch)
ciqkit sim battery 8 off | dnd on | notify 5 | time 24 | units statute | colorshift red
ciqkit sim display aod       # [UI] high|aod|off
ciqkit sim weather --avail on --cond Rain --temp 9      # [UI] restarts the app; run before `display`
ciqkit sim shot [path]       # face-only PNG; then READ it
ciqkit sim scenario <name> | list | gallery all         # reusable configs + matrix
ciqkit test [device]         # unit tests
```

`set` keys: `battery charging days dnd notify alarms sleep time units colorshift training wifi ble fontscale`.
Run `ciqkit sim help` for the full list; **batch related keys into one `set`** (each `set`
relaunches once, ~8–10 s).

Pictures go to `CIQKIT_SHOT_DIR`, else `CIQKIT_TEST_DIR/pictures`, else `bin/screenshots`. `shot`
prints the path it wrote.

## Configs & verifying

- Named configs live in the toolkit's `scenarios/default.scenarios` (`name: battery=25 charging=on` or
  `name: ui:weather --avail on --cond Snow --temp -4`). This project's own are in
  `tests/tests.yaml`; every `runtests integration` copies them to `test-output/ciqkit-states.txt` for ciqkit.
- Verify a change: `ciqkit sim reload` → set the state → `shot` and READ the PNG. Prefer a
  unit test (`ciqkit test`) for logic; use screenshots to confirm the visual.

## Depth on demand (in the toolkit repo / on GitHub)

- Why file-first, full key table, evidence: [SIMULATOR_CONTROL.md](https://github.com/Marshall-Belk/garmin-connectiq-devkit/blob/windows-update/docs/SIMULATOR_CONTROL.md)
- Test strategy / coverage mapping: [TESTING.md](https://github.com/Marshall-Belk/garmin-connectiq-devkit/blob/windows-update/docs/TESTING.md)
- Screenshots / store frames: [SCREENSHOTS.md](https://github.com/Marshall-Belk/garmin-connectiq-devkit/blob/windows-update/docs/SCREENSHOTS.md)

## Rules

- Changing `ciqkit sim` behavior REQUIRES updating this skill + docs in the same change and
  re-verifying on a real simulator ([CONTRIBUTING.md](https://github.com/Marshall-Belk/garmin-connectiq-devkit/blob/windows-update/CONTRIBUTING.md)).
- Errors: "not running" → `ciqkit sim launch`; `[UI]`/`shot` fails → close any open
  simulator dialog; file-based change not showing → it needs the relaunch that
  `set`/`scenario` already do.
