# Crafting tuning guide

Every crafting number lives in a plain file in `data/config/crafting/`. Open one in Godot
(double-click it in the FileSystem dock: every value shows in the Inspector with a tooltip) or as
text. No code needs touching. Ask in plain words ("make S a bit easier", "smaller stamina pool",
"repeats should keep five records") and the change is usually one number here.

Recipes are in `data/recipes/` (one file per item), stations in `data/stations/`, items in
`data/items/`. Adding a recipe, a station or an item is adding a file.

The design these numbers come from is `BLACKSMITHING_DESIGN.md`. Every value is a first guess
for playtesting.

Each minigame (smelting, casting, forging, quenching) has its own file here too, named after it,
with its own section in this guide once it is built.

## Grades and score (`grades.tres`)

Every step is scored 0 to 100: half speed, half precision. Speed is par time divided by the time
taken (never above 1). Precision is how close the result came to the target.

| Setting | Now | What it does |
|---|---|---|
| `speed_weight` / `precision_weight` | 0.5 / 0.5 | The split between speed and precision. A minigame may use its own split (casting leans to precision). |
| `grade_s_from` | 90 | Score needed for S (gold). |
| `grade_a_from` | 75 | Score needed for A (green). |
| `grade_b_from` | 55 | Score needed for B (yellow). |
| `grade_c_from` | 35 | Score needed for C (red). Lower is an F, which stops the craft. |
| `timeout_par_multiple` | 0 | Taking longer than this many par times ends the step as an F. 0 = no time limit (the setting since Dec 17, 2026). |
| `colour_s`, `colour_a`, `colour_b`, `colour_c`, `colour_f` | gold, green, yellow, red, near-black | Step bar and badge colours. The letter is always shown too. |
| `colour_pending` | grey | Steps not done yet. |

An item's grade is its lowest step grade, and no step can beat the worst input it used. Ore, coal,
scrap and bought parts have no grade and never limit anything.

When Rascal holds several grades of an input (S and B billets), a step uses the lowest grade that
will do, so better stock is kept (INVENTORY_DESIGN.md). A tick box on the step's card switches
that step to his best materials instead.

## How tools and stations change difficulty (`grades.tres`)

A tool's grade **never lowers the best possible score.** A flawless player gets an S with the
grade C kit. What a lower grade does is make clean play harder, in two ways:

| Setting | C | B | A | S | What it does |
|---|---|---|---|---|---|
| `power_c` ... `power_s` | 0.70 | 0.80 | 0.90 | 1.00 | Work one action achieves. A weaker tool needs more actions in the same par time. |
| `precision_c` ... `precision_s` | 0.70 | 0.80 | 0.90 | 1.00 | How forgiving an action is: the size of sweet spots. Below 1.00 the minigame also adds a visible sway to steer against, strongest at the C value. |

Each minigame decides what "power" and "precision" mean for it (heat per bellows pump, the
hammer's timing window...) and lists that in its own section.

## The forge and station tiers (`stations.tres`)

The workshop has one **forge**, a multi-use station that is bought at Mel's stall and never
crafted. Its grade (C, B, A or S) is the tier of every station in the workshop: furnace, casting
bench, anvil and quench tank, workbench. Buying a better forge installs it at once; the stall
only offers forges better than the one installed. Rascal starts with the **A forge**, which plays
exactly like the stations did before tiers (the old "Low" tuning). The test workshop panel
switches the forge freely. More tiers are one more entry in `tiers` (and one more grade in the
shop's forge entry).

| Setting | C | B | A | S | What it does |
|---|---|---|---|---|---|
| `tolerance` | 0.70 | 0.85 | 1.00 | 1.20 | Room for error in every minigame. Scales the smelting melting band and ideal zone (around the ideal heat), the forging and assembly hammer sweet spots, the assembly square-hit window, the quench green and yellow bands (around the centre line), and the casting perfect-fill band. Never changes the best possible score. |
| `power` / `precision` | 0.70 / 0.70 | 0.70 / 0.70 | 0.70 / 0.70 | 1.00 / 1.00 | The same idea as tool grades, for the station and its built-in parts (bellows, anvil, quench tank, crucible, moulds). |
| `like_grade` | 1 | 2 | 3 | 4 | The forge's grade: what the shop sells it as, and how it counts when a record asks for "equipment at least as good". |
| `furnace_max_temperature` | 1,500 | 1,500 | 1,500 | 1,900 | Hottest the furnace can get. |
| `furnace_heat_loss_per_second` | 25 | 25 | 25 | 15 | How fast the furnace cools. |
| `starting_tier` | | | a | | The forge Rascal starts with. |
| `legacy_ids` | | | low → a | high → s | Old tier ids still accepted by tests and old records. |
| `in_world_kinds` | sandbox, hub | | | | Maps where the workshop stands beside home. |

Shop price (`shop.tres`, entry `forge`): value 300 at B, so C 150, B 300, A 450, S 600 silver.

A station's parts can also be real items fitted into its slots (a better anvil); then that part
uses its own grade instead of the tier's (the forge's `tolerance` still applies).

## Working stamina and work costs (`stamina.tres`)

Working stamina is a pool that refills by itself. Crafting actions spend it; whatever it cannot
cover is paid in real mana. It shows as a pale strip over the mana bar while crafting.

| Setting | Now | What it does |
|---|---|---|
| `working_stamina_fraction` | 0.30 | Pool size as a share of maximum mana (30 at 100 mana). |
| `working_stamina_regen_per_second` | 1.0 | Free refill per second of minigame time. |
| `stamina_overdraft_to_mana` | 1.0 | Mana paid per point the pool could not cover. |
| `action_costs` | see below | Stamina per action, by name. |
| `work_units_by_operation` | smelt 4, cast 2, forge 6, quench 1, assemble 1 | Work units charged when a step starts. One unit is one starting-pickaxe strike: 0.25 food and 0.5 water (survival's rule). A whole pickaxe is 14 units. |
| `work_units_default` | 1 | For operations not in the table. |

| Action (`action_costs`) | Stamina |
|---|---|
| `bellows_pump` | 1.0 per pump |
| `ash_scoop` / `add_fuel` | 1.5 per scoop / 0.5 per lump of coal |
| `pour_per_second` | 0.5 while tilting the crucible |
| `blow_light` / `blow_standard` / `blow_heavy` | 0.75 / 1.5 / 3.0 per hammer or chisel blow |
| `quench_per_second` | 0.5 while the piece is in the bath |

Goal: a whole pickaxe at a normal pace costs little or no mana. Rushing or heavy tools dip into
mana. With no mana left, actions wait for the pool to refill.

## Records, repetition, XP and levels (`records_xp.tres`)

Passing a step by hand stores a **record**: its grade, what it was made from and with, and every
cost (mana, stamina, work units, extra coal or oil, minigame time). A record can be repeated
instantly: same grade, same costs, no XP. It needs inputs at least as good as recorded and tools
and stations at least as good as the ones it was set with. Recorded time credits the stamina that
would have refilled over it, so a repeat costs the same mana as the original.

| Setting | Now | What it does |
|---|---|---|
| `records_kept_per_step` | 3 | Records kept per item and step. The best grade and the cheapest record at each grade are kept automatically; pinned records are never dropped. |
| `repeat_needs_equal_or_better_equipment` | on | A record cannot be repeated with worse tools or stations. |
| `xp_share_c` / `b` / `a` / `s` | 40% / 60% / 80% / 100% | Share of a step's XP paid once that grade is reached by hand. Improving pays the difference. Repeats and transmutation pay nothing. |
| `tier_unlock_share` | 0.90 | Share of a tier's XP needed to open the next tier. At 0.90, straight A's (80%) are not enough. |
| `levels_per_tier` | 20 | Levels a tier spans. XP per level = tier total × unlock share ÷ levels (22.5 in the slice). 20 follows PROGRESSION_RECOVERY_DESIGN.md: the slice's content is worth about 20 profession levels. |
| `max_level` | 300 | Professions stop here. |
| `tier_order` / `tier_names` | Boughsteel basics | Tiers in order. A tier's XP total is the sum of its recipes' step XP. |

Step XP is set per step in the recipe files (`xp_value`):

| Step | XP |
|---|---|
| Smelt Boughsteel billets | 50 |
| Cast Boughsteel billets | 40 |
| Forge pickaxe head | 70 |
| Forge hammer head, chisel, shovel blade, tongs | 60 each |
| Quench pickaxe head | 40 |
| Quench hammer head, chisel | 30 each |
| Assemble | 0 |
| **Tier total** | **500** (450 reaches level 21, which opens the next tier) |

## F and scrap (`grades.tres`)

| Setting | Now | What it does |
|---|---|---|
| `f_recovery_share` | 0.5 | Share of the metal that comes back as Boughsteel scrap after an F, rounded down. A pickaxe head is 6 units of metal, so 3 scrap. Fuel and bought parts are lost. |
| `scrap_as_ore` | 1 | One scrap replaces this many iron ore in a smelting charge. Scrap is used before ore. |
| `recycle_item_share` | 0.5 | For melting down finished items (not built yet). |

## Transmutation (`transmutation.tres`)

Hidden until Rascal learns it (later in the game; the test workshop has a switch). It finishes a
step with perfect speed and accuracy, needs no tools or station, costs real mana, pays no XP,
stores its own repeatable record, and still cannot beat a lower-grade input.

| Setting | Now | What it does |
|---|---|---|
| `transmute_mana_per_work_unit` | 3 | Mana cost = the step's work units × this. Forging (6 units) costs 18. |
| `button_label` | Just fucking transmute it | The button text. |
| `unlocked_at_start` | none | Operations known from a new game. |

## Pickaxe and starting kit (`tools.tres`)

| Boughsteel pickaxe, Quality 1 | C | B | A | S |
|---|---|---|---|---|
| `pickaxe_power_*` (mining power) | 1.00 | 1.35 | 1.70 | 2.00 |
| `pickaxe_durability_*` | 200 | 280 | 340 | 400 |

Strikes to break a tile = hardness ÷ power, rounded up. At S, soft earth breaks in one hit.
`pickaxe_swing_interval` (0.35 s) and `pickaxe_reach_tiles` (1) are the same at every grade.

| Setting | Now | What it does |
|---|---|---|
| `starting_kit` | hammer, chisel, tongs, shovel | Crafting tools hanging on the workshop rack at the start. |
| `starting_kit_grade` | 1 (C) | Their grade. The test workshop's kit toggle swaps it. |

## Minigame speed (`minigame_speed.tres`)

| Setting | Now | What it does |
|---|---|---|
| `speed_options` | 100%, 85%, 70%, 50% | The choices offered on the Guide card and in the test workshop. |
| `default_speed` | 100% | Until the player picks another. |

A slower speed slows the whole minigame together, including the clock par is measured against,
so it scores exactly the same: no XP, grade or record penalty. The choice is saved to
`user://crafting_settings.cfg`.

## Materials (`materials.tres`)

The character of Trufula (light), Boughsteel (standard) and Adamantite (heavy) as tools, and the
working temperatures of each as a workpiece. Minigames read these by name; the Guide card shows
them.

| | Trufula | Boughsteel | Adamantite |
|---|---|---|---|
| `force_per_action` | 0.6 | 1.0 | 1.8 |
| `area` | 0.6 | 1.0 | 1.6 |
| `fine_control` (lower is finer) | 0.5 | 1.0 | 2.0 |
| `stamina_per_action` | 0.75 | 1.5 | 3.0 |
| `force_on_resistant_stock` | 0 (cannot) | 0.5 | 1.0 |
| `safe_on_hot_work` | no: scorches above 200, burns after 1 s | yes | yes |

Boughsteel temperatures (`working_values`): smelting 1,250 to 1,400 (ideal 1,325); pouring 1,400
down to 1,250; forging 900 to 1,150, half effect below 800, burns above 1,250; quench at 800 or
hotter, in oil.

## Recipes (`data/recipes/*.tres`)

Each recipe is a list of steps. Per step you can change: `par_seconds` (fixed par time, the same
for every tool), `inputs`, `output_item` and `output_quantity`, `xp_value`, `metal_units` (decides
scrap), `work_units` (-1 uses the operation's value above), and the `tools` and `station` it needs.

| Recipe | Inputs | Steps (par seconds) |
|---|---|---|
| Boughsteel billets | 6 iron ore, 3 coal (scrap may replace ore) | Smelt (30), Cast (60) → 2 billets |
| Boughsteel pickaxe | 6 iron ore, 3 coal, 1 wooden handle | Smelt (30), Cast into the pickaxe head mould (24), Forge (52), Quench (26), Assemble (12) |
| Boughsteel hammer | 2 billets, 1 wooden handle | Forge (52), Quench (10.4), Assemble (12) |
| Boughsteel chisel | 1 billet | Forge (52), Quench (26) |
| Boughsteel shovel | 1 billet, 1 wooden handle | Forge (52), Assemble (12) |
| Boughsteel tongs | 2 billets | Forge (52) |
