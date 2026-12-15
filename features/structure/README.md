# Structure feature (supports and cave-ins)

Assignment 001 section 11. Loaded automatically as `features/structure/feature.tscn`; removes
itself outside `StructureConfig.enabled_kinds` (underground only). Tunables:
`data/config/structure.tres`, explained in plain words in `docs/STRUCTURE_TUNING.md`.

| File | Role |
|---|---|
| `stability_map.gd` (`StabilityMap`) | Simulation: steps from each dug tile to the nearest anchor (natural passage, support, rubble); STABLE / UNSTABLE / CRITICAL |
| `cave_in_system.gd` (`CaveInSystem`) | Simulation: supports, pending cave-in zones and their timers, reinforcement, collapse to rubble, safe-tile search. Emits the structure `Events` |
| `structure_feature.gd` (`StructureFeature`) | Advances the simulation, right-mouse hold to place / take down, inventory, moves and hurts Rascal, wires the views |
| `structure_view.gd` | Supports, unstable outlines, pulsing red falling area with a timer bar, pebbles, dust, camera shake, hold ring. Below the fog; warnings only on tiles Rascal sees now |
| `stability_debug_overlay.gd` | F4 overlay (above the fog, debug only) |
| `structure_panel.gd` | HUD warning at the top centre: "Unstable roof", "CAVE-IN!" countdown when Rascal is under it, "Cave-in nearby" otherwise. Supports carried show in the HUD pack panel |
| `structure_config.gd` | `StructureConfig` resource class |

## Contracts

- **Anchors:** map metadata `natural_open_cells` (from the cave generator) are natural and always
  stable. Without that key, every open cell at setup counts as natural (hand-made maps).
- **Stability is recomputed** after any `TerrainMap.cell_changed` (next `advance()`), and at once on
  support placement or removal. Only dug cells are searched, so it is cheap.
- **Zones:** every critical tile not already falling starts a zone (it plus the joined unsafe
  tiles). A tile is in at most one zone; new zones always get the full `warning_seconds`. On each
  recompute a zone drops tiles that became stable; it is cancelled when no critical tile remains,
  otherwise re-announced with its remaining time.
- **Events:** `support_placed`, `support_removed`, `collapse_warning(cells, seconds)`,
  `collapse_cancelled(cells)` (with the exact list last announced, which Audio keys on),
  `collapse_happened(cells)`. Damage goes through survival's `apply_damage(amount, &"cave_in")`
  (which emits `player_damaged`). Audio already maps all of these to sounds.
- **Rascal:** `CaveInSystem.before_collapse` runs before tiles change. If Rascal's cell is in the
  zone he is hurt and moved to `find_safe_cell()` (open ground only, explored only via the
  visibility node's `is_cell_explored`, not in any pending zone); if none, his tile is spared.
  If he only overlaps the edge he is nudged back onto his own tile, unhurt.
- **Visibility:** collapses change only `TerrainMap`; the visibility memory keeps its snapshot
  until Rascal sees the tiles again. Warnings and pebbles are drawn only on currently visible tiles.
- **Supports don't block movement** (roof timbers Rascal walks under), so they never trap him in a
  one-tile tunnel.
- **Load-bearing supports** (`CaveInSystem.removal_is_unsafe`): the first click is refused
  (`Action.UNSAFE`) and a danger symbol shows over Rascal. For `unsafe_removal_window_seconds` the
  next click breaks it with `remove_support(cell, true)`: the zones it creates collapse at once,
  with no `collapse_warning` (only `collapse_happened`). Approved exception to "always telegraphed".
- **Rumble:** Audio swells `structure_rumble` from `RUMBLE_QUIET_DB` to the cue volume as the
  nearest pending collapse comes due; the view's shake builds from `warning_shake_pixels` to
  `warning_shake_end_pixels` over the same time.
- **Test hooks:** `StructureFeature.hold_override` (bool) and `target_override` (Vector2i);
  `act_on(cell)` skips the hold time; `CaveInSystem.advance(seconds)` fast-forwards.
- **Screenshots:** `xvfb-run godot --path . res://tests/capture_structure.tscn -- --out=/tmp/s.png [--debug]`.
