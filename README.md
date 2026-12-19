# Mystaria — game repository

Design documents (`CREATIVE_STUDIO_GUIDE.md`, `GAME_VISION.md`, `MINING_DESIGN.md`, and the proposed
`BLACKSMITHING_DESIGN.md`) live at the repository root. The Godot project for **Assignment 001: Playable Mining Prototype** lives here too.

Building a level or a generator? Read the **[world generation rules](docs/WORLDGEN_RULES.md)** first.

## Playing the prototype on Windows

### The quick way: the ready-made game

1. Download `Mystaria-Windows.zip` (linked from the pull request and the project thread).
2. Right-click it, choose **Extract All...**, and open the extracted folder.
3. Double-click **Mystaria.exe**. Nothing needs installing.

Windows may show "Windows protected your PC" because the file isn't signed. Click **More info**,
then **Run anyway**. The game is one file with everything inside it; you can move it anywhere.
If it ever closes unexpectedly, its log is in
`%APPDATA%\Godot\app_userdata\Mystaria Mining Prototype\logs\godot.log`.

### From the source, in Godot

1. Install **Godot 4.7.2-stable** (standard build, not .NET). The project uses GDScript only.
2. Start Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** (or the ▶ Play button, top right) to run.

The first import takes a few seconds while Godot builds its cache in `.godot/` (ignored by git).
To build `Mystaria.exe` yourself: **Project > Export > Windows Desktop > Export Project** (Godot
offers to download the export templates the first time).

### Where you start: the test hub

The game opens in a lit test room. Walk up to a station and press **E**:

| Station | What it does |
|---|---|
| Cave entrance (right) | Start a new underground expedition: a brand-new cave every time |
| Trail to the surface (left) | Go to a new surface mining area |
| Pantry and well | Refill health, mana, food, water and the sprint reserve, and top up the placeholder trail bread (3) and healing draughts (2) for trying item buttons |
| Anvil | Repair your tools |
| Timber pile | Take 5 more wooden supports |
| Test board | Open the test and debug settings (same as F10) |
| Ore bin | Empty the ore you carry into the bin (it keeps a running total) |
| Practice room | The hand-made room with every rock type, for quick tests |
| Bed | Sleep: mana full, health back to at least half |

In a cave, a **ladder** at the entrance and the **exit door** at the far end of the main path lead
back to the hub. On the surface, the **signpost** leads home. **F12** returns to the hub from
anywhere.

### Controls

| Input | Action |
|---|---|
| W A S D | Move (smooth, any direction) |
| Shift | Sprint (uses the sprint reserve, the pale strip along the bottom of the mana bar) |
| 1 – 9, 0 | Press that hotbar slot (top row). Out of combat the Tools tab holds every carried tool: pressing one takes it in hand. In combat the Combat tab holds every action |
| Click a hotbar slot | Same as its key |
| Drag a hotbar slot | Rearrange: drop it on another slot (they swap). Item buttons dragged off the bar are removed |
| Drag a potion, food, rope or support from the pack onto the hotbar | Make an item button (it uses the item's own art). In combat, using an item that isn't in the Shimmer costs +1 action |
| Keys (on the hotbar) | Hotbar menu: **Rebind keys**, Reset keys, Reset layout |
| Rebind mode | Point at any hotbar button (or End Turn) and press a key to add it; a button can have several keys. Esc clears the pointed-at button's keys; Esc with nothing pointed at, or Done, finishes. A key on two buttons is allowed but warned about (orange key plate) |
| Space (combat) | End Turn (rebindable) |
| Hold left mouse (pickaxe) | Dig toward the mouse: the first rock that way within reach (gold outline) |
| Left click (prospector) | Scan. In a cave it scans where the mouse points; on the surface it points to the nearest deposit |
| Hold right mouse (in a cave) | Put a wooden support up on an open tile, or take one down |
| E | Use what you're standing at (stations, bed, door, ladder, signpost) |
| Tab or I | Open or close the pack (Pack and Character pages) |
| Drag an item (pack open) | Move it to any slot: empty slots, the same item (tops up) or another item (swaps) |
| Click an item (pack open) | Send it to the Shimmer and back. On the tool belt: take that tool in hand |
| Right-click an item (pack open) | Take a tool in hand, or stow a carried tool in the pack |
| Mouse wheel, `+` / `-` | Zoom |
| Esc | Pause menu: freezes the whole game (minigames and combat too), sound sliders, Quit game. Esc closes an open window first (pack, tutorial, shop, Keys menu, debug panel) and, in rebind mode, belongs to the hotbar |
| F10 | Test and debug settings: travel, refills, repairs, every overlay, balance values. Actions > Interface opens the **UI pilot preview** (every new UI component and state) |
| E (at the workshop station in the hub) | Open the workshop: craft, repeat records, test switches. Esc or the button closes it |
| E (beside an incapacitated enemy, out of combat) | Capture her with a rope (she then follows Rascal) |
| E (at Dame Vespera's post in the hub) | Deliver captives, complete the bounty contract, take the next one |

To try crafting without the world, run `res://features/crafting/workshop/test_workshop.tscn` (open
it in the editor and press F6). To play one crafting minigame on its own, run
`res://features/crafting/bench/minigame_bench.tscn` (add `-- --operation=smelt --kit=c --tier=low`
from the command line).

Debug keys (all overlays start switched off; F10 has a switch for each):

| Key | Action |
|---|---|
| F1 | Info text (position, speed, tile under the mouse, seed) |
| F2 | Tile grid |
| F3 | Line-of-sight view |
| F4 | Structural stability |
| F5 | Hidden ore |
| F6 | Buttons under the bars to fill or empty each stat |
| F7 | Refill health, mana, food, water and sprint reserve |
| F8 | Repair tools |
| F9 | New underground expedition from anywhere |
| F11 | New surface mining area from anywhere |
| F12 | Back to the hub |
| Shift+F12 | Spawn a test runt at the mouse (caves, out of combat) |

### The screen

- **Bottom left:** health, mana (with the sprint reserve as a pale strip along its bottom), food
  and water, with the numbers in bold on each bar. When combat starts, food and water fade away
  over about a second and a half while health and mana slide down into their place; they come back
  the same way afterwards.
- **Top centre:** structural warnings: amber "Unstable roof" when you're near unsafe ground, a red
  pulsing "CAVE-IN!" countdown when the roof above you is coming down, orange "Cave-in nearby"
  when it's elsewhere.
- **Top right:** the round minimap of what Rascal has seen (caves only) and, under it, the active
  bounty with its progress and your ropes, captives, silver and XP.
- **Bottom centre:** the hotbar: what Rascal holds (main and off hand) on the left, the tabs
  (Tools out of combat, Combat in a fight, Wakecraft in both) and two rows of twelve slots with
  their keys in the corner. Tools show durability and the one in hand is outlined in gold. In
  combat the action pips, Cancel and End Turn join it. Above it: the latest prospector reading,
  prompts like "E: Repair tools", and one line of controls for what's selected. Hover anything for
  a full tooltip.
- **Tutorials** open in their own window at the top centre; **Got it** or Esc closes them.
- What you carry, the Shimmer slots, load and XP are in the pack (Tab or I).

### Starting at a particular place

Add these after `--` when launching (from a shortcut's Target box, or in Godot under
**Project Settings > Editor > Run > Main Run Args**):

- `--seed=12345` opens that exact cave (the seed is shown in F1, in F10, and printed in the log).
- `--surface` opens the surface mining area (add `--seed=N` for a particular one).
- `--practice` opens the practice room.
- `--combat-test` opens cave 12345 with the Milestone 1 test runt.
- `--bounty-test` opens cave 12345 with Milestone 2's two runts, a miner and a hunter (see
  `docs/COMBAT_M2_PLAN.md`). In combat the action bar has Capture (2 actions, needs a rope).
- `--environment-test` opens cave 12345 with Milestone 3's river, pool, puddles, ice, steam and
  smoke, and a runt behind the steam.

## Running the automated tests

```
godot --headless --path . res://tests/test_runner.tscn
```

Add `-- --filter=movement` to run only the test files whose name contains "movement", and
`--test=name` to run only matching tests inside them. Exit code 0 means everything passed. The
whole suite takes about four minutes; `test_acceptance.gd` plays every acceptance criterion of
the assignment through the real game.

Checks that need real drawing (colour, monochrome memory, black unexplored ground, crack
pictures) run with a display:

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . res://tests/acceptance_visual.tscn
```

`tests/capture_hud.tscn` saves screenshots of the hub, the HUD, the pack window and the debug panel.

## Documentation

- `docs/ARCHITECTURE.md` — code layout, extension points and who owns which files.
- `docs/TUNING.md` — where every balance value lives, plus the pack, Shimmer, hub and debug panel
  settings, in plain words.
- `docs/CAVE_TUNING.md`, `docs/STRUCTURE_TUNING.md`, `docs/SURFACE_TUNING.md` — caves, supports and
  cave-ins, and the surface area, in plain words.
- `docs/CRAFTING_TUNING.md` — every crafting setting, in plain words.
- `features/crafting/MINIGAME_INTERFACE.md` — how a crafting minigame plugs in.
- `docs/DEVLOG.md` — development log: what is implemented, tested, configurable and open.
