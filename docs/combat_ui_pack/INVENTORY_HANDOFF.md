# Mystaria | Inventory illustration integration handoff

**Status:** All eight individual artwork designs explicitly approved by Stalker, December 11, 2026. Texture dimensions, RGBA mode, transparent margins and visual contact sheet checked. Godot import, in-engine presentation and performance have not been tested. No repository changes were made by Quill for this package.

## Deliverables

- `runtime/`: eight 80×80 RGBA PNGs, intended for initial 1x inventory, hotbar and item inspection integration.
- `source/`: eight normalized 256×256 RGBA PNGs for higher-resolution display or future pipeline work.
- `originals/`: eight untouched 1254×1254 generated approved images, retained for future reprocessing (not runtime imports).
- `manifest.json`: stable asset IDs, generation provenance, actual dimensions, alpha bounds, SHA-256 checksums, proposed runtime paths and known item-resource mappings.
- `review/contact_sheet.png`: all eight icons against ivory and charcoal; individual earlier review sheets also retained.

## Integrate

1. Inspect current local repository structure and confirm IDs, because the main-branch snapshot reviewed here may lag local development. Copy only `runtime/*.png` into the existing item texture directory (proposed `res://assets/items/`); keep stable asset filenames. Retain `source/` and `originals/` outside active runtime import if possible.
2. Wire item definitions to texture references using the existing data-driven `icon` field or equivalent. Reuse that icon in inventory, combat hotbar, tooltips/inspection and existing prospector ore-type indicators. Do not add duplicate gameplay item definitions just for icons.
3. Use lossless imports and linear UI filtering, preserving aspect ratio and center pivot; no global change to world/pixel-art filtering. No baked grade, quantity, rarity, frame or labels. Dynamic overlays remain independent. Avoid cropping irregular silhouettes.

| Asset file | Gameplay mapping |
|---|---|
| `item_rope.png` | Rope / capture restraint. No matching `data/items/rope.tres` in reviewed main tree; use current local implementation or leave pending. |
| `item_wooden_support.png` | `data/items/wooden_support.tres` |
| `item_sword.png` | `data/items/sword.tres` (exceptional starter sword, not later crafted weapon) |
| `item_basic_pickaxe.png` | `data/items/basic_pickaxe.tres` (broken-head starter, not crafted Boughsteel icon) |
| `item_prospector.png` | `data/items/prospector.tres` |
| `item_trufula_root.png` | Approved Trufula root resource. Reviewed main still contains `copper_ore.tres`, `copper_node.tres`, `copper_ore_rock.tres`; verify material migration before assigning. |
| `item_coal.png` | `data/items/coal.tres` |
| `item_adamantite_ore.png` | Approved Adamantite ore resource. Reviewed main still contains `ruby.tres`, `ruby_node.tres`, `ruby_ore_rock.tres`; verify material migration before assigning. |

Do not overwrite previously approved Boughsteel pickaxe or iron ore assets. Neither is included in this incremental pack. The legacy copper/ruby mappings are migration hints, not permission to silently rename data, alter saves, or repurpose unrelated assets. The approved brown Trufula root and burgundy Adamantite are artwork choices for this slice; they do not independently amend shared Codex lore or in-world ore seam colors. Prospector sensing technology remains unspecified; no mechanical changes are implied.

## Acceptance checks

- All 8 relevant definitions resolve to intended icons without missing-resource errors, where gameplay definitions exist.
- Check inventory, hotbar and inspection at 1920×1080 and smaller/larger UI scales; no clipping, stretch, fringes or background artifacts. Check contrast on ivory and dark slots; coal should remain distinguishable from iron and Adamantite.
- Preserve dynamic grade and count overlays; preserve raw-resource ungraded behavior.
- Check ore symbols at existing 14 px presentation, especially coal vs Adamantite. If unreadable, report for a future dedicated symbol pass rather than changing scan mechanics.
- Report missing resources, changed paths, engine test results, and remaining integration blockers. Do not claim a completed implementation merely from the delivered PNGs.

References: `CREATIVE_STUDIO_GUIDE.md`, `UI_REFERENCE_DIRECTION.md`, `INVENTORY_DESIGN.md`, `MINING_DESIGN.md`, `BLACKSMITHING_DESIGN.md`, `TACTICAL_COMBAT_DESIGN.md` in `MyStalker/mystaria-game` main; `07_Centaurs_and_Smithcraft.md` and `public/players/materials.md` in `MyStalker/mystaria-codex` main.
