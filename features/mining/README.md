# Mining feature (excavation and pickaxe durability)

Assignment 001 sections 8 and 9. Loaded automatically as `features/mining/feature.tscn` in every
map kind except `hub`.

| File | Role |
|---|---|
| `excavation.gd` (`Excavation`) | Rules only: target checks, reach and line of reach, strike, damage stages, durability, drops, work-cost hook, Events |
| `mining_feature.gd` (`MiningFeature`) | Hold-to-swing cadence, directional target and outline, F8 repair, wires the views below |
| `crack_overlay.gd` | Light / heavy / nearly-destroyed crack overlays drawn on damaged tiles (child of TerrainView) |
| `impact_effects.gd` | Chips, hit flash, camera nudge, break debris and dust, ore glints, "+1 Copper ore" popups |
| `pickaxe_visual.gd` | Placeholder pickaxe held by Rascal and its swing arc (child of Rascal) |
| `mining_panel.gd` | HUD: pickaxe durability bar, XP counter, short hints |
| `ground_items.gd` | Ore dropped on the floor when the inventory is full; picked up by walking over it |
| `mining_config.gd/.tres` | Tunables that are not tool or terrain stats |

## Contracts

- **Directional digging:** Rascal digs toward the mouse. `Excavation.find_target()` walks a ray
  from his centre in the mouse direction and takes the first solid cell whose edge is within
  `reach_tiles` (basic pickaxe 1.0, so the adjacent tile). The cursor need not be over the tile.
  The mouse-cell outline is hidden while the pickaxe is selected; the target cell is outlined
  instead (gold, or red when refused).
- **Strike pipeline:** tool usable, then target valid (solid, excavatable, nearest edge within `reach_tiles` of
  Rascal's centre, some part of the cell visible in a straight line without crossing another
  solid cell), then work energy, then damage, wear, break and drop. A refused strike changes
  nothing and costs nothing.
- **Strikes:** each landed strike adds `ToolDef.mining_power` to the cell's damage in TerrainMap;
  the cell breaks at `TerrainDef.hardness` (same rounding as `TerrainDef.strikes_needed`).
  Damage persists in TerrainMap for the whole expedition.
- **Stages:** 0 undamaged, 1 lightly cracked, 2 heavily cracked, 3 nearly destroyed, 4 broken.
  Any damage shows at least stage 1; then thirds of the hardness.
- **Work cost:** `Excavation._try_spend_work()` calls `try_spend_work(MiningConfig.work_per_strike)`
  on the first node in group `&"player_stats"` (the survival feature). No such node means work is
  always available. `can_work()` is used read-only for the aim colour.
- **Events emitted:** `tool_swung` (each landed swing), `tile_struck(cell, impact_category, stage)`
  for every landed strike including the breaking one (stage 4), `tile_broken` after the cell has
  opened, `item_collected` for drops that fit and for floor pickups, `tool_exhausted` once when durability hits zero,
  `tool_repaired` on repair.
- **Repair:** F8 (`debug_repair_tool`) repairs every carried tool. `Excavation.repair(tool)` is the
  call a future smithing interaction should use.
- **Full inventory:** ore that doesn't fit drops on the floor where the tile was
  (`ground_items.gd`) and is picked up automatically when Rascal walks over it with room.
- **Test hooks:** `MiningFeature.hold_override` (bool), `direction_override` (Vector2) and
  `target_override` (Vector2i), like
  Rascal's movement overrides. `Excavation.work_provider` replaces the group lookup.
