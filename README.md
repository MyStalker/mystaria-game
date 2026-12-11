# Mystaria — game repository

Design documents (`CREATIVE_STUDIO_GUIDE.md`, `GAME_VISION.md`, `MINING_DESIGN.md`, and the proposed
`BLACKSMITHING_DESIGN.md`) live at the repository root. The Godot project for **Assignment 001: Playable Mining Prototype** lives here too.

## Running the prototype on Windows

1. Install **Godot 4.7.2-stable** (standard build, not .NET). The project uses GDScript only.
2. Start Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** (or the ▶ Play button, top right) to run.

The first import takes a few seconds while Godot builds its cache in `.godot/` (ignored by git).

### Controls (current milestone)

| Input | Action |
|---|---|
| W A S D | Move (continuous, diagonals normalized) |
| Shift | Sprint |
| Mouse | Aim / tile targeting (white outline) |
| Mouse wheel, `+` / `-` | Zoom |
| 1 / 2 / 3 | Select tool (pickaxe, prospector) |
| Hold left click (pickaxe selected) | Dig toward the mouse (first solid tile within reach, outlined) |
| Left click (prospector selected) | Prospector scan: aim the cone with the mouse underground |
| E | Sleep, when beside the home bedroll |
| E (beside an incapacitated enemy, out of combat) | Capture her with a rope (she then follows Rascal) |
| E (at Dame Vespera's post in the start area) | Deliver captives, complete the bounty contract, take the next one |
| E (at the exit door) | Leave the cave at the end of its main path and return to the start area |
| F1 | Debug info panel |
| F2 | Tile grid overlay |
| F3 | Line-of-sight debug view |
| F5 | Hidden ore overlay (debug) |
| F6 | Survival debug: buttons to refill or empty each stat |
| F7 | Refill health, mana, food, water and sprint reserve |
| F8 | Repair carried tools (debug) |
| F9 | Leave and start a new underground expedition (random seed) |
| E (at the signpost beside the start) | Walk to the surface mining area (a new one each visit) |
| E (at the signpost on the surface) | Walk back home to the start area |
| F11 | Go to a new surface mining area from anywhere (debug) |

Tactical combat test scenarios: `-- --combat-test` (Milestone 1, one test runt) and
`-- --bounty-test` (Milestone 2: two runts, a miner and a hunter; see `docs/COMBAT_M2_PLAN.md`).
In combat the action bar has Capture (2 actions with a rope from the pack) for incapacitated enemies.

To reopen a specific cave, run with `-- --seed=12345` (the seed is printed and shown in the F1
panel). To open the surface mining area directly, run with `-- --surface` (add `--seed=12345` for
a specific one). F4 and F10 are reserved for later debug overlays and controls (see `docs/ARCHITECTURE.md`).

## Running the automated tests

```
godot --headless --path . res://tests/test_runner.tscn
```

Add `-- --filter=movement` to run a single test file. Exit code 0 means everything passed.

## Documentation

- `docs/ARCHITECTURE.md` — code layout, extension points and who owns which files.
- `docs/SURFACE_TUNING.md` — every surface mining setting, in plain words.
- `docs/DEVLOG.md` — development log: what is implemented, tested, configurable and open.
