# Mystaria Worldgen Sandbox

A standalone Godot 4.7 project for trying out level-aware world generation. It shares no files with
the range playtests and uses flat debug colours only (no art). Open `project.godot` and press Play.

## Using it

Type a seed (a number or any word) and press Enter or **Regenerate**. The drop-down also holds the two
elevation proofs. **Level shown** cuts away everything above a level so you can see under bridges.
**Check seeds from here** tests a run of seeds; click a flagged one to open it.
Controls are listed in the window.

All checks from a terminal (tests, then seeds, in parallel). Reports go to `out/`:

    powershell -ExecutionPolicy Bypass -File tools\run_checks.ps1 -Seeds 400

## How it fits together

| Folder | What is in it |
|---|---|
| `sim/` | Blocks by (x, y, level), movement, shots, mining, cave-ins, water. No drawing. |
| `gen/` | `room_templates.gd` (hand-drawn rooms: edit the text pictures), the two proofs, the generator. |
| `check/` | The map checker and its list of problem codes. |
| `view/` | The window. `wall_visuals.gd` is the only place that says how tall walls are drawn. |

**Height.** One level is one block, about as tall as Rascal. Terrain height is the level; drawn wall
height is a separate table that `sim/`, `gen/` and `check/` may not load (a test enforces this).

**Same tile, different level.** Everything is addressed by (x, y, level). Walking changes level only by
stairs, drops or jumps. Level shots stay on the shooter's level. Mining takes the block on the miner's
level unless you ask for the ceiling or floor. Decks are solid to shots and water.

**Route.** 8 to 12 rooms in one chain from the top row to the bottom, always including the flooded basin,
broken gallery and overlook. Then 2 to 5 optional rooms and 1 to 3 loops. All loops together can skip at
most 2 main rooms.

## Cave-ins

- **Floating** blocks (no face-to-face chain of blocks back to bedrock) fall in the same strike that cut
  them loose. They become rubble, so any ore in them is lost, as in V11.
- **Unsafe roof** (the smaller collapse): a dug tile 5 or more steps from support. V11's 3-second warning
  runs and a support cancels it. Then the tunnel closes and the ground above sinks by the tunnel's height,
  with any stairs, water or bodies on it. Under solid rock there is nothing to sink, so rubble fills the hole.

## Choices to confirm

- V11 has no jump. `sim/move_rules.gd` assumes: clear 1 tile, climb 0 levels, drop 1 level.
- Roof collapses keep V11's warning; only floating blocks are instant.
- A block touching only by an edge or corner counts as floating.
- Bridges, brick and stairs can't be mined, but they do fall when cut loose.
