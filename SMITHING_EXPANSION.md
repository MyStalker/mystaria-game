# Smithing expansion (game design note and thread split)

December 12, 2026. Spec: "Mystaria: Smithing Expansion" (thread root).

## Base

- **Base branch:** `claude/project-thread-ydjqln` in MyStalker/mystaria-game.
- It starts from PR 40 (blacksmithing tuning) with PR 38 (combat log) and PR 39 (HUD rework) merged in. All three merged cleanly; the full suite passes (572/572).
- Phase 1 lands on this branch in two pushes:
  1. **Contract push (first, small):** every new item, operation name, recipe skeleton and core API signature below. The new operations run on the existing stand-in minigame until a thread registers the real one, so every chain is craftable end to end from day one.
  2. **Foundations push:** the real tool-wear ledger, workpiece suspend/resume, the adamantite weight in the four existing minigames, tungsten swap everywhere.
- Parallel threads branch from the **contract push** and merge the foundations push in when it lands (their folders don't overlap with it).
- **Contract push is up:** commit `c9736be` on `claude/project-thread-ydjqln`. Full suite 583/583 (the 572 existing tests, with crafting tests adapted to the alloy step, plus 11 new in `tests/unit/test_crafting_expansion.gd`). API reference for minigame threads: "Smithing expansion additions" in `features/crafting/MINIGAME_INTERFACE.md`.

## What the audit found (and what it means)

- **Multi-component work already mostly exists.** Recipes are chains of steps; any step with a storable output leaves a graded item (cast pick head, forged head, hardened head). The run planner marks steps HELD when Rascal already holds their result, so prepared stock already skips upstream steps, and a step's grade is "what play earned, limited by the worst graded input". That is the existing quality aggregation; it carries forward without rerolling. Phase 1 keeps it.
- **What's missing is mid-step persistence.** A step can only finish or fail; leaving it is an F. Phase 1 adds suspendable workpieces (below), which is what tool breakage, switching components mid-step and long carving/pressing need.
- **Minigames plug in by convention.** A `minigames/<name>/minigame.tres` with an `operation` takes over every recipe step with that operation. That is the seam the parallel threads use.
- **Powder already exists.** `SmeltingFirebox` (smelting) has physics lumps that break into smaller lumps plus powder when struck (`smack`), a column heightfield of dust, and a brush that shoves lumps and moves dust. The pressing thread extends/reuses that rather than writing a new powder sim.
- **Hammer strikes are shared.** `CraftHammerCharge` (hold-to-charge, sweet spot, overcharge shake) is used by forging and assembly; carving's chisel and pressing's crusher reuse it.
- **Adamantite** is already a material (`adamantite`, weight class heavy, resistant stock) in `materials.tres`. The spec's "adamantine" weight goes on that existing material; no duplicate material is created.
- **No inventory save file exists yet** (only settings and hotbar keys persist). Save compatibility is handled with a legacy-id alias: anything asking for `adamantite_ore` gets `tungsten_ore`.

## Phase 1 contract (what every thread can rely on)

### Items (`data/items/`, all placeholders)

| Id | Notes |
|---|---|
| `tungsten_ore` | Replaces `adamantite_ore` in cave veins, surface nodes, prospector, shop, debug grants. `adamantite_ore` becomes a legacy alias. |
| `boughsteel_alloy_charge` | Graded. Output of Boughsteel alloying (iron ore + coal); input of Boughsteel smelting. |
| `tungsten_compact` | Graded. Output of crushing and pressing tungsten ore. |
| `sintered_tungsten` | Graded. Output of sintering. |
| `adamantite_alloy_charge` | Graded. Output of Adamantite alloying (sintered tungsten + iron ore); input of Adamantite smelting. |
| `adamantite_billet` | Graded. Finished heavy Adamantite stock. Existing Adamantite equipment/progression stays. |
| `adamantite_scrap` | Scrap for failed Adamantite steps. |
| `trufula_haft` | Graded. Carved Trufula component; accepted in place of the wooden handle at assembly. |
| `bristle_brush` | Crafting tool, design `brush` (pressing). |
| `boughsteel_carving_saw`, `boughsteel_carving_chisel`, `boughsteel_file` | Carving tools, designs `carving_saw`, `carving_chisel`, `file`. Demo kit holds 4 of each. |
| `adamantite_carving_saw`, `adamantite_carving_chisel`, `adamantite_file` | Same designs, Adamantite (100% speed, 1x wear on Trufula). In the test panel, not the starting kit. |

### Operations and recipes (`data/recipes/`)

| Recipe | Steps (operation in brackets) |
|---|---|
| `boughsteel_billets` | Alloy [`alloy`] → Smelt [`smelt`] → Cast [`cast`] |
| `boughsteel_pickaxe` and the other Boughsteel tools that start from ore | Alloy [`alloy`] → Smelt → Cast → Forge → Quench → Assemble (smelt now takes the alloy charge + coal as fuel) |
| `adamantite_billets` | Crush and press [`press`] → Sinter [`sinter`] → Alloy [`alloy`] → Smelt → Cast |
| `adamantite_hammer` | (billets) → Forge → Quench → Assemble, to exercise the weight handling |
| `trufula_haft` | Carve [`carve`] at the workbench, no fire |

Prepared stock skips upstream steps through the existing HELD logic: holding a Boughsteel alloy charge skips alloying; holding Adamantite billets skips the whole powder route.

### Core APIs (`features/crafting/core/`, `minigame/`)

- **Material handling** (`CraftMaterialDef`, edited only in `materials.tres`): `mass_multiplier` (Adamantite 2.0), `manipulation_speed` (Adamantite 0.5), `processing_efficiency`, `wear_multiplier`, `allowed_operations`, plus a per-workpiece table `tool_on_workpiece[tool material] -> {speed, wear}` (Trufula: Adamantite 1.0/1x, Boughsteel 0.5/4x). Read with `context.handling()` → `CraftHandling` (`speed`, `mass`, `move_toward()` helper for heavy acceleration and momentum, `impact_pitch`).
- **Tool wear** (`CraftToolWear`, kept on the workshop): durability per physical copy of each crafting tool. Minigames call `context.wear(role, amount)` (amount already multiplied by the workpiece table; returns `{broken}`), `context.tool_copies(role)` and `context.swap_tool(role, copy)`. `CraftToolTray` is a shared UI strip (equipped tool, durability bar, spare copies, broken copies, click to swap) that any minigame adds. Broken copies stay in the pack, unusable. Tool breakage plays `craft_tool_break`.
- **Workpieces** (`CraftWorkpiece`, kept on the workshop): a minigame may call `suspend()` instead of `complete()`/`fail()`. The run then keeps the step's consumed inputs, the minigame's `_save_state()` dictionary, precision so far and time spent, and the step can be resumed later (`_restore_state(state)` in `_start`) without consuming inputs again. Several workpieces (for different recipes/components) can be open at once. The crafting screen lists them as "Unfinished work".

## Thread split and file boundaries

Each thread owns only the files in its row. Shared files are edited only by Phase 1 (me). If a thread needs a shared change, it asks in its PR rather than editing it.

| Thread | Owns | Must not edit |
|---|---|---|
| **A. Foundations (this thread)** | `features/crafting/core/*`, `features/crafting/minigame/*`, `features/crafting/ui/*`, `data/config/crafting/materials.tres`, `tools.tres`, `stamina.tres`, `shop.tres`, all `data/items/*` and `data/recipes/*` structure, tungsten in mining/surface/prospector/terrain, weight handling inside the existing smelting/casting/forging/quenching/assembly folders | the three new minigame folders |
| **B. Alloying** | `features/crafting/minigames/alloying/` (registers `alloy`), `data/config/crafting/alloying.tres`, `tests/unit/test_crafting_alloying.gd`, the `params` of `alloy` steps | recipe structure, core |
| **C. Powder pressing and sintering** | `features/crafting/minigames/pressing/` (registers `press`) and `features/crafting/minigames/sintering/` (registers `sinter`), `data/config/crafting/pressing.tres`, `sintering.tres`, their tests, `params` of `press`/`sinter` steps. May copy or subclass `SmeltingFirebox` inside its own folder | `smelting/` itself |
| **D. Fireless carving** | `features/crafting/minigames/carving/` (registers `carve`), `data/config/crafting/carving.tres`, `tests/unit/test_crafting_carving.gd`, `params` of `carve` steps | core wear/tray code (use the API) |
| **E. Integration (after B–D merge)** | Phase 5 regression pass, calibration in `docs/CRAFTING_TUNING.md`, Windows build, previews; Phase 6 assembly only if time allows | |

Every thread: placeholder art drawn in code or simple PNGs in its own folder; sound cues in its own `cues/` folder with its prefix (`alloy_`, `press_`, `sinter_`, `carve_`); numbers in its `.tres` config; tests that follow `MINIGAME_INTERFACE.md` (perfect player ≈ 100 with C kit/Low forge, half speed scores the same, config changes behaviour). Each opens a PR into `claude/project-thread-ydjqln`.

## Open decisions with configurable defaults

- Adamantite alloy ratio: 2 sintered tungsten : 1 iron ore by default (`alloying.tres`).
- Boughsteel: 6 iron ore + 2 coal into the alloy charge, 1 coal as smelting fuel (recipe data).
- Ore per batch for pressing scales with the output item's `metal_units`; scoring normalises by it.
- Carving tool durability: calibrated so 4 Boughsteel copies of each finish one Trufula haft with room to spare.
- Canon: the codex is not edited. The game's Adamantite route (tungsten + iron) diverges from `07_Centaurs_and_Smithcraft.md` (Hearthiron is the iron/tungsten alloy there, Adamantite natural); this is recorded in `BLACKSMITHING_DESIGN.md` as a game-only divergence for the creator to reconcile.
- Canon: the codex is not edited. The game's Adamantite route (tungsten + iron) diverges from `07_Centaurs_and_Smithcraft.md` (Hearthiron is the iron/tungsten alloy there, Adamantite natural); this is recorded in `BLACKSMITHING_DESIGN.md` as a game-only divergence for the creator to reconcile.

## Canon divergence (game only)

The shared codex (`mystaria-codex/07_Centaurs_and_Smithcraft.md`) defines Hearthiron as an
iron/tungsten alloy and Adamantite as a naturally sourced metal. By the creator's direction this
game makes Adamantite from tungsten and iron and no longer mines Adamantite ore. The codex is not
changed and Hearthiron is untouched; reconciling the two is the creator's call.
