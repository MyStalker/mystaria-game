# Water, ice, steam and smoke tuning guide

Every setting for the battlefield environment lives in one file: `data/config/environment.tres`.
Open it in Godot (every value has a tooltip) or as text. No code changes are needed.

## How it works, in one paragraph

On top of the normal map there are separate layers for loose surfaces, water, ice, steam and smoke,
and hazards. Water is counted in **puddles**: one full tile of water is three puddles (Codex). A
puddle covers one tile, never stacks, and never slows anyone down. Extra water spreads outward to the
nearest dry tiles in a circle. A river swallows any water that reaches it and gives 3 puddles' worth
per tile every round. Deep water and ice are difficult terrain (moving onto them costs two steps).
One puddle turned to steam makes a 3x3 cloud; more spreads outward in a circle. Steam lasts one minute
(10 rounds). Every tile of steam a line of sight crosses costs -1 Attack, smoke -2, and -10 or worse
blocks sight completely. A cave-in that buries a wet tile pushes its water to the next open tile.
Rascal's implement has a small reservoir that refills when he walks through deep water or a river.

## Time

| Setting | Now | What it does |
|---|---|---|
| `seconds_per_round` | 6 | Real seconds per combat round, outside combat (rivers refresh, steam ages). |

## Water

| Setting | Now | What it does |
|---|---|---|
| `units_per_full_tile` | 3 | Puddles in one full water tile (Codex). Reference only. |
| `river_supply_per_tile` | 3 | Puddles a river tile gives per round (approved). |
| `deep_water_units` | 3 | Puddles a deep pool tile holds before it is drained (provisional). |
| `spread_max_tiles` | 12 | How far extra water may spread. Beyond that it pools as deep water. |

## Ice

| Setting | Now | What it does |
|---|---|---|
| `ice_is_difficult` | on | Ice costs 2 movement (approved). |
| `deep_water_is_difficult` | on | Deep water and rivers cost 2 movement (approved). |
| `ice_melt_radius_feet` | 30 | Area of the future "all ice to water" spell (approved). |

## Steam and smoke

| Setting | Now | What it does |
|---|---|---|
| `steam_tiles_per_unit` | 9 | Steam tiles per puddle (approved). |
| `steam_seconds` | 60 | How long steam lasts (approved). |
| `smoke_seconds` | 60 | How long smoke lasts (provisional; Codex leaves it open). |
| `steam_penalty_per_tile` | 1 | Attack penalty per steam tile along the line (approved). |
| `smoke_penalty_per_tile` | 2 | Attack penalty per smoke tile (approved). |
| `vision_block_threshold` | 10 | At this total, direct sight is blocked (approved). |
| `count_observer_tile` | off | Whether the tile you stand on counts (provisional). |

## Reservoir

| Setting | Now | What it does |
|---|---|---|
| `reservoir_capacity_units` | 3 | Default untuned implement holds one full tile (provisional). |
| `reservoir_start_units` | 0 | Water at the start of a new game. |
| `implement_dry_weight` | 1.0 | Implement weight in kg without water (provisional). |
| `water_mass_per_unit` | 1.0 | kg per puddle of water (Codex leaves volume open). |
| `refill_on_walk` | on | Walking through deep water or a river refills (approved). |

## Test scenario

Launch with `-- --environment-test` (Windows: double-click `Environment Test.bat`). Cave seed 12345.
Around the start: a river to the right, a deep pool to the left, four puddles above, an ice patch
below, a steam cloud and smoke to the east, and a test runt waiting behind the steam.
