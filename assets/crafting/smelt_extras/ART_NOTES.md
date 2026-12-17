# Smelting extras (Morrie, December 17, 2026)

Unchanged copies from 10_smelt_extras/asset, drawn by
`features/crafting/minigames/smelting/smelting_extras_art.gd` and `smelting_view.gd`. Fire,
ash, the crucible front/rear and the approved coal textures are unchanged; each extra falls back
to the old drawing (or to nothing) when missing.

| Files | Source | Use |
|---|---|---|
| `smelt_coal_0N_{light,heavy,split}.png` | registered-cracks/ | crack stages 1 to 3 over coal texture N, same transform as the coal |
| `crucible_billet_{solid,slump,trace}.png` | billet-registered/ | the charge in the crucible as melt rises (replaces the drawn ash-lump stand-in) |
| `coal_hammer_impact.png`, `coal_ash_puff.png`, `coal_spill_puff.png` | asset/ | one-shot puffs on a damaging blow, a broken lump and spilled coal; off with reduced effects |
| `smelt_stoking_port_open.png` | asset/ | stoking port on the furnace frame, lit by the furnace shader (trial placement) |
| `smelt_guide_{aim_ring,oversize_rim,brush_direction}.png` | guides/ (`aim_ring`, `oversize_rim`, `brush_direction`) | hammer aim, heavy-coal rim and brush direction guides |

Not wired: coal fall/contact/rebound poses, the shovel_drop, coal_hover_rim and tool_pointer
guides, and the rear crucible repaint from 10_smelt_backdrop (it would replace the approved rear).
