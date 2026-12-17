# Forge art (Morrie, Dec 17, 2026 drop) — all CANDIDATE art pending Morrie's signoff

Byte-identical copies of the pack files, renamed. Loaded by
`features/crafting/minigames/forging/forging_art.gd`; every visual falls back to the old drawing
if a file is missing. Nothing here changes a rule.

| File here | Source pack / file | Used for |
|---|---|---|
| forge_reg_hammer_head.png, forge_reg_chisel.png, forge_reg_shovel_blade.png, forge_reg_tongs.png | 07_forge_states/wave2/<shape>_paint_registered.png | Cold metal of each target cell while forging (exact 14x8 cells, 32 px each) |
| forge_reg_<shape>_warming.png | 07_forge_states/wave5/<shape>-warming.png | Red-hot state, faded in by heat (450 to the material's half-speed heat) |
| forge_reg_<shape>_hot.png | 07_forge_states/wave5/<shape>-hot.png | Orange-hot state, faded in across the working band |
| forge_boughsteel_hammer_head_released.png | 07_part_place/source/boughsteel_hammer_head_released.png | Finished silhouette after Done; carried piece in the tongs |
| forge_adamantite_hammer_head_released.png | 07_part_place/source/adamantite_hammer_head_released.png | Same; its colour matches the approved half-crimson item art (assets/items/item_adamantite_hammer_head.png) |
| forge_boughsteel_shovel_blade_released.png | 07_part_place/source/boughsteel_shovel_blade_released.png | Same (updated shovel blade) |
| forge_boughsteel_chisel_released.png | 07_part_place/source/boughsteel_chisel_released.png | Same (also the chisel blank: same silhouette) |
| forge_boughsteel_tongs_released.png | 07_part_place/source/boughsteel_tongs_released.png | Same |
| forge_boughsteel_pick_head_released.png | 07_part_place/source/boughsteel_pick_head_released.png | Same (updated pick head), fitted to the crescent's traced placement, not the old stepped grid |
| forge_boughsteel_billet_released.png, forge_adamantite_billet_released.png | 07_part_place/source/billet_*_released.png | The billet in the tongs before the piece is shaped (centred display footprint, not a forging target) |
| forge_stopwatch_face.png, _face_warning.png, _needle.png, _pivot.png | 09_shared_ui/runtime/forge_stopwatch_*.png | Strain dial under the strain bar (needle = strain, warning face past the strain limit) |
| forge_stopwatch_example_000/090/180/270.png | 09_shared_ui/runtime/ | Hand reference frames only; not loaded |

Not used: 07_forge_states pickaxe_head registered/state paint (old stepped shape, not the current
crescent grid), the png/ casting candidates, 07_large_parts (reference only). The 07_part_place
runtime exports are 16 px per cell, a third of the in-game cell, so the 2x source files are used.
