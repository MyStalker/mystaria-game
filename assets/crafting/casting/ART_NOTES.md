# Casting art (Morrie, 2026-12-17 drop)

All files are candidate art for Morrie's signoff unless noted. Loaded by
`features/crafting/minigames/casting/casting_art.gd`; the minigame falls back to its code drawing
when a file is missing. No game rule reads any of these.

Source pack `01 Casting - player-facing art` (unpacked as `01_casting_player/`), copied unchanged:

| File here | Source in pack | Used for |
| --- | --- | --- |
| casting_bench.png | runtime/casting_bench.png | bench backdrop (cropped to cover, not stretched) |
| crucible_{upright,pour}_{full,half,low}.png | runtime/crucible_*.png | tongs-held crucible; pose from the flow, level from metal left |
| pour_stream.png | runtime/pour_stream.png | pour strip, spout to landing point, width by flow |
| aim_cross.png | runtime/aim_cross.png | where the tongs are heading (mouse) |
| sprue_focus_ring.png | runtime/sprue_focus_ring.png | ring on each mould's live sprue cell |
| impact_01..03.png | runtime/impact_0*.png | one-shot impact (60/90/100 ms) on touchdown and splashes |
| spill_hot.png, spill_cool.png | runtime/spill_*.png | missed / splashed / spilled metal, crossfading hot to cool |
| gauge_frame.png, gauge_fill.png | runtime/gauge_*.png | flow and heat gauges; fill cropped to the value and tinted |
| mould_billet_*.png | registered/billet_*.png | registered billet plate (10 x 3) and its four fills |
| mould_pickaxe_head_*.png | registered/pickaxe_head_*.png | see note below |

From `07 Forge - finished part placement` (`07_part_place/`), resized from `source/` (448 x 256)
to 392 x 224 so the 10 x 3 display footprint matches the 28 px cells on the bench:

| File here | Source in pack | Used for |
| --- | --- | --- |
| released_boughsteel_billet.png | source/boughsteel_billet_released.png | billet leaving the mould (red-hot, cooling) |
| released_adamantite_billet.png | source/adamantite_billet_released.png | same, Adamantite |

The released pick head uses the already-approved crescent `res://assets/ui/forging/forge_piece_pickaxe_head.png`
(not copied), placed by the forge's `piece_art_rect`.

Not imported: `registered/*_cavity_mask.png` and `*_cavity_wall.png` (the fills already carry the
exact cavity alpha), the `source/` 2x masters, and the archive pack `01_casting_moulds/` (its
registered files are byte-identical duplicates of `registered/` here).

Note on the pick head: the registered pick head plate is painted for a symmetric 10 x 4 cavity
(`...2222...` / `.23333332.` / `1233333321` / `1........1`), but the live mould is built from the
current crescent forge drawing and is 11 x 5. The plate is therefore not used as a whole; the
minigame lays the same paint cell by cell on the live cavity (billet plate rim, pick head plate face,
billet fills). If the forge shape ever matches the registered rows again, the registered plate and
fills are used automatically.
