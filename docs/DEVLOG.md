# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

---

## 2026-12-16: Fire plume and D-scale art on by default

Stalker: enable both by default instead of behind flags.

- `SmeltingFxTuning.plume_enabled` is now true; `--fire-plume` is gone.
- D-scale art and spacing are on; `--d-art`, `--d-spacing` and `--d-scale` are gone.
  `DScaleDemo.art_override` / `spacing_override` remain for tests and captures
  (`capture_d_scale.tscn -- --spacing-off` for the 32-unit comparison shots).
- Hub and practice room now draw the painted floor, walls and trim with the D art and spacing
  (`CaveArtFeature.ROOM_KINDS`).
- Fixed hard-edged dark squares at wall corners and ledges: `LightOccluderField` no longer puts
  occluders on the visible wall ring, only on the rock behind it. Tradeoff: light now passes
  one-cell-thick walls visually (sight and lit-cell rules are unchanged).

---

## 2026-12-16: Coal veins fitted to the wall, D-scale art test

Branch `claude/d-scale-coal`, from `claude/ui-cave-combined`. Stalker: "proceed with the coal and
D scale art."

- **Coal veins** (Morrie's coal vein rendering decision): one seeded vein per wall row, fitted to
  the painted face with feathered, tapered ends; shared across cells and across stone-to-dirt;
  mining clears one section and re-rolls nothing; coal in dirt gets a dirt face. Godot only, no
  new art. Collision, drops, generation, lighting and fog unchanged.
- **D-scale test** behind `--d-art`, `--d-spacing`, `--d-scale` (see `docs/CAVE_ART.md`). Off by
  default; TILE_SIZE stays 32.
- Verified: `test_cave_ore_face.gd` (7), `test_d_scale.gd` (4), full headless suite; captures
  under Xvfb (OpenGL) at 1920x1080 gameplay zoom.
- Known issues: actors are never hidden behind a wall in this wall style; fixed lights and props
  grow with the world under D spacing; only Rascal and the runt have D art; the T06 band's warm
  host flecks are faded out, so a coal-only band from Morrie would read cleaner.

---

## 2026-12-15: Walkable painted cave (demo v0)

Branch `claude/cave-walkaround`, from `claude/project-thread-o65wi5`. Stalker approved Morrie's
cave environment handoff; this puts that art into the existing underground cave.

- **Painted cave** (`features/cave_art/`): ground, rock tops and wall faces painted from Terrain
  01/02 with a stone-to-earth blend; seeded dressing: damp alcove with pool, worked tunnel with
  collapsed shaft, kobold camp, one set of approved P06 remains; wall torch and exit lantern with
  flickering, shadowed light; painted exit frame. Details in `docs/CAVE_ART.md`.
- Terrain, collision, digging, pathing, controls and the exit are unchanged (checked by
  `tests/unit/test_cave_art.gd`). `--classic-cave` shows the old tiles, `--peaceful` turns off
  wandering enemies.
- Verified: full headless test suite; screenshots of seeds 12345 and 777 under Xvfb (OpenGL).
  Not yet run on Windows; the export preset now ships the art manifest JSON.
- Known issues: short earth/stone wall runs switch hard, no outer-corner art, props have no
  collision, remembered areas show live art.

---

## 2026-12-15: Natural sounds replace every synthesised placeholder

Branch `claude/project-thread-o65wi5`. Stalker's brief: no game blips and boops; natural sounds,
instrument notes welcome.

- **All 155 WAVs replaced** (99 cues, mining and every crafting screen) with CC0 recordings
  (Kenney, OpenGameArt authors, rubberduck, Ben Burnes) and CC0 orchestral samples (VSCO 2 CE:
  glockenspiel, xylophone, marimba, anvil, timpani, triangle, bell tree, log drum, claves, ratchet).
  Same names and format (44.1 kHz mono 16-bit), level-matched to the old files, loops crossfaded
  seamlessly, so no cue, import or code changed.
- Records: `audio/LICENSES.md` (sources, authors, links), `audio/SOUND_AUDIT.md` (one line per file),
  `audio/tools/build_natural_audio.py` (every trim, layer and pitch shift). The ten placeholder
  generator scripts are removed so nothing can overwrite the new sounds.
- Untested in engine (no Godot in the build container); the files pass the checks
  `tests/unit/test_audio.gd` makes (length over 0.05 s, loops still forward). Needs a listen.
- Open: combat, shop and UI events still have no sounds; `player_hurt` is a body hit, no voice.

---

## 2026-12-13: Rascal's attic (illustrated smithy) and the painted smelting furnace

Branch `claude/project-thread-ur66rk`, on the smithing expansion base (`claude/project-thread-ydjqln`).
Art: Quill's attic interaction pack and smelting furnace pilot (approved). Mechanics unchanged.

- **Reusable illustrated interiors** (`features/interiors/`, README there). An `InteriorDef`
  (`data/interiors/*.tres`) names the art per variant, the usable objects (mask + signed distance
  map per variant), environmental lights and the glow settings. `InteriorView` shows it: one
  transform for art, masks and cursor (cover within 8 % of the art's shape, else letterbox);
  `InteriorHitMap` picks at most one object (direct hit wins, else the nearest outline within
  100 px; past the distance map's 64 px range an exact outline distance; hysteresis 14 px between
  neighbours); `interior_glow.gdshader` draws a rim and soft halo round the outline, times a
  140 px spotlight on the cursor (widened by the depth when the cursor is deep inside a big
  object, so its nearest edge lights), plus a faint warm wash on the object. Fades 120 / 180 ms;
  click: 200 ms flare of the whole silhouette, then a 300 ms fade into the destination, once;
  right click / Esc / B cancels during either. Keyboard and controller: arrows or d-pad move focus
  spatially, Enter / Space / E / A use it (Tab stays the pack key). Environmental lights
  (`InteriorLightLayer`) are separate from the cursor glow. `lighting/lit_art.gdshader` lights
  painted layers through a light-response map (the furnace).
- **Reduced effects** (new pause-menu switch, `AccessibilitySettings`, saved to
  `user://accessibility.cfg`): static thin outline, near-instant fades, short flare.
- **Rascal's attic.** E at the workshop now climbs into the attic (layer 9, under the HUD; the
  hotbar, minimap, quest tracker and hints fold away, vitals stay). Furnace and bellows, casting
  table, anvil and quench barrel open the existing crafting screen; closing it returns to the
  attic. Bed: the home rest. Chest: Rascal's pack (opens over the room). Trapdoor or Esc: back
  down. Mirror and lantern are decoration. Day / night art with matching masks; no game clock
  exists yet, so N switches it (test). The night lantern's light is painted in, so its
  environmental light is defined but off (no double lighting).
- **Smelting furnace art.** The painted pack replaces the shape-drawn furnace body: chamber and
  fuel-bed backs and the frame behind the simulation, divider and lip over the coal and ash, the
  interface on top. The fire bed keeps its proportions inside the painted fuel bed, on its floor;
  the crucible sits in the painted upper chamber; the bellows nozzle meets the painted inlet.
  Firelight: four lights through the pack's response map, tinted by the fire colour, scaled by
  its strength, the two bed lights by how much heat each half of the bed holds. Bellows,
  crucible, coal, ash, flames, shovel and brush stay shape-drawn until their art exists.
  `SmeltingView.furnace_art_enabled = false` restores the old furnace.
- Captures: `tests/capture_attic.tscn` (`--at`, `--focus`, `--flare`, `--reduced`, `--overlay`,
  `--variant`), `tests/capture_attic_world.tscn`.
- Verified: new `test_interiors.gd` (18) and `test_smelting_furnace_art.gd` (4, including the
  same bot scoring identically with and without the art); full suite in the PR.
- Known limits: masks are the pack's hand traces (checked by overlay at 1080p, day and night;
  no glow spill onto unrelated surfaces seen); the quench barrel reads
  empty (no water layer); bed upgrades need separate furniture art; the painted attic furnace is
  not a simulation asset (the minigame uses the front-facing pack).

## 2026-12-12: Thick casting metal, 98 % accuracy for S, turning assembly hammer

Branch `claude/project-thread-3uxs7u` (PR 40), from Stalker's next playtest.

- **Cast.** `spread_rate` 10 → 5, and a new `spread_keep_share` 0.85: a cell only gives up the
  metal above 85 % of its depth, so very little runs from the poured square into its neighbours.
  Holding the crucible still now fills one square and spills. To keep cell-by-cell pouring
  possible: `freeze_seconds` 40 → 75, cast par 28 → 60 s (two billets) and 14 → 24 s (pick head).
  The perfect script still gets S with the C kit. The typical script with the C kit (swaying
  crucible) runs dry nearly every time on two billets; with the S kit on the S forge it averages
  91.
- **S needs 98 % accuracy** (precision) in casting and quenching (`s_min_precision`), on top of
  the S score; below it the step is capped at A. Quench: every part in the green now scores full
  marks (`score_at_target_edge` 1.0), so accuracy is how much of the head is in the green: about
  one part in the yellow is still allowed.
- **Assembly.** The hammer rides an arc around the handle's pivot and tilts as you move it (its own
  tilt is drawn 3× the angle, `hammer_tilt_visual`).
- Verified: see PR 40 for the full-suite count.

## 2026-12-12: Casting flow, forge and quench speed

Branch `claude/project-thread-3uxs7u`, on top of the combined build with the Lanternwood font (PR 37).

- **Cast.** The metal is thicker: `spread_rate` 30 → 10, so a cell fills mainly when the stream
  is poured right into it, and the stream has to be moved over the mould. To make that possible,
  `freeze_seconds` 30 → 40 and cast par 12 → 28 s (two billets) and 7 → 14 s (pick head). The
  typical script now moves the stream like the perfect one, with aim error and a greedy pour.
  With the C kit it averages 73 (B), with the S kit on the S forge 89 (A).
- **Forge.** Par 40 → 52 s (about 30 % more time for an S).
- **Quench.** Par ×1.3 (pickaxe and chisel 20 → 26 s, hammer 8 → 10.4 s). An S now allows up
  to 10 % of the parts outside the green (`s_off_green_share`); more than that caps it at A.
- Verified: full suite (Linux, Godot 4.7.2 headless), 556 passed, 0 failed.

## 2026-12-12: Lanternwood display font and combined build

Branch `claude/project-thread-mcgoci`: PR 32 + PR 33 (facing) + PR 36 (hotbar, which includes
PR 34) + PR 35 (blacksmithing tuning), merged together, plus the final display face.

- Lanternwood (Stalker's approved artwork) replaces the Cinzel placeholder in
  `UiTokens.FONT_DISPLAY`; Cinzel is removed. The .ttf was traced from the raster handoff with
  `assets/fonts/tools/build_lanternwood.py` (upsample, smooth, potrace, normalise to cap 700 /
  x-height 513 on a 1000 em). 193 glyphs: A-Z, a-z, tabular 0-9 (one 600-unit advance),
  punctuation, symbols, the accented Latin set (accents composed onto the main letters where they
  separate cleanly; ÅÆÇØŒ æçøœ traced whole), constructed straight quotes, degree, middle dot,
  .notdef, and the silver mark at U+E000 (`UiTokens.SILVER_GLYPH`, not wired to prices yet).
  Basic kerning (AV, LT, To, Y., ...) in GPOS.
- The display face falls back to Alegreya for anything it lacks (`$`, backtick, other scripts).
- Licence: the face is the project's own (`assets/fonts/Lanternwood-LICENSE.txt`), not OFL.
- Merge: only `docs/DEVLOG.md` conflicted (both entries kept).
- Open: spacing and kerning are a first pass from heuristics; the source letters are about 45 px
  tall, so outlines are smoothed rather than redrawn.

## 2026-12-12: Unified hotbar (BG3 model) with rebindable keys

Branch `claude/project-thread-jbmi9o`, on top of the inventory polish (PR 34).

- One hotbar for the overworld and combat (`HudHotbar`, native 1080p, bottom centre): hands panel
  (main hand = the tool in hand, off hand empty for now), tabs, 2 rows x 12 slots. Out of combat
  the Tools tab holds every carried tool (the old `HudToolBar` is gone). Combat closes the Tools
  tab and opens the Combat tab with all eight actions, the pips, Cancel and End Turn; ending combat
  switches back. Wakecraft is in both and empty. Tabs are data (`HotbarLayout.TABS`).
- Rearranging: drag any slot onto another (swap). Usable items (consumables and placeables) dragged
  from the pack or Shimmer become item buttons with the item's own art and count; dragging one off
  the bar removes it. Actions and tools can't be removed, only moved.
- Keys: slots own their keys by position. Defaults 1-9, 0 on the top row, Space on End Turn.
  The Keys button opens the hotbar menu: Rebind keys (closes the menu; point at a button and press a
  key to add it; several keys per button; Esc clears the pointed-at button; Esc with nothing
  pointed at, or Done, finishes), Reset keys, Reset layout. A key on two buttons is warned about in
  the banner, with orange key plates, and with a hint when pressed (the first button wins). Binding
  a key that is also a game control (E, Tab...) adds a note. Saved to `user://hotbar.cfg`.
- Item costs: using an item in combat costs 1 action, +1 unless it is in the Shimmer (or on the
  bandolier, not designed yet). The +1 shows as a grey pip on the button and in the tooltip. Capture
  now follows the same rule: a rope in the Shimmer makes it cost 1 instead of 2.
- Tooltips: actions (cost, what it does, why it's unavailable, keys), tools (durability, in hand),
  items (effect, count, where it is and what it costs to take out, keys), empty slots.
- Placeholder items for testing: `trail_bread` (+35 food) and `healing_draught` (+40 health), with
  `ItemDef.use_effects`. The hub pantry tops them up to 3 and 2.
- Removed the `tool_1..3` and `end_turn` input actions: the hotbar runs bound keys itself.
- Assumptions: the bandolier is a second quick-access set beside the Shimmer (hook:
  `HotbarItems.quick_access`); keys belong to slot positions like BG3, so a key keeps its slot when
  the slot's contents change tabs.
- Verified: new `tests/unit/test_hotbar.gd` (9 tests); updated HUD / combat tests; full suite (see
  the PR); screenshots with `tests/capture_hotbar.tscn`.

---

## 2026-12-12: Inventory, weight and XP polish

Branch `claude/project-thread-h3cmzm`, on top of the final combined build (PR 32).

- Frames: the watercolor wash no longer shows outside the gold border (it was drawn to the canvas
  edge while the gold line sits 2 to 20 px inside it). `UiTheme` pulls the wash in with negative
  expand margins, so every MainFrame and HudFrame window is fixed at once.
- Tabs and buttons: each state's art paints its body at slightly different bounds (the selected tab
  is 7 px narrower). Padding is now measured per state from the texture's alpha
  (`UiTheme.body_pad`), so a tab no longer changes size when selected.
- Drag and drop: `UiItemSlot` is a drag source and drop target through Godot's own drag and drop,
  with `ItemDragData` as the payload, a see-through drag ghost and valid / danger drop highlights.
  `Inventory.transfer_to_slot` moves, tops up or swaps, honouring Shimmer stack limits. The hotbar
  can accept the same drags (`ItemDragData.is_usable()` marks potions, food and placeables).
- Equip and stow: right-click (or drag) takes a tool from the pack or Shimmer into Rascal's hands,
  or stows a carried tool in the pack. Stowed tools keep their instance (durability, grade).
  Crafted Boughsteel pickaxes are equipped the same way. Refused during combat. Repairs reach
  stowed tools; combat no longer adds a second sword when the first is stowed.
- Weight: `CarryLoad` totals the pack and carried tools (the Shimmer is weightless) against a
  capacity from STR, END, DEX and INT, and gives the encumbrance tier. `InventoryFeature` applies
  it: burdened sprinting costs more, overloaded is slower with no sprint, straining is slower
  still, and above 150% mining and ground pickups stop (`Inventory.collect`). Unit weights now
  follow `INVENTORY_DESIGN.md`.
- `UiWeightBar`: tier name and colour, carried / capacity, ticks at 75 / 100 / 125%, a tooltip with
  every tier, and a preview of the change while hovering or dragging (into the Shimmer is
  weightless). In the pack window and, compact, in the HUD pack panel.
- XP: `XpTracks` puts combat XP, mining and blacksmithing in one shape; `UiXpBar` shows any of them
  (badge with level, bar, numbers). New Character page in the pack window; `HudXpFeed` pops a slim
  bar up under the minimap whenever a track gains XP. Mining levels use a provisional curve.
- Display font: Cinzel (OFL) as a placeholder in `UiTokens.FONT_DISPLAY`, one path to swap. Used for
  the pack title, character stats, XP bars and the bounty (quest) panel.
- Verified: new `tests/unit/test_inventory_ui.gd`; full suite (see the PR); screenshots with
  `tests/capture_inventory.tscn` at 1080p. Untested: real hardware, real mouse drags by hand
  (drags are tested through the drag API, not a physical mouse).
- Open: off-hand gear and the other equipment slots don't exist yet (the off hand is an outline);
  the water reservoir still shows kg; bag capacity and unlimited pack slots are not done.

## 2026-12-12: Blacksmithing tuning and forge tiers

Branch `claude/project-thread-3uxs7u`, on top of the final combined build (PR 32). Stalker's
playtest notes of 2026-12-12.

- **Forge tiers.** The forge is one bought station (item `forge`, never crafted) whose grade sets
  every station's tier: C, B, A, S. The A forge is the old starting tuning. A new tier value,
  `tolerance` (C 0.70, B 0.85, A 1.00, S 1.20), widens or narrows every minigame's forgiving
  zones (`CraftMinigameContext.tolerance()`). Bought at Mel's stall (C 150 to S 600 silver), it
  installs at once; only better forges are offered. Test panel: one Forge row.
- **Quench.** An S needs every part in the green; anything outside caps the step at A. Half (or
  more) green with the rest in the yellow is at least an A. Green parts score 0.95 to 1.00.
  Minigames can now set `grade_floor` / `grade_cap` on their result. Shift locks the head's angle
  only; it still moves with the mouse.
- **Forge S check.** The perfect script reached S (20 s of a 30 s par), but a script with human aim
  and half a second of thought per blow needed about 40 s even with the S kit, so S was out of
  reach for people. Forge par is now 40 s on every recipe; that script now gets S with the S kit
  and A to high B with the C kit. New test: `test_a_skilled_player_can_reach_s`.
- **Cast.** `spare_metal_share` 0.4 → 0: the crucible holds exactly what the moulds need, so any
  metal splashed, spilled or missed is metal a mould will lack, and it can run dry (an F if a
  mould is under 80 %). Typical-script averages with the C kit dropped a lot (billets 9, pick head
  61); S kit 76 / 83. One value to soften if it is too hard.
- **Assemble.** Every blow bends the handle a little (less as it goes home). Move the hammer
  (mouse, or A and D) square over the leaning handle's top: a square blow in the green straightens
  it; landing beyond the top overcorrects past straight, landing short leans it further. A green
  or orange dot shows if the hammer is square. Placeholder swing-down (motion streaks, no frames)
  and a new hit sound, `craft_assemble_hit`.
- Verified: full suite (Linux, Godot 4.7.2 headless), 518 passed, 0 failed. Untested: Windows
  hardware, and how the exact-metal cast feels to a person.

## 2026-12-12: Final combined build with the combat UI pack

Branch `claude/project-thread-o855k8`: the combined build plus the UI pilot (PR 26), casting into
the pick head mould (27), the assembly step (28), playtest fixes (29), forgiving quenching (30) and
the forging charge bar (31), with the combat UI + inventory pack 1.1 on top. Full write-up:
`docs/combat_ui_pack/INTEGRATION_REPORT.md`.

- Hotbar: icon action slots with live cost pips and names, Cancel slot, painted action / offensive
  pips with a static preview state, round End Turn, divider textures.
- Initiative row: layered portraits (question-mark placeholders under stable ids), party / enemy
  frames, current-turn overlay, state badges. `EnemyDef.portrait` added (asset id).
- Minimalist bars with symbols and live numbers; Shimmer fill for the Guard; sprint overlay over
  mana. The pilot's mirrored-frame workaround is gone (the new frame is closed).
- Eight item icons (rope, wooden support, sword, basic pickaxe, prospector, Trufula root, coal,
  Adamantite) in the hotbar, pack, tooltips and prospector symbols.
- d20 mark in the combat log; hit chance plate over targets.
- Verified: new `test_combat_ui_pack.gd`; full suite (see PR); screenshots at 720p, 1080p, 1440p.
  Untested: real hardware.
- Merge notes: `docs/CRAFTING_TUNING.md` pickaxe row combines the casting route (27) with the
  assembly par time (28); dev log entries from both sides kept.

## 2026-12-11: UI pilot integration (1920x1080, shared theme, pack window)

Branch `claude/project-thread-xvl8ii`, on top of the combined build. Full write-up, asset findings
and processing decisions: `docs/ui_pilot/INTEGRATION_REPORT.md`.

- Base layout 1920x1080 (approved in UI_REFERENCE_DIRECTION.md); window opens at 1600x900. The camera
  zooms by 1.5 so world framing is unchanged; tiles and simulation untouched.
- Screens not yet reskinned keep their 1280x720 layout inside `LegacyUiRoot` (scaled to fit).
- Shared `UiTheme` built from the pilot art; Alegreya + Source Sans 3 bundled with OFL notices.
- Pack window (Tab) rebuilt in the new style; survival bars use the painted bars; UI pilot preview
  in F10 > Actions > Interface.
- Verified: unit tests (see PR); renders at 720p, 900p, 1080p, 16:10, ultrawide and 1440p on a
  software renderer. Untested: performance on real hardware.
- Deviation: none from approved design. The pack grid still shows the prototype's slot capacity
  (the weight-limited inventory is not built yet); nothing in the art fixes a capacity.


## 2026-12-11: Combined build, playtest fixes (Stalker)

### Changed
- **Overworld attacks that connect always hit** (`CombatConfig.overworld_attacks_always_hit`, on).
  A sword swing that reaches an enemy, a hunter arrow that reaches Rascal and an arrow that touches
  another creature hit regardless of the d20; the roll still decides a natural 20 critical. Tactical
  attacks still roll normally.
- **Mel's stall sells rope**: 2 silver each, never runs out, not bought back (price provisional;
  restraint pricing is still open in the design). Same rope item that Capture uses.
- **Incapacitated enemies stay upright and pulse red** (they can still attack) instead of lying down.
  Dead enemies still lie with a red cross; captives stand bound.

### Tested
- Full suite (Linux, Godot 4.7.2 headless): **475 passed, 0 failed**, no script errors. New:
  `test_overworld_swing_that_connects_always_hits` (natural 2 still hits),
  `test_miss_does_not_start_combat_when_rolls_decide` (option off), `test_mel_sells_rope_for_captures`,
  `test_incapacitated_enemy_pulses_red_upright`.

## 2026-12-11: Forging: hold-to-charge hammer, wider sway, faster reheat

Branch `claude/forging-charge-1797014929`, on top of the combined build (`claude/project-thread-z0n5m0`).
Only forging changed (plus one shared class), following Stalker's second playtest.

### What changed
- **Hold to charge.** The timing ring is gone. Hold the left mouse button and a charge bar under
  the cursor fills (0.6 s for a standard hammer, 0.5 light, 0.8 heavy). Let go in the green sweet
  spot (centre 75 %, half-width 0.10 with a High anvil down to 0.06 with a Low one) for a full
  blow; earlier carries less power. Past the sweet spot the hammer rattles: the landing point
  jumps to a new random spot every 0.03 s, up to 0.6 cells at a full bar. Power is not lost by
  overcharging, only aim.
- **Shared `CraftHammerCharge`** (`features/crafting/minigame/craft_hammer_charge.gd`) holds the
  charge, sweet spot and rattle on the minigame clock, with its own tests. The assembly thread is
  using the same class.
- **Wider figure 8:** C 1.2 cells (twice the old C), B 0.6 (the old C), A 0.3, S none. Set per
  grade in `forging.tres` (`sway_cells_c` / `_b` / `_a`).
- **Heat rises twice as fast:** reheat through the band takes 1 s High / 1.25 s Low (was 2 / 2.5).
- **Forge starts from the cast pick head.** When the step's input is a casting (casting PR 27's
  `boughsteel_pick_head_casting`), the workpiece starts in the target shape: thick body heavy,
  edges short, more even for a better casting grade, same total metal as a billet. Even the best
  casting starts at about 67 % match, so Done on a raw casting is still an F. Billet recipes are
  unchanged. Checked with PR 27 merged locally: the full suite passes with both.
- Scripted players: the perfect player lets go at the sweet spot's centre; the typical one lets go
  with a 0.07 error and steers against the sway 0.3 s late (a reaction lag instead of a share of
  the sway, since the sway now moves at one speed whatever its size).

### Verified (Linux, Godot 4.7.2)
- Full suite: 479 passed, 0 failed. New tests: the charge class (5), overcharge rattle in
  forging, sweet-spot release lands on target with grade C, early release is weaker, grade S holds
  still up to the spot, sway sizes per grade, reheat 1 s / 1.25 s, mouse press charges and release
  strikes.
- Perfect player still scores S on every shape with the C kit. Typical player: about 90 with the
  S kit, 67 with the C kit.

### Untested
- Feel with a real mouse. Sweet spot size, charge time and rattle size are first guesses.

---

## 2026-12-11: Combined build (blacksmithing + combat Milestones 1 to 3)

Branch `claude/project-thread-z0n5m0`: main (combat M1) + the blacksmithing integration branch
`claude/project-thread-2egz3v` + PRs 19, 20, 21, 23, 24 (blacksmithing) and 22, 25 (combat). Not
merged into main.

### Integration decisions
- HUD: the blacksmithing HUD layout wins. Combat's `set_tool_panels_hidden` now hides the tool bar,
  tool readouts, structural alerts and the controls line (the old tool panels no longer exist).
- Surface art: the new ore set (iron, adamantite, trufula sprigs) redrawn on transparent backgrounds,
  as combat M1 asked; copper and ruby node art removed.
- Debug panel: maximum health steps by 1 (it rounded M1's 151 to 150).
- Start area: the test hub. Dame Vespera's post has a fixed hub cell beside the cave entrance
  (`HubMap` letter V) and is still placed in the practice room. The combat feature now also runs in
  the hub (no enemies spawn there) so captives follow Rascal home as before.
- F12 was both "back to the hub" and "spawn a runt"; the runt spawner is now Shift+F12.
- `--environment-test` caves get no natural expedition enemies, so the scenario stays repeatable.
- Encounter: environment concealment (M3) and ranged attacks / stray arrows (M2) combined in
  `_resolve_attack`; new rounds keep the environment tick and M2's `can_act()` order filter.
- Tests: the survival, HUD and shop world tests now wait for parsed input to flush on process
  frames (they double-fired or missed it under the heavier combined world).

### Test results (Linux, Godot 4.7.2 headless, 2026-12-11)
`godot --headless --path . res://tests/test_runner.tscn` -> **472 passed, 0 failed**. Screenshots
under Xvfb (hub, crafting, combat, bounty, environment) ran with no script errors and were checked
by eye. Windows build: `Mystaria-Windows-combined.zip` with Combat, Bounty and Environment Test
launchers.

### Known
- In the hub the taller top-left HUD column (bounty panel, reservoir line) covers the pantry
  station's label when the camera is at the spawn; walking left reveals it.

---

## 2026-12-11: Assignment 002, Milestone 3 (environment, no spells)

Scope per the assignment's milestone split: the layered terrain simulation, puddles, rivers, deep
water, ice, steam and smoke, tactical time, and the implement reservoir. Wakecraft spells are not
built (the current additive MP-to-Power conversion is still missing from the Codex), but every medium
operation a spell needs exists as a plug-in. Breakable walls, burial and Kharak cave-ins stay in
Milestone 4. Enemy AI code is untouched.

### Implemented
- `core/environment/TacticalEnvironment`: independent layers (structure via the shared map, surface,
  liquid, ice, atmosphere, hazard). Water in puddle units (Codex Nov 18: one full tile = 3 puddles).
  Puddles never stack or hinder walking; excess spreads to the nearest dry tiles in Euclidean
  (circular) order through open ground; rivers absorb what reaches them and supply 3 units per tile,
  refreshed every round; deep pools are finite; nowhere to spread = it pools (never deleted).
- Deep water, rivers and ice are difficult on the tactical grid (cost 2), so enemy pathing respects
  them without AI changes. Ice is its own layer, separate from the Freeze status.
- Steam: one unit makes 9 tiles, first the 3x3 square, the rest radially; no stacking (refresh);
  60 s = 10 rounds. Smoke the same way (lifetime provisional). Each tile on the sightline costs
  -1 (steam) / -2 (smoke) Attack, shown in the hit preview and the roll log; -10 blocks direct
  attacks and hostile vision (End Combat and joins).
- Tactical time: one environment round per combat round after the first; real seconds outside
  combat (6 s per round). The opening overworld attack already sees steam and smoke.
- `WaterReservoir`: potable, refills from deep water and rivers walked through (overworld and
  tactical moves), pour/transfer/drink debit real volume, dry weight and water mass tracked
  separately. HUD line "Reservoir water n/3 (kg)". Persists across maps like the inventory.
- Cave-ins: rubble clears steam/smoke/surface/hazard on its tile and displaces water and ice to the
  nearest open tile. Pending cave-ins are mirrored into the HAZARD layer (`&"collapse"`) so AI and
  spells can query them without reaching into the structure feature.
- Spell plug-ins: `deposit_water`, `overshoot_cell` (missed medium attacks land on the last open tile
  before a wall, seeded), `take_water`, `add_ice`, `freeze_puddle`, `melt_ice_within` (30 ft),
  `vaporize`, `make_steam`, `add_smoke`. `clone()` for Flow Mode's temporary evaluation.
- Repeatable scenario `-- --environment-test` (cave seed 12345): river, deep pool, puddles, ice,
  steam, smoke and a test runt behind the steam. Placeholder drawing for every layer.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-11)
`godot --headless --path . res://tests/test_runner.tscn` -> **222 passed, 0 failed** (199 existing,
23 new: `test_environment_layers.gd` 15, `test_environment_combat.gd` 8). Covered: Codex unit scale,
no stacking and nearest-first spreading, 3x3 radial spread, river absorption and pools, sealed-pocket
pooling, river refresh by round and by real time, difficult terrain, freeze and 30 ft melt with
conservation, 3x3 steam lasting exactly 10 rounds, radial excess steam without stacking, sightline
concealment sums and the -10 block, seeded overshoot, cave-in displacement, hazards and clone
independence, reservoir refill/pour/transfer/weight; in combat: move costs on ice/deep/river vs
puddles, steam penalty in preview and roll, -10 blocks attacks, ageing per round; in a real World:
clock pause in combat, refill on a tactical move through a river, hostile vision blocked by smoke,
pending cave-ins on the hazard layer and cleared after the collapse, and the scenario is identical on
two runs. `-- --environment-test` ran 200 frames headless with no errors; screenshots under Xvfb
(`tests/capture_environment.tscn`) checked by eye.

### Provisional values (in `data/config/environment.tres`)
Deep pool 3 units per tile, spread limit 12 tiles, smoke 60 s, observer tile not counted on the
sightline, reservoir 3 units (one full tile), implement 1 kg dry, 1 kg per unit of water.

### Open / not built
- Wakecraft spells, MP costs and Power: blocked on the current additive MP-to-Power formula.
- Hydration-unit to medium-unit conversion, transfer action costs, source priority: open in canon,
  so drinking from the reservoir is not yet wired to survival water.
- No carry-weight system exists, so reservoir weight is tracked but not applied.
- Fire is not in the slice; fire + water -> steam and ash is left for when fire exists.
- Steam does not condense back to water (open in canon); `vaporized` counts converted units.
- Remembered (out-of-sight) tiles do not show water yet.
- The cave generator makes no water; rivers and pools come from the scenario until Milestone 4's
  River Kharak arena or a generation pass adds them.
## 2026-12-11: Assignment 002, Milestone 2, enemy behavior and capture

Branch `claude/project-thread-j44jk2`, based on main after PR 18. Plan, interpretations and open
questions: `docs/COMBAT_M2_PLAN.md`.

### Implemented
- **Enemy AI profiles** (`core/combat/combat_ai.gd`): runts swarm and spread around Rascal for Pressure;
  miners and Kharak-stat enemies close in and prefer Full Attacks; hunters keep their distance, step away
  from adjacent foes (one disengage attempt per turn), find a firing line and shoot up to 10 tiles.
  Incapacitated enemies stay put and only attack what is already in reach.
- **Ranged attacks and stray arrows** (`Encounter`): bow range and clear line required; a missed shot
  flies on and the first creature in its path (friend or foe) gets a fresh roll; rock stops it.
- **Overworld hunters**: hold at range, back off inside 4 tiles, shoot arrows that lead Rascal
  (`Ballistics.lead`). An arrow reaching Rascal is the hunter's opening attack (once; hit starts combat,
  enemy ambush if the hunter was out of sight; miss flies on). Arrows can strike other kobolds.
- **Enemy sprint on MP** (`EnemyStamina`): chasing enemies sprint while MP is above half and stop at half.
- **Capture**: Capture action (2 actions with a pack rope: retrieve + tie) on an adjacent incapacitated
  enemy, or E beside her out of combat. Captives leave the fight, become persistent entities that walk
  behind Rascal and travel between maps. Rascal starts with one rope. Capture tutorial on the first
  eligible enemy.
- **Bounties** (`BountyLedger`, `features/bounty/`): placeholder Dame Vespera post in the start area
  (E delivers all captives, completes the active contract, accepts the next). Four sequential contracts
  from data; contract XP 4/8/14/20 and silver 75/120/180/300 once. Bounty panel on the HUD.
- **XP**: once per individual (incapacitation or death); capture, later death and delivery add nothing.
  Fixed a Milestone 1 bug: enemy ids restarted on every map, so a new runt could share an id with an
  earlier one and lose its XP. Ids are now unique for the session.
- Fixed a Milestone 1 bug found by the new battle soak test: during the 2 s after a knockout, a
  still-active enemy could start a second fight with the knocked-out Rascal and trigger a second
  return to the start. Enemies now wait until he is back home.
- **Natural spawns**: ordinary caves get three enemy groups chosen by the active contract (no Kharak).
- **Placeholder art and sound**: per-archetype three-quarter kobolds with mirroring (runt, miner with
  helmet lamp and pick, hunter with hood, bow and quiver, horned 2x2 Kharak with cape), bound captives,
  sprint lines, arrows and tracers; reused cues for bow (swing), capture (support place) and delivery
  (collect).

### Tested
- Full suite (Linux, Godot 4.7.2 headless): **228 passed, 0 failed**, no script errors. 30 new tests in
  `test_combat_m2_core.gd` and `test_combat_m2_world.gd`: approved profiles, each AI profile, Kharak
  2x2 approach, range and line rules, stray arrow hits and rock stop, lead aim math, enemy sprint
  stop at half, capture rules and costs, captives skip turns and cannot be attacked, XP once across
  incapacitation / capture / death / delivery, contracts sequential and banked, contract XP once,
  unique Kharak retire, the full 400 XP route to level 5 and 675 silver, spawn plan determinism,
  starting rope once, unique ids across maps, tactical capture through the action bar with the
  tutorial, overworld capture and escort following, captives travelling home and Vespera completing
  the contract, overworld arrows leading Rascal and striking another kobold, enemy sprint in the
  world, natural spawns, the `--bounty-test` scenario, and a soak test of a mixed four-enemy battle
  over three dice seeds.
- Screenshots under Xvfb (`tests/capture_bounty.tscn`): archetype line-up with an arrow in flight,
  Capture targeting with the tutorial, captives following Rascal to Vespera.
- `-- --bounty-test` and an ordinary `-- --seed=777` cave ran 600 frames headless with no errors.

**Not verified:** Windows play feel, how hunters feel to chase, arrow speed and sprint numbers in play.

### Repeatable test scenario
`godot --path . -- --bounty-test` (cave seed 12345, combat dice seed 7): two runts together about 6
tiles from Rascal, a miner about 14 tiles along the cave, a hunter about 22. The runt contract is active
and Rascal has his rope. F9 / exits then give ordinary caves with natural spawns; E at Vespera's post
in the start area delivers.

---

## 2026-12-11: Combat Milestone 1, playtest feedback (Stalker)

### Changed
- Sword blade about twice as long; swing twice as fast (interval 0.225 s).
- An overworld sword swing roots Rascal for the swing plus a 0.25 s recovery window (no movement, no
  re-swing); `Rascal.movement_locked`, `CombatFeature.SWING_RECOVERY_SECONDS`. Entering combat clears it.
- Overworld tool keys are locked and the tool UI is hidden during combat, restored on exit.
- Moving away from an enemy now shows a disengage success chance on the path. d20 + Agility + 2 per Dash
  level vs 10 + controller Attack (55% base vs the test runt, 65% Dash, 75% Double Dash). First Dash
  square still free. Provisional until the Codex has a d20 movement-control rule.
- Surface ore art regenerated with transparent backgrounds; terrain view blends it over the broken-into
  tile and the crack overlay is masked to the rock, so no dark square appears while mining.

### Tested
- Full suite: 199 passed, 0 failed, no script errors. `test_swing_roots_rascal_through_recovery`. New test `test_disengage_chance_preview_and_dash_bonus`;
  world tests check tool panels hide and tool keys lock in combat and return afterward.
- Visual check of a cracked surface boulder: no dark square.

---

## 2026-12-11: Assignment 002, Milestone 1, seamless tactical combat foundation

Plan: `docs/COMBAT_M1_PLAN.md` (sources, interpretations, gaps). Milestone 1 only.

### Implemented
- **Pure combat core** (`core/combat/`, no nodes): `CombatRules` (current additive HP/d20 arithmetic
  with Codex citations), `CombatDice` (seeded, scriptable), `Combatant`, `ResourcePool` /
  `PlayerStatsPool`, `TacticalGrid` (shared TerrainMap, 8-way, no corner cutting, difficult terrain,
  footprints), `Encounter` (initiative, turns, actions, attacks, defenses, Pressure, Shimmer,
  incapacitation, XP, joins, hazards, ending), `CombatAI` (runt: close in, Full/Quick attack, Dash),
  `LineOfSight`, `HeroSheet` (benchmark build, equipment grades), `Progression` (XP curve, once per
  individual, contracts once).
- **Data**: `data/combat/enemies/{runt,miner,hunter,kharak}.tres` (approved table),
  `data/combat/equipment/` (starter WR12/AR4, Boughsteel sword and medium armor C/B/A/S),
  `data/combat/combat_config.tres` (provisional values in one place), `data/items/sword.tres`.
- **Feature** (`features/combat/`): sword in tool slot 3; overworld swing resolves the opening attack
  once after the swing finishes; hit on an unaware target = party ambush turn, aware = ordinary
  initiative with the attack already spent, miss = no combat and the target notices (then reacts
  after a short alert). Unaware runts notice Rascal after 1 s within 3 tiles in sight; aware runts
  walk over and start ordinary combat. Same-map switch to the 5-ft grid (no arena), Rascal input
  locked (WASD, mining, supports, prospector, bed), ground-click movement with path/allowance
  preview, ability targeting overrides movement, Space/End Turn, Esc/right click cancels.
  Uninvolved enemies freeze; they join after any turn when they see a combatant. End Combat appears
  when all foes are down or none sees Rascal; disengaged foes stunned 0.5 s; expedition exit always
  escapes; restarting a fight within 6 s keeps the spent attack/movement (no free reset). Defeat
  (HP and Shimmer gone) returns to the start with 10% HP.
- **Tactical cave-ins**: real-time warnings stop counting in combat; a warned cave-in falls at the
  end of Rascal's next complete turn; breaking a load-bearing support (Support action, danger symbol
  first, no action spent on the refusal) collapses instantly. Creatures under it roll Reflex vs DC 12
  (provisional), failure takes 70 minus armor, everyone is moved to the nearest safe tile.
- **HUD** (native controls): initiative portraits (hover highlights + inspect line, click centres the
  camera), turn banner, two action pips + separate offensive diamond with sparkle cost preview, every
  action on the bar (two-action buttons marked ◆◆), hit % over targets, dice/modifier/damage log,
  floating damage, smooth enemy HP bars, configurable animation speed, survival HUD combat layout
  (big HP/MP, food/water/sprint hidden, Shimmer shown on the health bar when active).
- **Shared touches** (additive): `PlayerStats` Shimmer fields (restored by sleep/debug restore);
  survival `set_combat_mode`; `StructureFeature.turn_based` / `collapse_handler`; `ToolType.WEAPON`;
  `Events.combat_started/ended`; input actions `end_turn` (Space), `combat_cancel` (Esc),
  `debug_spawn_enemy` (F12); `input_enabled` checks on prospector LMB and bed E;
  `survival.tres` max_health 100 → 151 (approved L1 benchmark; cave-in 70 is now the reference);
  `scenes/main.gd` `--combat-test`.

### Repeatable combat test scenario
```
godot --path . -- --combat-test            # cave seed 12345, combat dice seed 7
```
Two unaware test runts are placed by a deterministic search from the spawn: one 6 steps away, one
18 steps away (freeze/join). Press 3 for the sword and left-click next to the runt to strike. F12
spawns another runt at the mouse. Screenshots: `godot --path . res://tests/capture_combat.tscn --
--out=/tmp/combat.png` (needs a display).

### Test results (Linux, Godot 4.7.2 headless, 2026-12-11)
`godot --headless --path . res://tests/test_runner.tscn` → **197 passed, 0 failed** (161 existing,
all still passing, plus 36 new). New coverage:
- Rules: approved enemy table; grade multipliers (24/32/40/48, 15/20/25/30, starter 12/4); benchmark
  build L1-L5 (HP 151/155/159/163/171, raw 35/48/57/66/76); hits to exhaust L1 2/4/5/15 and L5
  1/2/2/5; incoming L1 15/40/46/68 and L5 0/18/34/52; natural 1/20 and confirmation; mitigation,
  fixed AP, post-armor crit doubling; Quick -2 hit chances; Shimmer emergency thresholds; XP curve,
  9/9/9/3 route = 354 combat + 46 contract = 400, level 5, no duplicate awards; Combat Lab parity.
- Encounter: two actions / one attack; Full vs Quick; preview spends nothing; confirmed and failed
  crits; Quick confirmation keeps -2; blocked, occupied, out-of-range and difficult movement; split
  movement; Dash; zone-of-control hold and Double Dash exemption; Parry trigger rules; Shimmer
  overflow and emergency Break; incapacitation, kill, single XP; incapacitated -4 / half damage;
  ambush opening exactly once with first-turn commitment; miss alerts without combat; join;
  End Combat conditions; hazard avoidance; AI closes in and attacks.
- In a real World: sword added; HP 151 shared; ambush entry, input lock, combat HUD layout, snap,
  enemy damage lands on survival health; miss; aware runt starts ordinary combat; click movement;
  freeze; join through perception; manual End Combat (not automatic); 0.5 s stun; no free reset;
  exit escape; cave-in does not fall in real time, survives the enemy turn and falls at the end of
  Rascal's next turn; load-bearing support refusal then instant collapse; scenario placement is
  deterministic.
- `--combat-test` launched headless for 200 frames without errors; screenshots under Xvfb checked
  by eye (`previews/combat-m1-move.png`, `previews/combat-m1-target.png`).

**Not verified:** Windows, real mouse/keyboard feel, audio mix of reused placeholder cues, combat
save/reload (**blocker: no save system exists yet**).

### Rules sources (Codex `main`, read 2026-12-11)
`22_Combat_Endurance_and_Shimmer_Guard.md`: Nov 27 unified Accuracy/Agility/Poise; Nov 27 universal
attack commitment; Nov 26 rebase compensation; Nov 26 collapse hazards; Nov 23 critical confirmation
reuses primary values; Nov 22 Batch 1 foundation; Nov 22 movement/Double Dash; Nov 22 Shimmer Guard;
Nov 16 reach and movement control. `public/players/combat.md`, `health.md`. Combat Lab parity:
`combat_lab/hp_d20_rules.py`, `combat_lab/character_rules.py`.

### Provisional values and interpretations (all in `combat_config.tres` or EnemyDef)
Opening swing = Quick Attack; cave-in falls at the end of Rascal's next full turn; hazard DC 12 and
70 minus armor; movement-control contest d20 + Agility vs d20 + Attack (ties hold); Half/Full Parry
+2/+4; Pressure = adjacent able hostiles beyond the first (cap 3); diagonal step = 1 tile; ordinary
movement is a free allowance, Dash +1x, Double Dash +3x; runt notice 3 tiles / 1 s, vision 7 tiles,
overworld speed 3 tiles/s; reset guard 6 s; placeholder sounds reuse pickaxe/impact cues.

### Gaps reported, not guessed
- Hostile movement control: Technique was retired Nov 27 and the movement contest was not migrated.
- Parry: canon effect is "+1/+2 category harder" with no d20 conversion.
- Natural collapse hazard DC: GM-set, no value. Burial status not implemented (later milestone).
- Shimmer overflow edge at activation: carry-over used (canon: "needs adjudication").
- Spell Power: complete additive MP-to-Power conversion is absent from the Codex, and Combat Lab
  `spellcasting.py` still uses `int_squared_plus_implement_test`. Blocks numeric Wakecraft (M3).
- Combat Lab `hp-d20-1` predates the HP rebase, confirmation crits and Quick -2: only current
  arithmetic was ported.
- Survival mana (100 work units) vs Codex MP (19 at L1): not merged; no M1 action spends MP.

### Deviations
- Enemies are unaware placeholder runts that stand still until they notice Rascal (overworld AI is
  Milestone 2). Incapacitated runts keep acting after their stunned turn at -4 / half damage, per
  the design doc; capture is Milestone 2.
## 2026-12-11: Forging feel: steady figure-8 sway, hammer direction, tongs, strain

Branch `claude/project-thread-4ae1i3`, on top of the integration build (`claude/project-thread-2egz3v`).
Only forging changed, following Stalker's playtest notes.

### What changed
- **Sway.** The landing point no longer springs around the aim with every ring. It travels a
  steady figure 8 at one speed (`sway_speed_cells_per_second` 0.5) for every tool; worse tools
  trace a bigger 8 (`sway_cells_worst` 0.6 at grade C, about 0.4 at B, 0.2 at A) and grade S
  tools do not sway. The 8 is drawn faintly around the cursor and the ring still sits exactly
  where the blow lands.
- **Timing.** Because timing no longer moves the blow, a mistimed click now moves less metal
  (down to `mistimed_power_share` 0.5). This keeps the ring meaningful. *Deviation:* the notes
  did not say what timing should do once sway stopped depending on it; this is my reading.
- **Hammer direction flipped.** Metal travels away from the hammer: hit the top of a lump and it
  goes down, the left side and it goes right.
- **Hold Space to reheat.** Holding Space (or the mouse on the forge) makes the tongs carry the
  piece into the fire over `tongs_seconds` (1 s); letting go carries it back the same way. The
  Space key cap on the forge lights while held, with "Hold Space to reheat" / "Let go to take it
  out" under it and a tongs progress bar. No blows while the piece is in the tongs.
- **Strain.** A strain bar under the heat gauge rises in the fire (full in 3.2 s). Above 75 % it
  costs 25 % precision a second. Out of the fire it falls twice as fast as heat.
- **Heat falls 50 % slower:** `cool_seconds_high` / `_low` 10 / 8 → 15 / 12.
- Scripted players steer against the sway (the typical one follows 70 % of it), aim at the far
  side of a lump, and leave the fire before the strain limit.

### Verified (Linux, Godot 4.7.2)
- `godot --headless --path . res://tests/test_runner.tscn`: all passed (see the PR for the count).
  New forging tests: steady figure 8 (constant speed, full width, half height, crosses the
  middle), grade S holds still, blows drive metal away from the hammer, tongs timing in and out,
  strain rise / limit / damage / twice-as-fast fall, heat 15 s / 12 s.
- Perfect player still scores S on every shape with the C kit; typical player averages about 98
  with the S kit and 67 with the C kit.
- Screenshots: `res://tests/capture_forging.tscn` under Xvfb.

### Untested
- Feel with a real mouse on Windows: sway speed and size are first guesses for playtesting.

---

## 2026-12-11: Integration build, ores, Wave 4 hub and blacksmithing together

Branch `claude/project-thread-2egz3v`. One playable build from every open branch, merged in this
order on top of main: ore swap (PR 10), Wave 4 HUD, hub and Windows build (PR 16), crafting core
(PR 13), smelting (PR 14), shop and silver (PR 15), quenching (PR 11), casting (PR 12), forging
(PR 17). Only the docs conflicted (`README.md`, `docs/ARCHITECTURE.md`, `docs/DEVLOG.md`); both
sides were kept. No code conflicts.

### Changes made during integration
- `tests/unit/test_inventory.gd`: the Shimmer stack-limit test took the alphabetically first
  material and assumed one pack slot holds 50 of it. With the new ores that is Adamantite
  (stacks to 20), so the test now uses the material with the biggest stack. Game code unchanged.
- README: the workshop row now says it is in the hub.

### Verified (Linux, Godot 4.7.2)
- `godot --headless --path . res://tests/test_runner.tscn`: 353 passed, 1 failed before the test
  fix above; the inventory file then passed 7 of 7.
- In the real game (main scene under Xvfb): the hub shows the four workshop stations (furnace,
  casting bench, forge, workbench) in the middle row and Mel's stall below them. E at the furnace
  opens the workshop; Boughsteel billets played the real smelting then casting minigames, and the
  Boughsteel pickaxe played forging, quenching and then the automatic assembly. E at the stall
  opens the shop.
- The Windows export's pack, run with the Linux engine, registers all four minigames and boots
  with no errors. **Not verified:** the .exe itself on Windows.

### Open
- The workshop stations and the stall have no name labels over them, unlike the hub's own
  stations.

---

## 2026-12-11: Mined materials become coal, Trufula root, iron and Adamantite

Branch `claude/project-thread-n5rsam`. Stalker's decision of 2026-12-11: keep coal, put Trufula
where copper was, add iron as rare as Trufula, and put Adamantite where ruby was, with new colours
and prospector symbols. On a decision card Stalker chose "Root seams, worked cold" for Trufula:
the Codex makes Trufula a cultivated wood that cannot go near fire, so in the caves it is
**Trufula root**, woody seams in the rock. The Codex was read and not changed.

### Changes
- **Four materials, underground and on the surface.** Copper and ruby are gone.

  | Material | Item id | Cave terrain | Surface node | Strikes | XP | Colour | Badge |
  |---|---|---|---|---|---|---|---|
  | Coal (unchanged) | `coal` | `coal_ore_rock` | `coal_node` | 5 | 4 | near-black | C |
  | Trufula root | `trufula_root` | `trufula_root_rock` | `trufula_root_node` | 12 | 20 | pale green | T |
  | Iron ore | `iron_ore` | `iron_ore_rock` | `iron_node` | 6 | 10 | rust red | I |
  | Adamantite ore | `adamantite_ore` | `adamantite_ore_rock` | `adamantite_node` | 8 | 30 | violet | A |

- **Item ids match the blacksmithing design** (`BLACKSMITHING_DESIGN.md`, PR 9): `iron_ore` and
  `coal` are what its first pickaxe needs, and cave Trufula is `trufula_root`.
- **Caves** (`data/config/cave_generation.tres`): Trufula root takes copper's rule unchanged
  except that it runs in longer seams (`elongation` 2.5 instead of 1.5). Iron is a new rule with
  the same numbers as Trufula root. Adamantite takes ruby's rule unchanged: rare, 1 to 3 tiles,
  last quarter of the path, within 10 tiles of it. Coal is still first, so the guaranteed veins
  by the entrance are coal. Nothing in `core/generation/` needed a code change.
- **Surface** (`data/config/surface_mining.tres`): the same swap. Iron nodes use the same numbers
  as Trufula root nodes; Adamantite sits where ruby did (1 or 2 single-tile nodes, 22+ tiles out).
- **Trufula root is drawn as wood, not as ore.** Underground it is a rock tile with pale green
  roots running through it (`data/terrain/art/trufula_root_rock.png`, set as the terrain's
  `texture`); the roots leave each tile at the middle of every edge so a seam joins up. On the
  surface it is a few small sprigs coming up from a root ("Trufula sprig"); mining one digs out
  Trufula root. It is still mined like ore.
- **Trufula root is twice as hard as iron**: 12 strikes against 6 with the basic pickaxe,
  underground and on the surface (Stalker, 2026-12-11, after the first version of this change
  had it at 6). It gives twice the XP too: 20 against iron's 10 ("for now", Stalker,
  2026-12-11).
- **Why it is underground**: the seams are the roots of a massive Trufula tree in the plot
  (Stalker, 2026-12-11). Small sprigs on the surface come from the same roots.
- **Prospector symbols** come from the item data, so each material now has its own badge: its
  colour and its initial. The prospector lists softest first, so a scan that finds all four
  shows C, I, A, T. No change to `features/prospector/`.
- **Start area**: its two ore patches are now iron.
- Guides updated: `docs/CAVE_TUNING.md`, `docs/SURFACE_TUNING.md`, `docs/ARCHITECTURE.md`.

### More to mine than before
Iron is an addition, not a replacement, so totals go up. A default 5-screen cave now averages
about 170 tiles to mine (103 coal, 31 Trufula root, 31 iron, 5 Adamantite; 20 seeds), up from
about 137. A surface visit averages about 28 (14 coal, 6 Trufula root, 6 iron, 1 or 2 Adamantite;
300 seeds), up from about 21. The first pickaxe in the blacksmithing design needs 6 iron ore and
3 coal, so one cave supplies several.

### Test results (Linux, Godot 4.7.2 headless)
`godot --headless --path . res://tests/test_runner.tscn` → **164 passed, 0 failed** (161 before;
3 new), run again after the hardness and sprig changes. New and changed checks: the eight mineral terrains drop exactly the four items; copper and
ruby no longer exist; four different colours and badge letters; the Trufula seam has its root
tile; Trufula root takes 12 strikes and gives 20 XP, iron 6 and 10, in the caves and on the
surface; the cave and surface configs list the four
materials in order with iron's rule equal to Trufula root's; over 60 cave seeds iron and Trufula
root have the same number of veins and tiles within a tenth (5.0 veins per cave each, mean size
6.2 and 6.1), every cave has both, Adamantite is 1 to 3 tiles and never earlier than 0.75 of the
path; the prospector names coal, Adamantite and Trufula root in a cone (softest first) and leaves
out iron outside it; all four mine with the ore impact and drop one item.
The main scene ran 120 frames headless with no errors in the start area, in a cave
(`-- --seed=12345`) and on the surface (`-- --surface --seed=5`). Screenshots of the four cave
tiles, the four badges over Rascal and the four surface nodes were checked by eye under Xvfb.
**Not verified:** Windows, and how the colours read on Stalker's screen.

### Decisions and placeholders
- **Colours are placeholders.** The Codex gives no colour for Trufula, iron ore or Adamantite.
  Pale green for Trufula root follows the blacksmithing design; rust red and violet were picked
  to be easy to tell apart from each other, from coal and from grey rock.
- **Trufula root still uses the ore impact sound and particles** when struck. A woody sound would
  suit it better; that belongs to the audio feature and was left alone.
- **Hardness and XP**: iron takes copper's 6 strikes and 10 XP, Adamantite takes ruby's 8 strikes
  and 30 XP. Trufula root takes 12 strikes for 20 XP, twice iron on both.
- **A full Trufula vein is slow work**: 12 strikes a tile is 3 food and 6 water per tile at the
  current work cost, and 12 of the basic pickaxe's 200 durability.
- **Not touched** (Wave 4 HUD and integration work is running in parallel): `world/hud.gd`,
  `scenes/`, `autoload/`, `project.godot`, feature code. Three comments in `features/mining/`
  that said "Copper ore" now say "Iron ore".

### Open questions for creative direction
1. ~~Should Trufula root be as hard to mine as iron, or softer?~~ Answered: twice as hard.
2. ~~Is Trufula root wanted on the surface?~~ Answered: yes, as small sprigs.
3. The colours: pale green, rust red and violet. Any you would rather have?
4. ~~Should Trufula root give more XP than iron?~~ Answered: twice as much for now (20).

## 2026-12-11: Wave 4, HUD, inventory, test hub, debug panel, Windows build and acceptance (sections 13, 15, 16, 18)

Branch `claude/project-thread-44y0gf`. Merged with main after the blacksmithing, inventory and
combat design documents landed (design documents only; no code conflicts). Ore types and cave
generation were left alone (a separate thread is swapping the ores); every new test avoids
naming a specific ore.

### Implemented
- **Final HUD** (`world/hud.gd`, `world/hud/`). The Hud now owns the layout and features add widgets
  to named regions. Top left: health, mana with the sprint reserve as a pale strip along its bottom
  edge, food, water. Top centre: structural warnings (amber "Unstable roof" near unsafe ground, red
  pulsing "CAVE-IN!" countdown under a falling roof, orange "Cave-in nearby" otherwise). Top right:
  the existing minimap. Bottom centre: tool bar (number key, name, selected tool outlined in gold,
  pickaxe durability bar that turns amber then red, "WORN OUT" at zero), the prospector's latest
  reading in green or red just above it, "E: ..." prompts, one shared hint line, and one line of
  controls for what is selected. Bottom right: pack summary (each item and how many, slots used,
  FULL), the Shimmer slots and the mining XP counter. Bottom left: the sound button. Clicking a HUD
  button or the open pack never digs or places a support.
- **Minimal inventory** (`core/inventory/`). Pack size from `data/config/inventory.tres` (12 slots).
  Three weightless **Shimmer** slots beside the pack, with the prototype stack limits from the new
  `INVENTORY_DESIGN.md` (raw materials 20, consumables 10, tools and large items 1 per slot).
  **Tab** or **I** opens the pack window: tools with durability, every pack slot, the Shimmer slots;
  click a stack to move it into the Shimmer or back. Items in the Shimmer still count as carried.
  Full pack: ore still drops on the floor (unchanged, Stalker's earlier rule).
- **Mining XP counter.** Counts across maps for the session; shown in the pack panel.
- **Test hub** (`features/hub/`, `scenes/main.gd`). The game now opens in a lit room with labelled
  stations, used with E: cave entrance (new cave every time), trail to the surface, pantry and well
  (refill everything), anvil (repair), timber pile (5 supports), test board (debug panel), ore bin
  (empties carried ore into a running tally), practice room (the old hand-made room), bed (sleep).
  Ways back: exit door at the far end of a cave, a ladder at the cave entrance, the surface
  signpost, a door in the practice room, F12 from anywhere.
- **Debug panel** (F10 or the test board). Actions: travel (hub, new cave, cave by seed, surface,
  practice room), restore all, repair, +5 supports, wear out the pickaxe, hurt Rascal, empty or fill
  each stat, fill or empty the pack. Overlays: a switch for every debug overlay (grid, line of
  sight, stability, hidden ore, seed, info text, stat buttons), all off at start and kept in step
  with the F keys. Balance: about 40 values (movement, survival, sprint, mining, every pickaxe and
  the prospector, every rock's hardness, stability and cave-ins, sight, pack size, hub), live, with
  a reset button.
- **Docs.** `docs/TUNING.md` (where every number lives, in plain words, plus the pack, Shimmer, hub
  and panel settings), README rewritten with Windows launch steps, the hub, every control and the
  screen layout; ARCHITECTURE updated (maps and hub, HUD regions, debug panel).
- **Windows build.** `export_presets.cfg` (Windows x86_64, one `Mystaria.exe` with the game
  embedded, test files left out). Exported with the official 4.7.2 templates: 110 MB, about 40 MB
  zipped.

### Section 16 acceptance (Linux, Godot 4.7.2, 2026-12-11)
`tests/unit/test_acceptance.gd` plays each criterion in the real game: WASD, Shift, the mouse
buttons, number keys and E arrive as input events, the mouse is aimed by moving it, and results are
read from the running game. Rascal is only teleported to set a scene up (to a rock face, a vein,
the exit door). `tests/acceptance_visual.tscn` checks drawn pixels under Xvfb.

| # | Criterion | Result | How it was exercised |
|---|---|---|---|
| 1 | Moves smoothly without snapping | **Pass** | Held D+S: no frame moves more than a quarter tile, he passes between tile centres, diagonal speed equals walking speed, he stops off-centre and stays there, walls stop him. |
| 2 | Walking and sprinting distinct | **Pass** | 4 tiles/s walking, 8 sprinting; different footstep sounds; back to walking on release. |
| 3 | Sprint consumption depends on danger | **Pass (approved change)** | Stalker replaced this: sprint always drains the reserve. Measured: cost follows distance sprinted, walking costs nothing, empty reserve draws mana, empty mana drops him to a walk. |
| 4 | Reserve regenerates through walking | **Pass** | 2 to 6 in one second of walking at 4/s, none while sprinting, walking costs no food, water or mana. Also refills standing still (approved change). |
| 5 | Mining consumes work, can exhaust mana | **Pass** | Real digging: food and water fall 1 to 2 per strike; with neither, 1.5 mana per strike; at no mana the strike is refused, the HUD says too tired, and he walks back. |
| 6 | Walls obstruct vision | **Pass** | Rock behind a wall face is unseen; every visible open tile has a clear sight line; breaking the face shows the next tile at once. |
| 7 | Explored terrain becomes monochrome | **Pass** | After walking away the entrance room is remembered and drawn from the snapshot; a change out of sight stays out of memory until seen. Pixels: 28 of 28 remembered tiles monochrome, 22 were coloured while seen. |
| 8 | Hidden deposits not seen through walls | **Pass** | Standing 2.8 tiles from a buried vein and walking round it: no ore tile seen, remembered or on the minimap; pixels: 11 of 11 drawn black. |
| 9 | Prospector gives useful direction | **Pass** | Clicked toward a vein: positive reading, HUD line and tone; the other way: negative. No terrain revealed. Surface arrow within 14 degrees of the nearest node. |
| 10 | Terrain visibly deteriorates | **Pass** | Stone struck four times: light, heavy, nearly destroyed, broken; overlay shows each; pixels change at every stage and darken; damage stays after walking away. |
| 11 | Terrain types need different effort | **Pass** | Real digging: soft earth 2, stone 4, hard rock 8 strikes, ore rock more than stone; each with its own impact sound. |
| 12 | Large veins uncovered and harvested | **Pass** | Dug out a whole connected vein of 5+ tiles found from the entrance, bracing as he went: one ore per tile, XP per tile, HUD shows the haul, part of it was hidden at first. |
| 13 | Pickaxes degrade | **Pass** | One durability per strike, HUD follows; at 0 it says WORN OUT, digging stops, he keeps it; F8 repair restores it. |
| 14 | Supports prevent instability | **Pass** | Dug tiles 1 to 3 stable, 4 unstable (HUD warns); held right mouse to place a support, tile 4 became stable and 3 more tiles dug safely; a tunnel elsewhere was unaffected; a spare support came down and back into the pack. |
| 15 | Cave-ins warn in time to escape | **Pass** | Digging a fifth tile started a 3 s warning with countdown, rumble and marked tiles; he walked out in time, then the roof fell (after at least 2.5 s) and he lost no health. |
| 16 | Cave-ins damage and relocate safely | **Pass** | Stayed under it: 70 damage, moved to an explored open tile joined on foot to his passage, outside the rubble, within 10 tiles, and walked away. At 0 health he still moves (approved: nothing happens). |
| 17 | Rubble can't generate resources | **Pass** | Dug the rubble out, let it fall, dug again, three rounds: 2 strikes each, no items, no XP, pack unchanged. |
| 18 | Surface mining works without cave-ins | **Pass** | Mined three nodes: same pickaxe wear, work cost and pack; cracks progress; no warnings or rumble after four seconds on dug ground; right mouse does nothing there. |
| 19 | Placeholder sounds play appropriately | **Pass** | Every sound in section 14 was heard beside its action across the run, always on a player with a sound loaded; cave-in sound only for real cave-ins. |
| 20 | Leaving permits a new expedition | **Pass** | E at the cave entrance, dig, E at the exit door: back in the hub, old cave gone; next entry has a new seed and different veins; ladder and F9 work too. |
| 21 | Launches without errors, standalone | **Pass, with a limit** | The exported game (from `Mystaria.exe`) launched in the hub, a cave, the surface and the practice room with no script errors, and was played with real X11 keyboard and mouse input (walk to the cave, E, dig, Tab, F10). It ran on Linux with the same 4.7.2 engine; the Windows executable itself could not be started here (Wine crashes in this cloud machine before running any program). |

Whole suite: `godot --headless --path . res://tests/test_runner.tscn` → **208 passed, 0 failed**
(about 4 minutes). New: acceptance 20, HUD 9, inventory 7, hub 6, debug panel 5. Visual checks:
`acceptance_visual.tscn` 13 of 13 passed. Screenshots of the hub, HUD, pack window and panel taken
under Xvfb with `tests/capture_hud.tscn` and checked by eye.

**Not verified:** running on real Windows (only the Linux engine on the exported game); real-mouse
feel of the HUD; how the hub feels to use.

### Known issues
- Godot prints "resources still in use" at exit only when forced to quit (`--quit-after`, or the
  process killed). Closing the window goes through the audio thread's clean shutdown.
- `--quit-after` style headless runs print an ALSA error here because the machine has no sound
  card; Godot falls back to silent audio.

### Configurable values (prototype, not balance)
`data/config/inventory.tres`: pack 12 slots, Shimmer 3 slots, Shimmer stacks 20 / 10 / 1.
`data/config/hub.tres`: use range 1.4 tiles, 5 supports per visit, zoom out one step in the hub,
ladder at cave entrances on. Every other value is unchanged and listed in `docs/TUNING.md`.

### Architectural decisions
- The Hud owns layout through regions, so features never position widgets and the screen stays
  consistent as features are added.
- The debug panel edits the shared config resources directly, so a change applies everywhere at
  once with no reload; values reset on restart unless copied into the file.
- Hub actions live in `HubActions`, shared by the stations and the panel, so both do the same thing.
- The game starts in the hub; the old hand-made room stays as the practice room.
- Shared files touched: `world/hud.gd` (rewritten), `world/world.gd` (pack from config),
  `scenes/main.gd` (hub start, F12, F10, practice room), `project.godot` (F12, Tab/I),
  `autoload/events.gd` (three request signals), `autoload/debug_flags.gd` (seed flag),
  `autoload/audio.gd` (sound button moved bottom left), and small HUD wiring in the mining,
  prospector, structure, survival, surface and expedition features. `MiningPanel` was folded into
  the HUD tool bar, hint line and XP counter.

### Deviations from approved design
- **Pack slots, not weight.** The assignment asks for configurable capacity; `INVENTORY_DESIGN.md`
  (approved after the assignment) wants a weight-limited pack with unlimited distinct slots. The
  prototype keeps slots and the full-pack drop rule; the weight model is left for the inventory
  work.
- **Sprint danger range overlay retired.** Stalker's change means sprinting always costs the
  reserve, so there's no danger zone to draw; F6 now shows the stat buttons. The panel says so.
- Supports given at cave start and from the timber pile rather than crafted (unchanged).

### Open questions for creative direction
1. Should wooden supports count as "large items" (one per Shimmer slot) or stack like materials?
   Now: large, one per slot.
2. Is the hub layout (stations around one room) what you want to test from, or would you prefer
   a menu?
3. Mining XP is only a counter for now. Should it be kept between play sessions (saving)?

## 2026-12-11: Crafting core, step bar and test workshop (BLACKSMITHING_DESIGN.md, thread 1)

Branch `claude/project-thread-xgknzg`. Folder `features/crafting/`, configs
`data/config/crafting/`, content `data/recipes/`, `data/stations/`, new `data/items/` files,
plain-language guide `docs/CRAFTING_TUNING.md`, minigame contract
`features/crafting/MINIGAME_INTERFACE.md`.

### Implemented
- **Minigame plug-in interface.** `CraftMinigame` base class, `CraftMinigameContext` (step,
  inputs, material, implements with power, precision and visible sway, own config, shared clock,
  working stamina), `CraftMinigameResult` (speed and precision scores, seconds, stamina, mana,
  consumables, failure and why). A minigame registers itself with a `minigame.tres` in its own
  folder; nothing shared is edited. `CraftBench` runs one headlessly for scripted players, and
  `features/crafting/bench/minigame_bench.tscn` plays one by hand.
- **Stand-in minigame.** Two sliders (speed, precision), a stamina slider and a Fail button, used
  for every step until the real minigames register.
- **Recipes as steps.** Six recipes (billets, pickaxe, hammer, chisel, shovel, tongs) as data. A
  run shows the whole chain from what Rascal holds: billets he already has show as done in their
  colour and the run starts after them; missing billets add their own smelt and cast steps.
- **Grades.** Score = 50% speed + 50% precision; S 90, A 75, B 55, C 35, else F. A step cannot
  beat its worst graded input, so an item carries its lowest step grade. F stops the run; the
  step's inputs are lost and half the metal comes back as scrap, which replaces ore in a charge.
  Molten metal cannot be stored: smelting and casting run back to back.
- **Graded items, Quality 1.** Grades ride on the existing inventory: each grade of an item is
  its own stack (two B billets stack, a B and an S do not) through `CraftItems`, with no change
  to `Inventory`.
- **Stations** (furnace with bellows, casting bench with crucible and moulds, forge with anvil and
  quench tank, workbench) as data with Low and High tiers and part slots. Tools are Rascal's best
  of each design on the workshop rack or in his pack.
- **Tool grade never caps the score.** Grades only change the power and precision a minigame
  is handed. Tested: perfect play is an S with the C kit on Low stations.
- **Working stamina** (30% of max mana, refills 1 per minigame second, then real mana) and work
  units through survival's `try_spend_work` (a pickaxe is 14 units of food and water).
- **Minigame clock and speed slider** (100 / 85 / 70 / 50%): everything in a minigame runs on it,
  so a slowed run scores the same. The Guide pauses it.
- **Records and repetition.** Every pass stores a record with grade, input grade, equipment and
  costs. Repeat one step or the whole item in one click; it needs equal or better inputs and
  equipment, reproduces the grade and costs (with recorded time crediting stamina), pays no XP.
  Three kept per step: best grade and cheapest per grade, pinned ones never dropped.
- **XP and levels.** XP only for a new or improved manual grade (40 / 60 / 80 / 100% of the
  step's value). 500 XP in the slice tier over 20 levels (22.5 per level); 450 XP reaches level
  21, which opens the next tier. Level cap 300.
- **Transmutation** ("Just fucking transmute it"), hidden until learned: perfect speed and
  accuracy, no tools or station, step work units × 3 mana, no XP, its own repeatable record, and
  it cannot beat a lower-grade input.
- **Screens.** Step bar across the top (gold S, green A, yellow B, red C, dark F with a cross,
  grey pending, bright outline on the current step, a pip with the best grade still possible and
  the reason on hover). Quality review after every step (speed and precision bars, score, grade,
  what limited it, tools used, XP, new record, costs; Continue or Stop here). Guide card (steps,
  temperature bands by colour and number, which tool suits which job, speed setting). Mana bar
  with the stamina strip. Practice mode for any step (nothing used or recorded).
- **Test workshop.** The four stations stand beside Rascal's home in the start area; E opens the
  workshop. Its test panel switches each station Low or High, swaps the tool kit between grades
  C, B, A and S, sets minigame speed, unlocks transmutation, forces the stand-in, gives
  materials and refills mana. A crafted pickaxe can be equipped from the carried list. Also
  runnable alone: `features/crafting/workshop/test_workshop.tscn`.
- **Crafted pickaxe as a tool.** `CraftTools.make_tool_instance` turns a graded pickaxe into a
  normal `ToolInstance` (C 1.00 / 200, B 1.35 / 280, A 1.70 / 340, S 2.00 / 400), so mining
  feels a better pickaxe with no change to mining.
- **Placeholder sound.** Eleven original synthesised cues (open, step start, one per grade, new
  record, assembly, transmute, stand-in), generated by
  `features/crafting/audio/tools/generate_crafting_audio.py`. Silent in headless runs.
- **Progress** (records, XP, learned transmutations, silver at 0) and the workshop outlive a
  world, and `CraftProgress` saves to and loads from a dictionary, ready for saving.

### Tested
- Headless: 58 crafting tests in `tests/unit/test_crafting_*.gd` (contract, rules, screens and
  world placement, every crafting script compiles) plus the whole existing suite: 219
  passed, 0 failed.
- Screenshots under Xvfb (`tests/capture_crafting.tscn`): the workshop beside home, the workshop
  screen, the step bar mid-run with a review, the stand-in, the Guide, the choice card with a
  record and transmutation.
- Not tested by a human yet. Nothing has been played on Windows.

### Shared files touched (small and additive)
- `autoload/events.gd`: a Crafting section with five signals.
- `tests/test_runner.gd`: a test file that does not compile now counts as a failure. Before, its
  tests were silently reported as passing.
- `data/items/`: fifteen new item files (billets, scrap, heads, tools, handle, oil).

### Deviations and decisions
- **`iron_ore` fallback.** The cave ore thread adds `iron_ore`. Until it lands, crafting uses a
  stand-in definition in `features/crafting/data/fallback_items/`; once the real item exists the
  real one wins automatically. The fallback can then be deleted.
- **The basic pickaxe is not renamed yet** (thread 7's job). Crafted pickaxes are separate
  `boughsteel_pickaxe` items; equipping one replaces the belt's pickaxe.
- **The speed slider is on the Guide card and the test panel.** There is no options menu yet.
- **No new input actions.** Space is read directly by minigames; E opens the workshop.
- **Design documents that landed on main during this work** (COMMERCE, INVENTORY,
  PROGRESSION_RECOVERY) are followed where they touch the core: silver is a two-decimal number;
  a step uses the lowest grade of an input that will do, with a tick box for the best; a tier
  spans 20 levels instead of 10, since the slice's content should be worth about 20 profession
  levels. Multi-tile pickaxe coverage (A two tiles, S four) belongs to mining and is not built
  here.
- **Assembly with no graded inputs** takes grade B (`CraftRun.UNGRADED_AUTOMATIC_GRADE`). Never
  happens in the slice.

### Open questions
- None blocking. The numbers in `docs/CRAFTING_TUNING.md` all wait for playtesting.

---

## 2026-12-11: Wave 3, supports and cave-ins (section 11)

Branch `claude/project-thread-gqrb2w`. Folder `features/structure/`, config
`data/config/structure.tres`, plain-language guide `docs/STRUCTURE_TUNING.md`.

### Changes after Stalker's answers (2026-12-11)
- **Cave-in damage is 70** (was 35).
- **Unstable tiles never fall on their own.** Roofs only come down after a warning.
- **The warning swells.** The rumble starts quiet and grows louder until the roof falls, and the
  camera shake builds with it (0.4 to 2 px). The placeholder rumble is a new, more unsettling loop:
  grinding rock, groans and trickling pebbles (still original and synthesised).
- **Load-bearing supports.** The first click on a support that is holding the roof is refused and a
  yellow danger symbol appears over Rascal's head. For 60 seconds the next click breaks the support
  (item returned) with no second symbol. After 60 seconds the symbol comes first again.
- **Breaking a load-bearing support collapses the roof instantly**, with no countdown.
- **Supports can be walked through** (already the case; now covered by a test).

### Approved deviation from the assignment (Stalker, 2026-12-11)
The assignment asks for every cave-in to be telegraphed for about three seconds. Stalker has
overridden that for one case: when Rascal breaks a support he was just warned about (the danger
symbol), the roof it held falls at once. Every other cave-in keeps the full warning. Switch:
`instant_collapse_on_support_removal` in `data/config/structure.tres`.

### Implemented
- **Local stability.** Every dug tile is measured in steps through open ground to the nearest
  anchor: a natural passage (cave generator's `natural_open_cells`, always stable), a wooden
  support, or rubble. 1 to 3 steps stable, 4 unstable, 5+ critical. Diagonal steps count as one;
  stability never passes through a diagonal crack between two solid tiles.
- **Wooden supports.** Hold right mouse on an open tile within 2 tiles (0.5 s) to put one up; hold
  on a support (0.75 s) to take it down and get the item back. Stability is recalculated on place
  and remove. Rascal is topped up to 10 supports when a cave starts (stand-in for crafting).
  Supports are roof timbers: they don't block movement.
- **Cave-ins.** A critical tile starts a cave-in covering it and the unsafe tiles joined to it:
  3 s of rumble, pulsing red tiles with a timer bar, falling pebbles and a light camera shake, plus
  a "Cave-in!" countdown on the HUD when Rascal is under it. A support that makes the ground safe in
  time calls it off. Then the tiles become rubble with a dust burst and a heavy shake.
- **Rascal caught.** 35 damage (through survival), then moved to the nearest safe tile he has
  explored, walking open ground only (never through walls, never into unseen chambers, never into
  another falling area), within 10 steps. With nowhere to go, the roof spares his tile instead of
  burying him. Standing just outside is safe; brushing the edge only nudges him back onto his tile.
- **Rubble** is the existing `rubble` terrain: 2 strikes, no drops, not a mineral.
- **Edge cases.** Taking down a support that holds the roof starts the usual warning (the HUD warns
  while you hold). Overlapping trouble: a tile belongs to one cave-in at a time and new tiles get
  their own full warning. Partly braced cave-ins drop the braced tiles and keep the rest on the same
  timer. A cave-in that blocks a tunnel doesn't chain: rubble braces the tiles beside it.
- **Visibility.** Collapses Rascal doesn't witness don't reach his remembered map until he sees
  them again; warnings and pebbles are drawn only on tiles he can see.
- **Audio** comes from the existing events: `structure_rumble` during warnings, `cave_in`,
  `support_place`, `support_remove`, `player_hurt`. Leaving the cave mid-warning stops the rumble.
- **F4 debug overlay:** step count and colour per dug tile, supports "S", natural passages
  outlined, seconds left per cave-in.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-11)
`godot --headless --path . res://tests/test_runner.tscn` → **150 passed, 0 failed** after the
changes above (5 new: `test_structure_stability.gd` 11, `test_structure_world.gd` 12,
`test_audio.gd` 1). The new ones cover: a broken load-bearing support collapses at once with no
warning event; first click refused with the symbol, second click breaks it, 70 damage and safe
relocation; the 60-second window expiring; a click (no hold) is enough inside the window; Rascal
walks through a support; the rumble is quiet at the start of a warning and loud near the end.
The first version ran 145 passed, 0 failed, twice
(19 new: `test_structure_stability.gd` 10, `test_structure_world.gd` 9). Covered: 1–3 stable,
4 unstable, 5 critical; natural passages stable and read from generated caves; a support in time
cancels a cave-in and extends safe digging by 3; collapse exactly after the warning, into
resource-free rubble that digs out in 2 strikes; partial bracing; support removal starts a cave-in;
overlapping cave-ins keep separate full timers; a collapse that blocks a passage doesn't chain and
open ground no longer crosses it; the safe-tile search follows open ground, avoids unexplored tiles
and returns nothing when sealed in; no bracing through diagonal cracks. In a real World: underground
only, top-up to 10, place/recover with inventory, reach and walls, hold timing and release, caught
Rascal takes 35 damage and lands on the nearest safe tile up the shaft and can walk away, escaping
in time costs nothing, nowhere safe spares his tile, unseen collapse stays out of memory until seen,
no pebbles drawn out of sight, sounds play, rumble starts and stops, F4 toggles.
Screenshots under Xvfb (`tests/capture_structure.tscn`, seed 12345) checked by eye.

**Not yet verified:** Windows, and real mouse feel of the hold-to-place timing.

### Configurable values (prototype, not balance)
All in `data/config/structure.tres`; see `docs/STRUCTURE_TUNING.md`. Stable 3, unstable 4, diagonal
steps on, rubble braces on, warning 3.0 s, unstable tiles join the collapse, unstable self-collapse
chance 0, damage 70, relocation 10 steps, 10 supports per cave, reach 2 tiles, place 0.5 s,
remove 0.75 s, danger window 60 s, instant collapse on breaking a load-bearing support, warning
shake 0.4 to 2 px. Rumble swell: `RUMBLE_QUIET_DB` -26 and `RUMBLE_RAMP_SECONDS` 3 in
`autoload/audio.gd`.

### Architectural decisions
- Distance is walked through open ground, not measured straight through rock, so a support in one
  tunnel never props up a neighbouring one.
- Only dug tiles are searched, so recalculation stays cheap on big caves.
- Rubble braces its neighbours. Without that, a cave-in that blocks a tunnel could cut later digging
  off from every anchor. Switchable.
- Shared files touched: `autoload/audio.gd` (rumble swell), `audio/sfx/structure_rumble_loop.wav`
  and its generator, `audio/README.md`, one test in `tests/unit/test_audio.gd`. Nothing else: the
  feature uses existing `Events` signals, `DebugFlags` F4, `wooden_support.tres` and `rubble.tres`.

### Deviations from approved design
- Supports are given at cave start rather than crafted (woodworking isn't in this assignment).

### Open questions for creative direction
1. ~~Unstable tiles caving in on their own?~~ answered: never, only when warned.
2. ~~Damage and warning?~~ answered: 70 damage; the warning is a swelling rock rumble with a light
   shake.
3. ~~Load-bearing supports?~~ answered: refuse once with a danger symbol, then the next click within
   60 s breaks it and the roof falls at once.

---

## 2026-12-10: Wave 3, surface mining area (section 12)

Branch `claude/project-thread-kxscb4`. Folder `features/surface/`, config
`data/config/surface_mining.tres`, tuning guide `docs/SURFACE_TUNING.md`.

### Implemented
- **Surface mining area**: a procedurally laid out meadow (56 × 36 tiles) with trees, unminable
  rock outcrops and small, visible mineral nodes of **coal, copper and ruby only** (no diamond).
  No tunnels, supports or cave-ins: the nodes are the only thing that can be mined.
- **Nodes are ordinary mineral terrain** (`coal_node`, `copper_node`, `ruby_node`), so the existing
  mining and prospector code runs on them unchanged: directional strikes toward the mouse, the
  same pickaxe power, swing speed and durability, the same work costs (food and water 1:2, then
  mana), the same inventory and floor drops, the same crack stages, particles and sounds. Node
  hardness, drop and XP match the underground ore rock (5 / 6 / 8 strikes with the basic pickaxe).
  A broken node leaves grass. Partial damage is kept for the visit.
- **Prospector** uses its existing surface mode: an arrow toward the nearest node (no distance)
  and the floating ore symbol.
- **Less productive than underground, easier to reach.** A visit averages about 21 ore (14 coal,
  6 copper, 1–2 rubies) against about 137 ore tiles in a default cave (both measured over 20
  seeds). Copper starts 10 tiles out; rubies at least 22 tiles out and pushed toward the far side.
- **Getting there**: a signpost beside Rascal's start (E), F11 from anywhere, or launch with
  `-- --surface [--seed=N]`. A signpost at the bottom of the surface area (E) walks back home.
  Each visit is a new area from a printed, reproducible seed. Inventory, tools and survival stats
  carry over both ways.
- Every node is guaranteed reachable on foot with an open side to mine from; nodes keep a 2-tile
  gap so each reads as a separate rock; trees and outcrops keep clear of nodes and of the arrival
  clearing.
- Placeholder art: boulder tiles with coloured ore flecks (PNG, drawn by
  `features/surface/tools/make_placeholder_art.py`), grass, grey outcrops, round trees, wooden
  signposts. A short arrival hint explains the area.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **137 passed, 0 failed** (11 new in
`test_surface_mining.gd`). Covered:
- Generation: same seed gives the same area, another seed a different one; over 15 seeds every
  node count and size is within its rule, nodes are one connected piece, keep the gap and their
  minimum distance from the arrival point, only coal/copper/ruby node terrain is minable, and
  every node can be walked up to. Over 8 seeds the surface has under a third of a cave's ore.
- Node terrain takes the same strikes, drops the same item and gives the same XP as the matching
  underground ore.
- In a real surface World: aiming toward the node targets it, aiming at grass targets nothing;
  the node breaks on exactly the expected strike, damage stages only rise and reach "nearly
  destroyed" first, the cell becomes walkable grass, coal goes into the inventory, durability drops
  one per strike, food and water are spent. Partial damage stays; with no food, water or mana the
  strike is refused and nothing changes.
- Surface prospector: positive reading pointing at the nearest node, coal symbol, HUD text with no
  number or distance, reading announced at the fixed surface strength.
- Main scene: `start_surface` loads mining, prospector, survival and surface, not visibility or the
  cave door, and announces `expedition_started(&"surface", seed)`. The start-area signpost (kept
  clear of the home bed) opens the surface, the surface signpost returns home, the inventory is
  the same object throughout. F11 is bound and opens the surface from inside a cave. No surface
  signpost in caves.
- Main scene ran 120 frames headless with no errors, both normally and with `-- --surface --seed=5`.
  Screenshots under Xvfb (`tests/capture_surface.tscn`) checked by eye: start signpost, arrival,
  a cracked coal node, the prospector arrow and symbol, zoomed out.

**Not verified:** Windows, real mouse and keyboard feel, and whether the amounts feel right in play.

### Known issues
- Rascal draws over a node directly north of him (same depth-sorting issue as cave walls).
- No surface ambience yet (the audio thread's ambience table only lists caves); the surface is quiet.

### Configurable values (prototype, not balance) — `data/config/surface_mining.tres`
| Value | Current |
|---|---|
| Area size | 56 × 36 tiles |
| Arrival clearing | 4 tiles |
| Trees / outcrops / outcrop size | 45 / 7 / 3–8 tiles |
| Gap between nodes / scenery clearance | 2 / 1 tiles |
| Coal nodes | 6–8 nodes of 1–3 tiles, from 6 tiles out |
| Copper nodes | 3–5 nodes of 1–2 tiles, from 10 tiles out, prefer far 0.3 |
| Ruby nodes | 1–2 nodes of 1 tile, from 22 tiles out, prefer far 0.8 |
| Node hardness | `data/terrain/*_node.tres`: coal 5, copper 6, ruby 8 (same as underground) |
| Signpost use range | 1.3 tiles |
| Arrival hint | 8 s |

### Architectural decisions
- Nodes are terrain cells rather than separate node objects, so excavation, cracks, durability,
  work costs and the surface prospector are reused with no changes and no copies.
- Separate node terrain files (not the cave ore files) so surface nodes can look like boulders on
  grass, leave grass behind, and be tuned apart from underground ore if wanted. They start equal.
- Each visit is a fresh, seeded area, like caves. Persisting surface deposits is left for the hub
  and save work.

### Shared files touched (small, additive)
- `project.godot`: new input action `debug_surface_area` (F11).
- `autoload/events.gd`: new signal `surface_area_requested`.
- `scenes/main.gd`: `start_surface(seed)`, F11, the signal, and `-- --surface`.
- `data/terrain/`: new `grass`, `rock_outcrop`, `coal_node`, `copper_node`, `ruby_node`.
- `data/config/surface_mining.tres` (new). `README.md` controls, `docs/ARCHITECTURE.md` notes.
- For the supports and cave-ins thread: structure code should stay off on `kind == &"surface"`.

### Deviations from approved design
- None known. Surface deposits regenerate every visit (prototype); the design's "authored deposits
  finite" belongs to the overworld, not this test area.

### Open questions for creative direction
1. Is about 21 ore per visit the right amount, or should the surface be richer or poorer?
2. Should surface nodes be quicker to break than underground ore (they match it now)?
3. Should the surface area stay the same between visits (finite, depleting) instead of new each time?

---

## 2026-12-10: Wave 2, survival, mana and sprint reserve

Branch `claude/project-thread-dmnswm`. Folder `features/survival/`, config `data/config/survival.tres`.

### Changes after first playtest (Stalker, 2026-12-10)
- **Sprinting always costs the sprint reserve**, with or without enemies nearby. The
  danger-proximity rule (3x enemy view range), the red test enemy, the F6 danger rings and the
  `danger_proximity_changed` signal are removed. This replaces the assignment's danger rule.
- **The reserve refills for free whenever Rascal isn't sprinting**, standing still or moving
  (4 per second; empty to full in 5 s. Doubled from 2 per second at Stalker's request.)
- **The sprint reserve is a thin translucent bar laid over the bottom of the mana bar** instead of
  a bar of its own.
- **At 0 health nothing happens outside battle**; defeat belongs to future combat. Health already
  clamped at 0 with no other effect, so no code change.
- Unchanged: once the reserve is empty, sprinting draws ordinary mana (provisional). Once both are
  empty, sprint is blocked until Shift is released, so a trickle of regeneration can't make Rascal
  flicker between walking and sprinting.

### Implemented
- `PlayerStats` (simulation only): health, mana, food, water and a separate sprint reserve sized at
  20% of maximum mana. No stamina; walking costs nothing.
- **Work costs.** `try_spend_work(units)` charges food and water at 1:2. Whatever food or water is
  missing is paid in mana (reserve energy), including a partial shortfall. If mana can't cover it,
  the work is refused and nothing is spent; `Events.work_energy_exhausted` fires once per episode.
  Walking is never blocked. One work unit = one basic pickaxe strike (the excavation thread decides).
- **Sprint reserve** (as revised above). Sprinting drains the reserve, then ordinary mana
  (provisional, can be turned off in config). With neither left, sprint is blocked and Rascal walks.
- **Home recovery.** A placeholder bedroll near spawn on sandbox and hub maps (or wherever map
  metadata `home_cell` says). Press E beside it to sleep: mana full, health raised to at least 50%
  (never lowered), sprint reserve full, no free food or water.
- **HUD.** Prototype bars for health, mana (with the sprint reserve overlaid), food and water,
  top left, plus status lines (out of food/water so work uses mana, too exhausted to work, sleep
  prompt). The final HUD layout is wave 4.
- **Debug.** F6 shows buttons that refill or empty each stat. F7 refills everything.
- Stats persist between worlds (`SurvivalFeature.persistent_stats`), so leaving an expedition keeps
  Rascal's state. `reset_persistent_stats()` starts fresh.
- New signal on `Events`: `player_rested(location)`.
  Survival emits the existing `player_damaged` and `work_energy_exhausted`.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10, after the playtest changes)
`godot --headless --path . res://tests/test_runner.tscn` → **43 passed, 0 failed** (18 survival). Covered:
- Stats: start full, reserve is 20% of max mana; work uses food and water at exactly 1:2 and no mana;
  missing food is paid in mana while water is still used; a partial shortfall only charges mana for
  the shortfall; unaffordable work is refused with nothing spent and announced once per episode;
  sprint uses reserve, then mana, then stops; mana fallback can be disabled; regeneration is free
  and caps at max; home sleep follows the baseline rules; damage clamps at 0 and emits
  `player_damaged`; each debug restore works.
- In a real World with physics frames: the feature joins group `player_stats`; the HUD has health,
  mana, food and water bars with the sprint reserve overlaid on mana and no separate sprint bar;
  walking costs no food, water or mana; the reserve refills standing still and walking at no cost;
  sprinting with no enemy around drains reserve, then mana, then drops Rascal to walking speed,
  stays blocked while Shift is held and resumes after it is released; the sandbox gets a bed on open
  floor; E sleeps only when beside the bed; F7 refills everything; stats carry over to a new world.
- The movement test that blocks sprint by hand still passes: survival only changes
  `Rascal.sprint_permitted` when its own verdict changes.
- Rendered the sandbox under Xvfb and checked the mana bar with the reserve overlay by eye.

**Not yet verified:** Windows, real keyboard feel, and the excavation thread actually calling
`try_spend_work` (its branch isn't merged yet).

### Configurable values (prototype, not balance) — `data/config/survival.tres`
| Value | Current |
|---|---|
| Max health / mana / food / water | 100 / 100 / 100 / 100 |
| Sprint reserve | 20% of max mana (20) |
| Food per work unit / water per work unit | 0.25 / 0.5 (about 400 strikes of food, 200 of water) |
| Mana per missing food / per missing water | 2.0 / 2.0 (1.5 mana per strike with both empty) |
| Sprint cost | 0.5 per tile (full reserve ≈ 40 tiles ≈ 5 s at sprint speed) |
| Reserve regen when not sprinting | 4 per second (empty to full in 5 s) |
| Mana sprint fallback | on |
| Home sleep health floor / bed reach | 50% / 1.5 tiles |

### Architectural decisions
- Stats are a plain `RefCounted`; the feature node owns frame logic and is the `player_stats`
  group member other features call. Survival runs its physics step before Rascal's
  (`process_physics_priority = -10`) so the sprint verdict applies the same frame.
- Sprint cost is per tile moved (from `Events.player_moved`), so pushing into a wall costs
  nothing; regeneration is per second.
- Home placement comes from the map kind or `home_cell` metadata, so the wave-4 hub can position it.

### Deviations from approved design
- Sprinting costs the reserve everywhere, not only within 3x an enemy's view range, and the reserve
  refills while standing still. Both per Stalker's playtest direction, replacing the assignment.
- The mana fallback for sprinting is the assignment's provisional choice.

### Open questions for creative direction
1. ~~What happens at 0 health?~~ answered: nothing outside battle; defeat is for future combat.
2. ~~Should sprint danger need line of sight?~~ moot: sprint now always costs the reserve.
3. ~~Should safe sprinting refill the reserve?~~ answered: the reserve refills whenever Rascal isn't
   sprinting, standing or moving.
4. Are the work costs roughly right? From full, Rascal can strike about 200 times before water runs
   out, then about 100 more with mana covering the water (food still lasts). With both provisions
   empty, a full mana bar pays for about 66 strikes.
5. Once the reserve is empty, should sprinting keep drawing ordinary mana (current), or stop?

---

## 2026-12-10: Excavation and pickaxe durability (sections 8 and 9)

### Changes after first playtest (Stalker, 2026-12-10)
- **Directional digging.** Rascal now digs the adjacent tile in the direction of the mouse; the
  cursor no longer needs to be over the tile. The target is the first solid cell along a ray from
  Rascal toward the mouse whose nearest edge is within reach. Reach is now measured to the tile's
  nearest edge, and the basic pickaxe reach changed from 1.75 to 1.0 tile (adjacent tiles only).
  The mouse-cell outline is hidden while the pickaxe is selected and the target tile is outlined
  instead.
- **Full inventory drops ore on the floor** as a pickup where the tile was, instead of losing it.
  Walking over it picks it up once there is room (`item_collected` fires then).
- Swing speed (0.35 s) approved as is.
- Tests: **51 passed, 0 failed** (4 new: directional targeting, edge-distance reach, digging
  toward the mouse in a real World, ore dropped and picked up). Checked a render by eye under Xvfb.

Branch `claude/project-thread-xarjnl`. Everything lives in `features/mining/` (see its README),
plus two small shared edits: `tool_repaired` signal and the stage-4 note on `tile_struck` in
`autoload/events.gd`.

### Implemented
- Mouse-directed excavation: hold left mouse with the pickaxe selected (key 1) to strike the
  cell under the cursor once per `swing_interval`. The first swing is immediate; releasing and
  clicking again cannot beat the swing timer. Holding over open ground or an unreachable wall
  does not swing, wear the tool or cost work.
- Reach and line of reach: the target must be within the tool's reach of Rascal's centre and some
  part of it must be visible in a straight line that crosses no other solid cell. No mining
  through walls or through a diagonal pinch; diagonal faces with an open side are mineable.
- Per-terrain work: damage accumulates in `TerrainMap`, so partly mined tiles keep their progress
  for the whole expedition. Strikes needed = `ceil(hardness / mining_power)`.
- Breaking: the cell becomes its `broken_into` terrain (floor) and is walkable at once; ore is
  awarded only on the breaking strike; rubble and stone award nothing. Mining XP is counted
  (prototype counter shown in the HUD panel).
- Five damage stages: undamaged, lightly cracked, heavily cracked, nearly destroyed (cracks plus
  missing corner chunks and darkening), broken. Reusable placeholder crack overlays are generated
  at startup (two variants); illustrated overlays can be dropped into `MiningConfig.crack_textures`.
- Strike feedback: stone chips thrown off the face toward Rascal in the rock's colour, a white
  hit flash, a small camera nudge, Rascal turns to the target and swings a placeholder pickaxe.
  Breaking adds a debris burst, dust, ore glints and a floating "+1 Copper ore". Sounds are the
  audio thread's: it listens to the Events below.
- Pickaxe: power, swing interval, reach, durability from `data/items/basic_pickaxe.tres`
  (`ToolDef`). Each landed strike costs `durability_per_strike`. At zero the pickaxe stays on the
  belt but refuses to strike, with a HUD hint. F8 repairs all carried tools.
- HUD panel: pickaxe name, durability bar (green, amber at 40%, red at 15%) and hints ("Pickaxe
  worn out", "Too tired to mine", "Inventory full"). Aim outline turns gold on a mineable cell,
  red on an unreachable, unbreakable or refused one.
- Work cost: one hook, `Excavation._try_spend_work()`, calls `try_spend_work(units)` on the
  survival node in group `player_stats` (PR 2), so no wiring is needed when survival merges.
  Without survival, work is always available.
- Events: `tool_swung`, `tile_struck` (stage 1-4, 4 = the breaking strike), `tile_broken`,
  `item_collected`, `tool_exhausted`, new `tool_repaired`.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **47 passed, 0 failed** (22 new).
- `test_mining_rules.gd` (13): basic pickaxe breaks soft earth / stone / ore rock / hard rock in
  2 / 4 / 6 / 8 strikes with the expected stage sequence; damage persists while mining elsewhere;
  ore only on break, none from rubble or stone; full inventory reports lost ore; floor, bedrock,
  out-of-map, out-of-reach, behind-a-wall and corner-pinch targets refused; diagonal face around
  an open corner allowed; refused strikes cost nothing; durability per strike, exhaustion keeps
  the tool, `tool_exhausted` once, repair; custom tool stats change strike counts without code;
  survival can refuse work and is asked for `work_per_strike`; event order and payloads.
- `test_mining_feature.gd` (9, real World and physics frames): feature loads, skips the hub;
  holding breaks stone after four swings at the 0.35 s cadence; release stops, click spam does
  not speed up; no mining with the prospector selected; crack overlay stages 1, 2, 3 then gone;
  chips, flash and swing animation spawn and the camera nudge returns to zero; ore lands in the
  inventory; worn-out pickaxe stops and is kept, F8 (real input event) repairs it; Rascal digs
  through a wall and walks through the new tunnel.
- Main scene ran 120 frames headless with no errors. Rendered under Xvfb and checked by eye:
  crack stages, hit flash, debris and popup all draw.

**Not yet verified:** real mouse feel on Windows, how strikes feel with sound (audio thread), and
survival refusing work in a real game (only tested with a stand-in stats node).

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Mining power / swing interval / reach / durability | `data/items/basic_pickaxe.tres` | 1.0 / 0.35 s / 1.0 tile to the tile's edge / 200 |
| Floor pickup radius | `features/mining/ground_items.gd` `PICKUP_RADIUS` | 14 px |
| Terrain hardness | `data/terrain/*.tres` | soft 2, stone 4, ore 6, hard 8, rubble 2 |
| Durability per strike | `features/mining/mining_config.tres` | 1 |
| Work units per strike | same | 1.0 |
| Crack darkening per stage | same | 7% |
| Chips / debris / dust particles | same | 9 / 26 / 10 |
| Hit flash | same | 0.09 s at 45% |
| Camera nudge strike / break | same | 1.2 px / 3 px over 0.12 s |

### Decisions
- Swings only happen at a valid target, so the swing timer never eats a click aimed at air.
- The line-of-reach check samples the cell's centre, edge midpoints and corners: a wall face
  Rascal can see is mineable even when the line to its centre clips a neighbouring corner.
- ~~Ore that doesn't fit in a full inventory is lost~~ now dropped on the floor (Stalker).

### Open questions for creative direction
1. ~~Is 0.35 s per swing the right rhythm?~~ Answered: yes. Should mining slow Rascal's walking?
2. ~~Full inventory~~ answered: ore drops on the floor.

---

## 2026-12-10: Placeholder audio, buses and volume control (section 14)

Branch `claude/project-thread-vjnfoq`. Owns `autoload/audio.gd`, `audio/`, `default_bus_layout.tres`.

### Changes after first play (Stalker, 2026-12-10)
- Sound judged "decent for a placeholder".
- **Prospector readings now grow with the ore found.** The single positive chime became three
  sounds: faint (one soft G5 note, -12 dB), moderate (two rising notes ending on E6, -7 dB) and
  strong (three brighter notes ending on C7 with a shimmer, -2 dB). Audio picks one from an
  optional third `strength` argument on `prospect_reading` (the prospector's faint / moderate /
  strong bucket, 1–3), agreed with the prospector thread. Until that argument is emitted, a
  positive reading plays the moderate sound. Tested: each strength plays its own cue, cue volume
  rises with strength, and the last note's measured pitch rises (786 / 1317 / 2093 Hz). Not heard.
- Other sounds are byte-identical to the first version (the new sounds use their own random
  generator so the shared seed did not shift).

### Implemented
- **36 original placeholder sounds** synthesised by `audio/tools/generate_placeholder_audio.py`
  (numpy, fixed seed, so re-running gives byte-identical files). Covers every sound section 14
  lists: walking (4 variants), sprinting (4, heavier), pickaxe swing (2), soft / stone / hard / ore
  impacts (3 each; ore adds a crystal chime so finding ore is audible), terrain break (2),
  resource collection, support placement and removal, positive and negative prospector readings,
  a seamless 3 s structural rumble loop, cave-in (2), taking damage (2), plus a tool-exhausted
  clunk and an optional **quiet 24 s cave ambience loop** (low air, water drips, distant creaks).
- **Cues** (`audio/cues/<id>.tres`, `SoundCue` resource): variants, bus, volume, pitch spread,
  volume spread, positional or flat, max overlapping instances, minimum gap. Variants rotate
  randomly and never repeat back to back.
- **Pitch variation** on repeated sounds: footsteps ±8 %, impacts ±4–7 %, swings ±6 %, breaks
  ±6 %, plus ±1–1.5 dB volume jitter.
- **Buses**: Master (with a hard limiter at -0.5 dB so stacked impacts can't clip) ← SFX and
  Ambience.
- **Volume control**: `Audio.set_volume(bus, 0..1)` / `get_volume`, saved to
  `user://audio_settings.cfg`. A collapsed **"Sound" button** at the top of the HUD panel column
  opens Master / Effects / Ambience sliders.
- **Wired to `Events`**, so other threads' features get sound by emitting what they already emit
  (full map in `audio/README.md`). Impacts, breaks and supports play at the cell's position
  (gentle panning, fading out around 37 tiles away); readings, damage and the rumble play flat.
  The rumble starts on `collapse_warning`, is shared by overlapping warnings, and stops when the
  last one is cancelled or collapses (or its time + 1 s passes, as a safety net).
- Cave ambience fades in on underground and sandbox maps and fades out when the world closes or
  on `expedition_ended`. Surface and hub maps are silent for now.
- How to replace any sound: `audio/README.md`. Licences: `audio/LICENSES.md` (no external assets).

### Test results (Linux, Godot 4.7.2, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **38 passed, 0 failed** (13 new in
`tests/unit/test_audio.gd`). Covered:
- Buses exist and route to Master; all 18 cues load real audio on an existing bus; both loops
  are imported as looping.
- Every Events signal above plays the right cue and the player is actually playing; impact
  category `none` is silent; impacts play at the struck cell's centre.
- 24 footsteps: every pitch within ±8 %, more than 10 distinct pitches, no variant twice in a row.
- Spamming 10 sprint footsteps never exceeds the cue's overlap limit.
- Volume: 50 % = -6 dB, 0 mutes, values clamp; restored after the test.
- Rumble: two overlapping warnings give one rumble; cancelling one keeps it; the collapse of the
  other plays the cave-in and fades the rumble out; an unresolved warning stops by itself.
- Ambience starts in the sandbox on the Ambience bus, stops when the world closes, follows
  `expedition_started` / `expedition_ended`, and is off for surface maps.
- The HUD gets one volume panel with three sliders that follow `set_volume`.
- In a real World, walking Rascal plays walk footsteps, sprinting plays sprint footsteps, and
  standing still plays none.
- Main scene ran 120 frames headless with no errors or warnings. Under Xvfb the expanded volume
  panel renders correctly (screenshot checked by eye), and closing the window exits cleanly
  (3 runs, no warnings).
- The generator was re-run and produced byte-identical files; loop seams were checked
  numerically (the jump at the seam is no bigger than an ordinary sample step).

**Not yet verified:** what any of it **sounds like**. This environment has no audio output, so
the sounds were designed and checked as numbers (levels, lengths, loop seams), never heard. The
mix balance, the feel of each impact and the ambience level need Stalker's ears on Windows.
Mining, prospector, supports and survival sounds are also untested against the real features,
which are being built in parallel; they are tested by emitting the same Events those features
will emit.

### Known issues
- Godot 4.7.2 prints "ObjectDB instances leaked / resources still in use" at exit if any sound
  is still playing at the moment the engine quits. Workarounds: closing the window goes through
  `Audio.silence_and_quit()` (stops everything, waits 0.15 s, quits), so Audio sets
  `auto_accept_quit = false`. Code that quits directly should call `Audio.silence_and_quit()`
  instead of `get_tree().quit()`. Headless runs skip ambience (`Audio.ambience_in_headless`) so
  the test runner exits cleanly.
- Clicking the volume sliders also counts as a left click for any feature that polls
  `primary_action` (e.g. a pickaxe swing). The panel is collapsed by default; the integration pass
  may move it into the debug or settings panel (`Audio.add_volume_panel_to_hud = false`).
- `work_energy_exhausted` and the mining thread's new `tool_repaired` signal have no sound yet.

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Per-cue volume, pitch and volume spread, overlap, min gap | `audio/cues/*.tres` | e.g. footsteps -14 dB ±8 %, impacts -4 dB ±4–7 % |
| Bus volumes | in game (Sound panel) or `Audio.set_volume` | 100 % each |
| Master limiter ceiling | `default_bus_layout.tres` | -0.5 dB |
| Impact category → cue | `Audio.IMPACT_CUES` | rubble uses the soft impact |
| Map kind → ambience | `Audio.AMBIENCE_BY_KIND` | underground and sandbox |
| Positional fade distance | `Audio.MAX_DISTANCE` | 1200 px (about 37 tiles) |
| Voices | `Audio.POSITIONAL_VOICES` / `FLAT_VOICES` | 16 / 8 |
| Ambience and rumble fades | `Audio.AMBIENCE_FADE` / `RUMBLE_FADE` | 1.5 s / 0.4 s |

### Architectural decisions
- Sounds are files plus `.tres` cues rather than generated at runtime, so replacing one is a file
  drop and tuning is done in the inspector.
- Audio only listens to `Events`; it adds no signals to `events.gd` and edits no shared scene.
  The one outward touch is adding the volume panel through the documented `hud.add_panel()`.
- 2D positional players for world events and flat players for readings and alerts, both pooled
  in the Audio autoload.

### Deviations from approved design
- None known.

### Open questions for creative direction
1. Should the surface have its own ambience (wind, birds)? Not added, as it wasn't asked for.
2. Should running out of work energy, or repairing the pickaxe, make a sound?

---

## 2026-12-10: Caves v3, coal / copper / ruby, deeper veins grow, prospector symbols

Stalker approved the long caves and asked for three ores (coal common, copper less common with
smaller veins, ruby rare, 1–3 tiles, only near the end), veins that grow larger deeper in, a
generator that is tuned from one config, a 5-screen cave for this test, and prospector symbols.

### Changes
- **Ores**: new terrain and items `coal_ore_rock` → coal (hardness 5) and `ruby_ore_rock` →
  ruby (hardness 8); copper (6) unchanged. Per 5-screen cave: about 10 coal veins, 5 copper,
  2 ruby. Ruby only in the last quarter of the path and within 10 tiles of it.
- **Veins grow with depth**: each rule sets a size range at the entrance and at the exit door,
  and a vein's size comes from how far along the path it is. Coal 5–8 → 10–16, copper 3–5 → 6–10,
  ruby 1–2 → 2–3.
- **One config, plain settings**: `data/config/cave_generation.tres` now sizes everything from
  `main_path_screens` (map size, room counts and ore counts scale with it). Ore rules use
  `veins_per_screen`, `min_veins`, `appears_from`/`appears_until` (share of the path),
  `max_tiles_from_path`, `size_at_entrance`/`size_at_exit` and `exposed_share`. Hardness along
  the path is now `along_path_hardness_at_exit` (relative to the path, so it works at any
  length). New `min_path_rooms` (2). New guide `docs/CAVE_TUNING.md` lists every setting.
- **Prospector symbols**: each scan shows one symbol over Rascal's head per ore type it picked
  up (underground: every type in the cone; surface: the nearest deposit's type), up to 9 in
  rows of 5. They hold 2.5 s and fade over 1 s. Symbols use the ore item's `icon` if set,
  otherwise a badge in the item's colour with its initial. The HUD line also names the types.
  Readings never carry positions or counts.

### Test results (Linux, Godot 4.7.2 headless)
`godot --headless --path . res://tests/test_runner.tscn` → **48 passed, 0 failed**. Over 200 seeds
of the 5-screen cave: entrance to exit door 84–120 tiles (median 102, 5.1 screens); path 2+ wide
on 97–100% of its tiles; 2+ rooms on every path; every vein within its rule's size range for its
depth and inside its window, none touching; exposure and accessibility guarantees hold.
Over 60 seeds: coal 10.4 veins per cave (mean 9.9 tiles; 7.2 near the entrance, 12.4 near the
exit), copper 5.0 (mean 6.0; 4.4 → 7.6), ruby 2.0 (mean 2.5, largest 3, earliest at 0.76 of the
path). Asking for 3 and 10 screens gave 3.4 and 9.8. Prospector: types reported per cone, 9-symbol
layout, symbols fade on time, surface scan shows the deposit's symbol. Screenshot of three
symbols over Rascal checked by eye under Xvfb.

---

## 2026-12-10: Caves v2, long winding main path, rooms and an exit door

Stalker asked for long caves (about 20 screens of main path) that wind and change direction
often, a path that is usually wider than one tile with frequent rooms, extra rooms off the main
path, ore both buried and exposed, and an exit door at the end. Entering stays on F9.

### Changes
- **Layout rewritten** (`CaveGenerator`, generator id `caves_v2`). Map is 96×96 tiles, planned in
  12-tile blocks. The main path is a self-avoiding random walk through 34 blocks that prefers to
  turn (70%) and drifts downward, so it snakes back and forth and ends near the bottom. Each step
  is a 2–3 tile wide tunnel; 45% of the blocks it visits hold an irregular room. Stretches are
  confined to their own blocks so neighbouring legs never merge into shortcuts.
- **Side rooms**: 10 rooms in empty blocks beside the path, each joined by a 1–2 tile tunnel,
  plus 5 sealed pockets with no tunnel (found by digging).
- **Exit door** at the end of the main path (`features/expedition/`): a placeholder doorway;
  stand at it and press E to leave. The cave is discarded and you return to the start area
  (`Events.expedition_exit_requested`, handled in `scenes/main.gd`). F9 still starts a new cave.
- **Ore**: 30 copper veins per cave; 8 start on a passage or room wall (exposed), the rest are
  fully buried (no tile touches open ground). `OreVeinRule.exposed` sets the split.
- **Hardness** keeps the approved gradient, now measured along the path: rock is soft at the
  entrance and along the main path and hardens slowly with distance walked along the path
  (0.003 per tile) and quickly with distance from it (0.1 per tile).
- Metadata adds `exit_cell`, `main_path_cells` and `rooms`.

### Test results (Linux, Godot 4.7.2 headless)
`godot --headless --path . res://tests/test_runner.tscn` → **45 passed, 0 failed**. Over 150 seeds:
- Shortest walk from entrance to exit door: 358–437 tiles, median 404 (17.9–21.9 screens,
  median 20.2, counting a screen as 20 tiles wide at default zoom). Exit always reachable on foot.
- 99–100% of main-path tiles sit in a fully open 2×2 square (path at least 2 wide).
- 6–14+ rooms on every main path (median 14); every side room is joined to the path on foot and
  every sealed room is not.
- Every vein one cluster of 5–15 tiles, none touching; at least 8 exposed and 22 buried in every
  cave; all earlier guarantees still hold (safe entrance, starter vein, accessibility).
- Solid rock 15% soft, 57% stone, 28% hard. Path walls near the entrance are all soft; walls turn
  to stone about 5–7 tiles off the path; rock 20+ tiles off the path is all hard; along the path
  the walls go from soft to stone over roughly the first 250 tiles walked.
- About 270 ms per map including the analysis.
- Exit door: placed at the exit cell, prompt shows beside it, using it discards the cave, returns
  to the start area and fires `expedition_ended` once; no door in the start area.
- Main scene with `-- --seed=17` ran 120 frames headless with no errors; screenshots of the
  entrance and the exit door checked by eye under Xvfb.

**Not yet verified:** how the length and winding feel in real play, and performance of the
combined build (visibility, mining) on the larger 96×96 map.

---

## 2026-12-10: Caves, revision after Stalker's first play

### Changes
- **Rock mix** (Stalker): rock starts soft and is gradually replaced by harder rock, slowly with
  distance from the exit and quickly with distance from the main path.
  - New **main path**: a winding trunk tunnel from the entrance to a cavern about 80% of the way
    across the map, joining the caverns it passes, plus 2 side branches (was: links to the 3
    nearest caverns). Over 200 seeds the main path reaches 43–55+ tiles from the spawn.
  - Hardness score = 0.008 per tile from the exit + 0.1 per tile from the main path + noise
    (±0.45). Soft below 0.6, hard above 1.8, stone between. Measured over 40 seeds: rock beside
    the main path near the exit is all soft, turning to stone about 5–7 tiles off the path, and
    rock 20+ tiles off the path is all hard. Beside the path, rock stays soft for about 30 tiles
    from the exit, then stone creeps in (mean rank 0.6 of 2 at 60+ tiles). The rise is about
    8 times faster per tile away from the path than away from the exit.
  - Overall share of solid rock over 200 seeds: 18% soft, 43% stone, 39% hard (was 25/46/29).
  - `CaveGenConfig`: `exit_hardness_per_tile`, `path_hardness_per_tile`, `hardness_noise_amount`,
    `main_path_depth` replace `depth_hardness_weight`; `connected_caverns` now counts side branches.
  - `CaveAnalysis.distance_field()` added (chamfer distance), used for the path distance.
- **Prospector sound payload** (agreed with the audio thread): `Events.prospect_reading` now carries
  `strength: int` (0 none, 1 faint, 2 moderate, 3 strong) so audio can raise volume and tone with
  ore found. Surface readings send 2 when a deposit is found.

### Test results
`godot --headless --path . res://tests/test_runner.tscn` → **44 passed, 0 failed**. New test
measures the hardness gradients above; the 200-seed guarantee test still passes and now also
checks that the main path always leads at least 25 tiles deep.

---

## 2026-12-10: Milestone 5 (part), procedural caves and the prospector

Branch `claude/project-thread-3ebhfw`. Covers assignment sections 7 and 10.

### Implemented
- **Seeded cave generator** (`core/generation/`). `CaveGenerator.generate(seed)` returns a
  `TerrainMap`. Same seed and config always give the same map. Steps:
  1. A safe entrance room (7×5) at a random spot on the top edge, with an opening in the top row
     (`entrance_cell`, the way out). Rascal spawns in the room.
  2. Natural caverns from a cellular automaton; specks are filled in and oversized halls trimmed.
  3. Winding 1–2 tile natural tunnels link the entrance to the nearest 3 caverns, branching from
     whichever part of the network is closest. Other caverns are sealed pockets found by digging.
  4. Three hardness bands (soft earth, stone, hard rock) from noise plus a depth term, so rock gets
     harder farther from the entrance. No hard rock near the entrance.
  5. Copper veins grown as single connected clusters of 5–15 tiles, stretched along a random axis
     so they read as seams. Veins never touch each other, even diagonally, so every vein the
     player uncovers is one vein of the intended size. A distance bias favours deeper spots.
  6. Guarantees: at least 2 veins reachable by breaking 3 tiles or fewer from the spawn, and at
     least one vein within 10 tiles of the spawn (so the first prospector sweep finds something).
     Extra veins are added beside the passages when a seed falls short.
- Map metadata: `seed`, `spawn_cell`, `entrance_cell`, `natural_open_cells` (open at generation,
  for the stability thread's "natural passages are stable" rule), `veins`, `vein_terrain`.
- `CaveAnalysis`: dig-cost search (fewest tiles to break to reach a cell), walkable region and
  ore clusters. Used by the generator's guarantees, the tests and debug.
- **Fresh expedition each entry**: F9 discards the current map and generates a new underground
  expedition with a random seed (inventory and tools carry over). The seed is printed and shown
  in the F1 panel; launch with `-- --seed=N` to reopen that exact cave. `expedition_ended` and
  `expedition_started` fire on `Events`. The integration pass will move this into the test hub.
- **Prospector** (`features/prospector/`, tool slot 2, click to scan, 0.8 s between scans).
  - Underground: a mouse-aimed cone (12 tiles, 30°) that sees through walls and reports a rough
    signal, "faint", "moderate" or "strong ore signal in that direction", or "nothing in that
    direction". More ore, or nearer ore, reads stronger. The reading carries the aim axis and the
    strength word only, not the bearing, distance or count, so it never reveals a tile. A faint
    cone outline shows the aim while the prospector is selected; a scan pulses the whole cone green
    (brighter for stronger signals) or red (nothing).
  - Surface maps (`kind == &"surface"`): a 40-tile radius scan. A ring sweeps out, then an arrow
    beside Rascal points to the nearest remaining deposit (the HUD says "deposit found, follow the
    arrow"; no distance, per Stalker), or the HUD says no deposits are in range.
    Deposits are terrain marked `mineral`, plus any node in group `&"mineral_deposit"` (hook for
    the surface thread's mineral nodes).
  - Every reading is announced on `Events.prospect_reading(positive, direction)` for audio.
- **F5 hidden-ore overlay**: outlines every ore tile, drawn above everything. Off by default.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **43 passed, 0 failed** (25 existing + 18
new). New coverage:
- 200 seeds (1–200), every guarantee checked on each: spawn and entrance open and connected; no
  ore within 5 tiles and no hard rock within 7 tiles of the spawn; all three hardness types present;
  no bedrock inside the map; natural passages lead out of the room; every vein is one 4-connected
  cluster of 5–15 tiles and no two veins touch even diagonally; every vein reachable by digging;
  ≥2 veins within 3 dug tiles; a vein within 10 tiles of the spawn.
  Measured over those 200 seeds: vein sizes 5–15 (median 10, 2,593 veins); solid rock is 25% soft
  earth, 46% stone, 29% hard rock; natural open area 8–21% (median 14%); nearest vein needs a
  median of 1 dug tile (worst 3); walkable area from the spawn at least 111 tiles (median 174);
  about 100 ms per map including the analysis.
- Same seed gives an identical map; a different seed gives a different one.
- Distance bias: mean vein distance from the spawn rises from 33 to 42 tiles when the bias goes
  from 0 to 4 (40 seeds each).
- Vein count and size follow the config resource.
- F9 flow in the real main scene: new expedition replaces the old world (freed, only one world),
  inventory carried over, new map differs, `expedition_started`/`expedition_ended` fire correctly,
  Rascal arrives at the spawn cell.
- Rascal walks out of the entrance room along a generated passage with real physics.
- Prospector: cone finds ore through solid stone; misses it behind, to the side, out of range;
  cone width respected (10° off: found with 30°, missed with 16°); reading returns the aim, not the
  ore bearing, and the HUD text has no distances or coordinates; hard rock and rubble never read
  as ore. Strength: one distant tile reads faint, a few tiles at mid range moderate, a big nearby
  vein strong; a 12-direction sweep from the entrance over 30 caves gave 301 nothing, 30 faint,
  25 moderate, 4 strong. Surface scan picks the nearest deposit, re-targets after it is mined out, reports "none"
  out of range, and counts `mineral_deposit` nodes. In a real World: no scan with the pickaxe
  selected, cooldown blocks a double scan, readings reach `Events`, HUD updates, surface maps use
  surface mode. F5 overlay is off by default and updates when ore is mined.
- A full 12-direction sweep from the entrance finds ore in 30 of 30 generated caves.
- Main scene launched headless with `-- --seed=5` for 120 frames: no errors. Screenshots of an
  underground scan, the F5 overlay and a surface scan rendered under Xvfb and checked by eye.

**Not yet verified:** real mouse and keyboard play on Windows, how the cone feels in play, and
audio (nothing plays until the audio thread listens to `prospect_reading`).

### Known issues
- Ore tiles currently look different from plain rock everywhere on the map. Hiding them until
  seen is the visibility thread's job.
- The prospector pulse and F5 overlay draw above everything; once fog exists the pulse should
  stay uniform (it is) so it reveals nothing.
- No obstacles or props are placed in caves yet.

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Map size | `data/config/cave_generation.tres` | 72×56 tiles |
| Entrance room, safe radius | same | 7×5, 5 tiles (no ore), +2 (no hard rock) |
| Cavern open chance, smoothing, min/max size | same | 0.42, 5 passes, 12–160 tiles |
| Tunnel wander, wide-tunnel chance | same | 0.4, 0.35 |
| Hardness per tile from exit / from main path, noise amount, frequency | same | 0.008 / 0.1, 0.45, 0.09 |
| Soft / hard thresholds | same | 0.6 / 1.8 |
| Main path depth, side branches | same | 0.8 of the map, 2 |
| Copper veins per map, size, distance bias, elongation | same (`vein_rules`) | 12, 5–15, 0.5, 1.5 |
| Accessibility guarantee | same | ≥2 veins within 3 dug tiles; 1 vein within 10 tiles |
| Prospector cone range / width | `data/items/prospector.tres` | 12 tiles / 30° |
| Prospector surface radius | same | 40 tiles |
| Time between scans | same (`swing_interval`) | 0.8 s |
| Signal strength weights / thresholds | `features/prospector/prospector_scan.gd` | 1.0 near → 0.25 at range per ore tile; moderate ≥ 2, strong ≥ 5 |

### Architectural decisions
- Generation is pure simulation (no nodes) and writes only a `TerrainMap` plus metadata, so the
  surface thread can write its own generator the same way.
- Ore types are `OreVeinRule` sub-resources in the config: a rare ore later is a new rule with a
  higher `distance_bias`, no code change.
- New `TerrainDef.mineral` flag marks prospectable terrain, instead of guessing from drop items.
- "Distance from the entrance" is straight-line tile distance from the spawn for now (the design
  leaves the metric open).

### Deviations from approved design
- None known.

### Open questions for creative direction
1. ~~Underground yes/no or rough strength?~~ answered: rough strength, implemented.
2. ~~Surface distance or arrow only?~~ answered: arrow only, implemented.
3. ~~Cave sizes and rock mix?~~ answered: rock softest near the exit and main path; revised.

---

## 2026-12-10: Wave 2, underground visibility and minimap

Branch `claude/project-thread-u018iy`. Feature folder `features/visibility/`.

### Implemented
- **Line of sight** (`VisibilityMap`, simulation only). A cell is visible when a straight line
  from Rascal's exact position (not his cell) reaches any part of it without crossing a
  vision-blocking cell. Omnidirectional, independent of facing. A line passing exactly through a
  corner is blocked if either side cell blocks, so there is no seeing through a diagonal crack
  where two walls touch. Wall cells tucked into a room's inside corner are shown when both walls
  beside the corner are seen (otherwise every room corner was a black notch).
- **Three states per cell.** Visible: live, full colour. Remembered: last-observed snapshot of the
  terrain, monochrome. Unseen: black. Changes out of sight (e.g. a collapse) do not reach the
  memory until the cell is seen again.
- **Rendering.** `MemoryLayer` (a collision-free TileMapLayer inside TerrainView) draws the
  remembered snapshot over the live tiles; `FogRenderer` (one quad, `fog.gdshader`) blacks out
  unseen cells and greys remembered ones. Fog uses hard cell edges so nothing concealed bleeds
  through. Fog sits at z 5: above terrain and props, below feature overlays (z 10).
- **Excavation updates sight before the next frame is drawn** (terrain changes in sight trigger a
  deferred recompute in the same frame).
- **Minimap** in the top-right corner (`Minimap`). Same rules: visible cells in colour, remembered
  cells grey, unseen cells blank, ore only once exposed. A 40×40-cell window centred on Rascal.
  The F1 debug label now sits under it.
- **F3** (`debug_line_of_sight`) lifts the fog and tints cells by state: green visible, blue
  remembered, red unseen.
- Hooks for later: node in group `&"visibility"` answers `is_cell_visible(cell)` /
  `is_cell_explored(cell)`; nodes in group `&"hidden_when_unseen"` (future creatures) are hidden
  whenever their cell is out of sight. Visibility is not enemy detection and nothing reads it as such.
- Active on `underground` and `sandbox` maps (configurable), so the sandbox shows it today.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **41 passed, 0 failed** (16 new in
`tests/unit/test_visibility.gd`). Covered:
- Walls block sight; the far room and ore inside rock stay concealed with no snapshot.
- From 540 eye positions along a corridor, no cell beyond the first wall face is ever visible.
- Long corridor: both walls stay visible end to end even with Rascal hugging one side.
- Diagonal cracks between touching walls never leak sight (adjacent and from every position in
  the room).
- Memory: cells leaving sight become remembered; an out-of-sight collapse leaves the memory
  showing floor (live tiles and collision are rubble); seeing it again updates the snapshot.
- In a running world: breaking a wall reveals the room behind it before the next frame, fog and
  minimap update (ore appears in colour on the minimap only once exposed); remembered cells show
  monochrome on both; the memory layer has no collision; facing does not change sight; the
  `hidden_when_unseen` group works; the feature skips non-enabled map kinds; the minimap sits in
  the top-right corner; the sight extent covers the whole screen at every zoom level.
- Flood fill vs brute force over 60 random positions in the sandbox: misses 35 of 8,657 visible
  cells (0.4%), all far cells seen only through hairline slivers. Misses hide; they never reveal.
- Timing: sandbox big hall 5 ms per recompute at a 32-tile extent; a fully open 80×80 floor
  takes ~50 ms at 32 tiles but ~7 ms at the default-zoom extent (~13 tiles), which is why the
  extent is bounded by the screen by default.
- Rendering checked by eye under Xvfb (`tests/capture_visibility.tscn` walks Rascal around the
  sandbox and saves play, zoomed-out and F3 screenshots).

**Not yet verified:** Windows, real keyboard/mouse play, procedural cave maps (generation lands in
another wave-2 thread), and frame time on large open caverns at the widest zoom.

### Known issues / deviations
- **Sight extent follows the screen.** Sight is evaluated out to just past the screen corner at
  the current zoom (capped at 32 tiles). Everything on screen is correct, but parts of a large open
  cavern that were never on screen are not mapped on the minimap until they are. Turn off
  `limit_sight_to_screen` to always use 32 tiles (slower in open caverns).
- Sight is recomputed every 4 px of movement, not every frame.
- Remembered cells keep a terrain snapshot only. Remembered tile damage is not drawn separately;
  crack overlays from the mining feature draw on top and are greyed like everything else.
- Static props (obstacles) in remembered areas are shown live but greyed; only nodes in
  `hidden_when_unseen` are hidden. Moving creatures should join that group.
- Rascal can still be drawn over the north wall (milestone 1 known issue); no wall cutaway yet.

### Configurable values (`data/config/visibility.tres`)
| Value | Current |
|---|---|
| Map kinds with line of sight | underground, sandbox |
| Max sight extent | 32 tiles |
| Limit extent to the screen (+ margin) | on, +2 tiles |
| Recompute after Rascal moves | 4 px |
| Remembered brightness / lift / tint | 0.75 / 0.1 / slightly cool |
| Unseen colour | black |
| Minimap cell size / window | 5 px / 40 cells (200 px square) |

### Shared files touched
- `world/hud.gd`: new `add_corner_panel(control)`; the F1 debug label moved into that top-right
  column, under any corner panels. No behaviour change otherwise.
- `data/config/visibility.tres` (new).

### Open questions
- Should remembered areas also keep a snapshot of objects (supports, dropped items) rather than
  greying the live ones?
- Is the screen-bounded sight extent acceptable, or should sight map large caverns beyond the
  screen at some performance cost?
- Minimap: toggle key, zoom, or entrance marker wanted? (No input action reserved yet.)

---

## 2026-12-10: Milestone 1, project foundation and movement

Branch `claude/project-thread-sfbmi4`. Engine Godot 4.7.2-stable (matches Stalker's install).

### Changes after first review (Stalker, 2026-12-10)
- Sprint is now **2.0× walking speed** (8 tiles/s), up from 1.7×.
- Standing still, Rascal now **faces the mouse**; while moving he faces his movement direction.
  A 4 px dead zone stops him flickering when the cursor is right on top of him.
- Placeholder art recoloured to Stalker's reference palette (charcoal-purple fur, cream belly,
  snout and horns, pale spots on the back), keeping the original simple shapes. Only a faint
  wobble on the body and head edges hints at fur. No tail. (A fluffier version with a big striped
  tail was tried and rejected by Stalker.)
- Default zoom (2×) confirmed as correct.

### Implemented
- Godot project (GDScript, GL Compatibility renderer, 1280×720, canvas_items stretch).
- Square tile grid (`Grid`, 32 px tiles) and simulation-side `TerrainMap` (terrain + per-cell damage,
  change signals, bedrock outside bounds).
- Data-driven definitions: `TerrainDef`, `ItemDef`, `ToolDef` resources and the `Defs` registry.
  Seven terrain types (floor, soft earth, stone, hard rock, copper-bearing rock, rubble, bedrock),
  four items (copper ore, wooden support, basic pickaxe, prospector).
- `ToolInstance` (per-tool durability), `ToolBelt` (carried tools, select with 1/2/3),
  minimal slot `Inventory` (stacking, capacity). No gameplay uses them yet.
- `Events` bus with the signals the wave-2 features need (movement, strikes, breaks, readings,
  supports, collapses, damage). `DebugFlags` with all overlays off by default.
- `TerrainView`: TileMapLayer built at runtime from terrain definitions, with generated placeholder
  tile art and per-tile collision; repaints automatically when `TerrainMap` changes.
- Rascal: continuous WASD movement with acceleration/deceleration, normalized diagonals, circle
  collider that fits one-tile tunnels, Shift sprint (movement only, no cost yet), mouse aim
  (`aim_cell`, `aim_direction`), toward/away facing with horizontal mirroring, walk bob,
  footstep events. Placeholder kobold drawn with primitives.
- Follow camera: fixed orientation, smoothed follow, stepped zoom (mouse wheel or +/-).
- World scene with automatic feature loading (`features/<name>/feature.tscn`), HUD host, hovered-cell
  outline, F1 debug info panel, F2 grid overlay, placeholder obstacles.
- Sandbox room exercising every terrain type, corridors, pillars and obstacles (main scene for now).
- Headless test runner (`tests/test_runner.tscn`) and a screenshot helper.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **25 passed, 0 failed** (after review changes). Covered:
- Data: all terrain registered; basic pickaxe needs 2/4/6/8 strikes on soft/stone/ore/hard;
  bedrock unbreakable; rubble drops nothing; tool durability clamps and repairs; inventory stacking
  and overflow; tool belt selection.
- Terrain map: grid conversions (including negatives), damage ratio, terrain change clears damage
  and emits once, out-of-bounds is bedrock, sandbox parses.
- Movement (real physics frames in a real World): position not tile-snapped; reaches 4.0 tiles/s;
  diagonal speed equals straight speed; sprint reaches 8.0 tiles/s and falls back to walking when
  `sprint_permitted` is false; stops when input released; never enters solid cells; slides along
  walls; navigates a one-tile winding tunnel; a wall cell becomes passable the moment it is set to
  floor (excavation path); obstacles block; facing toward/away and left/right follow movement;
  footsteps only while moving; camera settles on Rascal, zooms, never rotates.
- World: main scene boots, emits `world_ready` once, tiles mirror the map, debug flags default off.
- Main scene also ran 120 frames headless with no errors or warnings, and rendered correctly under
  Xvfb (screenshot checked by eye).

**Not yet verified:** running on Windows, real keyboard/mouse feel (tests drive movement through
`move_intent_override`), and performance on large procedural maps.

### Known issues
- Rascal is drawn on top of wall tiles directly north of him; there is no depth sorting between
  terrain and actors yet. Expected to be revisited with the visibility/cutaway wall work.
- Placeholder art only; tile art is generated from colours at startup.

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Tile size | `core/grid/grid.gd` `TILE_SIZE` | 32 px |
| Walk speed | `data/config/rascal_movement.tres` | 4.0 tiles/s |
| Sprint multiplier | same | 2.0× (8 tiles/s) |
| Acceleration / deceleration | same | 60 / 80 tiles/s² (≈0.07 s to full speed) |
| Footstep stride | same | 0.55 tiles |
| Collision radius | same | 9 px |
| Zoom levels | `FollowCamera.zoom_levels` | 1.0–3.0, default 2.0 |
| Terrain hardness | `data/terrain/*.tres` | soft 2, stone 4, ore 6, hard 8, rubble 2 |
| Basic pickaxe | `data/items/basic_pickaxe.tres` | power 1.0, 0.35 s swing, 200 durability, 1.75-tile reach |
| Prospector | `data/items/prospector.tres` | 12-tile range, 30° cone, 40-tile surface radius |
| Inventory capacity | `World.DEFAULT_INVENTORY_CAPACITY` | 12 slots |

### Architectural decisions
- GDScript and the GL Compatibility renderer: simplest toolchain, broadest Windows GPU support.
- Ore is a terrain type with a drop rather than a separate ore layer; rubble is a terrain with no
  drop. Simple, and makes "rubble never yields ore" structural.
- Features load from `features/*/feature.tscn` so parallel threads don't edit the same scene file.
- Every input action and debug key is defined now so later threads don't edit `project.godot`.
- Rascal faces toward/away based on movement direction, or the mouse when standing still
  (sprites are toward/away only per Stage 3); features can turn him with `face_toward()`.

### Deviations from approved design
- None known. Sprint costs, survival and visibility are intentionally not in this milestone.

### Open questions for creative direction
1. ~~Sprint speed~~ answered: 2× for now. Walk speed (4 tiles/s) still to be judged in play.
2. ~~Face the mouse when idle?~~ answered: yes, implemented.
3. ~~Zoom~~ answered: default zoom is correct.

## 2026-12-12: Combat log window, namesake numbering, incapacitated hit bonus
- Incapacitated targets are 20% easier to hit: `CombatConfig.incapacitated_defense_penalty = -4`
  lowers the defense target by 4 (each d20 point is 5%, so +20 percentage points, still bounded by
  natural 1/20). It follows the target's state, so it would apply to Rascal too, but Rascal is
  knocked out (not incapacitated) at 0 HP, so today it only matters for enemies. Attack lines say
  "(incapacitated target −4)".
- Namesakes are numbered when combat starts (`Encounter.number_duplicates()`): "Kobold runt 1",
  "Kobold runt 2". Newcomers take the lowest free number; names go back when the fight ends. The
  opening attack line is rewritten with the number.
- The combat log has its own window (`ui/components/ui_combat_log.gd`): title bar with the d20
  mark, title in the display face, current round and a collapse button; gold rule; inset scroll
  well. Names are underlined (party in mist, hostiles in rose); the final total of every d20 check
  is bold gold; hit/miss/critical/final damage/incapacitated are highlighted; "Round N." becomes a
  centred divider. Screenshot: `tests/capture_combat_log.tscn`.
- Verified: full suite (Linux, Godot 4.7.2 headless), 562 passed, 0 failed.

## 2026-12-15: UI overhaul P00 and F4 (branch claude/ui-overhaul)

- P00: merged main's 8 newer design and catalogue docs (ASSET_CATALOGUE, CRAFTING_UI_PRODUCTION,
  SMELTING_PIPELINE, ART_ASSET_WORKFLOW, the forge VFX handoff, music log, UI direction and audio
  additions) into the code branch `claude/project-thread-o65wi5`. No conflicts.
  `HEAD..origin/main` is now empty; `origin/main..HEAD` is the 113 code commits main lacks.
- F4: imported Morrie's approved art from the Dec 14 handoffs. All ten download zips matched the
  briefs' SHA-256, and every manifested PNG inside matched its manifest. Runtime-ready families are
  byte-identical copies: `assets/ui/minimap` (I1 to I3), `quest_tracker` (J1), `hud_info` (R1),
  `dialogue` (UI-DLG), `smelting` (delta v01), `smelting/forge` (VFX v2), `forging` (anvil v01),
  `quench`. Crafting A01 to A08 and B01 to B11 sources are preserved untouched in
  `art_source/crafting/` (gdignored); `assets/ui/crafting/` holds trimmed, resized runtime
  derivatives (B08 and B10 are RGB on black, so their alpha is derived by an edge flood fill).
  Each family folder has an `asset_manifest.json` (source, state, size, SHA-256). Tokens in
  `UiTokens`; `UiTheme.tex()` searches the new families; the UI preview shows each family.

## 2026-12-15: UI overhaul F1, F2, F3, F5 (foundations, branch claude/ui-wt-found)

- F1 tokens and theme: the palette stays at the component-board hexes (night #0F1220, indigo
  #232A46, twilight #4A426E, Shimmer #B68BFF, ivory #F6F1E6, mist #D8D1C9, gold #E9C76A, ink
  #252938; HP #D86B79, mana #76AFDF, stamina #90C39C), now labelled "trial values, final approval
  after composited contrast check" (confirmed as the trial set by Morrie's Dec 14 brief). New
  tokens: FOCUS_RING, SELECTION, nine-slice margins (main 32, support 16, dialogue 24, tooltip 12,
  button 16/12), contrast minimums, equipment/icon/action/portrait sizes, HUD message colours, and
  TEXT_PAIRS / SHAPE_PAIRS tables. `tests/unit/test_ui_contrast.gd` checks every text token on its
  intended surface (4.5:1; large-only text and shapes 3:1) and the six states of every variation.
  The grade A letter is now ink (ivory on the A green was 2.8:1) and grade letters draw at 19 px
  bold (large text) so C's ivory letter clears 3:1. Every button family has normal, hover,
  pressed, selected, disabled and focused: focus is a ring cut from each family's own "focused" art
  (corner brackets and glow, body removed) drawn over whichever state shows; tabs get a violet
  underline; checkboxes and toggles a hover wash and a flat ring. New `ToggleButton` and
  `SecondaryToggleButton` show the selected art while on. Slots draw the focus ring over hover,
  pressed and selection; action and hotbar slots add a flat ring when a focused slot shows another
  state. Captures: `tests/capture_ui_preview.tscn` now also saves `_preview_buttons`.
- F2 scale: `AccessibilitySettings` gains `ui_scale` (75 to 150 %) and `text_scale` (100 to
  150 %), saved in user://accessibility.cfg, default 100 %. `UiScaleRoot` (ui/components) applies
  the UI scale to the HUD's native root and the pause menu live; `UiTheme.set_text_scale` rescales
  every theme font size in place, `UiTheme.font_px()` serves code that overrides a size. Sliders
  ("Interface size", "Text size") are in the pause menu; a slider applies when let go. New capture
  `tests/capture_hud_scale.tscn` renders the HUD at 1280x720, 1920x1080, 2560x1440, 3840x2160,
  1920x1200 and 3440x1440 at 100 %, at UI 75 % and at UI and text 150 %, and lists labels below
  12 px on screen. At 1280x720 / 100 % eleven labels land at 9 to 11 px (bar values, quest
  footer, controls line, hotbar tabs); at 150 % none do. Note: `AccessibilitySettings.reload()`
  would have called GDScript's own `Script.reload()` and reset its static state; the test helper
  is `forget_loaded()`. The test runner now resets the settings after the pause menu reads them.
- F3 component geometry: button states map each state's own painted rim (`UiTheme.rim_pad`, which
  ignores the selected star and the focus brackets) onto the control rect and share content
  margins, so neither button nor label moves between states; the primary "selected" star is
  covered in an in-memory copy with the rim beside it (the PNG is untouched). Slot overlays
  (selected, focus, tints, Shimmer celestial) are shifted by `UiTheme.overlay_offset` so their
  painted body is centred on the slot body (they were 1.5 to 3 px off). Bars already share one
  20 px interior and a closed frame (combat UI pack 1.1); nothing to change.
- F3 art re-export requests (for Quill / Morrie): (1) primary button "selected": move the star off
  the bottom centre or deliver it as a separate piece; (2) one canvas and body per button family
  (primary, secondary, icon still differ by up to 7 px; code compensates); (3) slot overlays
  (selected, focus, Shimmer selected / focus) centred on the slot base's body; (4) toggle track and
  thumb as separate pieces so the thumb can slide; (5) 4 px transparent padding on effect sprites;
  (6) badges (lock, favourite, equipped, attention) with clean alpha instead of approximate mattes;
  (7) the Shimmer centre sigil; (8) a tab "focused" state that differs from hover (brackets like
  the buttons); (9) a darker ochre outline on the gold selection ring: gold on ivory is 1.5:1.
- F5 HUD shell: every HUD region is native 1080p under the scaled root. Prompts (`HudPrompt`,
  display face), hints (`HudHint`), the controls line (`HudControls`, wraps when too wide) and
  alerts (`HudAlert` on `HudAlertPanel`) are theme styles on a `HudMessage` night pill; the pill
  follows its label's visibility. `add_panel` no longer wraps in `LegacyBox` (now unused and
  marked deprecated). Shop and workshop prompts moved from `add_panel` to `add_prompt`; the
  surface arrival hint stays in the top-left column (native width 450); the prospector readout
  and structural warnings use the native styles. Tutorial window and XP feed sizes follow the
  text scale; XP rows use the message pill. Captures: `tests/capture_hud_rework.tscn` takes
  `--size=` and adds an `_alert` shot.
- Open questions: (a) palette: does the painted watercolor composite (not the flat token) keep
  every pair above its minimum? Needs Morrie's composited check before the trial values are final;
  (b) should the UI scale default to 125 % at 1280x720 and below (720p labels land at 9 to 11 px
  at 100 %)? (c) focus ring colour: the art's violet, while violet is otherwise reserved for
  Shimmer and temporary dialogue; keep, or move focus to gold?
## 2026-12-15: UI overhaul S02, S01, S03, S04 (HUD worker, branch claude/ui-wt-hud)

- S02 minimap: the code-drawn ring is gone. I1 ring over the I2 backing and vignette; I3 markers at
  16 px (exit arch, captive rope, quest star on visible bounty targets, turn-in ring at Vespera when
  captives are in tow); the player arrow turns with Rascal's facing. The ring's clear centre is
  about 5 px smaller than the 264 px disc per edge at half scale, as Morrie measured; it overlaps
  the disc edge with no gap. No compass points (I1 as approved). Quest tracker now sits on the J1
  backing at half scale (32 px source nine-slice margins, star block kept fixed), 340 px wide so
  the title fits on one line.
- S01 vitals: R3 crosswalk recorded in `StatusCatalog` (3 confirmed, 13 marked provisional, 3 with
  no art drawing a two-letter placeholder). Buildup stays a translucent stripe inside the HP bar;
  several statuses share it as equal stripes (provisional); the HP number moves clear of the
  icons; the bar's tooltip lists each status and its buildup. Advanced-tier pulse holds steady with
  reduced effects. Working stamina stays green.
- S03 hotbar: offensive pip on attack slots, centre dot on preview pips, the combat log rises above
  the hotbar when it would cover Cancel or End Turn.
- S04 combat HUD: R1 inspect panel for the hovered or pinned initiative portrait (exact values
  only for the selected character, Group Q; others show condition text), rising health or Shimmer
  fill on portraits, Flow Mode toggle button (state only; settings in N05). Portraits stay
  question-mark placeholders.
- No new PNGs. Shared files touched: `ui/components/ui_status_overlay.gd` (stripe pulse helper,
  placeholder icon, tooltip text), `core/combat/status_catalog.gd` (comments and `is_provisional`),
  `ui/theme/ui_tokens.gd` (new section at the end). New component: `ui/components/ui_nine_slice.gd`.
## 2026-12-15: UI overhaul N01 and S11 (dialogue panel, Vespera's prompt)

- N01: the approved indigo dialogue panel (UI-DLG-002..007) is assembled live in
  `UiDialoguePanel`: nine-slice L100 T180 R100 B100, rails at (14, 153), fixed star at
  floor((w - 86) / 2) + 12, 124, right rail 8 px inside the star, optional left or upward tail
  behind the panel (12 px overlap), all at art scale 0.5. The PNG's outer 4 px padding and a 1 px
  light extraction line beside it are left out by a 6 px region trim (slice lines unchanged).
  `DialogueView` is the two-portrait screen (question-mark placeholder cards, active speaker gold
  and full colour, listener dimmed with their last expression), 24 px Source Sans 3 text, choice
  rows with yellow "!" / "?" and violet temporary marks (yellow wins, both symbols stay).
  Proposed data format (pending Quill/Stalker review): `data/dialogue/*.json` via `DialogueLibrary`,
  walked by the presentation-only `DialogueRunner`; see `docs/DIALOGUE_DATA.md`. Captures:
  `tests/capture_dialogue.tscn`; tests: `tests/unit/test_dialogue.gd`.
- S11: Vespera's "E: ..." prompt is a native 1080p label above the hotbar (no `add_layer_child`;
  nothing else uses it now). E at her post opens her conversation in the dialogue panel; the yellow
  "?" (hand over captives) and "!" (next contract) choices run the unchanged `visit_vespera()`, and
  her reply lists the result. Captures: `tests/capture_bounty.tscn` (`_vespera`, `_vespera_report`);
  tests: `tests/unit/test_bounty_dialogue.gd`.
## 2026-12-15: UI overhaul S08 and S09 shared chrome (branch claude/ui-wt-craft)

- S08: the crafting screen left `LegacyUiRoot` and is now the full-screen watercolor profession
  page at native 1080p, built from the imported crafting art (A01 to A08, B01 to B11) through
  `CraftSkin` and the new `CRAFT_*` tokens. Header with the A02 title, the skill bar and the three
  B01 tabs; catalogue with the B05a/b material dropdown, B06 search and B04 folding categories;
  recipe page with required materials (have / need, a written status and a tick, half disc or
  cross, so never colour alone), a process strip of one node per chain entry (no fixed count),
  a B09 quantity selector and the B07/B08 Craft, Guide and Practice buttons; the item art in the
  right third. Unfinished Projects and Records are their own tabs. The footer shows labelled mana
  and working-stamina bars (green) with current/max and Leave. Developer switches moved into a
  plain drawer, closed by default. A07/A08 (Fiery Crystal) is a custom scroll bar.
- Quantity above 1 repeats the whole item from its records, so it unlocks only once every step
  has a record (`CraftRun.can_repeat_all`); otherwise it stays at 1. No crafting rule changed.
- Placeholders (drawn, no new PNGs): E operation icons, D process nodes, connectors and material
  markers, F item art (the inventory icon at up to 2x with "Illustration to come"). C bars reuse
  `UiResourceBar`; grade badges are letter plus colour, F with a cross.
- S09 shared chrome: step bar, step chip, review card and Guide card themed and native. Grades
  are always letter and colour, F gets a cross; the Guide pauses the minigame clock.
- Minigames now render in the stage at native size; the per-minigame views are converted
  separately.
- Tests: new `test_crafting_page.gd` (native root, catalogue filter/search/fold, materials agree
  with the run, written statuses, node count follows the chain, quantity rule, scroll handle,
  F cross); one assertion added to the workshop test. Captures: `tests/capture_crafting.tscn`
  and `tests/capture_expansion.tscn` take `--size=WxH` and shoot every tab and the drawer.
## 2026-12-15: S09-smelting, S09-forging, S09-quenching (branch claude/ui-wt-mini)

- S09-smelting: forge VFX v2 over the modular painted furnace pilot (the flat Forge Base stays
  reference only). `SmeltingFx` reads coal temperature, fuel, pump and brush events and never
  writes the simulation: every burning coal carries its own flames (they follow it), a few shared
  flames rise from the largest gaps, more heat means more and taller fire, used-up coal fades, a
  pump compresses the bellows leather (frame and nozzle stay put), throws a gust and leans the
  fire. Reduced effects: one steady flame per coal, no gust, no smoke; particles are capped.
  Smelting delta art: coal pieces, ash, crucible rear/liquid/front with the pool rising with the
  melt, shovel and brush (head and handle), heat gauge frame/strip/pointer/trends, draught dial,
  workshop backdrop. Not used: the assembled crucible tongs (smelting has no crucible-tongs
  action). Tests: `tests/unit/test_smelting_fx.gd` (the handoff's acceptance list).
- S09-forging: the approved anvil set. The 14x8 grid sits on the painted anvil's face (fitted
  from the 1060x606 face rect; at 1080p a cell is about 56 px because the whole anvil is shown);
  metal cells use flat/worked/thin/lump tinted by heat, the charge bar uses track/fill/marker, the
  landing marker the round hammer face, the rack the slot base (6 slots) and burn overlay, strikes
  the flash/spark/chip FX; the tongs swap open/grip on the existing 1-second carry. Click mapping
  and tuning are unchanged. Tests: `tests/unit/test_forging_art.gd`.
- S09-quenching: the approved reference quench art fills the simulation's wave polygon (blue body
  for water, the neutral body tinted for oil), the surface strip follows the waves, and a ripple
  ring marks each part breaking the surface (smooth, irregular, broken with boiling). The
  submersion mask is not used (the liquid shape comes from the simulation's columns).
- Captures: `tests/capture_smelting.tscn` (`--size`, `--stage`, `--state`, `--reduced`),
  `tests/capture_forging.tscn` (`--size`, `--stage`), `tests/capture_quenching.tscn` (`--size`).
- S09 other views: `MinigameArt` (features/crafting/minigames/shared) puts the workshop backdrop
  under casting, assembly, alloying, carving and pressing (each keeps its own colour as a wash) and
  gives them the theme's body font. Their layouts are not yet scaled for native 1080p; casting
  still draws its code-shape placeholders (no casting art exists yet).
- Verified: full suite (Linux, Godot 4.7.2 headless), 690 passed, 0 failed.
## 2026-12-15: UI overhaul S05, S07, S10 (branch claude/ui-wt-inv)

- S05 pack window: equipment and pack combined (13 positions around a placeholder figure, two
  undecided accessories labelled, Shimmer below the figure), symbol-first combinable filter bar
  with placeholder glyphs, scrollable pack grid, inline tool belt, and a rich mouseover tooltip
  (sources, uses, recipe diagram, comparison with the tool in hand, projected load, water payload
  support). New shared pieces: `UiFilterBar`, `UiItemGrid`, `UiItemTooltip`, `ItemInspection`.
  Captures `tests/capture_inventory.tscn` at 1080p and 720p.
- S07 stall screen: native 1080p (legacy root dropped), theme frame, shared filter bar and item
  tooltip on every row, ∞ / "N left" stock, quantity selector with a deal preview (appraisal,
  price or tariff, offer, total, silver before → after), Favor gate display only. No rule changes.
  Repair and shared storage are not built (no rules yet). Captures `tests/capture_shop.tscn`.
- S10 interiors: captions and the attic hint use theme label types with sizes read from the theme
  (so a text-size setting reaches them), tokenised outline and fade colours, and reduced effects
  now soften the click flare to a steady brighter thin outline. Captures `tests/capture_attic.tscn`
  day and night at 1080p and 720p, plus `--reduced --flare`.

## 2026-12-15: UI overhaul S06 (branch claude/ui-wt-s06)

- Pause menu is now Resume, Settings, Quit game. Settings opens a native 1080p settings screen
  (`SettingsScreen`) with the six approved categories; the game stays paused and Escape steps back
  (settings, then the menu, keeping the core brief's Escape order). The window shrinks to fit at
  large UI scales and its page scrolls.
- Moved in: volume (Audio), interface and text size (Interface), reduced effects and the existing
  penalty-free minigame speed 100/85/70/50 % (Accessibility; the same setting as the crafting
  Guide, and an open crafting screen picks up a change when the menu closes), hotbar keys with a
  Rebind entry point and Reset, plus a read-only list of the fixed game keys (Controls). All
  persist through their existing stores; `CraftSettings` gained a `path` for tests.
- Absent because their systems don't exist yet: animation speeds (combat has only the designer
  value `CombatConfig.animation_speed_scale`), visual equivalents for audio cues, and every
  automation setting (no automatic drinking exists yet). Gameplay and Automation say "none yet".
- Tests `tests/unit/test_settings_screen.gd`; captures `tests/capture_settings.tscn` (`--size`).
## 2026-12-15: UI overhaul N03 (branch claude/ui-wt-n03)

- N03 character and progression: the pack window's Character page became two pages, Hero and
  Professions (tabs Pack / Hero / Professions). Hero: hero level, combat XP bar, the five
  attributes with what each one feeds (found by asking the rules with a raised copy of the sheet),
  combat gear, and eight derived numbers (health, mana, weapon damage, attack bonus, agility,
  defense, armor, carrying capacity), each with a breakdown that adds up to the rule's own result
  and "what one more point does" lines computed by the rules (`HeroStats`). Professions: a
  symbol-first tile per implemented profession (mining, blacksmithing, from `XpTracks`), the tier
  guide and blacksmithing step records (best grade by hand, XP an improvement would still pay;
  repeats pay nothing) from `ProfessionSummary`.
- Not built, waiting on game systems (no rules in code): unspent attribute points, allocation with
  preview and explicit confirmation, innate/allocated split, training points and their rank/cost
  previews (no Training tab), advisory builds, permanent bonuses linked to the journal. Skill
  feeds no rule yet and says so. Mana is the survival setting (no attribute formula yet).
- `XpTracks.crafting` now rounds XP into a level down, so a bar never reads full before the level.
- Tests `tests/unit/test_character_screen.gd`; captures `tests/capture_inventory.tscn` (`_hero`,
  `_hero_attack`, `_professions`, `_professions_mining`) at 1080p and 720p.
## 2026-12-15: UI overhaul N05 (branch claude/ui-wt-n05)

- N05 Flow Mode settings: `FlowMode` now holds and saves (`user://flow_mode.cfg`) the master
  toggle, button visibility, the three eligibility checkboxes (party ambush on, normal on, enemy
  ambush off, as approved) and independent HP-damage and mana-spent limits (% of max, each with
  its own switch; defaults 25 % / 50 % are provisional). New `FlowModePanel` edits them, with
  Defaults and Done. Opened by clicking the hotbar's Flow Mode button (it no longer toggles), by
  holding the new `flow_mode` key (F; a tap toggles), or from the Keys menu when the button is
  hidden. No combat code reads the settings and there is no result summary: Flow Mode resolution
  is not built. Tests `tests/unit/test_flow_mode_settings.gd`; captures
  `tests/capture_flow_mode.tscn` (`--size`).
## 2026-12-15: UI overhaul N04 (branch claude/ui-wt-n05)

- N04 home screens over the attic, built only on systems that exist. Bed: `HomeBedPanel` previews
  what survival's home rest restores (health, mana, sprint reserve, Shimmer now -> after, from the
  new read-only `PlayerStats.home_rest_preview()`; food and water not restored) and Sleep calls
  the existing `rest_at_home()`. Storage: `HomeStorageWindow` puts the pack beside the workshop
  rack (`CraftWorkshop.rack`) on S05's grid, filter bar, tooltips and load bar; click moves a
  stack across, drag drops on a slot (`Inventory.move_stack_to` / `transfer_to_slot`); carried
  overworld tools stay in the pack. The attic's bed and chest open them (they no longer rest at
  once / open the pack). Left out, no system yet: save, training management, refunds, rent / day /
  expiration previews, the shop's shared storage with bulk-deposit protections and keep
  quantities. Tests `tests/unit/test_home_screens.gd` (+ the attic routing test updated);
  captures `tests/capture_home.tscn` (`--size`, `--variant`).
## 2026-12-15: UI overhaul S12 (branch claude/ui-wt-s12)

- S12 debug panel and UI preview. The F10 panel is native 1920x1080 in plain developer styling:
  new `DevTheme` (`ui/theme/dev_theme.gd`; flat palette boxes, UI face at the dense size, gold
  edge on pressed, no painted art; tokens `UiTokens.DEV_*`), the same rule as the crafting
  developer drawer. Same tabs, actions and balance rows as before. The UI preview's tool bar uses
  `DevTheme` too, and new `UiPreviewSections` adds every overhaul component on sample data: HUD
  (hotbar slot states, quest tracker, R1 info panel, tutorial window, XP and load bars, status
  buildup), pack / shop / home (filter bar, item grid, rich tooltip, storage, bed), the Hero and
  Professions pages, dialogue, combat log and Flow Mode, the crafting skin, and the settings
  screen opened over the preview (Escape closes it first).
- The 1280x720 shims are gone: `ui/legacy_ui_root.gd` and `ui/legacy_box.gd` deleted, and the
  HUD's unused `legacy_root` / `add_layer_child()` removed. Tests that checked "not under the
  legacy root" now use `TestCase.check_native_ui()` (no scaled ancestor up to the canvas layer);
  the shop one opens the real stall in a world instead of reading the source.
- Tests `tests/unit/test_debug_panel.gd` (+2); captures `tests/capture_debug_panel.tscn` (new) and
  `tests/capture_ui_preview.tscn` (now one shot per section plus the settings overlay), `--size`.
## 2026-12-15: Leveling up, mana from the rules, Level Up page (work in progress) (branch claude/ui-wt-prog)

Stalker (Dec 15): "Add in leveling up. A work in progress level up screen. Including the ability to
spend stat points and training points. With a ui that shows what changes in terms of derived stats
when you spend those points." and, on mana, "Refer to Mystaria charecter creation rules to
detirmine mana."

- Mana. `CombatRules.natural_mp(END) = floor(END) + 10` and `max_mp(END, ranks) = natural + 5 x
  Mana Capacity ranks`. Sources: Codex `01_World_and_Shimmer.md` "Natural MP = floor(new
  effective END)" (Nov 5 global rebasing) and "Natural MP: ... floor of revised effective END"
  (Hero quick reference), the +10 natural-MP compensation (Nov 26 "rebase compensation
  finalization"), and Mana Capacity "+5 maximum MP per rank ... after the existing +10
  compensation" (Nov 26, and `public/players/training.md`). Kobold has no END modifier and the
  game uses no racial multiplier, so nothing else applies. It reproduces the approved benchmark
  MP column 19/20/21/22/24 (TACTICAL_COMBAT_DESIGN.md), which replaced `HeroSheet.codex_mp`.
- Survival reads its maxima from the hero: `PlayerStats.max_mana()` / `max_health()` return
  `HeroSheet.max_mp()` / `max_hp()` when a hero is linked (`SurvivalFeature.setup` links the
  persistent sheet); without one (stand-alone tests) the config's values are used. HUD bars,
  home rest, the sprint reserve, `PlayerStatsPool` (combat), crafting's `CraftVitals`, Flow Mode
  and item effects all go through these. Raising a maximum never refills. The debug panel's
  "Maximum health / mana" sliders are gone (they no longer drive anything). No other survival
  number changed.
- What that changes in feel (level 1, 19 mana instead of 100): mining on mana alone after food or
  water runs out is 12 strikes (1.5 mana each), not 66; the sprint reserve (20% of max mana) is
  3.8, so about 8 tiles of sprint before sprinting draws mana (was 40) and it refills in about a
  second; sleeping fills mana to 19; crafting's working stamina (30% of max mana) is 5.7 instead
  of 30, so hammering overdraws into mana much sooner; a future QI mana potion (5 MP) is a quarter
  of the bar. Health stays 151 at level 1 and now rises with END (155 at END 10).
- Leveling. `HeroSheet` now keeps `allocated` (points per attribute) and `training` (ranks), and
  follows `Progression.leveled_up` (`sync_level()`, also called lazily). Budgets: attribute points
  2 x level + 10 starting bonus (12 at level 1, PROGRESSION_RECOVERY_DESIGN.md), TP
  `floor(2L + allocated SKL x t(L))` with t = 0.5 through level 10 then the Codex anchors (1 at 25,
  2 at 50, 2.5 at 75 and 100) linearly; +1 to all five every fifth level (not allocated, earns no
  TP). A new game is `benchmark(1)` as before: +8 STR / +4 END applied, 0 attribute points and
  2 TP unspent. Spending is a plan: `plan_error()`, `preview()`, `apply_plan()`; Skill allocated in
  the same plan pays for its training. No refunds here (bed refunds are not touched).
- Training (`core/combat/hero_training.gd`): only the two options whose rank price and per-rank
  effect the Codex gives exactly. Mana Capacity: +5 MP per rank, 20 ranks, 2/3/4/5 TP per rank in
  bands of five. Agility: +1 per rank (22_Combat Nov 23 evasion experiment, made Agility training
  on Nov 27), 2 TP for ranks 1-4 then 8/14/22/32/44/58/74 per pair and the C(2r-5)+C(2r-4)
  continuation (22_Combat Dec 12, training guide). Agility training is added after the attribute
  bonus and its +10 ceiling (`CombatRules.agility_total`), so defense and initiative see it. Left
  out: Accuracy (price given, per-rank benefit not stated), HP and Armor (benefit given, price
  UNRESOLVED), Damage (unresolved), Movement and others (undefined).
- UI. Pack window tab "Level up (N)" (`HudLevelUpPage`, title "Level up (work in progress)" and a
  WORK IN PROGRESS tag): +/- steppers per attribute and training option with the current value,
  pending points and the value after; budgets "N left (M now)"; a table of every derived number
  Now / After / Change (rows that change are tinted) from `HeroStats.derived()` of the sheet and
  of its preview; the selected number's breakdown after the plan with "(was N)" on changed parts;
  Reset, and Confirm (nothing is applied before it; refused in combat). `HudLevelUpNotice` at the
  top centre says "Hero level N! ... to spend" with Spend points / Later. The Hero page's mana and
  agility breakdowns now show END, the +10 bonus and training ranks; Skill reads "Training
  points (allocated points only)". Stepper +/- glyphs are drawn placeholders on the IconButton art.
- Tests `tests/unit/test_level_up.gd` (new, 11); updated for the new rules: test_character_screen
  (mana is the rule's, END feeds mana, hero page still has no spending controls), test_survival_world
  / test_hub / test_acceptance (mana maxima are the hero's 19; the sprint refill test measures a
  third of a second because the reserve is now 3.8), test_debug_panel / test_combat_world (read
  `max_health()`). Captures `tests/capture_level_up.tscn` (notice, before, plan, after, hero).
- Open: the attic bed panel (`features/interiors/attic/home_bed_panel.gd`, being rebuilt on another
  branch) still shows `stats.config.max_mana` (100) as the bar maximum; it should read
  `stats.max_mana()` / `max_health()`. tests/capture_home.gd likewise.
## 2026-12-15: Attic smithy flow (branch claude/ui-wt-work)

- Stalker's request (Dec 15): the workshop is entered by a door with an anvil sign beside Rascal's
  home (`WorkshopDoorProp`, placeholder drawing; E: "Go into the workshop"); the old anvil /
  furnace / bench station props are gone from the overworld. The door opens the attic, the
  default room, where only the bed, storage and forge respond.
- Glow, three looks: near an object the light leans toward the cursor (as before); with the
  cursor on it the light goes even all round like a button; a click pulses it with a ring running
  outward. Reduced effects keep the static outline and drop the ring. `InteriorGlowConfig` gains
  `even_fade_seconds`, `pulse_seconds`, `pulse_ring_*`.
- Bed sleeps at once: fade to black, survival's existing `rest_at_home()` at the darkest point,
  fade back (shorter under reduced effects). The bed's caption previews what it restores.
- Storage: the rack, no weight limit and outside the carried load. Drag, right click (one) and
  shift + right click (whole stack), both ways; it persists with the workshop.
- Forge mode: the Blacksmithing screen is the menu (bed and storage disabled). A chosen recipe
  hands the run to the room: a step strip across the top fills with each step's grade letter and
  colour, a selector arrow (placeholder) points at the station for the next step, and clicking
  it plays that step's minigame. When the item is made it goes into the pack and the finished card
  offers Continue crafting (menu) or Exit (room). Esc: menu -> room; mid-craft -> stop at a safe
  point (warns while a melt waits); finished -> exit. Minigame rules, grading and tuning untouched.
- `CraftScreen` gains `plays_in_room`, `run_ready`, `step_played`, `run_put_down`, `play_step()`;
  `CraftStepBar.guide_button` exposed. Tokens: new "Attic smithy" section at the end of `UiTokens`.
- Tests `tests/unit/test_attic_smithy.gd` (new); `test_interiors`, `test_crafting_screen`,
  `test_home_screens` and `capture_crafting` updated for the door and room flow. Captures
  `tests/capture_attic_smithy.tscn` (`--size`); `capture_home` and `capture_attic_world` updated.

## R3 alloy: Alloying bench with measuring cups, the mixing bin and a recipe book (branch claude/ui-wt-r3-alloy)

- Stalker's playtest (Dec 15, written under "Crush and press"; the bins, ratios and coal live in
  Alloying): three containers. Two measuring cups on scales that weigh them live (grams) and the
  mixing bin (the old crucible). Drag from a supply onto a cup to scoop; a cup holds one
  ingredient (a second is refused with a message); right click scoops 30 g back out, Dump back
  pours it all back. Drag a cup onto the bin to tip it in where it is held. Scooping straight
  into the bin is refused.
- The bin goes back to the supply only while it holds one ingredient; once mixed it is refused,
  unless the alloy transmutation is learned: "Transmute it back apart" separates it for the step's
  transmutation cost (3 real mana; free in practice). New context field
  `CraftMinigameContext.transmutation_known`, set by `CraftSession.build_context` from
  `CraftProgress.knows_transmutation`.
- Ratio bars kept, target band and marker off (`show_ratio_target`); the Guide and hints no longer
  give the proportions. A small recipe book (placeholder drawn in code, bottom left) opens with a
  click, closes with a click or Escape: every alloy by Quality I to V and grade C/B/A/S, from the
  new `AlloyingMixDef.quality_parts` (Quality I falls back to `parts`); undecided tiers are "—".
- Bots measure through the cups; perfect still S at every kit (Adamantite C/Low 98.6 at 15.8 s),
  typical means unchanged (94 / 77). New tests in `test_crafting_alloying.gd`; captures
  `tests/capture_alloying.tscn --pose=bench|book --size=WxH`.
## R3 hammer: 2026-12-15: the shared striking hammer for crush and press, and assembly (branch claude/ui-wt-r3-hammer)

- Stalker's request (Dec 15): a visible hammer for crush and press and for assembly, drawn in the
  scene's side-on perspective; hold to charge and it pulls back before the swing; no overcharge
  ("you cannot charge it too much here") but weak swings do much less. Sintering has no strike
  yet, so it is untouched (the coordinator is asking Stalker what it should do there).
- `CraftHammerCharge` gains an opt-in no-overcharge mode (`no_overcharge`, `power_exponent`: no
  sweet spot, no shake, power = charge ^ 2) and an opt-in swing (`swing_seconds`: release() starts
  the swing, tick() returns the blow when it lands; `pullback()`, `blow_in_flight()`, `busy()`,
  `charge_for_power()`). Defaults are unchanged, so forging and carving play exactly as before.
- `CraftHammerView` (new, `features/crafting/minigame/craft_hammer_view.gd`): placeholder hammer
  drawn in code (handle, head with a bright face, grip, fist, forearm stub) that turns about the
  smith's shoulder: the head lifts up and back over the shoulder with the charge and swings down
  onto the strike point, with a faint motion trail. Morrie to paint the real one.
- Pressing: Shift + hold left click (unchanged input) winds back; full at 0.35 s; the strike lands
  0.12 s after release where it was aimed then. Hammer precision no longer enters pressing (no
  sweet spot to narrow). Perfect bot: stops re-sweeping when a touch-up pass changes nothing.
- Assembly: same hammer and rules; the blow lands at the end of the swing where the hammer was
  let go; square blows straighten in proportion to their power; holding to full no longer splits
  the handle (overdriving still does). New visible side-to-side drift for cruder hammers
  (`hammer_sway_max_widths` 0.25 at sway 1) so the C kit stays harder than the S kit.
- Tests: updated the pressing and assembly tests that checked the old sweet spot or overcharge
  (assembly basher, forge widening the sweet spot, shake cocking the handle, swing timing); new
  tests for pull-back growing with charge, no penalty at a full hold, weak swings doing much
  less, and the blow landing after the swing (in both minigames and in CraftHammerCharge).
  Captures: `capture_pressing` and `capture_assembly` take `--size=WxH` and add mid-charge and
  mid-swing shots.
## R3 carve (branch claude/ui-wt-r3-carve)

Stalker's whittling notes (Dec 15 playtest) on the carving minigame:

- **Log, not a block.** `CarvingBlock.shape_log()` rounds the blank into a Trufula log (taper, long
  bumps, rounded ends, bark on the outside cells, end grain at the sawn ends, round shading). Wood
  outside the outline never existed. Settings in `carving.tres` ("The log (R3)").
- **Turn the work (R / button).** Two working faces, side and top, each its own grid and target profile
  (`top_shapes`; the haft's top is a little slimmer: a guess). The turn is instant. An end sawn off on
  one face is gone from the other. Precision averages both outlines; the overcut F is per face.
- **Focus (hold Shift).** Waste see-through, the shape's cells drawn as a grid; costs working
  stamina per minigame second, then mana. "Move without turning" moved from Shift to Ctrl.
- **Review.** Finish puts the piece on a turntable (`CarvingTurntable`: both faces combined, the shape
  drawn with an oval cross-section, waste left on as rough bits hanging off) beside the target shape;
  `CarvingConfig.finished_art` is the hook for Morrie's final art. The clock stops while looking;
  "Hand it in" or "Keep carving". Scripted players call `finish()` twice.
- Tuning that followed from the second face: recipe par 90 -> 135 s, wear per cell halved (tools per
  haft unchanged). Perfect still 100 on both kits; typical about 59 (C) against 74 (S).
- Tests: 8 new in `test_crafting_carving.gd`; the Shift test is now the Ctrl test; the chisel, file
  and saw tests measure from the log's edge; half-speed time tolerance 3 -> 5 s. Captures:
  `tests/capture_carving_r3.tscn` (`--out`, `--size`).
## R3 cauldron

- **Smelting crucible is one pot.** Stalker (Dec 15): "broken and unnatural in the back". The
  approved rear piece is the back half of a taller, straighter pot than the front piece, so drawn
  at 90 % it showed as a second, lower rim inside the front's two horn tips. The rear is now
  widened 3.5 % and squashed to 70.6 % height and lifted (`UiTokens.SMELT_CRUCIBLE_REAR_FIT`), so
  its back rim continues the front's rim, and the view draws a derived front,
  `assets/ui/smelting/smelt_crucible_foreground_joined.png`, whose horn tips fade into that rim
  (made by `tools/art/derive_crucible_front_joined.py`; the approved PNGs are untouched; keep the
  script's FIT in step with the token). Liquid, charge, side glow and pour are unchanged.
- Test: `test_smelting_fx` `test_props_layout` checks the back rim rises above the front, the rear
  stays inside the front's painted width and the chamber, and the joined front is imported.
## R3 shovel

- **The coal shovel is a physics shovel.** Stalker (Dec 15): "change the coal shovel to work off a
  physics based system ... It should be able to fall out of the shovel when used clumsily without
  being overly obnoxious to move around. The shovel should not flip upside down without clicking
  and it's range of rotation should be limited." New `SmeltingShovel`
  (`features/crafting/minigames/smelting/smelting_shovel.gd`): its own fixed-step sim in firebox
  units, stepped in the same loop as the firebox. The blade follows the mouse on a damped spring
  with a speed and acceleration cap, goes in through the furnace's side under the crucible shelf,
  and stays clear of the coal. Coal pieces on it are bodies with gravity, blade friction (the
  shovel's grip), coal-on-coal friction, a heel and a lip.
- **Controls.** Hold left click on the pile to scoop (pieces settle as they come; overfill rolls
  back onto the pile). Mouse wheel tilts the blade 4 degrees a notch, clamped to 24 down / 20 up;
  the blade also rocks with its own acceleration, clamped to the same range, so it never flips by
  itself. Left click elsewhere tips it out (turns to 115 degrees, holds, comes back); the coal pours
  off the tip along a dashed line. Shift + click smack and right-click brush are unchanged; the brush
  waits until the shovel is empty.
- **Spills.** A jerk, a hard stop or a steep tilt throws or slides coal off. Over the bed it falls
  in and burns; anywhere else it goes back to the pile, with a message and a review line. The bed
  chamber's walls keep thrown coal in. Grade: S grips 0.9 and rocks 0.22; C grips 0.7 and rocks
  0.38. Calm carrying loses nothing on any shovel.
- **Bots** carry with a smoothly accelerating hand at `bot_carry_y`, aim the pour (not the blade),
  and still pump while carrying. Fixed on the way: a bellows stroke could end one frame late
  depending on frame size, which made the half-speed run slower; strokes now carry the overshoot.
- Removed settings: `shovel_drop_sway`, `shovel_swing_period_seconds`, `drop_clump_width`,
  `bot_shovel_aim_error` (also from `sintering.tres`). New ones are in "Shovel physics".
- Tests: `test_actions`, `test_every_sway_is_visible_and_truthful` and
  `test_dropped_coal_falls_and_settles` rewritten for the new shovel; new
  `test_calm_carrying_spills_nothing`, `test_a_hard_jerk_spills_coal`,
  `test_the_shovel_never_flips_without_a_click`, `test_the_shovel_is_deterministic_for_a_seed`.
  Captures: `tests/capture_smelting.tscn --pose=shovel|spill|scoop`.

## R3 coalhammer: 2026-12-15: coal has durability and needs the hammer to break (branch claude/ui-wt-r3-coalhammer)

- **Ask.** Stalker (Dec 15): "When you hold shift in blacksmithing and click on coal, the coal
  breaks. I want this coal to have durability and need to be hit with a hammer in order to break."
  Applies to Smelting and Sintering (the same furnace).
- **Durability.** Every coal piece in `SmeltingFirebox` now carries `durability` and
  `durability_max` (`coal_durability_per_lump` x its fuel, 2.5 a lump: a 0.55 lump has 1.4, a 0.3
  piece 0.75). Burning down scales both, so cracks stay. Pieces under `coal_unbreakable_below`
  (0.22) cannot be broken. `firebox.smack()` is gone; `firebox.hammer(point, damage, head, splash,
  share)` damages the piece under the head fully and coal touching it by a quarter, and breaks a
  piece (2 or 3 pieces plus a quarter as powder, as before) only when its durability reaches 0.
- **The hammer.** Holding Shift with an empty shovel takes up the coal hammer (the shovel is set
  aside where it is; a loaded shovel must be tipped out first, the same rule as the brush). Shift
  + hold left click winds it back with the shared `CraftHammerCharge` (no overcharge, power =
  charge squared, 0.15 s swing on the minigame clock), drawn with `CraftHammerView` over the bed
  with its face on the coal it will land on, a ring and durability bar on that piece and a
  wind-up meter. Damage = `hammer_hit_damage` x hammer power x swing power. Smelt and sinter steps
  list no hammer, so `SmeltingMinigame._start` puts in a neutral stand-in (`CraftImplements.stand_in`,
  power 1.00, no wear), as sintering already did for the shovel. Each swing pays
  `hammer_stamina_share` (0.5) of `ash_scoop`.
- **Cracks.** Placeholder cracks drawn in code over the coal art, in three steps as durability
  drops (`SmeltingView.crack_stage`), each piece along its own lines.
- **Bots.** When a lump stops the brush they put it down, wind the hammer fully back (typical:
  up to `bot_hammer_early` early), swing until the lump breaks, and brush on from where they
  stopped. Scores unchanged within noise (perfect/typical, before -> after): smelt S/High
  98.8/93.7 -> 98.8/93.6, C/Low 97.0/68.0 -> 97.0/68.4; bulk 6 billets S 71.4/64.8 -> 71.4/65.1,
  C 69.4/32.7 -> 69.4/32.5; sinter S 98.6/92.2 -> 98.6/92.1, C 96.4/77.7 -> 96.4/77.2.
- **Settings.** New "Coal hammer" group in `SmeltingConfig` (also `sintering.tres`); removed
  `smack_radius`, `smack_seconds`; renamed `smack_powder_share`, `smack_min_piece_fuel`,
  `smack_scatter_speed`, `smack_stamina_share` to `break_powder_share`, `break_min_piece_fuel`,
  `break_scatter_speed`, `hammer_stamina_share`.
- Tests: `test_actions` and `test_brush_shoves_light_coal_and_stops_at_heavy_lumps` updated (no
  smack); new `test_coal_durability_scales_with_size`, `test_a_weak_tap_does_not_break_a_big_lump`,
  `test_full_swings_break_a_big_lump`, `test_the_hammer_cannot_be_overcharged`,
  `test_the_hammer_waits_for_an_empty_shovel_and_hits_neighbours_a_little`,
  `test_the_coal_hammer_is_deterministic_for_a_seed`, `test_bots_break_lumps_that_stop_the_brush`,
  and sintering's `test_sintering_breaks_coal_with_the_hammer`. Captures:
  `tests/capture_smelting.tscn --pose=hammer|cracked`.

## R3 steady: 2026-12-15: the shovel and the coal hammer stop moving left and right; bigger shovels; Shift hint (branch claude/ui-wt-r3-steady)

- **Ask.** Stalker (Dec 15): "let's make the shovel stop moving left to right in the smelt
  minigame, same for the new hammer. Be sure instructions are on screen to hold shift to switch to
  the hammer. Shovels of higher quality should be larger, scooping more coal at once." Smelting
  and sintering (the same furnace).
- **Shovel: no sway.** The shovel implement's sway is no longer used. `shovel_grip_best/_worst`
  and `shovel_wobble_best/_worst` became one `shovel_grip` (0.9) and `shovel_wobble` (0.22), the
  old best values, for every grade; `SmeltingMinigame.shovel_swing` is gone. The blade's follow
  (a critically damped spring) was checked not to swing past the mouse; it is unchanged.
- **Shovel: size from power.** `SmeltingShovel.set_size()` scales blade length, heel and lip by
  power ^ `shovel_size_exponent` (0.75, new; `SmeltingMinigame.shovel_size`), and the view draws the
  painting at the blade's own length (`SmeltingView.shovel_blade_px()`), so the drawn and physics
  blades are one. S: 40 long, 1.5 lumps; A 37, 1.35; B 34, 1.2; C 31, 1.05. Every grade fills to
  its capacity and calm carrying spills nothing.
- **Hammer: straight down.** `CraftHammerView` has a `straight` option (default off, so pressing
  and assembly keep their arc): the head rises straight up over the strike point
  (`STRAIGHT_LIFT`, 1 hammer length at a full wind-up) and comes straight down.
  `SmeltingView.hammer_draw_opts()` turns it on. `CraftHammerCharge` already had no shake with
  `no_overcharge`, and the blow already landed at the x let go at; both are now tested.
- **Shift hint.** A line under the furnace, level with the coal pile's label, is always drawn while
  the step runs (`SmeltingView.bed_hint()`): "Hold Shift: hammer     Hold right click: brush";
  "Hold Shift: hammer (tip the shovel out first)" with coal on the shovel; with the hammer in hand
  what the left button does (gold). The panel tip moved up the list so a short panel keeps it; the
  brush's warning reads "Too heavy: hold Shift for the hammer". Guide text updated in both
  minigames.
- **Scores** (perfect / typical of 8): smelt S/High 98.8 / 93.6 before and after; smelt C/Low
  97.0 / 68.4 before, 97.0 / 68.5 after; sinter S 98.6 / 92.1 both; sinter C 96.4 / 77.2 before,
  96.4 / 76.7 after.
- **Tests.** Updated (behaviour Stalker asked to change): `test_grade_only_changes_difficulty` (size
  instead of `shovel_swing`), `test_every_sway_is_visible_and_truthful` (the C shovel no longer
  rocks more than the S), `test_calm_carrying_spills_nothing` (all four grades). New:
  `test_no_shovel_drifts_left_or_right`, `test_a_better_shovel_is_bigger_and_carries_more`,
  `test_the_coal_hammer_comes_down_where_it_is_aimed`, `test_the_hammer_hint_is_always_on_screen`
  (smelting), `test_the_hammer_hint_is_on_screen_and_nothing_drifts` (sintering).
  `tests/capture_smelting.tscn` takes `--op=sinter`.

## R3 glow: 2026-12-15: the attic's glow outline is smooth (sub-pixel distance maps, softer shader) (branch claude/ui-wt-r3-glow)

- **Ask.** Stalker (Dec 15): "we need a much better mask for the room menu. It's currently jagged
  and poorly attatched to the objects which glow." This branch fixes the jagged part in code.
  "Poorly attached" comes from the masks themselves (hand-traced polygons, per ART_NOTES and
  manifest.json); new masks are for Morrie, and the masks are untouched here.
- **Why jagged.** The art pack's distance maps were built from a thresholded mask: across the
  outline the distance jumps -1 -> +1 px, so the rim (2.5 px, 1 px of smoothing, strengths
  1.3 / 1.0, hard clamp at 1.5) traced pixel stairs, made bigger by the ~1.15x upscale at 1080p.
- **Distance maps.** New `tools/art/build_interior_sdf.py` rebuilds every hotspot's map (day and
  night) from the mask's own antialiased edge: 4x bilinear upsample, the 50% crossing found to a
  fraction of a pixel, exact distance near the outline and jump flooding beyond, same 8-bit
  encoding (128 at the outline, +-64 px, round(128 + d * 127 / 64)). It writes new
  `attic_sdf_<obj>_subpx.png` files next to the originals (never overwritten) and points
  `data/interiors/attic.tres` at them (`--write-def`). Matches a brute-force reference to the
  quantisation step. Re-run when the masks change: `assets/interiors/attic/SDF_README.md`.
- **Shader.** `interior_glow.gdshader`: the rim is a Gaussian band (sigma at least
  `rim_softness_px` = 1.25 logical px) centred just outside the outline; the halo fades in across
  the outline instead of stepping at 0; the hard clamp is a soft limit (`soft_limit` 1.4) that
  leaves light below 60% of it unchanged (so the faint proximity glow keeps its strength) and
  rolls off above. `InteriorGlowConfig`: rim 1.3 -> 0.9, halo 1.0 -> 0.7, new `rim_softness_px`,
  `soft_limit`. Proximity spotlight, on-object even glow, click pulse and reduced effects keep
  their behaviour.
- **Tests.** New `tests/unit/test_interiors_glow_r3.gd`: the `_subpx` maps load (originals kept);
  across every outline the distance changes by at most ~1.5 px between neighbours, edge pixels
  use at least 6 levels and 95% of half-covered pixels lie within 0.6 px of the outline (all three
  fail on the old maps); bilinear samples ramp through the outline with no jumps; every object's
  outline pixels pick it, just outside it is found, and a view click on each object opens it once.
- **Captures.** `tests/capture_attic.tscn` at `--resolution 1920x1080`, before/after crops of the
  chest, bed and furnace edges, day and night, near, on, click pulse and reduced effects.

## HUD v05 dock: 2026-12-15: painted dock, scrolling rows, F1/F2 tab keys, cost pips (branch claude/ui-wt-hud-dock)

Morrie's v05 painted dock, checkpoints 1 and 2 of `assets/ui/hud_v05/00_README.md`.

- **Skin.** The dock is the washed window as a nine-slice (26 px margins on the 512x240 source;
  the 2x art above 1.25 density, drawn at half scale so padding stays logical). Tab chips,
  Flow/Keys/lock/row buttons and the message line use the washed plate. No gold perimeter.
  `HudDockStyle` (a StyleBox) and `HudDockSkin` in `world/hud/`; tokens under `# --- HUD dock ---`.
- **Header.** "In hand", Combat/Tools F1 and Wakecraft F2 chips with live key labels, "ROWS a-b / n",
  the action pool, Flow, Keys, lock, - row / + row. End Turn's hourglass, title and key label sit in
  one inner box with a bottom inset; a long rebound label ellipsises inside it.
- **Rows.** Two rows visible; each tab has 2-8 rows (4 by default, a guess), scrolled by scrollbar,
  wheel over the grid, PageUp/PageDown (`hotbar_row_up/down`) and keyboard focus. Scroll per tab,
  row count and the lock are saved in HotbarState's `view`. Slot index = row*12+col, so keys and
  bindings stay with their slot.
- **Tab keys.** F1 (Tools out of combat, Combat in combat) and F2 (Wakecraft) are Keybinds targets
  mirrored onto `hotbar_tab_primary/wakecraft`, rebindable in Keys. Debug overlays moved to
  Ctrl+F1 / Ctrl+F2 with exact modifier matching, so one key never fires both. Old keybind saves
  get F1/F2 only where those keys are free.
- **Cost pips.** `HotbarCost` (core/hotbar) turns the resolver's cost (`CombatFeature.action_requirement`,
  `item_requirement`, `action_pool`; `Encounter.uses_attack`) into pips: a diamond per action, a
  sunburst only for the attack. Hover or focus previews the same cost in the pool; only a missing
  requirement is red with its ×; range/stance blockers never are. pip_states() is no longer clamped.
  Tooltips carry "Spends ...", "1 more action needed." or "Already attacked this turn.".
- **Combat log.** Starts collapsed in a fight when it has to rise above the dock (150% UI).
- **Tests.** `test_hud_dock_v05.gd` (7). Updated: `test_hotbar` (slot count follows rows; the
  offensive mark is now the sunburst pip) and `test_combat_ui_pack` (one divider, not two).
- **Captures.** `tests/capture_hud_v05.tscn` (`--size`, `--ui`, `--reduced`).
## HUD v05 portraits

Morrie's approved v05 HUD for the portrait, vitals and combatant parts (checkpoint 3 and the top-left
of checkpoint 1 in `assets/ui/hud_v05/00_README.md`). No more big bars across the scene.

- **Vitals plate (top left).** New `UiHudPlate` draws the washed plate nine-slice
  (`ui_hud_washed_plate_{1x,2x}`, 16 px margins at 1x; the 2x texture at high UI scale with the
  same logical padding, no gold perimeter). `SurvivalHud` now holds Rascal's crop in the party
  portrait frame with a level badge, and slim text-free Health and Mana bars (`UiHudVitalBar`).
  Hover or keyboard focus shows the value centred on the bar and the name in a small plate that
  follows the cursor (beside the bar on focus); no tooltip popup. Food and water sit in a smaller
  plate tucked under it and keep the 1.5 s fade and fold when combat starts; Health and Mana stay
  fixed. `world/hud.gd` puts the vitals column top left; the bottom-left bars are gone.
- **Initiative row.** `UiInitiativePortrait` gains an injury fill (red rising from the bottom as HP
  is lost, falling on heal; purple for lost Shimmer) and separate hatched status strips with an
  icon in the corner, which never cover the injury fill. Names sit under each frame, the turn
  banner is a small "Your turn" plate, and Rascal's frame shows his crop. Status catalog, masks,
  faction cues, tooltips and the inspect panel are kept.
- **Under-feet bars.** New `CombatantFootBars` draws small HP and Mana bars below the feet of every
  visible combatant in combat, Rascal included, plus a thin status strip; nothing through fog, and
  an empty track where there is no Mana. Enemies in the encounter hide their overhead bar.
- **Tests.** New `tests/unit/test_hud_v05_portraits.gd` (7 tests). Updated for the changed layout:
  `test_hud.gd` (vitals at the top left) and `test_hud_rework.gd` (food and water fade while
  Health and Mana stay fixed). Captures: `tests/capture_hud_v05_portraits.tscn`.

## R4 light

Stalker after playing the demo: "We need to change the lighting to not display to the player in
squares." Gameplay stays per cell; only the drawing is smooth (docs/LIGHTING.md, "Soft light and
dark, no squares").

- **Fog shader.** `fog.gdshader` / `FogRenderer` now draw a smooth field: each light's reach as a
  soft circle (positions sent every frame), a narrow soft edge that is exactly 0 inside every
  hidden cell (no bleed), and a wide bilinear-blurred edge so the outline of the dark no longer
  follows the cell steps. Memory (grey) fades into the never-seen black the same way. Seen cells
  beyond the light fade to darkness, not to grey. The state texture is RGBA8 (R state as before,
  G/B masks); `soft_sample()` mirrors the shader for tests. New Fog knobs in `VisibilityConfig`.
- **Actor shadows** fade out over the last 1.5 tiles of a light's reach.
- **Tests.** New `tests/unit/test_soft_fog.gd` (7). Existing lighting, lamp and visibility tests
  unchanged and green.
- **Captures.** `tests/capture_cave_lighting.tscn` (neutral shots now also lift the light limit
  from the fog).
## R4 toasts

Stalker, Dec 15, after playing the demo: the mining XP notification covered the quest log, and a
prospector in hand when a fight started kept displaying.

- **Notification placement.** New `world/hud/hud_placement.gd` (`HudPlacement`, owned by the HUD
  as `hud.placement`). Panels that take screen space are occupants: the HUD registers its own
  (vitals, side panels, every minimap/corner panel, quest tracker, seed and debug text, the dock,
  the controls line above it, the pack window, tutorial windows, the hotbar's menu, banner and Flow
  panel) and other panels join the group `HudPlacement.GROUP` (the combat HUD's initiative row,
  inspect panel, combat log and End Combat). An occupant counts while it is visible, with its rect
  as drawn, in the native root's coordinates, so nothing has to report opening, closing,
  collapsing, resizing or a UI-scale change. Each notification stack asks `find_spot()` every frame
  from its usual place: the XP feed slides down the right edge (under the minimap, then under the
  quest tracker, debug text or End Combat) and steps left of a panel only when the edge is full;
  the top-centre alerts (structural warnings, level-up notice) slide down; the hints, prompts and
  readouts above the dock rise. A best-first search over "just past this panel" places, where a
  step aside costs three times a step along the slide; with nowhere free it takes the place that
  covers least. Stacks also give way to each other (alerts, then the messages, then the XP feed).
  The look of every notification is unchanged.
- **Prospector in combat.** `ProspectorFeature` listens to `Events.combat_started/ended`. A fight
  that starts with the prospector in hand brings out the sword (else the next tool on the belt),
  stops the pulse (`ProspectorView.stop()`), clears the ore symbols, the HUD line and the controls
  hint; during the fight it never draws its aim cone or scans. It stays put away afterwards and is
  picked again as usual.
- **Tests.** New `tests/unit/test_hud_placement.gd` (5: the search, XP bar clear of the quest
  tracker, moves when a panel opens/shrinks and back when it closes, alerts and hints give way, the
  pack window, 720p and 150 % UI scale with a tutorial and the level-up notice up) and
  `tests/unit/test_prospector_combat.gd` (2). Captures: `tests/capture_toasts.tscn`.
## R4 lantern

Stalker after the Dec 15 demo: "It should be possible to activate a lantern as an item in your
hotbar, you don't need an off hand slot for it. You do need an off hand slot for a torch."

- **Lantern.** The oil lantern is an ordinary carried item (pack or Shimmer), no longer worn in the
  off hand. It hangs at Rascal's belt; its hotbar button (any slot, any tab), L, or right-click in
  the pack opens and closes the shutter whatever is in his hands. `ToolBelt.lantern` /
  `lantern_lit` hold the shutter (carried between maps); a lantern that leaves the inventory goes
  out. It still starts lit. The Tools tab starts with its button in slot 4 (key 4); a hotbar save
  from before gets it once (`HotbarLayout.seed_lantern`, `lantern_seeded` in the view).
- **Torch.** New `data/items/torch.tres` (`LightItemDef.needs_hand`), wall-torch reach (5 tiles).
  Only gives light held in the off hand; its hotbar button takes it there (the held item goes back
  to the pack) and pressing again puts it away. The pack's off-hand slot takes torches only. A fresh
  game starts with one in the pack.
- **Light sources.** `CarriedLantern` has two sources on Rascal: the belt lantern (drawn at his hip)
  and the off-hand torch (`lighting.torch`, drawn in his hand with the torch flame).
- **Hotbar.** A light's button glows (warm glow, amber ring, a small flame) while it gives light;
  the dock's off-hand slot shows a held torch. In combat the lantern toggles free on Rascal's turn;
  a torch can't change hands (like tools).
- **Placeholders.** `assets/ui/placeholders/torch_item.png` (the wall torch cut from its bracket)
  and `oil_lantern_item.png` (the lantern art padded square so the icon is not squashed).
- **Tests.** New `tests/unit/test_hotbar_lights.gd` (5). Updated for the asked change:
  `test_lighting` (lantern starts at the belt, leaves the pack -> no light), `test_hotbar`
  (lantern button on the default Tools tab), `test_inventory_ui` (off-hand weight is a torch).
  Captures: `tests/capture_hotbar_lights.tscn`.
## R4 whittle: 2026-12-15: carving turns only on Q / E, a tool bar with numbered buttons, tools stack to 99 (branch claude/ui-wt-r4-whittle)

Stalker after the full demo: "the ONLY thing that should cause rotation is Q and E. Not mouse
movement", bespoke buttons for whittling's selectable tools (labelled, icons, number hotkeys),
"as well as being able to bring up to 99". Notes in `features/crafting/minigames/carving/TUNING.md` (R4).

- **Q / E only.** Q / E turn the tool in hand (tap one step, hold to keep turning, on the minigame
  clock); Ctrl + Q / E turn the work a quarter turn (was R); in the review Q / E turn the piece while
  held (it no longer spins by itself or by dragging). Mouse movement never turns the tool, the wheel
  does nothing. Guess: tool and work share Q / E, told apart by Ctrl.
- **Tool bar.** `CarvingToolBar` under the bench: Saw / Chisel / File buttons with a placeholder
  icon on the action-slot art, the hotkey number on a badge, copies at hand and wear. Number keys
  and the buttons take a spare when the copy in hand is broken. `CarvingConfig.tool_icons` is the
  hook for Morrie's icons.
- **Up to 99.** Carving saws, chisels and files (both metals) stack to 99 (was 1). Guess at
  "bring up to 99": how many of each tool can be brought to the bench.
- **Tests.** `test_crafting_carving.gd`: R3's Ctrl test replaced (moving never turns; Q / E turn;
  Ctrl + Q / E turn the work, R no longer does; review turns only on Q / E), plus tool bar, number
  keys, broken-tool spare and 99-stack tests. Captures: `tests/capture_carving_r4.tscn`.
## R4 alloy

Stalker: "For dragging on alloy, make it instead so it works off a shovel visibly filling up. Use
the same shovels and controls as for smelt. Also, make sure both shovels face the left."

- **Alloying moves powder with smelting's shovel.** New `AlloyingShovel` extends `SmeltingShovel`
  (same blade, physics, spill and tip-out) and knows the bench: two supply tubs, the two cups on
  their scales and the mixing bin. Hold left click in a supply and grains (15 cells, 75 g each)
  come onto the blade one by one, drawn in the ingredient's colour, until it is full; carry it
  calmly and left click over a cup to tip it in; the wheel tilts it. A jerk spills grains back to
  their supply (or, over the bin, into it unmeasured). A tip-out over the bin is refused (measure
  in a cup first). Left click a cup with the shovel empty to tip the cup in; hold in the bin to
  stir. The line under the bench names the controls; the blade's load reads above it in grams.
  Capacity 300 cells x the shovel's power, blade size power ^ 0.75: the same shovel as smelting.
  The alloy steps now list the shovel (stand-in if a step does not) and par is 30 s (was 15).
  The scripted players scoop, carry and tip like a person; all calibration targets still hold
  (alloying `TUNING.md`).
- **Both shovels face left.** `SmeltingShovel.facing` (-1) mirrors the blade's frame; the painting
  already faces left, so it is drawn at one uniform scale with no mirror or squash
  (`SmeltingView.draw_shovel_art`, shared by alloying). The tilt from carrying is not mirrored, so
  a sideways carry still feels the same (heel first is the forgiving way).
- **Tests.** `test_crafting_alloying.gd` measuring helpers now use the shovel; the drag test is
  replaced (Stalker's change) by a mouse test of scooping and tipping, plus tests that the shovel
  visibly fills grain by grain, that its grade sets its size as in smelting, and that both shovels
  face left. `test_crafting_smelting.gd`'s jerk test flicks toward the tip, now left.
- **Captures.** `tests/capture_alloying.tscn` gains `--pose=scoop|carry|pour` and `--grade=S|C`.

## Fire prototype, attic layers, dirt corners and crafting fixes: 2026-12-16 (branch claude/ui-cave-combined)

Stalker (Dec 16): build the fire prototype, the full attic and dirt corners, and the fix batch
("crafting works with items both from your inventory and storage", "up to 99" means crafting 99 at
once); "I want sintering to have no drift for now"; lantern starts on the hotbar, selecting it
toggles it, once per turn in combat. Crafted-item silhouettes / hot metal and the D-scale test held.

- **Crafting 99 at once (0287366).** Replaces the 29833e9 guess: tools stack to 1 again, and the
  recipe page picks a batch of up to 99. One run is played; the rest of the batch are made at that
  grade with materials and durability spent per item (`CraftRun.finish_batch`,
  `CraftSession.make_from_records`), with a summary line.
- **Tools and materials from pack, Shimmer and storage (0287366).** `CraftWorkshop.tool_places`
  and `CraftStore.sources` read the rack, the carried pack and its Shimmer pouch. Made items still
  go to the pack (or the rack when it is full).
- **Sintering without drift (0287366).** `SinteringConfig.draught` (false) zeroes the draught's
  wander. Read "drift" as the draught's wander because shovel drift was already removed Dec 15.
- **Lantern once per turn in combat (0287366).** Still starts lit on the hotbar and toggles from
  it; in combat a second toggle in the same turn is refused (`CombatFeature.lantern_toggle_blocked`).
- **Eight-layer attic (8a41f6f).** Morrie's day and night layers (1670x942 registration, night
  lantern emission) draw in order; hotspot masks and SDFs come from her hit masks; the hover glow
  is clipped behind layers that stand in front (`InteriorView` occluders). Old flat paintings stay
  as fallback. `tests/capture_attic.gd --all` captures station hovers.
- **Dirt wall lip and elbows (f1c287f).** `CaveWallTrimView` draws the straight lip along exposed
  earth tops and Morrie's outer and inner elbows at turns, mirrored to keep the pale edge on the
  cap side; presentation only (no collision, fog or light change). `--no-trim`, `--trim-px=N`.
  The lip PNG comes from the D-scale wide wall pack (may be imported again by the coal thread).
- **Fire plume pilot (off by default).** `SmeltingFx.plume` (tuning `plume_enabled` or
  `-- --fire-plume`): each coal lays plume puffs along its path so a fast drag stays one connected
  tongue, with a near-white core drawn on the coal itself; bellows bend and briefly flare it.
  Presentation only; reduced effects keep the steady flame. Captured as a labelled debug replay
  (`tests/capture_fire_plume.tscn -- --mode=plume|flames`) since a drag with a mid-drag pump
  cannot be done reliably by bot through normal controls.
- **Tests.** Crafting batch, storage, sintering, carving, hotbar lights, interiors (layers),
  cave art (trim corners) and smelting fx (plume) tests added or updated.
