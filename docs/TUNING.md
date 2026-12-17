# Tuning guide: where every number lives

Every balance value in the prototype is a plain number in a file under `data/` (or, for mining
feel, `features/mining/mining_config.tres`). Open the file in Godot (double-click it in the
FileSystem dock; every value has a tooltip) or in any text editor. No code changes are needed.
These are prototype values for testing, not final balance.

**Trying a value without editing files:** press **F10** in the game (or use the test board in the
hub) and open the **Balance** tab. Changes apply at once and last until the game is closed;
"Reset every value" puts them back. When a value feels right, copy it into the file named below.

## Which file holds what

| You want to change... | File | Guide |
|---|---|---|
| Walking and sprinting speed, how quickly Rascal starts and stops | `data/config/rascal_movement.tres` | below |
| Health, mana, food and water maximums, work costs, sprint reserve, sleeping | `data/config/survival.tres` | below |
| Durability and work per strike, crack look, particles, screen shake | `features/mining/mining_config.tres` | below |
| How much work each rock takes, its XP and what it drops | `data/terrain/<rock>.tres` | below |
| Pickaxe power, swing speed, durability, reach; prospector range and width | `data/items/<tool>.tres` | below |
| Pack size and Shimmer slots | `data/config/inventory.tres` | below |
| The test hub | `data/config/hub.tres` | below |
| Sight distance, memory tint, minimap | `data/config/visibility.tres` | below |
| Cave size, paths, rooms, rock mix, ore veins | `data/config/cave_generation.tres` | `docs/CAVE_TUNING.md` |
| Stability distances, supports, cave-in warning and damage | `data/config/structure.tres` | `docs/STRUCTURE_TUNING.md` |
| Surface area size and mineral nodes | `data/config/surface_mining.tres` | `docs/SURFACE_TUNING.md` |
| Sound volumes and pitch variation | `audio/cues/<sound>.tres` | `audio/README.md` |

## Movement (`data/config/rascal_movement.tres`)

| Setting | Now | What it does |
|---|---|---|
| `walk_speed_tiles` | 4.0 | Walking speed in tiles per second. |
| `sprint_multiplier` | 2.0 | Sprinting speed as a multiple of walking (2.0 = twice as fast). |
| `acceleration_tiles` | 60 | How quickly he reaches full speed. Lower feels heavier and slidier. |
| `deceleration_tiles` | 80 | How quickly he stops when you let go. |
| `stride_tiles` | 0.55 | Distance between footstep sounds. |

## Health, mana, food, water and sprint (`data/config/survival.tres`)

| Setting | Now | What it does |
|---|---|---|
| `max_health`, `max_mana`, `max_food`, `max_water` | 100 each | Size of each bar. |
| `food_per_work_unit` | 0.25 | Food used per pickaxe strike. |
| `water_per_work_unit` | 0.5 | Water used per strike (twice the food: the approved 1 to 2 ratio). |
| `mana_per_missing_food`, `mana_per_missing_water` | 2.0 each | When food or water runs out, mana pays this much for each missing point. With both empty a strike costs 1.5 mana. |
| `sprint_reserve_fraction` | 0.4 | Size of the sprint reserve (free sprint before mana) as a share of maximum mana (40 with 100 mana). Doubled from 0.2 on Dec 17 (Stalker: twice as much free sprint). |
| `sprint_cost_per_tile` | 0.5 | Reserve used per tile sprinted, so a full reserve lasts 80 tiles at 100 mana. Sprinting always uses it (Stalker's change). |
| `sprint_regen_per_second` | 4.0 | Reserve regained per second while not sprinting (empty to full in 10 seconds at 100 mana). |
| `sprint_uses_mana_when_reserve_empty` | on | With the reserve empty, sprinting draws ordinary mana. Off: he can't sprint until it refills. |
| `home_min_health_fraction` | 0.5 | Sleeping restores health to at least this share. Mana always refills fully. |

Health reaching 0 does nothing yet (Stalker's choice for the prototype).

## Mining (`features/mining/mining_config.tres`)

| Setting | Now | What it does |
|---|---|---|
| `durability_per_strike` | 1 | Pickaxe durability lost per strike that lands. |
| `work_per_strike` | 1.0 | Work units each strike costs (multiplies the food, water and mana costs above). |
| `stage_darkening` | 0.07 | How much darker a tile gets at each crack stage. |
| `chip_particles`, `break_particles`, `dust_particles` | 9, 26, 10 | Stone chips per strike, per break, and dust. |
| `strike_shake_pixels`, `break_shake_pixels` | 1.2, 3.0 | Camera nudge on a strike and on a break. 0 turns it off. |

## Rock (`data/terrain/<rock>.tres`)

| Setting | What it does |
|---|---|
| `hardness` | Work needed to break the tile. A basic pickaxe does 1 per strike, so hardness 4 = 4 strikes. Now: soft earth 2, stone 4, hard rock 8, rubble 2, ore-bearing rock 5 to 8 depending on the ore. |
| `mining_xp` | Mining XP for breaking it (shown bottom right). Rubble gives 0. |
| `drop_item`, `drop_quantity` | What breaking it puts in the pack. Rubble has none, so cave-ins can never make ore. |

## Tools (`data/items/<tool>.tres`)

| Setting | Basic pickaxe | What it does |
|---|---|---|
| `mining_power` | 1.0 | Work done per strike. 2.0 halves the strikes for every rock. |
| `swing_interval` | 0.35 | Seconds between swings while the button is held. |
| `max_durability` | 200 | Strikes before it wears out (then it's kept but can't dig until repaired). |
| `reach_tiles` | 1.0 | How far it reaches toward the mouse. |

| Setting | Prospector | What it does |
|---|---|---|
| `scan_range_tiles` | 12 | How far a cave scan reaches through rock. |
| `scan_cone_degrees` | 30 | How wide the cave scan is. |
| `surface_scan_radius_tiles` | 40 | How far the surface scan looks for the nearest deposit. |
| `swing_interval` | 0.8 | Seconds between scans. |

A new tool is a new file in `data/items/` with its own numbers; nothing else changes.

## Pack and Shimmer (`data/config/inventory.tres`)

| Setting | Now | What it does |
|---|---|---|
| `pack_slots` | 12 | Slots in Rascal's pack. Each holds one kind of item up to that item's `max_stack` (set in its `data/items/` file; ore 20 to 50, supports 20). When the pack is full, new ore drops on the floor and is picked up by walking over it once there's room. |
| `shimmer_slots` | 3 | Weightless Shimmer slots (the approved starting number). |
| `shimmer_material_stack` | 20 | Ore and other raw materials per Shimmer slot. |
| `shimmer_consumable_stack` | 10 | Food, water and medicine per Shimmer slot (none in the prototype yet). |
| `shimmer_large_item_stack` | 1 | Tools, equipment and large items (wooden supports count as large) per Shimmer slot. |

The Shimmer limits come from `INVENTORY_DESIGN.md`. Open the pack with **Tab** or **I**: drag a
stack onto any slot, click it to send it to the Shimmer or back, right-click a tool to take it in
hand or stow it. Things in the Shimmer still count as carried: supports there can still be placed.
Nothing goes into the Shimmer by itself.

### Carrying weight (same file)

Rascal hauls the pack plus every carried tool; the Shimmer weighs nothing. Capacity comes from his
attributes (now 20 x (13 + 9) + 10 x (5 + 5) = 540 lb). Unit weights are each item's `weight` in
`data/items/` (iron ore 1, coal 0.4, Trufula root 0.5, Adamantite ore 2.5, support 1, pickaxe 3,
prospector 1, per `INVENTORY_DESIGN.md`).

| Setting | Now | What it does |
|---|---|---|
| `str_end_lb` | 20 | Pounds of capacity per point of STR and of END. |
| `dex_int_lb` | 10 | Pounds per point of DEX and of INT. |
| `bonus_lb` | 0 | Flat extra pounds (a future bag). |
| `comfortable_share` | 0.75 | Up to 75% of capacity: no penalty. |
| `burdened_share` | 1.0 | Up to 100%: sprinting costs more. |
| `overloaded_share` | 1.25 | Up to 125%: slower, no sprint. |
| `straining_share` | 1.5 | Up to 150%: very slow. Above it nothing more can be picked up (mined ore drops on the floor). |
| `burdened_sprint_cost` | 1.5 | Sprint reserve cost multiplier while burdened. |
| `overloaded_speed` | 0.8 | Walking speed while overloaded. |
| `straining_speed` | 0.55 | Walking speed while straining or too heavy. |

These are the design's prototype thresholds; the exact penalties are still open there.

### Mining level (`features/mining/mining_config.tres`)

| Setting | Now | What it does |
|---|---|---|
| `xp_first_level` | 100 | Mining XP from level 1 to 2 (provisional: no mining curve is designed yet). |
| `xp_growth` | 1.5 | Each later level needs this many times the one before. |

## Test hub (`data/config/hub.tres`)

| Setting | Now | What it does |
|---|---|---|
| `use_range_tiles` | 1.4 | How close Rascal must stand to use a station. |
| `supports_per_visit` | 5 | Wooden supports the timber pile hands out each time. |
| `zoom_steps_on_arrival` | -1 | Zooms out one step in the hub so the whole room fits. 0 keeps the cave zoom. |
| `ladder_at_cave_entrance` | on | A ladder back to the hub at every cave's entrance. Off: leave by the exit door at the far end (or F12). |

The room itself is drawn as letters in `features/hub/hub_map.gd` (`ROWS`); move a letter to move a
station.

## Sight and minimap (`data/config/visibility.tres`)

| Setting | Now | What it does |
|---|---|---|
| `max_sight_tiles` | 32 | Furthest Rascal can see down a straight tunnel. |
| `remembered_brightness` | 0.75 | How bright remembered (monochrome) areas are. |
| `remembered_tint` | pale blue-grey | Colour of remembered areas. |
| `minimap_enabled` | on | The minimap in the top-right corner. |
| `minimap_window_cells` | 40 | How many tiles across the minimap shows. |
