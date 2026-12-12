# Surface feature (surface mining area)

Assignment 001 section 12. Loaded automatically as `features/surface/feature.tscn`. Tuning:
`data/config/surface_mining.tres`, explained in plain words in `docs/SURFACE_TUNING.md`.

| File | Role |
|---|---|
| `surface_generator.gd` (`SurfaceGenerator`) | Builds the meadow `TerrainMap` from a seed: nodes, outcrops, trees; checks every node is reachable |
| `surface_config.gd` (`SurfaceConfig`), `surface_node_rule.gd` (`SurfaceNodeRule`) | The tunables (one rule per ore) |
| `surface_feature.gd` (`SurfaceFeature`) | On the surface: trees, signpost home, arrival hint. In the start area (the test hub): signpost to the surface |
| `surface_tree.gd`, `trail_sign.gd` | Placeholder tree obstacle and signpost |
| `art/*.png`, `tools/make_placeholder_art.py` | Placeholder node tiles (ore boulders and the Trufula root knot) and the script that draws them |

## Contracts

- **Nodes are terrain.** `coal_node`, `trufula_root_node`, `iron_node` and `adamantite_node` in
  `data/terrain/` are solid, excavatable, `mineral = true`, `broken_into = &"grass"`. Because of
  that, the shared mining feature (directional strikes, cracks, particles, sounds, durability,
  work costs, inventory, ground drops) and the prospector's surface mode (arrow to the nearest
  node, no distance, ore symbol) work on them with no surface-specific code. Nothing in `features/mining/` or
  `features/prospector/` was changed.
- **No tunnels.** Everything else solid on the surface (`rock_outcrop`, also the area's edge) is
  not excavatable. No structure / cave-in code should run on `kind == &"surface"`.
- **Getting there.** `Events.surface_area_requested` (signpost in the start area) and F11
  (`debug_surface_area`) make `scenes/main.gd` call `start_surface(seed)`; the signpost home
  emits the existing `Events.expedition_exit_requested`. `-- --surface [--seed=N]` launches
  straight in. `expedition_started(&"surface", seed)` / `expedition_ended(&"surface")` fire as
  for caves.
- **Map metadata** (from the generator): `spawn_cell`, `seed`, `trailhead_cell`, `trees`,
  `nodes` (cells per node), `node_terrain`, `area = &"surface"`. A start-area map may set
  `surface_trail_cell` to place its signpost; otherwise one is found about three tiles from the
  spawn, clear of the home bed.

Tests: `tests/unit/test_surface_mining.gd`. Screenshots: `xvfb-run godot --path .
res://tests/capture_surface.tscn -- --out=/tmp/surface`.
