# Who owns what

> **First draft (2026-12-17), for Stalker to adjust.** Stalker has the final say on every line here.

Two contributors work on this repository:

- **Morrie** (Stalker's ChatGPT assistant): art, theme and other visual resources.
- **Clair** (Stalker's Claude sessions): gameplay, minigame and system scripts, and the tests.

"Owner" means: you may change files there without asking first. You still follow
[CONTRIBUTING.md](CONTRIBUTING.md) (own branch, tests pass, a line in [HANDOFF_LOG.md](HANDOFF_LOG.md)).
To change a file you don't own, or one marked **ask first**, write a line in HANDOFF_LOG.md
saying which file and why *before* you change it, and wait for the owner (or Stalker) to agree.

A note on UI: almost all of Mystaria's UI is drawn in GDScript (`ui/components/*.gd`,
`world/hud/*.gd`, the minigame views), not in `.tscn` scenes. So UI *layout code* is marked
**ask first** below, while the art it draws (`assets/ui/`) and the theme tokens belong to Morrie.

## Morrie

| Path | What's there |
|---|---|
| `assets/` (all of it) | Game art: characters, crafting, environment, fonts, FX, interiors, items, portraits, UI art. Includes the `.import` files and the art-side `.json` manifests and registration files next to the images. |
| `art_source/` | Layered source art and references (not loaded by the game). |
| `ui/theme/` | `ui_tokens.gd`, `ui_theme.gd`, `dev_theme.gd`: colours, fonts, spacing, the look of every control. |
| `tools/art/`, `tools/cave_art/` | Art preparation scripts. |
| `ASSET_CATALOGUE.md`, `CRAFTING_UI_PRODUCTION.md`, `UI_REFERENCE_DIRECTION.md`, `CREATIVE_STUDIO_GUIDE.md` | Art approval records and art direction. |
| `docs/ART_ASSET_WORKFLOW.md`, `docs/SMELTING_FORGE_VFX_HANDOFF.md`, `docs/ui_pilot/`, `docs/combat_ui_pack/` | Art workflow and UI art handoffs. |

## Clair

| Path | What's there |
|---|---|
| `autoload/` | Global singletons (events, audio bus, defs, debug flags, pause menu). |
| `core/` | Combat, data, environment, grid, hotbar, inventory, lighting and generation logic. |
| `data/` | Game data: combat, crafting config, dialogue, items, recipes, stations, terrain. |
| `features/` | Every gameplay system and all crafting minigames (except the **ask first** items below). |
| `scenes/`, `world/` (except `world/hud/`), `actors/` | Main scene, world, debug panel, actors. |
| `tests/` | The test runner, unit tests and capture scenes. |
| `audio/*.gd`, `audio/tools/` | Sound cue and volume code, the audio build script. |
| `docs/DEVLOG.md`, `docs/ARCHITECTURE.md`, `docs/*_TUNING.md`, `docs/*_PLAN.md`, `docs/LIGHTING.md`, `docs/CAVE_ART.md`, `docs/WORLDGEN_RULES.md` (its **[S]** rules change only on Stalker's word), `docs/DIALOGUE_DATA.md`, `docs/ASSIGNMENT_002_COMBAT.md` | Engineering docs and tuning notes. |

## Job assignments (temporary)

| Job | Who | Paths | Since |
|---|---|---|---|
| New forging picture and repair system (handoff "00 Forge and repair system - implementation handoff (Clair, 2026-12-17).md" in the Roost) | Morrie, art and code | `features/crafting/minigames/forging/`, a new repair or grinding minigame folder, the repair bench, `features/crafting/core/craft_tool_wear.gd`, the repair parts of `core/data/tool_instance.gd`, `features/hub/hub_actions.gd` and `features/crafting/ui/craft_dev_drawer.gd`, the new forge and wheel shaders, and their tests | 2026-12-17, Stalker: "drop a handoff with the plan to morrie. We'll have her try this instead." |

While a job is listed here, Clair asks Morrie first before changing those paths. When the job is merged,
its row comes out and the paths go back to the owners above.

## Ask first (shared)

| Path | Why |
|---|---|
| `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `icon.svg`, `.gitattributes`, `.gitignore` | Project-wide settings; a change here affects everyone's build. |
| `ui/components/`, `ui/inventory/`, `ui/dialogue/`, `ui/settings/`, `ui/preview/`, `ui/accessibility_settings.gd`, `world/hud/` | UI layout drawn in code: Morrie's look, Clair's behaviour. |
| Shaders (`*.gdshader`, for example in `features/cave_art/` and `features/interiors/`) | Visual output, written as code. |
| Sound files (`audio/sfx/`, `audio/ambience/`, `audio/cues/`, `*.wav` cue files inside `features/`), `audio/LICENSES.md`, `audio/SOUND_AUDIT.md` | Every sound needs its licence recorded; check before adding or swapping one. |
| Design docs at the repository root (`GAME_VISION.md`, `*_DESIGN.md`, `SMELTING_PIPELINE.md`, `SMITHING_EXPANSION.md`, `INTRODUCTORY_*`, `MUSIC_PRODUCTION_LOG.md`) | Stalker's design decisions; change them only on Stalker's word. |
| `README.md`, `OWNERSHIP.md`, `CONTRIBUTING.md` | The rules themselves; Stalker approves changes. |
| `HANDOFF_LOG.md` | Everyone adds lines; nobody edits or deletes someone else's line. |

Anything not listed: **ask first**, and add it to this file once it's settled.
