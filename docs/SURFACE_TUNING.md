# Surface mining tuning guide

Every setting for the surface mining area lives in one file:
`data/config/surface_mining.tres`. Open it in Godot (double-click it in the FileSystem dock to
see every value in the Inspector, each with a tooltip) or as text. You don't need to touch any
code. Ask in plain words ("more iron on the surface", "adamantite a bit closer", "fewer trees") and
the change is usually one or two numbers here.

The surface area is an open meadow with trees, rock outcrops and small **mineral nodes**: rocks
with ore in them (and small Trufula sprigs), standing in the open where you can see them. There are no tunnels, no supports
and no cave-ins. A node tile gives one ore when it breaks, exactly like an ore tile underground.

## How to get there

| How | What happens |
|---|---|
| Signpost beside Rascal's start, press **E** | Walks to a fresh surface area. |
| **F11**, anywhere | Same, from the start area or from inside a cave. |
| Signpost at the bottom of the surface area, press **E** | Walks back home to the start area. |
| Launch with `-- --surface` | Opens straight into the surface area. Add `--seed=12345` for a specific one. |

Each visit is a new area. The seed is printed when it opens, so "seed 12345 has no iron near
the start" can be checked.

## What's shared with underground mining (not set here)

The pickaxe (power, swing speed, durability), the work cost per strike (food, water, then mana),
the inventory, the crack stages, particles and sounds, and the prospector are all the same code
and the same numbers as underground. Change those in their usual places:
`data/items/basic_pickaxe.tres`, `data/config/survival.tres`, `features/mining/mining_config.tres`.

## Area and scenery

| Setting | Now | What it does |
|---|---|---|
| `area_size` | 56 × 36 | Size of the meadow in tiles. The view is about 20 × 11 tiles at the default zoom, so this is roughly 3 screens wide and 3 tall. |
| `arrival_clearing_tiles` | 4 | Open ground around where Rascal arrives: no nodes, trees or rocks this close. |
| `trees` | 45 | Number of trees. They block walking, not mining. |
| `outcrops` | 7 | Number of unminable rock clumps. |
| `outcrop_size` | 3–8 | Tiles per rock clump. |
| `node_gap_tiles` | 2 | Minimum open ground between two nodes, so each one reads as a separate rock. |
| `node_clearance_tiles` | 1 | Trees and rocks keep this far from nodes, so every node can be mined from any side. |

Every node is always reachable on foot from the arrival point. If a layout walls one in, the
area is re-rolled from the same seed automatically.

## Ore nodes

Each material has its own rule (Inspector: `node_rules`; text: the `Rule_...` blocks). Only the
ones listed here appear on the surface: coal, Trufula root, iron and Adamantite, the same four
as underground.

| Setting | Coal | Trufula root | Iron | Adamantite | What it does |
|---|---|---|---|---|---|
| `nodes_min` / `nodes_max` | 6–8 | 3–5 | 3–5 | 1–2 | How many nodes of this kind each visit has. |
| `tiles_min` / `tiles_max` | 1–3 | 1–2 | 1–2 | 1 | Size of each node in tiles (each tile is one item). |
| `min_tiles_from_arrival` | 6 | 10 | 10 | 22 | Never closer than this to where Rascal arrives. |
| `prefer_far` | 0 | 0.3 | 0.3 | 0.8 | 0 scatters nodes anywhere allowed; 1 pushes them as far out as the area allows. |

Iron is exactly as rare as Trufula root: the two rules are identical. To keep them equally rare,
change both together. Adamantite sits where ruby used to: one or two single-tile nodes, far out.

**How productive is it?** Measured over 300 seeds, a surface visit averages about **28 tiles to
mine** (14 coal, 6 Trufula root, 6 iron, 1 or 2 Adamantite). A default 5-screen cave averages
about **170** (over 20 seeds). The surface is quicker to reach and every node is in plain sight,
but it gives far less. To make the surface richer, raise `nodes_max` or `tiles_max`; to make it
poorer, lower them.

## Node hardness, drops and XP

These are on each node's terrain file in `data/terrain/`: `coal_node` (hardness 5),
`trufula_root_node` (12), `iron_node` (6), `adamantite_node` (8). By default they match the
underground terrain (`coal_ore_rock`, `trufula_root_rock`, `iron_ore_rock`,
`adamantite_ore_rock`), so a node takes the same number of strikes as the same material
underground: 5, 12, 6 and 8 with the basic pickaxe. Trufula is twice as hard as iron. They drop the same items too (`coal`,
`trufula_root`, `iron_ore`, `adamantite_ore`). If you want them to differ (for example "surface
iron takes 3 strikes"), change only the node file. To keep them matched, change both files.

## Placeholder art

The nodes are four small PNGs in `features/surface/art/`, drawn by
`features/surface/tools/make_placeholder_art.py`: grey boulders with coloured flecks for coal
(near-black), iron (rust red) and Adamantite (violet), and a few small pale green sprigs for
Trufula, which is a wood and not a metal. The sprigs come up from the roots of the massive tree,
and mining one digs out Trufula root. Replace them with illustrated 32 × 32 tiles at
any time; nothing else needs to change. Trees and signposts are drawn in code
(`surface_tree.gd`, `trail_sign.gd`) until real art exists.

## Adding a new surface ore

1. A node terrain file in `data/terrain/` (copy `iron_node.tres`, set `mineral = true`, point
   `drop_item` at the ore item, set `broken_into = &"grass"`).
2. A new rule in `data/config/surface_mining.tres` with that terrain id.

The prospector finds it and shows its symbol automatically.
