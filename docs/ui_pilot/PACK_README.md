# Mystaria UI pilot: combined Groups A + B

Author-approved art direction: dark watercolor, ivory supporting boxes, gold accents, violet Shimmer. Base viewport 1920×1080. This archive consolidates the approved pilot art, not the full vertical slice.

## Contents
- `runtime/assets/`: 39 integration candidates (37 unchanged Group A textures, 2 normalized Group B item icons). Copy this tree into the existing project after checking file conflicts. Do not copy source/originals/references into the Godot import tree.
- `source/assets/`: matching 39 higher-resolution normalized masters. Group A files unchanged, Group B icons 256×256.
- `originals/group_b/`: all five approved Group B original PNGs, unmodified; three sheets still require extraction/cleanup. These are not runtime textures.
- `references/`: approved inventory, master component sheet and button-state reference. These are visual guides, not literal interactive menu textures.
- `manifest.json`: merged asset index; `documentation/` retains original Group A manifests and notes and Claude integration instructions.

## Readiness
Group A came with 37 source/runtime pairs. The consolidation checked dimensions and RGBA mode against the manifest. Group A documentation reports approximate alpha/masks/inpainting and no engine validation. No pixels changed in Group A. Two Group B item icons were cropped, proportionally resized and padded; inspect their edges at 80px. B01/B01S/B02 need extraction, matte cleanup or individual regeneration; no fake runtime textures supplied. All approved sources remain intact. No gameplay or engine implementation has been changed.

Read `documentation/CLAUDE_HANDOFF.md` before integration. The authoritative approved designs are in MyStalker/mystaria-game main, particularly UI_REFERENCE_DIRECTION.md and owning gameplay design documents. Generated labels or sample stats do not supersede them.


## Fixed extraction update
This package now includes processed Group B extractions under `source/runtime/assets/ui/buttons`, `.../bars` and `.../effects`. They were derived from the approved original sheets to resolve the baked-checkerboard and overlapping-sheet issues.\n

## Official pickaxe revision
B03 now uses the approved bare natural branch shaft without cloth bandages, preserving the metallic crescent head and watercolor style. Original, 256×256 source and 80×80 runtime PNG replaced under existing asset ID. Superseded bandaged original retained in `originals/archive/`. Other textures unchanged from the fixed pack; 109 source/runtime pairs indexed in manifest.json. Earlier extraction-pending notes are historical; processed B01/B01S/B02 candidates exist but still need visual and engine validation.
