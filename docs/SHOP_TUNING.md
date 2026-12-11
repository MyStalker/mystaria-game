# Shop tuning guide

Every price, stock level and shop setting lives in one file:
`data/config/crafting/shop.tres`. Open it in Godot (double-click it in the FileSystem dock to
see every value in the Inspector, each with a tooltip) or as text. No code needs touching. Ask
in plain words ("coal a bit cheaper", "the stall should pay more for S tools", "stock 20 coal")
and the change is usually one number here.

Design sources: `COMMERCE_DESIGN.md` (approved December 10, 2026; it replaces the earlier prices
in `BLACKSMITHING_DESIGN.md` section 13 where they differ) and Stalker's answers of 2026-12-11.
In short: silver is the only currency, appraised one to one with Gems but never exchanged, with
two decimal places. Rascal starts with 10. Grades are appraised at C 50%, B 100%, A 150% and
S 200%. Ordinary merchants buy at half the appraisal. Selling the same thing again never lowers
its price. Raw materials cost a lot because of Lord Harkness's tariffs on the non-Avowed.

## Using it

| Where | What happens |
|---|---|
| Mel's stall, a few steps from Rascal's start | Walk up and press **E**. |
| Left column, **Buy** | Materials, bought parts, and tools at grades C, B and A. Greyed out when sold out or too dear. |
| Right column, **Sell** | Everything in Rascal's pack, with what the stall pays. **All** sells the whole stack. Items the stall doesn't buy are greyed out. |
| **E**, **Esc** or **Close** | Closes the stall. Rascal can't move while it is open. |

Silver is on the crafting progress (the same object as records and XP), so it carries over
between the start area, caves and the surface. It is shown as "25" when whole and "2.50"
otherwise.

## How a price is worked out

Every item has one **appraisal value** in silver. For graded items it is the grade B value.

- What the stall **pays** = appraisal at the grade you bring × `shop_buys_at` (now 0.5, half).
- What the stall **charges** = appraisal at the grade it stocks × `shop_sells_at` (now 1.0),
  unless the item has a `tariff_price`, which is charged instead (iron ore 25, coal 10).
- Grades multiply the appraisal: C × 0.5, B × 1.0, A × 1.5, S × 2.0.
- Prices are kept to two decimal places, never rounded to whole silver.

So a Boughsteel pickaxe (a light tool, appraised at 80):

| Grade | Appraisal | The stall pays | The stall charges |
|---|---|---|---|
| C | 40 | 20 | 40 |
| B | 80 | 40 | 80 |
| A | 120 | 60 | 120 |
| S | 160 | 80 | not sold (S is exceptional) |

## General settings

| Setting | Now | What it does |
|---|---|---|
| `starting_silver` | 10 | Silver Rascal starts with. Paid once, the first time the start area loads. |
| `class_values` | light tool 80, heavy tool 100, anvil 200 | Canon Quality I appraisal by price class. Every tool in the slice is a light tool. A tool picks its class with `value_class` in its own file in `data/items/`. |
| `grade_value_c` / `_b` / `_a` / `_s` | 0.5 / 1.0 / 1.5 / 2.0 | Appraisal multiplier by crafting grade. |
| `shop_buys_at` | 0.5 | Share of the appraisal the stall pays you. |
| `shop_sells_at` | 1.0 | Share of the appraisal the stall charges you (items without a tariff price). |
| `buys_any_priced_tool` | on | The stall also buys a tool that isn't on the price list, as long as it has a price class, so a new tool design sells without editing this file. |
| `restock_after_expedition` | on | Limited stock refills when Rascal comes home from a productive expedition. Off = it never refills. |
| `productive_expedition_items` | 1 | A trip counts as productive if Rascal picked up at least this many items on it. Walking into a cave and straight back out doesn't refill the stall. 0 = every trip counts. |
| `stall_name` | Mel's stall | Name on the stall screen and the E prompt. |
| `stall_map_kinds` | sandbox, hub | Maps that get a stall (the start area). |
| `use_range_tiles` | 1.5 | How close Rascal must stand to press E. |

## Price list

Each item is one entry under `entries` (in text: the `Entry_...` blocks).

| Setting on an entry | What it does |
|---|---|
| `item_id` | The item. |
| `value` | Appraisal in silver (at grade B for graded items). 0 = use its price class (80 for a light tool). |
| `shop_sells` | The stall sells it. |
| `tariff_price` | A fixed price the stall charges instead of the appraisal. 0 = none. |
| `sold_grades` | For tools: the grades the stall stocks (1 = C, 2 = B, 3 = A, 4 = S). Empty for ore and parts. |
| `stock` | How many after each restock, for each grade stocked. -1 = never runs out. |
| `shop_buys` | The stall buys it from you. |

What is on the list now (every item the stall sells starts at 99, by Stalker's request, for testing):

| Item | Appraisal | The stall sells for | The stall buys for | Stock |
|---|---|---|---|---|
| Iron ore | 2 | 25 (tariff) | 1 | 99 |
| Coal | 2 | 10 (tariff) | 1 | 99 |
| Trufula root | 4 | not sold | 2 | |
| Adamantite ore | 20 | not sold | 10 | |
| Boughsteel billet | 10 at B | not sold | C 2.50, B 5, A 7.50, S 10 | |
| Boughsteel scrap | 2 | not sold | 1 | |
| Wooden handle | 4 | 4 | not bought (TBD) | 99 |
| Crucible | 10 | 10 | not bought (TBD) | 99 |
| Billet mould | 6 | 6 | not bought (TBD) | 99 |
| Quenching oil (flask) | 3 | 3 | not bought (TBD) | 99 |
| Rope (capture restraint) | 2 | 2 | not bought | never runs out |
| Boughsteel pickaxe, hammer, chisel, tongs, shovel | 80 at B (light tool) | C 40, B 80, A 120 | C 20, B 40, A 60, S 80 | 99 of each grade |

Trufula root and Adamantite ore appear in the stall as soon as the cave ore change adds those
items; until then their entries are hidden. Scrap at 1 silver is a proposal: a unit of scrap is
one ore's worth of metal. "TBD" means the commerce design hasn't decided whether the stall buys
these back, so for now it doesn't. Tool heads, blanks, and the old copper ore and rubies have no
entry, so the stall doesn't buy them; add an entry to change that.

## No profit from bought inputs

The commerce design requires that every recipe loses money, even at grade S, when all its inputs
are bought at the stall and the result is sold back to it. Mining is what makes crafting pay. A
test checks every recipe in `data/recipes/` automatically. With today's prices:

| Recipe | Bought inputs | Sold back at S |
|---|---|---|
| Pickaxe or hammer (2 billets and a handle) | 184 | 80 |
| Tongs (2 billets) | 180 | 80 |
| Shovel (1 billet and a handle) | 94 | 80 |
| Chisel (1 billet) | 90 | 80 |
| 2 billets (6 iron ore, 3 coal) | 180 | 20 |

A billet bought this way costs 90 (3 iron ore at 25 and 1.5 coal at 10). The chisel is the
tightest case: an iron tariff below about 22 (with coal at 10) lets a bought-input S chisel turn
a profit, and the test will say so. The limited ore stock, refilled only after a productive trip, is the second guard (weak while the stall stocks 99).

## Not in this round

Bellows leather and grips are designed as bought parts, but nothing in the slice uses them yet,
so the stall doesn't stock them. Adding one is a new item file and one entry here. The crucible
and billet mould are on sale because the price list includes them; the casting bench comes with
one of each built in and doesn't use bought ones yet. Protecting favourite and reserved items
from bulk sales waits for those markers to exist (equipped tools are on the tool belt, not in the
pack, so they are never listed). Repair prices belong to the repair feature.
