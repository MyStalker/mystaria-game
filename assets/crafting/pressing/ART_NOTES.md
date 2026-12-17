# Pressing art

From Morrie's 2026-12-17 drop. All files are candidate exports awaiting Morrie's signoff.
Loaded by `features/crafting/minigames/pressing/pressing_art.gd`; every piece falls back to
the old code drawing when its texture is missing.

| File | Source pack / file | Used for |
| --- | --- | --- |
| press_bench.png | 02_pressing / sprites/press_bench.png | bench board under the press |
| press_die.png | 02_pressing / sprites/press_die.png | die walls and floor (drawn as three stretched pieces) |
| press_frame.png | 02_pressing / sprites/press_frame.png | press posts and beam |
| press_screw.png | 02_pressing / sprites/press_screw.png | screw, tiled above the punch |
| press_punch.png | 02_pressing / sprites/press_punch.png | punch plate |
| press_handle.png | 02_pressing / sprites/press_handle.png | cross-handle (foreshortened as it turns) |
| press_level_dash.png | 02_pressing / sprites/press_level_dash.png | average-level dash in the die |
| press_ore_bin.png | 02_pressing / sprites/press_ore_bin.png | ore crate |
| press_ore_held.png | 02_pressing / sprites/press_ore_held.png | lump held in the paw |
| tungsten_whole.png | 02_pressing / sprites/tungsten_whole.png | lump, crack <= 0.05 |
| tungsten_chipped.png | 02_chipped / runtime/tungsten_chipped.png | lump, 0.05 < crack <= 0.4 (existing thresholds) |
| tungsten_cracked.png | 02_pressing / sprites/tungsten_cracked.png | lump, crack > 0.4 |
| tungsten_falling_grain.png | 02_pressing / sprites/tungsten_falling_grain.png | falling grains |
| tungsten_powder_texture.png | 02_pressing / sprites/tungsten_powder_texture.png | loose powder columns |
| tungsten_pressed_texture.png | 02_pressing / sprites/tungsten_pressed_texture.png | pressed powder columns |
| strike_aim.png | 02_pressing / sprites/strike_aim.png | hammer aim ring |
| strike_hit.png | 02_pressing / sprites/strike_hit.png | strike flash (hit) |
| strike_miss.png | 02_pressing / sprites/strike_miss.png | strike flash (miss) |
| brush_paw_rest.png | 0205_delta / runtime/brush_paw_rest.png | brush in the paw, lifted |
| brush_paw_sweep.png | 0205_delta / runtime/brush_paw_sweep.png | brush in the paw, down and sweeping |

Not used: tungsten_crushed, press_tool_tray, press_brush (superseded by the held brush paws).
The hammer is the shared one in `../shared_tools/`.
