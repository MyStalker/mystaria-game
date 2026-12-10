# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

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
