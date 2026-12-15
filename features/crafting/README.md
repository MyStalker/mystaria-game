# Crafting (blacksmithing)

Design: `BLACKSMITHING_DESIGN.md`. Numbers: `docs/CRAFTING_TUNING.md` and
`data/config/crafting/`. Minigame contract: `MINIGAME_INTERFACE.md` in this folder.

| Folder | What lives there |
|---|---|
| `core/` | The rules: grades, graded items, recipes and runs, stations and the workshop, working stamina, records, XP, transmutation, the minigame clock. Plain classes, no scenes. |
| `minigame/` | The plug-in contract: `CraftMinigame`, its context and result, registration, `CraftBench` for scripted players, `CraftAudio`. |
| `minigames/<name>/` | One folder per real minigame (smelting, casting, forging, quenching). Each registers itself with a `minigame.tres`. |
| `standin/` | The stand-in minigame: two sliders. Used for any step without a real minigame. |
| `ui/` | The crafting screen, step bar, quality review and Guide. |
| `workshop/` | Station props in the world and the stand-alone test workshop scene. |
| `bench/` | A scene that plays one minigame on its own. |
| `audio/` | Cues for the screens (CC0 recordings and instrument samples; see `audio/SOUND_AUDIT.md`). |
| `data/fallback_items/` | A stand-in `iron_ore` until the cave ore change adds the real one. |
| `crafting_feature.gd` | Puts the workshop beside Rascal's home and opens the screen with E. |

Tests: `tests/unit/test_crafting_*.gd`. Screenshots: `tests/capture_crafting.tscn` (needs a
display; `xvfb-run` on Linux).
