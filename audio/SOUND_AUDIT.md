# Sound audit (2026-12-15)

Brief from Stalker: no "video game blips and boops"; sounds should feel natural, and instrument notes are welcome.

- Audited: **155 WAV files** (99 cues) in `audio/` and `features/crafting/`. Every one was synthesised by a
  numpy placeholder generator, so every one failed the brief.
- Replaced: **155**, all with CC0 recordings (Kenney, OpenGameArt, rubberduck, Ben Burnes) or CC0 orchestral
  samples (VSCO 2 CE: glockenspiel, xylophone, marimba, anvil, timpani, triangle, bell tree, log drum, claves, ratchet).
  Same file names, 44.1 kHz mono 16-bit, so cues and imports are unchanged. Licences: `audio/LICENSES.md`.
- No cue that code plays was missing a file.
- Open: nobody has listened in engine yet (judge by ear, tune `volume_db` in the cues). Some percussive clicks are a
  few dB quieter than before because real recordings have sharper peaks. `player_hurt` is a body hit with no voice.
  Combat, shop and UI events have no sounds hooked up at all (silent, not missing files).

| File | Now sounds like | Built from |
|---|---|---|
| `audio/ambience/cave_ambience_loop.wav` | dripping basement and water drops (seamless 24 s loop) | OGA Dripping water loop (qubodup); OGA Object Dropping into Water (angeloyazar) |
| `audio/sfx/cave_in_1.wav` | recorded cave-in / earthquake with rocks breaking | OGA Cave In (StarNinjas) |
| `audio/sfx/cave_in_2.wav` | recorded cave-in / earthquake with rocks breaking | rubberduck stones_03; rubberduck bfh1_breaking_02; OGA Earthquake and Open sesame (mieki256) |
| `audio/sfx/footstep_sprint_1.wav` | quicker steps on concrete | Kenney footstep_concrete_000 |
| `audio/sfx/footstep_sprint_2.wav` | quicker steps on concrete | Kenney footstep_concrete_001 |
| `audio/sfx/footstep_sprint_3.wav` | quicker steps on concrete | Kenney footstep_concrete_002 |
| `audio/sfx/footstep_sprint_4.wav` | quicker steps on concrete | Kenney footstep_concrete_003 |
| `audio/sfx/footstep_walk_1.wav` | boot on stone | OGA Fantozzi's Footsteps (qubodup) |
| `audio/sfx/footstep_walk_2.wav` | boot on stone | OGA Fantozzi's Footsteps (qubodup) |
| `audio/sfx/footstep_walk_3.wav` | boot on stone | OGA Fantozzi's Footsteps (qubodup) |
| `audio/sfx/footstep_walk_4.wav` | boot on stone | OGA Fantozzi's Footsteps (qubodup) |
| `audio/sfx/impact_hard_1.wav` | pick on rock with a metal ping | Kenney impactMining_003; OGA 31 pings and metal filing sounds (bart) |
| `audio/sfx/impact_hard_2.wav` | pick on rock with a metal ping | Kenney impactMining_004; OGA 31 pings and metal filing sounds (bart) |
| `audio/sfx/impact_hard_3.wav` | pick on rock with a metal ping | Kenney impactMining_001; OGA 31 pings and metal filing sounds (bart) |
| `audio/sfx/impact_ore_1.wav` | pick on rock with a glockenspiel note | Kenney impactMining_002; VSCO glockenspiel G6 |
| `audio/sfx/impact_ore_2.wav` | pick on rock with a glockenspiel note | Kenney impactMining_000; VSCO glockenspiel C7 |
| `audio/sfx/impact_ore_3.wav` | pick on rock with a glockenspiel note | Kenney impactMining_004; VSCO glockenspiel C7; VSCO glockenspiel G6 |
| `audio/sfx/impact_soft_1.wav` | soft dull thump | Kenney impactSoft_medium_000 |
| `audio/sfx/impact_soft_2.wav` | soft dull thump | Kenney impactSoft_medium_001 |
| `audio/sfx/impact_soft_3.wav` | soft dull thump | Kenney impactSoft_medium_002 |
| `audio/sfx/impact_stone_1.wav` | pick on rock | Kenney impactMining_000 |
| `audio/sfx/impact_stone_2.wav` | pick on rock | Kenney impactMining_001 |
| `audio/sfx/impact_stone_3.wav` | pick on rock | Kenney impactMining_002 |
| `audio/sfx/pickaxe_swing_1.wav` | airy swish | Ben Burnes Swish 1 |
| `audio/sfx/pickaxe_swing_2.wav` | airy swish | Ben Burnes Swish 2 |
| `audio/sfx/player_hurt_1.wav` | body punch with cloth (no voice) | Kenney impactPunch_medium_000; Kenney cloth1 |
| `audio/sfx/player_hurt_2.wav` | body punch with cloth (no voice) | Kenney impactPunch_medium_002; Kenney cloth2 |
| `audio/sfx/prospect_faint.wav` | one glockenspiel note G5 | VSCO glockenspiel G5 |
| `audio/sfx/prospect_moderate.wav` | glockenspiel G5, E6 | VSCO glockenspiel C6; VSCO glockenspiel G5 |
| `audio/sfx/prospect_negative.wav` | low log drum and marimba | VSCO LogDrumLo MedM v2 rr1; VSCO marimba C2 |
| `audio/sfx/prospect_strong.wav` | glockenspiel G5, E6, C7 | VSCO glockenspiel C6; VSCO glockenspiel C7; VSCO glockenspiel G5 |
| `audio/sfx/resource_collect.wav` | two xylophone notes G5 to C6 | VSCO xylophone C6; VSCO xylophone G5 |
| `audio/sfx/structure_rumble_loop.wav` | earthquake rumble, timpani roll, wood groan, pebbles (seamless 4 s loop) | rubberduck stones_03; OGA Earthquake and Open sesame (mieki256); OGA Tree Creaking (AntumDeluge); VSCO Timpani1 Roll v3 rr1 |
| `audio/sfx/support_place.wav` | heavy wood knock then plank | Kenney impactPlank_medium_000; Kenney impactWood_heavy_000 |
| `audio/sfx/support_remove.wav` | wood creak then knock | Kenney impactWood_medium_001; Kenney creak1 |
| `audio/sfx/terrain_break_1.wav` | rock breaking and pebbles falling | rubberduck stones_01; OGA Breaking Rock (themightyglider) |
| `audio/sfx/terrain_break_2.wav` | rock breaking and pebbles falling | rubberduck stones_02; rubberduck bfh1_breaking_01 |
| `audio/sfx/tool_exhausted.wav` | dull metal plate clunk | Kenney impactPlate_heavy_000 |
| `crafting/audio/sfx/craft_assemble.wav` | two wood knocks | Kenney impactWood_medium_000; Kenney impactWood_medium_002 |
| `crafting/audio/sfx/craft_assemble_hit.wav` | wood knock with light metal | Kenney impactMetal_light_000; Kenney impactWood_light_001 |
| `crafting/audio/sfx/craft_grade_a.wav` | glockenspiel C6 E6 G6 | VSCO glockenspiel C6; VSCO glockenspiel G6 |
| `crafting/audio/sfx/craft_grade_b.wav` | glockenspiel G5 C6 | VSCO glockenspiel C6; VSCO glockenspiel G5 |
| `crafting/audio/sfx/craft_grade_c.wav` | marimba G4 down to C4 | VSCO marimba C4; VSCO marimba G4 |
| `crafting/audio/sfx/craft_grade_f.wav` | marimba F3 down to C2 with log drum | VSCO LogDrumLo MedM v1 rr1; VSCO marimba C2; VSCO marimba F3 |
| `crafting/audio/sfx/craft_grade_s.wav` | glockenspiel C6 E6 G6 C7 with triangle | VSCO Triangle3-Hit v1 rr2; VSCO glockenspiel C6; VSCO glockenspiel C7; VSCO glockenspiel G6 |
| `crafting/audio/sfx/craft_open.wav` | leather handling | Kenney handleSmallLeather |
| `crafting/audio/sfx/craft_record.wav` | glockenspiel pentatonic run | VSCO glock fx up pentatonic med 01 |
| `crafting/audio/sfx/craft_standin_done.wav` | triangle | VSCO Triangle3-Hit v1 rr1 |
| `crafting/audio/sfx/craft_step_start.wav` | blacksmith's hammer tap | OGA Blacksmith's Hammer (VishwaJai) |
| `crafting/audio/sfx/craft_tool_break.wav` | wood snapping and metal falling | rubberduck metal_falling_01; rubberduck wood_breaking_01 |
| `crafting/audio/sfx/craft_tool_swap.wav` | belt and handle | Kenney beltHandle2 |
| `crafting/audio/sfx/craft_transmute.wav` | bell tree with glockenspiel run | VSCO BellTree Stroke1 v1; VSCO glock fx up chromatic fast 01 |
| `crafting/alloying/cues/alloy_pour_1.wav` | stones poured | rubberduck stones_01 |
| `crafting/alloying/cues/alloy_pour_2.wav` | stones poured | rubberduck stones_02 |
| `crafting/alloying/cues/alloy_spoil_1.wav` | heavy thud with steam | Kenney impactSoft_heavy_000; OGA Steam release sounds (bart) |
| `crafting/alloying/cues/alloy_stir_1.wav` | thick mud stir | rubberduck mud_02 |
| `crafting/alloying/cues/alloy_stir_2.wav` | thick mud stir | rubberduck mud_03 |
| `crafting/alloying/cues/alloy_tip_1.wav` | metal pot and mud slop | Kenney metalPot1; rubberduck mud_05 |
| `crafting/carving/cues/carve_chisel_1.wav` | small wood cuts | OGA Woodcutting (fvcalderan) |
| `crafting/carving/cues/carve_chisel_2.wav` | small wood cuts | OGA Woodcutting (fvcalderan) |
| `crafting/carving/cues/carve_chisel_3.wav` | small wood cuts | OGA Woodcutting (fvcalderan) |
| `crafting/carving/cues/carve_chunk_1.wav` | wood chunk falling | rubberduck wood_falling_01 |
| `crafting/carving/cues/carve_chunk_2.wav` | wood chunk falling | rubberduck wood_falling_02 |
| `crafting/carving/cues/carve_file_1.wav` | metal filing stroke | OGA 31 pings and metal filing sounds (bart) |
| `crafting/carving/cues/carve_file_2.wav` | metal filing stroke | OGA 31 pings and metal filing sounds (bart) |
| `crafting/carving/cues/carve_file_3.wav` | metal filing stroke | OGA 31 pings and metal filing sounds (bart) |
| `crafting/carving/cues/carve_saw_1.wav` | saw stroke on wood | OGA Saw or Wood Impact (StarNinjas) |
| `crafting/carving/cues/carve_saw_2.wav` | saw stroke on wood | OGA Saw or Wood Impact (StarNinjas) |
| `crafting/carving/cues/carve_saw_3.wav` | saw stroke on wood | OGA Saw or Wood Impact (StarNinjas) |
| `crafting/carving/cues/carve_select_1.wav` | claves click | VSCO Claves1 Hit v1 rr1 |
| `crafting/casting/cues/cast_done_1.wav` | metal knock, steam, glockenspiel G5 | Kenney impactMetal_medium_000; OGA Steam release sounds (bart); VSCO glockenspiel G5 |
| `crafting/casting/cues/cast_freeze_1.wav` | ice crackle with plate tap | OGA Ice breaking/shattering (IgnasD); Kenney impactPlate_light_001; OGA Steam release sounds (bart) |
| `crafting/casting/cues/cast_grip_1.wav` | metal latch | Kenney metalLatch |
| `crafting/casting/cues/cast_pour_1.wav` | bubbling glug | VSCO bubbles |
| `crafting/casting/cues/cast_pour_2.wav` | bubbling glug | VSCO bubbles |
| `crafting/casting/cues/cast_pour_3.wav` | bubbling glug | VSCO bubbles |
| `crafting/casting/cues/cast_pour_heavy_1.wav` | deep mud glug | rubberduck mud_01 |
| `crafting/casting/cues/cast_pour_heavy_2.wav` | deep mud glug | rubberduck mud_02 |
| `crafting/casting/cues/cast_pour_heavy_3.wav` | deep mud glug | rubberduck mud_08 |
| `crafting/casting/cues/cast_pour_thin_1.wav` | thin trickle of water | rubberduck loop_water_01 |
| `crafting/casting/cues/cast_pour_thin_2.wav` | thin trickle of water | rubberduck loop_water_01 |
| `crafting/casting/cues/cast_pour_thin_3.wav` | thin trickle of water | rubberduck loop_water_01 |
| `crafting/casting/cues/cast_sizzle_1.wav` | steam hiss | OGA Steam release sounds (bart) |
| `crafting/casting/cues/cast_sizzle_2.wav` | steam hiss | OGA Steam release sounds (bart) |
| `crafting/casting/cues/cast_splash_1.wav` | splash with a little steam | rubberduck splash_01; OGA Steam release sounds (bart) |
| `crafting/casting/cues/cast_splash_2.wav` | splash with a little steam | rubberduck splash_02; OGA Steam release sounds (bart) |
| `crafting/casting/cues/cast_tink_1.wav` | glockenspiel G6 | VSCO glockenspiel G6 |
| `crafting/forging/cues/forge_burn_1.wav` | steam hiss over crackle | OGA Fire Crackling (AntumDeluge); OGA Steam release sounds (bart) |
| `crafting/forging/cues/forge_chisel_1.wav` | short metal ping | OGA 31 pings and metal filing sounds (bart) |
| `crafting/forging/cues/forge_chisel_2.wav` | short metal ping | OGA 31 pings and metal filing sounds (bart) |
| `crafting/forging/cues/forge_chisel_3.wav` | short metal ping | OGA 31 pings and metal filing sounds (bart) |
| `crafting/forging/cues/forge_done_1.wav` | anvil, glockenspiel C7, triangle | VSCO Anvil Hit1 v3; VSCO Triangle3-Hit v2 rr1; VSCO glockenspiel C7 |
| `crafting/forging/cues/forge_fail_1.wav` | heavy plate and timpani | Kenney impactPlate_heavy_003; VSCO Timpani1 Hit v1 rr1 |
| `crafting/forging/cues/forge_match_chime_1.wav` | glockenspiel G5 C6 E6 G6 | VSCO glockenspiel C6; VSCO glockenspiel G5; VSCO glockenspiel G6 |
| `crafting/forging/cues/forge_miss_1.wav` | swish | OGA Swishes Sound Pack (artisticdude) |
| `crafting/forging/cues/forge_reheat_1.wav` | fire catching and crackling | OGA Catching fire (themightyglider); OGA Fire Crackling (AntumDeluge) |
| `crafting/forging/cues/forge_ring_bright_1.wav` | orchestral anvil | VSCO Anvil Hit1 v3 |
| `crafting/forging/cues/forge_ring_bright_2.wav` | orchestral anvil | VSCO Anvil Hit1 v2 |
| `crafting/forging/cues/forge_ring_bright_3.wav` | orchestral anvil | VSCO Anvil Hit1 v3 |
| `crafting/forging/cues/forge_ring_dull_1.wav` | dull metal collision | OGA 27 Metal Audio Samples (blacklodgegames); Kenney impactMetal_heavy_000 |
| `crafting/forging/cues/forge_ring_dull_2.wav` | dull metal collision | OGA 27 Metal Audio Samples (blacklodgegames); Kenney impactMetal_heavy_001 |
| `crafting/forging/cues/forge_ring_dull_3.wav` | dull metal collision | OGA 27 Metal Audio Samples (blacklodgegames); Kenney impactMetal_heavy_002 |
| `crafting/forging/cues/forge_scorch_1.wav` | short steam hiss | OGA Steam release sounds (bart) |
| `crafting/forging/cues/forge_start_1.wav` | light anvil tap | VSCO Anvil Hit1 v1 |
| `crafting/forging/cues/forge_take_out_1.wav` | metal pot / tongs | Kenney metalPot2 |
| `crafting/forging/cues/forge_thud_1.wav` | muffled heavy plate | Kenney impactPlate_heavy_001 |
| `crafting/forging/cues/forge_thud_2.wav` | muffled heavy plate | Kenney impactPlate_heavy_002 |
| `crafting/forging/cues/forge_tired_1.wav` | soft low breath-like swish | Ben Burnes Gentle Swish |
| `crafting/forging/cues/forge_tool_burn_1.wav` | flame whoosh and steam | OGA Catching fire (themightyglider); OGA Steam release sounds (bart) |
| `crafting/forging/cues/forge_tool_pick_1.wav` | metal click | Kenney metalClick |
| `crafting/pressing/cues/press_brush_1.wav` | coarse fabric brush | Ben Burnes Fabric 1 |
| `crafting/pressing/cues/press_brush_2.wav` | coarse fabric brush | Ben Burnes Fabric 2 |
| `crafting/pressing/cues/press_chip_1.wav` | light plate chip | Kenney impactPlate_light_000 |
| `crafting/pressing/cues/press_chip_2.wav` | light plate chip | Kenney impactPlate_light_001 |
| `crafting/pressing/cues/press_chip_3.wav` | light plate chip | Kenney impactPlate_light_002 |
| `crafting/pressing/cues/press_crack_1.wav` | wood cracking | Kenney impactWood_light_002; rubberduck wood_cracking_01 |
| `crafting/pressing/cues/press_crack_2.wav` | wood cracking | Kenney impactWood_light_003; rubberduck wood_cracking_02 |
| `crafting/pressing/cues/press_crack_3.wav` | wood cracking | Kenney impactWood_light_004; rubberduck wood_cracking_03 |
| `crafting/pressing/cues/press_done_1.wav` | wood thunk with glockenspiel G5 | Kenney impactWood_heavy_003; VSCO glockenspiel G5 |
| `crafting/pressing/cues/press_drop_1.wav` | stone set down | rubberduck stones_03 |
| `crafting/pressing/cues/press_drop_2.wav` | stone set down | OGA Different steps on wood, stone, leaves, gravel and mud (TinyWorlds) |
| `crafting/pressing/cues/press_pick_1.wav` | stone picked up | rubberduck item_stone_01 |
| `crafting/pressing/cues/press_pick_2.wav` | stone picked up | rubberduck item_stone_02 |
| `crafting/pressing/cues/press_refused_1.wav` | high log drum | VSCO LogDrumHi MedM v1 rr1 |
| `crafting/pressing/cues/press_screw_1.wav` | ratchet cranking | VSCO Ratchet1-Slow v1 rr1 |
| `crafting/pressing/cues/press_thud_1.wav` | heavy soft thud | Kenney impactSoft_heavy_001 |
| `crafting/pressing/cues/press_thud_2.wav` | heavy soft thud | Kenney impactSoft_heavy_002 |
| `crafting/pressing/cues/press_thunk_1.wav` | heavy wood thunk | Kenney impactPlank_medium_002; Kenney impactWood_heavy_002 |
| `crafting/quenching/cues/quench_band.wav` | glockenspiel C6 | VSCO glockenspiel C6 |
| `crafting/quenching/cues/quench_bubble_1.wav` | water bubble | rubberduck bubble_01 |
| `crafting/quenching/cues/quench_bubble_2.wav` | water bubble | rubberduck bubble_02 |
| `crafting/quenching/cues/quench_bubble_3.wav` | water bubble | rubberduck bubble_03 |
| `crafting/quenching/cues/quench_crack.wav` | glass crack with wood snap | Kenney impactGlass_medium_000; rubberduck wood_cracking_02 |
| `crafting/quenching/cues/quench_enter_air.wav` | slow swish | Ben Burnes Classic Swish 1 |
| `crafting/quenching/cues/quench_enter_oil.wav` | flame whoosh, oil bubbling, low hiss | OGA Catching fire (themightyglider); rubberduck water_boiling; OGA Steam release sounds (bart) |
| `crafting/quenching/cues/quench_enter_water.wav` | splash into hissing steam | rubberduck splash_03; OGA Steam release sounds (bart) |
| `crafting/quenching/cues/quench_lift.wav` | splash and drips | rubberduck loop_water_01; rubberduck splash_05 |
| `crafting/quenching/cues/quench_refused.wav` | high log drum | VSCO LogDrumHi MedM v2 rr1 |
| `crafting/quenching/cues/quench_select.wav` | claves click | VSCO Claves1 Hit v2 rr1 |
| `crafting/quenching/cues/quench_stir_1.wav` | water swirl | rubberduck loop_water_01 |
| `crafting/quenching/cues/quench_stir_2.wav` | water swirl | rubberduck loop_water_01 |
| `crafting/sintering/cues/sinter_done_1.wav` | metal knock with glockenspiel G5 | Kenney impactMetal_medium_001; VSCO glockenspiel G5 |
| `crafting/sintering/cues/sinter_slump_1.wav` | soft slump, mud, steam | Kenney impactSoft_medium_003; rubberduck mud_08; OGA Steam release sounds (bart) |
| `crafting/smelting/cues/smelt_ash_1.wav` | shovel scrape | OGA Shovel Sound (themightyglider) |
| `crafting/smelting/cues/smelt_ash_2.wav` | shovel scrape | OGA Digging Underground (Almitory) |
| `crafting/smelting/cues/smelt_bellows_1.wav` | air puff with leather creak | Kenney creak2; Ben Burnes Gentle Swish |
| `crafting/smelting/cues/smelt_bellows_2.wav` | air puff with leather creak | Kenney creak3; Ben Burnes Swish 2 |
| `crafting/smelting/cues/smelt_coal_1.wav` | stones with crackle | OGA Fire Crackling (AntumDeluge); rubberduck stones_01 |
| `crafting/smelting/cues/smelt_coal_2.wav` | stones with crackle | OGA Different steps on wood, stone, leaves, gravel and mud (TinyWorlds); rubberduck stones_02 |
| `crafting/smelting/cues/smelt_fail.wav` | thud, steam, timpani | Kenney impactSoft_heavy_003; OGA Steam release sounds (bart); VSCO Timpani1 Hit v3 rr2 |
| `crafting/smelting/cues/smelt_fire_low.wav` | quiet crackle | OGA Fire Crackling (AntumDeluge) |
| `crafting/smelting/cues/smelt_fire_roar_loop.wav` | fireplace roar and crackle (seamless 4 s loop) | OGA Fire Crackling (AntumDeluge); OGA Fireplace Sound loop (PagDev) |
| `crafting/smelting/cues/smelt_melt_done.wav` | boiling with glockenspiel G5 C6 | OGA boiling water loops (TinyWorlds); VSCO glockenspiel C6; VSCO glockenspiel G5 |
| `crafting/smelting/cues/smelt_overheat.wav` | steam hiss with xylophone warning C6 G5 | OGA Steam release sounds (bart); VSCO xylophone C6; VSCO xylophone G5 |
| `crafting/smelting/cues/smelt_refused.wav` | low log drum | VSCO LogDrumLo MedM v1 rr1 |
