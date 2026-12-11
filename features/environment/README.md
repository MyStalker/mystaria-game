# Environment feature (liquids, ice, steam, smoke, hazards, reservoir)

Assignment 002 Milestone 3, the part that does not need spells. Loaded automatically as
`features/environment/feature.tscn` on every map. Tunables: `data/config/environment.tres`, in plain
words in `docs/ENVIRONMENT_TUNING.md`.

| File | Role |
|---|---|
| `core/environment/tactical_environment.gd` (`TacticalEnvironment`) | Simulation: the layers, spreading, conservation, concealment, time |
| `core/environment/water_reservoir.gd` (`WaterReservoir`) | The implement's potable reservoir: refill, pour, transfer, drink, weight |
| `core/environment/environment_config.gd` (`EnvironmentConfig`) | Resource class for the tunables |
| `environment_feature.gd` (`EnvironmentFeature`) | Owns the map's environment and Rascal's reservoir, real-time clock, overworld refill, hazard mirroring, test scenario |
| `environment_view.gd` | Placeholder drawing of every layer (only on tiles Rascal sees now) |
| `environment_panel.gd` | HUD line: reservoir water and short hints |

## Contracts

- **Units:** every water quantity is in puddle units (Codex Nov 18: one full tile = 3 puddles).
- **Conservation:** water only moves between tiles, ice, the reservoir and steam. Rivers absorb water
  that reaches them (`river_absorbed`); a deposit with nowhere to spread pools as deep water.
- **Time:** in the overworld `advance_seconds(delta)` every physics frame; in combat
  `EnvironmentFeature.turn_based` is on and `Encounter` calls `advance_round()` at the start of every
  round after the first (6 s each).
- **Structure:** a tile turning solid (cave-in rubble) clears its steam, smoke, surface and hazards and
  displaces its water and ice to the nearest open tile as water. Pending cave-ins appear on the
  HAZARD layer as `&"collapse"`.
- **Visibility:** the view only draws on tiles in Rascal's sight right now. Remembered tiles show the
  map without water (provisional; no remembered-water snapshot yet).
- **Test hooks:** `build_test_scenario()`, `EnvironmentFeature.reset_persistent()`, direct layer
  painting (`set_river`, `set_deep_water`, `deposit_water`, `add_ice`, `make_steam`, `add_smoke`).
- **Screenshots:** `xvfb-run godot --path . res://tests/capture_environment.tscn -- --out=/tmp/e.png`.
