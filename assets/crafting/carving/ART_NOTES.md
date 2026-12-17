# Carving art

From Morrie's 2026-12-17 drop. All files are candidate exports awaiting Morrie's signoff.
Loaded by `features/crafting/minigames/carving/carving_art.gd`; every piece falls back to
the old code drawing when its texture is missing. Faces are sampled per cell over the
existing 120x30 stock grid, so hit testing is unchanged.

| File | Source pack / file | Used for |
| --- | --- | --- |
| log_side.png | 04_carving_runtime / runtime/log_side.png | waste stock, side face |
| log_top.png | 04_carving_runtime / runtime/log_top.png | waste stock, top face |
| log_end.png | 04_carving_runtime / runtime/log_end.png | end-grain face indicator |
| trufula_haft_side.png | 04_carving_runtime / runtime/trufula_haft_side.png | shape cells, side face (also the assembly Trufula haft) |
| trufula_haft_top.png | 04_carving_runtime / runtime/trufula_haft_top.png | shape cells, top face |
| trufula_haft_review.png | 04_carving_runtime / runtime/trufula_haft_review.png | "How it should look" in review |
| chips_bark.png | 04_carving_runtime / runtime/chips_bark.png | bark chip particles |
| chips_curl.png | 04_carving_runtime / runtime/chips_curl.png | curl particles |
| chips_slivers.png | 04_carving_runtime / runtime/chips_slivers.png | small chip particles |
| woodworking_surface.png | 04_carving_runtime / runtime/woodworking_surface.png | bench under the work |
| button_normal.png | 04_carving_runtime / runtime/button_normal.png | tool bar plate |
| button_hover.png | 04_carving_runtime / runtime/button_hover.png | tool bar plate, hover |
| button_selected.png | 04_carving_runtime / runtime/button_selected.png | tool bar plate, active tool |
| button_disabled.png | 04_carving_runtime / runtime/button_disabled.png | tool bar plate, broken / none at hand |
| keycap.png | 04_carving_runtime / runtime/keycap.png | hotkey badge (number stays live text) |
| wear_frame.png | 04_carving_runtime / runtime/wear_frame.png | frame round the wear bar |
| tool_saw.png | 04_carving_runtime / runtime/tool_saw.png | tool bar icon fallback |
| tool_chisel.png | 04_carving_runtime / runtime/tool_chisel.png | tool bar icon fallback |
| tool_file.png | 04_carving_runtime / runtime/tool_file.png | tool bar icon fallback |
| carving_saw_paw.png | 0205_delta / runtime/carving_saw_paw.png | saw in the paw |
| carving_chisel_paw.png | 0205_delta / runtime/carving_chisel_paw.png | chisel in the paw |
| carving_file_paw.png | 0205_delta / runtime/carving_file_paw.png | file in the paw |
