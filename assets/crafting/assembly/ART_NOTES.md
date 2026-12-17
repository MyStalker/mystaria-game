# Assembly art

From Morrie's 2026-12-17 drop. All files are candidate exports awaiting Morrie's signoff.
Loaded by `features/crafting/minigames/assembly/assembly_art.gd`; every piece falls back to
the old code drawing when its texture is missing.

| File | Source pack / file | Used for |
| --- | --- | --- |
| assembly_backdrop.png | 03_assembly / wave4/assembly_backdrop_source.png (copied as is, 1672x941) | backdrop and bench, cover-fit |
| haft_support_block.png | 03_assembly / wave4/haft_support_block.png | support blocks either side of the hole (haft fit) |
| vice_jaw_left.png | 03_assembly / wave4/vice_jaw_left.png | vice jaw (tang fit) |
| vice_jaw_right.png | 03_assembly / wave4/vice_jaw_right.png | vice jaw (tang fit) |
| vice_screw_base.png | 03_assembly / wave4/vice_screw_base.png | vice body (tang fit) |
| ferrule_side.png | 03_assembly / wave4/ferrule_side.png, resized 1534x919 -> 192x115 (Lanczos) | ferrule on the handle's foot (tang fit) |
| wood_split_overlay.png | 03_assembly / wave4/wood_split_overlay.png | handle split, length by the existing split value |
| seating_impact_sparks.png | 03_assembly / wave4/seating_impact_sparks.png | impact flash on a blow |
| wooden_haft_side.png | 0205_delta / runtime/wooden_haft_side.png | wooden handle |
| boughsteel_crescent_assembly_head.png | 0205_delta / runtime/boughsteel_crescent_assembly_head.png | Boughsteel pickaxe head |
| boughsteel_hammer_assembly_head.png | 0205_delta / runtime/boughsteel_hammer_assembly_head.png | Boughsteel hammer head |

The Trufula haft (adamantite hammer) reuses `../carving/trufula_haft_side.png`.
The hammer is the shared one in `../shared_tools/`.
Not used: bench_front, retaining_wedge, assembly_pin, nectar_root_seal (no game state for them).
