# Cave tuning guide

Every setting for the procedural caves lives in one file:
`data/config/cave_generation.tres`. You can open it in Godot (double-click it in the FileSystem
dock to see every value in the Inspector, each with a tooltip) or as text. You don't need to
touch any code. Ask in plain words ("make caves 8 screens long", "more iron", "adamantite only in
the last tenth") and the change is usually one or two numbers here.

"Along the path" means how far along the main path a spot is: 0 is the entrance, 1 is the exit
door. Rock off the path counts as the nearest point of the path. A "screen" is 20 tiles of
walking, the width of the view at the default zoom.

## Size and shape

| Setting | Now | What it does |
|---|---|---|
| `main_path_screens` | 5 | Length of the main path from entrance to exit door, in screens. The map grows to fit, and ore and room counts scale with it. 20 gives the long caves from the last test. |
| `path_turn_preference` | 0.7 | How often the path turns instead of going straight (0 to 1). Higher is twistier. |
| `path_width_min` / `path_width_max` | 2 / 3 | Main path tunnel width in tiles. |
| `path_room_chance` | 0.45 | Chance of a room at each step of the path. Higher means more rooms. |
| `min_path_rooms` | 2 | At least this many rooms on the main path. |
| `room_radius_min` / `room_radius_max` | 3 / 5 | Room size (half-width in tiles). |
| `tunnel_wander` | 0.3 | How wiggly each tunnel is (0 straight, 0.9 very wiggly). |
| `side_rooms_per_screen` | 0.5 | Rooms off the main path, joined by a small tunnel. |
| `sealed_rooms_per_screen` | 0.25 | Hidden pockets with no tunnel, found by digging. |
| `entrance_room_size` | 7×5 | The room Rascal arrives in. |
| `block_size` | 12 | Planning grid. Larger spreads the path out; leave it unless the path feels cramped. |

## Rock hardness

Rock starts soft at the entrance and along the main path. It gets harder slowly as you go along
the path and quickly as you dig away from it.

| Setting | Now | What it does |
|---|---|---|
| `along_path_hardness_at_exit` | 1.2 | How much harder the path's walls are by the exit door. Higher means stone (and then hard rock) takes over sooner. |
| `path_hardness_per_tile` | 0.1 | How fast rock hardens per tile away from the path. |
| `soft_threshold` / `hard_threshold` | 0.6 / 1.8 | Where soft earth turns to stone, and stone to hard rock. Raise both for softer caves. |
| `hardness_noise_amount` | 0.45 | How ragged the boundaries between rock types are. |
| `safe_radius` | 5 | No ore within this many tiles of the entrance, and no hard rock within this + 2. |

## Ore

The caves hold four materials: **coal**, **Trufula root**, **iron ore** and **Adamantite ore**.
Each has its own rule (Inspector: `vein_rules`; text: the `Rule_...` blocks). The first rule is
also used for the guaranteed veins near the entrance, so keep the commonest one first.

| Setting | Coal | Trufula root | Iron | Adamantite | What it does |
|---|---|---|---|---|---|
| `veins_per_screen` | 2.0 | 1.0 | 1.0 | 0.4 | How common. Veins per screen of main path. |
| `min_veins` | 2 | 1 | 1 | 1 | At least this many per cave. |
| `appears_from` / `appears_until` | 0 – 1 | 0 – 1 | 0 – 1 | 0.75 – 1 | Where along the path it can appear. |
| `max_tiles_from_path` | any | any | any | 10 | How far into the rock from the path it can be (0 = anywhere). |
| `size_at_entrance` | 5–8 | 3–5 | 3–5 | 1–2 | Vein size (tiles) near the entrance. |
| `size_at_exit` | 10–16 | 6–10 | 6–10 | 2–3 | Vein size near the exit door. Sizes in between scale, so veins grow deeper in. |
| `exposed_share` | 0.3 | 0.25 | 0.25 | 0 | Share of veins that show on a wall. The rest are buried. |
| `elongation` | 1.5 | 2.5 | 1.5 | 1.0 | 0 makes round blobs, 2+ makes long seams. |

Iron is exactly as rare as Trufula root: the two rules match except for `elongation`, which only
changes the shape (Trufula root runs in longer seams). To keep them equally rare, change both
rules together. Adamantite sits where ruby used to: rare, 1 to 3 tiles, in the last quarter of
the path.

**How much is there?** Measured over 20 seeds, a default 5-screen cave averages about **170
tiles to mine**: 103 coal, 31 Trufula root, 31 iron and 5 Adamantite. (Before iron was added the
total was about 137.)

Guarantees: `min_accessible_veins` (2) veins within `accessible_dig_tiles` (3) dug tiles of the
spawn, and a vein within `starter_vein_radius` (10) tiles of the spawn.

### The materials themselves

Hardness, drops and mining XP are on each terrain file in `data/terrain/`. The item each one
drops is in `data/items/`; its colour is the fleck colour in the rock, the minimap dot and the
prospector badge. The item ids match `BLACKSMITHING_DESIGN.md`.

| Terrain file | Shows as | Strikes (basic pickaxe) | XP | Drops (item file) | Placeholder colour | Prospector badge |
|---|---|---|---|---|---|---|
| `coal_ore_rock` | Coal seam | 5 | 4 | Coal (`coal`) | near-black | C |
| `trufula_root_rock` | Trufula root seam | 12 | 20 | Trufula root (`trufula_root`) | pale green | T |
| `iron_ore_rock` | Iron-bearing rock | 6 | 10 | Iron ore (`iron_ore`) | rust red | I |
| `adamantite_ore_rock` | Adamantite-bearing rock | 8 | 30 | Adamantite ore (`adamantite_ore`) | violet | A |

**Trufula root is a wood, not a metal.** The seams are the roots of a massive Trufula tree,
which is why they run through the rock down here. It is mined like ore, but it is **twice as
hard as iron and gives twice the XP** (12 strikes against 6, 20 XP against 10; to change that,
change `hardness` or `mining_xp` in `trufula_root_rock.tres`, and in `trufula_root_node.tres` to
keep the surface matched). It is
drawn as pale green roots running through the rock instead of ore flecks, and it is washed and
carved cold, never smelted. Its tile is a small picture, `data/terrain/art/trufula_root_rock.png`, drawn by
`data/terrain/art/make_placeholder_art.py`; replace the PNG with an illustrated 32 × 32 tile at
any time. The other three get their look from their colours.

The colours are placeholders: the Codex gives no colour for any of these materials.

A new material is a new terrain file (with `mineral = true`), a new item file, and a new rule
here. The prospector finds it and shows its badge automatically.

## Reproducing a cave

Every cave prints its seed and shows it in the F1 panel. Launch with `-- --seed=12345` to reopen
that exact cave, so you can say "seed 12345 has too much hard rock" and it can be checked.
