# Mining prototype architecture

Status: implementation notes for Assignment 001. Not design canon. Engine: **Godot 4.7.2-stable**,
GDScript, GL Compatibility renderer (widest Windows GPU support), 1280×720 base viewport.

## Principles

- **Simulation and presentation are separate.** Gameplay state lives in plain `RefCounted`
  classes (`TerrainMap`, `Inventory`, `ToolInstance`, `ToolBelt`). Nodes render it and react to its
  signals. Rascal is the exception: he is a `CharacterBody2D` because collision is physics.
- **Data-driven definitions.** Terrain, items and tools are `.tres` resources in `res://data/`,
  loaded automatically by the `Defs` autoload. Adding a terrain or tool is a new file, not code.
- **Event bus for feedback.** Systems announce outcomes on `Events` (strikes, breaks, readings,
  collapses...). Audio, particles and HUD listen. Systems should not call each other for feedback.
- **Features plug in, they don't edit shared scenes.** See *Feature folders* below.
- **Lean.** Only what the assignment needs; extension points are hooks, not frameworks.

## Layout

```
project.godot             autoloads, input map, physics layer names (shared: change sparingly)
default_bus_layout.tres   audio buses: Master, SFX, Ambience
autoload/
  defs.gd                 Defs: registry of TerrainDef / ItemDef / ToolDef resources
  events.gd               Events: global signal bus (the cross-feature contract)
  debug_flags.gd          DebugFlags: overlay toggles, all OFF by default (F1–F6, F10 panel)
  audio.gd                Audio: stub, owned by the audio thread
core/
  grid/grid.gd            Grid: TILE_SIZE (32 px), cell<->world conversions, neighbour lists
  grid/terrain_map.gd     TerrainMap: terrain + damage per cell, cell_changed/damage_changed
  data/*.gd               TerrainDef, ItemDef, ToolDef (Resource classes), ToolInstance
  inventory/              Inventory (slots, stacks, Shimmer, weight, transfers, stowed tools),
                          InventoryConfig, ToolBelt, CarryLoad (weight, capacity, encumbrance tier)
data/
  terrain/*.tres          floor, soft_earth, stone, hard_rock, rubble, bedrock; mined terrain:
                          coal_ore_rock, trufula_root_rock, iron_ore_rock, adamantite_ore_rock
  terrain/art/            placeholder tile for the Trufula root seam and the script that draws it
  items/*.tres            coal, trufula_root, iron_ore, adamantite_ore, wooden_support,
                          basic_pickaxe, prospector
  config/*.tres           tunables (movement, survival, inventory, hub, caves, structure, ...)
actors/rascal/            Rascal body, placeholder visual, MovementConfig, FollowCamera
world/
  world.tscn / world.gd   World: builds a map, spawns Rascal, loads features, emits world_ready
  world_context.gd        WorldContext: what features receive in setup()
  terrain_view.gd         TileMapLayer mirroring TerrainMap (art + collision)
  hud.gd                  Hud: owns the screen layout; features add widgets to its regions
  hud/                    HudHotbar, HudPackPanel, HudInventoryWindow (the HUD's own widgets)
  aim_indicator.gd        hovered-cell outline; features may set .color each frame
  grid_overlay.gd         F2 debug grid
  sandbox_map.gd          hand-made practice room (every rock type), door back to the hub
  obstacle.gd             placeholder environmental obstacle (physics layer 2)
features/                 one folder per gameplay feature (see below)
scenes/main.tscn          entry point and owner of maps: opens the test hub; F9/F11/F12, --seed etc.
scenes/debug_panel.gd     DebugPanel (F10): travel, refills, overlays, live balance values
export_presets.cfg        Windows Desktop export (one exe with the game embedded)
tests/                    headless test runner + unit/test_*.gd; test_acceptance.gd plays section 16;
                          acceptance_visual.tscn (needs a display) checks pixels
docs/                     this file, DEVLOG.md, TUNING.md and the per-area tuning guides
```

## Key contracts

### Grid and terrain
- `Grid.TILE_SIZE = 32`. A cell `(x, y)` covers pixels `[x*32, x*32+32)`. `Grid.cell_to_world`
  returns the cell centre.
- `TerrainMap` stores a terrain index + accumulated damage (work units) per cell. Outside the map
  everything is `bedrock` (solid, unbreakable). `set_terrain()` clears damage and emits
  `cell_changed`; `TerrainView` repaints the tile and its collision automatically, so excavation
  only ever touches `TerrainMap`.
- `TerrainDef.hardness` is work to break. Strikes = `ceil(hardness / ToolDef.mining_power)`.
  Basic pickaxe power 1.0 gives soft earth 2, stone 4, ore rock 6, hard rock 8.
- Ore is a terrain type (for example `iron_ore_rock`) with `drop_item`. `rubble` has no drop, so
  collapsed ground can never yield ore. The mined materials are coal, Trufula root, iron ore and
  Adamantite ore; their item ids (`coal`, `trufula_root`, `iron_ore`, `adamantite_ore`) are the
  ones `BLACKSMITHING_DESIGN.md` uses. Trufula root is a wood: mined like ore, but drawn as
  roots (`TerrainDef.texture`) and never smelted.
- `TerrainMap.metadata`: `spawn_cell` (Vector2i), `seed`, `obstacles` (Array[Vector2i]); generators
  may add more keys. The cave generator adds `entrance_cell`, `exit_cell` (exit door at the end of
  the main path), `natural_open_cells` (open at generation: natural, stable passages),
  `main_path_cells`, `rooms`, `veins` and `vein_terrain`.
- `TerrainDef.mineral` marks prospectable ore terrain. Surface mineral nodes can join group
  `&"mineral_deposit"` (any `Node2D`) to be found by the surface prospector scan.

### Cave generation (`core/generation/`)
`CaveGenerator.generate(seed, config = null) -> TerrainMap`; tunables in
`data/config/cave_generation.tres` (`CaveGenConfig` with `OreVeinRule` entries). `CaveAnalysis`
has dig-cost search, walkable region and ore clusters. `scenes/main.gd` `start_expedition(seed)`
(F9, or `-- --seed=N`) discards the current map and emits `expedition_ended`/`expedition_started`.
`features/expedition/` places the exit door; using it emits `expedition_exit_requested`, and
`scenes/main.gd` returns to the start area.

### Surface mining area (`features/surface/`)
`SurfaceGenerator.generate(seed, config = null) -> TerrainMap` builds an open meadow (`grass`)
with unminable `rock_outcrop` clumps, trees and visible mineral nodes (`coal_node`,
`trufula_root_node`, `iron_node`, `adamantite_node` terrain). Tunables in `data/config/surface_mining.tres`
(`SurfaceConfig` with `SurfaceNodeRule` entries), explained in `docs/SURFACE_TUNING.md`. Nodes
are ordinary mineral terrain, so mining and the surface prospector work on them unchanged.
`scenes/main.gd` `start_surface(seed)` (F11, the start-area signpost via
`Events.surface_area_requested`, or `-- --surface`) opens it; its signpost home emits
`expedition_exit_requested`. Map kind `&"surface"`: visibility, expedition door and (expected)
structure features stay off there.

### Maps and the test hub (`scenes/main.gd`, `features/hub/`)
`scenes/main.gd` owns maps; each one replaces the last and the pack, tools, stats and mining XP
carry over. It opens the **hub** (`HubMap`, kind `&"hub"`) at start and on
`Events.expedition_exit_requested` (exit door, ladder, signpost home, hub door, F12). Requests:
`Events.underground_expedition_requested` (cave entrance), `surface_area_requested` (signpost),
`practice_room_requested` (practice door, kind `&"sandbox"`), `debug_panel_requested` (test board).
`HubFeature` places a `HubStation` per map `stations` entry and runs E on them; it also puts the
ladder at a cave's `entrance_cell` and the door in the practice room. `HubActions` holds the
restore / repair / supports / ore-bin actions shared by stations and the debug panel. The bed and
the surface signpost stay the survival and surface features' own (map metadata `home_cell`,
`surface_trail_cell`).

### HUD (`world/hud.gd`)
The Hud owns the layout; features never position widgets themselves. Regions:
`add_vitals()` bottom left (survival bars; food and water fold away in combat over
`SurvivalHud.COMBAT_FADE_SECONDS`) · `add_panel()` top-left column · `add_alert()` top centre
(structural warnings) · `add_corner_panel()` top right (the circular minimap), with
`hud.quest_tracker` (`HudQuestTracker.set_quest(title, objectives, footer)`) under it ·
`add_prompt()` "E: ..." prompts and `add_readout()` tool results (prospector), both above the
hotbar. Messages: `show_hint(text, seconds)` (one shared line above the hotbar),
`set_control_hint(key, text)` (the controls line; "" removes), `show_tutorial(title, bbcode, seconds)`
(a framed `HudTutorialWindow`; Esc or Got it closes). The HUD's own widgets: `HudHotbar` (tools,
selection, durability), `HudInventoryWindow` (Tab/I). The `PauseMenu` autoload (Resume, Settings,
Quit game): Escape pauses the SceneTree; anything that uses Escape for itself (rebind mode,
crafting Guide, shop, pack, tutorial, Keys menu, debug panel) handles it first. Settings opens
`SettingsScreen` (`ui/settings/settings_screen.gd`, S06) in the menu's place, still paused; Escape
or Back returns to the menu. Its six categories (gameplay, controls, interface, accessibility,
audio, automation) list only settings whose system exists: hotbar keys (current keys, Rebind,
which closes the menu and calls `HudHotbar.start_rebind()`, and Reset) and the fixed game keys;
interface and text size; reduced effects and minigame speed; the `VolumePanel`. Gameplay and
automation say they have none yet. The screen keeps no state: each setting is saved by its owner
(`AccessibilitySettings`, `Audio`, `CraftSettings`, `HotbarState`) and `refresh()` re-reads them.
`hud.pointer_over_ui()` is true over buttons and open windows; mouse-driven features skip their
action then, so clicking the HUD never digs or places a support. Passive widgets set
`MOUSE_FILTER_IGNORE` so they never block the world.
All regions are native 1920x1080 under `hud.native_root`, a `UiScaleRoot` that follows the UI
scale setting (75 to 150 %, `AccessibilitySettings.ui_scale()`); text follows the text scale
(100 to 150 %) through the shared `UiTheme` (`UiTheme.set_text_scale`, `UiTheme.font_px()` for code
that overrides a size). Both sliders are in Settings > Interface. A Label passed to `add_prompt`
or `add_panel` is restyled (`HudPrompt` / `HudHint`) and put on a `HudMessage` pill that shows and
hides with the label; `Hud.make_message_label(text, variation)` and `Hud.message_panel()` build the
same look for readouts and alerts (`HudAlert`, `HudAlertPanel`). Nothing in the game uses the old
1280x720 scaled layout any more (S12 removed its shims and `add_layer_child()`); add full-screen
widgets with `add_native_child()`. Tests check a screen is native with `TestCase.check_native_ui()`
(no scaled ancestor between it and its canvas layer, a `UiScaleRoot` aside).
- Minimap (`features/visibility/minimap.gd`, S02): the I1 ring is drawn unclipped over a clipped
  disc; inside the clip, in order, the I2 backing, the explored cells (`Layer "Cells"`, nearest
  filter) and an overlay with the vignette, I3 markers (16 px) and the player arrow, which turns with
  Rascal's facing (eased; instant with reduced effects). North is always up. `MinimapMarkers.gather()`
  lists exits, captives, visible bounty targets and the Vespera post (turn-in ring or quest star,
  pinned to the rim when off the disc). The ring's clear centre is about 5 px smaller than the disc
  per edge at half scale; the overlap is intended (never stretch the ring).
- Quest tracker (`world/hud/quest_tracker.gd`) is a MarginContainer drawn on the J1 backing at
  half scale through `UiNineSlice.draw_on()` (`ui/components/ui_nine_slice.gd`, which keeps the
  top-centre star block fixed and stretches the rails). Sizes: `UiTokens.QUEST_TRACKER_*`.
- Vitals (`features/survival/survival_hud.gd`, S01): status buildup is a translucent stripe inside
  the HP bar (`UiStatusOverlay`), several statuses share it as equal stripes; icons sit at the right
  end and the HP number moves left of them. `StatusCatalog.is_provisional(id)` marks the R3 icons
  that are provisional; statuses with no art draw a two-letter placeholder disc.

### Inventory, weight and XP (`core/inventory/`, `features/inventory/`, `ui/components/`)
- `WorldContext.carry_load` (`CarryLoad`) is the one source for hauled weight: pack + carried tools,
  never the Shimmer (`Inventory.weightless`). `InventoryFeature` applies its tier every physics
  frame (Rascal `speed_multiplier` / `sprint_blocked_by_load`, `PlayerStats.sprint_cost_scale`,
  `Inventory.collect_weight_limit`). Pickups go through `Inventory.collect()`; deliberate transfers
  (crafting, shop, refunds) use `add()` and never fail on weight.
- A slot may carry `"tool": ToolInstance` (a stowed tool). It never stacks and moves whole.
  `InventoryFeature.equip_from_slot` / `stow_belt_tool` are the shared equip rules.
- Drag and drop: `UiItemSlot.drag_provider` / `drop_checker` / `drop_handler`, payload
  `ItemDragData`. Any Control accepts item drags by checking `data is ItemDragData`.
- `XpTracks` lists every experience track in one Dictionary shape; `UiXpBar` draws any of them,
  `HudXpFeed` pops one up on a gain. A new skill is one entry in `XpTracks`.
- Display face: `UiTokens.FONT_DISPLAY` + `UiTheme.display_font()` + Display* label variations.
- Pack window (`world/hud/inventory_window.gd`, S05): equipment and pack combined. 13 equipment
  positions (`equipment_buttons`: main/off hand, armour, ten accessories, two of them labelled
  "Not yet decided") around a placeholder figure, the Shimmer below it, then `UiFilterBar`,
  `UiItemGrid` (the pack), the tool belt and the load bar. Hover / focus / drag of something that
  can be held lights the hand slots (`two_handed` lights both).
- Hero and Professions pages (N03) replace the old Character page; tabs Pack / Hero /
  Professions (`PAGE_TABS`). `HudHeroPage` shows hero level and combat XP, the five attributes
  with what each feeds, and every derived number with a selectable breakdown; the numbers come
  from `HeroStats` (`world/hud/hero_stats.gd`), which only takes apart what `HeroSheet`,
  `CombatRules`, `CarryLoad` and the survival settings compute. `HudProfessionsPage` shows one
  symbol-first tile per skill track in `XpTracks` (only implemented professions) and, for
  crafting professions, the tier guide and step records from `ProfessionSummary`
  (`CraftProgress` + `CraftRecordsXpConfig`). The Hero page only reads.
- Level up page (work in progress, `HudLevelUpPage`, tab 4 `PAGE_LEVEL_UP`, label counts the
  waiting points): +/- steppers build a plan (`{"attributes": {id: n}, "training": {id: n}}`);
  the table compares `HeroStats.derived(sheet)` with `HeroStats.derived(sheet.preview(plan))` and
  the panel shows the selected number's breakdown after the plan; `HeroSheet.apply_plan()` runs
  only on Confirm, refused in combat. `HudLevelUpNotice` (HUD alert, top centre) polls the hero
  sheet and opens the page (`HudInventoryWindow.open_level_up()`). No advisory builds.
- Shared item UI, reused by the shop and later storage and crafting: `UiFilterBar` (symbol-first
  combinable filters + search; `matches(item, grade)`), `UiItemGrid` (scrollable slot grid;
  owners wire slots through a `configure(slot, index, stack)` callable), `UiItemTooltip` (draws a
  spec Dictionary; `to_text` is the plain accessible version) and `ItemInspection`
  (`ui/inventory/`, builds specs: sources and uses from recipes and terrain drops, a miniature
  recipe diagram, comparison with the tool in hand, burden preview, water payload).
  `UiItemSlot.inspect` (a Callable returning a spec) switches a slot to the rich tooltip.

### Hotbar (`core/hotbar/`, `world/hud/hotbar.gd`, `ui/components/ui_hotbar_slot.gd`)
- One hotbar for the overworld and combat (BG3 model): 2 rows x 12 slots per tab. `HotbarLayout`
  holds what is in each slot per tab (entries `{kind: action|tool|item, id}`); `HotbarLayout.TABS`
  is the tab list with the modes each shows in (Tools = overworld, Combat = combat, Wakecraft =
  both). A new tab is one entry. Tool slots follow the belt (`sync_tools`); actions and tools can be
  rearranged, never removed; item buttons come and go.
- `Keybinds`: targets (`slot_N` by position, `end_turn`) -> keys (physical keycode | modifier
  masks). Several keys per target; a key on two targets is allowed and reported (`conflicts()`).
  Escape is reserved. Defaults: 1-9, 0 on slots 1-10, Space on End Turn. There are no `tool_N` or
  `end_turn` input actions any more: `HudHotbar._unhandled_input` runs bound keys.
- `HotbarState` keeps both between maps and saves them to `user://hotbar.cfg` (the test runner
  sets `persist = false` and resets them before every test).
- `HotbarItems`: which items can be buttons (consumables, placeables), `ItemDef.use_effects`,
  quick access (the Shimmer; the bandolier plugs in at `quick_access()`), retrieval cost. Combat
  uses `CombatFeature.item_use_cost()` / `use_item()` (1 + 1 from the pack) and Capture's rope cost
  follows the same rule.
- Combat calls `hud.hotbar.enter_combat(self)` / `exit_combat()`; the CombatHud keeps portraits,
  banner, log and End Combat.
- Offensive actions (`Encounter.OFFENSIVE`) carry the offensive pip in the slot's lower left;
  preview pips get an ivory centre dot.
- Flow Mode (N05): `FlowMode` (`features/combat/flow_mode.gd`) holds the settings: master toggle,
  button visibility, eligibility per opening context (party ambush / normal / enemy ambush, approved
  defaults on / on / off), HP-damage and mana-spent limits (each on or off, % of max; provisional
  defaults 25 / 50), saved to `user://flow_mode.cfg` (the test runner sets `persist = false` and
  resets it before every test). `FlowModePanel` edits them; the hotbar attaches it to the HUD's
  native layer. Clicking the Flow Mode button opens it; the `flow_mode` key (F) toggles on a tap
  and opens it when held `UiTokens.FLOW_HOLD_SECONDS`; Keys menu > Flow Mode settings opens it when
  the button is hidden; Escape closes it. Nothing in combat reads these settings: the pre-combat
  resolution is not built.

### Debug panel (`scenes/debug_panel.gd`)
Lives under Main (survives map changes). Native 1920x1080 (S12): a `PanelContainer` down the right
edge (`UiTokens.DEV_PANEL_WIDTH`, `DEV_PANEL_MARGIN`) under a full-rect host on its CanvasLayer
(layer 20), styled by `DevTheme` (`ui/theme/dev_theme.gd`): plain flat boxes from the palette, the UI
face at the dense size, a gold edge on what is pressed, and no painted art, so developer controls
never read as player UI (the same rule as the crafting `CraftDevDrawer`). `DevTheme` types:
`DevTitle`, `DevHeading`, `DevNote`, `DevMessage`; tokens are the `DEV_*` section of `UiTokens`. It
does not follow the UI or text scale settings. Actions tab: travel, refills, pack and silver, and
the UI preview. Overlays tab: one switch per `DebugFlags.FLAGS` entry, kept in step with the F
keys. Balance tab: `SpinBox`es bound to config resource properties; edits apply at once (the
resources are shared) and `reset_balance()` restores start values. To expose a new value, add a row
to `_balance_sections()`. Capture: `tests/capture_debug_panel.tscn`.

The UI preview (`ui/preview/ui_preview.gd`, opened from the Actions tab or run on its own) shows the
pilot art in every state and, from `UiPreviewSections` (`ui/preview/ui_preview_sections.gd`), every
component built during the overhaul, live on sample data: HUD pieces, pack / shop / home windows,
the Hero and Professions pages, dialogue, combat log and Flow Mode, the crafting skin, the settings
screen (opened over the preview) and `DevTheme`. Its tool bar is plain `DevTheme`. Escape closes an
open settings screen first, then the preview. A new component gets a line in the matching section
function there. Capture: `tests/capture_ui_preview.tscn` (one shot per section).

### Crafting (`features/crafting/`)
Rules are plain classes in `features/crafting/core/` (`CraftRun` drives a run; `CraftSession`
bundles rules, content, inventory, workshop, progress, mana and the minigame clock). Minigames
plug in through `features/crafting/minigame/` as described in
`features/crafting/MINIGAME_INTERFACE.md`. Grades ride on the ordinary `Inventory` through
`CraftItems`. `CraftingFeature.progress()` and `CraftingFeature.workshop()` are the shared,
world-outliving state. Numbers: `data/config/crafting/` (`docs/CRAFTING_TUNING.md`).
Minigame art is presentation only and reads the simulation without writing to it: smelting's
fire effects live in `SmeltingFx` (stepped from the minigame's `_tick` through
`SmeltingView.advance_fx`, tunables in `SmeltingFxTuning`), forging draws the anvil set over the
same 14x8 grid mapping, quenching textures the simulation's own wave polygon. Art ids and
source-pixel geometry are `UiTokens` constants (section "S09-smelting, S09-forging,
S09-quenching").

The screen (`features/crafting/ui/`) is presentation only and sits at the native 1920x1080 base
(no scaled legacy root). `CraftScreen` is the full-screen profession page: A01 backdrop, header (A02
title, skill `UiXpBar`, B01 tabs Crafting / Unfinished Projects / Records), body, A06 footer with
`CraftVitalsBar` (labelled mana and working-stamina `UiResourceBar`s), and a hidden
`CraftDevDrawer` for test switches. The Crafting tab is `CraftCatalogue` (B05 material dropdown,
B06 search, B04 folding category headers, `CraftRecipeRow`s on B02/B03) beside `CraftRecipePage`
(required materials with a written status and a shaped marker, a `CraftProcessNode` per chain entry
however long the chain is, B09 quantity, B07/B08 actions, `CraftItemArt` in the right third).
`CraftLedgerPages` builds the other two tabs. During a run the header gives way to `CraftStepBar`
and its `CraftStepChip`s; cards (`CraftReviewCard`, `CraftGuideCard`, choice and summary) sit on
B10. `CraftSkin` owns the crafting theme variations, the StyleBoxTexture builders over
`assets/ui/crafting/` and the placeholder drawings for the families without art (C bars reuse
`UiResourceBar`, D markers, E operation icons, F item art). `CraftScrollBar` is the A07/A08
scroll bar. Sizes and colours are `CRAFT_*` tokens in `UiTokens`. `CraftUi` is kept for the
assembly and carving minigame views.
In the world the workshop is entered by a door with an anvil sign beside Rascal's home
(`WorkshopDoorProp`); it opens the attic (`features/interiors/`). There `CraftScreen` runs with
`plays_in_room`: it is the menu, hands a chosen run to the room (`run_ready`), plays one step on
request (`play_step`) and hands the review back (`step_played`), while `AtticScreen` points at the
station for each step and shows the strip and the finished choice.

### Physics layers
1 `terrain` (solid tiles) · 2 `obstacles` (props, supports) · 3 `player`. Rascal collides with 1 and 2.

### Rascal (`actors/rascal/rascal.gd`)
- Continuous movement: velocity eases toward `intent * speed`; `intent` is WASD from
  `Input.get_vector` (length ≤ 1, so diagonals are normalized). Circle collider, radius 9 px.
- `move_state` (IDLE/WALK/SPRINT), `facing` (TOWARD_CAMERA / AWAY_FROM_CAMERA), `facing_left`.
- `aim_world_position`, `aim_cell`, `aim_direction` refreshed every physics frame from the mouse.
- Hooks: `sprint_permitted` (survival blocks sprint), `speed_multiplier` (future magic, etc.),
  `move_intent_override` / `sprint_override` (tests, cutscenes, combat alignment),
  `input_enabled`, `face_toward(world_pos)` (e.g. while mining).
- Emits `Events.player_moved(distance, sprinting)` each moving frame and `Events.footstep` per stride.
- `$Visual` is a replaceable placeholder; any replacement just needs `facing`, `facing_left`,
  `moving`, `sprinting` properties. Equipment overlay layers belong inside it.

### Features (`res://features/<name>/feature.tscn`)
`World.start()` instances every `features/*/feature.tscn` (alphabetical) under `$Features` and calls
`setup(context: WorldContext)` if present. A feature:
- checks `context.kind` (`&"sandbox"`, `&"underground"`, `&"surface"`, `&"hub"`) and frees itself
  if it doesn't apply;
- adds world-space visuals under `context.overlay_root` (or its own node with a `z_index`),
  HUD widgets through the Hud's regions (see *HUD* above);
- reads input itself (`primary_action`, `secondary_action`, `interact`, ...) and only acts when its
  tool is selected (`context.tools.selected_of_type(...)`).

### Input map (all defined up front so nobody edits `project.godot` for input)
`move_up/down/left/right` WASD · `sprint` Shift · `primary_action` LMB · `secondary_action` RMB ·
`interact` E · `tool_1..3` 1–3 · `zoom_in/out` wheel, +/- · `debug_info_panel` F1 · `debug_grid` F2 ·
`debug_line_of_sight` F3 · `debug_stability` F4 · `debug_hidden_ore` F5 · `debug_danger_range` F6 ·
`debug_restore_all` F7 · `debug_repair_tool` F8 · `debug_new_expedition` F9 · `debug_panel` F10 ·
`debug_surface_area` F11 (added by the surface thread) · `debug_return_hub` F12 ·
`toggle_inventory` Tab / I (wave 4) · `flow_mode` F (N05: tap toggles Flow Mode, hold opens its settings).

## File ownership for parallel work

Each thread works mostly inside its own folders. Shared files may receive **small additive edits**
only (a new signal, a new field, a new `.tres`); call them out in the PR description.

| Thread | Owns | Expected shared touches |
|---|---|---|
| Visibility | `features/visibility/` | maybe `TerrainView` draw order |
| Survival & sprint | `features/survival/` (stats, sprint reserve, home recovery, F6/F7) | sets `Rascal.sprint_permitted`; new signals in `events.gd` |
| Excavation & tools | `features/mining/` (strikes, crack overlay, particles, durability, repair, F8) | `data/items/*` tool stats, `data/terrain/*` values |
| Caves & prospector | `core/generation/`, `features/prospector/`, F5/F9 | `scenes/main.gd` (to launch an expedition), new terrain `.tres` |
| Audio | `autoload/audio.gd`, `audio/`, `default_bus_layout.tres` | none expected |
| Supports & cave-ins (wave 3) | `features/structure/` | `data/items/wooden_support.tres` |
| Surface mining (wave 3) | `features/surface/`, surface map generator | |
| Crafting core (blacksmithing thread 1) | `features/crafting/` (core, minigame contract, screens, test workshop), `data/config/crafting/`, `data/recipes/`, `data/stations/` | `data/items/*` crafting items; `events.gd` Crafting section |
| Crafting minigames (threads 2 to 5) | `features/crafting/minigames/<name>/`, `data/config/crafting/<name>.tres`, `tests/unit/test_crafting_<name>.gd` | none: see `features/crafting/MINIGAME_INTERFACE.md` |
| Integration (wave 4) | `scenes/` hub, HUD layout, `export_presets.cfg`, docs | everything, carefully |

Work-cost hooks between threads: the excavation thread should ask survival whether work is
possible before each strike. Survival (`features/survival/`) puts its feature node in group
`&"player_stats"`; call `try_spend_work(units) -> bool` before a strike (one unit = one basic
pickaxe strike) and skip the strike on false. Also: `can_work(units)`, `apply_damage(amount,
source)` (cave-ins), and `.stats` (the `PlayerStats`).

Tests: put feature tests in `tests/unit/test_<feature>_*.gd` extending `TestCase`.

## Tactical combat (Assignment 002)

`core/combat/` is pure simulation (RefCounted, seeded dice, no nodes). `Encounter` owns initiative,
turns, actions and resolution and announces everything on signals; `CombatAI` decides enemy steps
using only Encounter's public API; `CombatRules` holds the formulas. `features/combat/` is input and
presentation (overworld initiation, mode switch, HUD, overlay, enemy actors). Rascal's HP, Shimmer
and mana stay in survival's `PlayerStats` (`PlayerStatsPool` adapts it), so there is one resource
pool. Numbers live in `data/combat/`. Details and the provisional rules: `docs/COMBAT_M1_PLAN.md`.

Progression lives on `HeroSheet` (persistent like `PlayerStats`): level (synced from
`Progression` XP), effective attributes plus the `allocated` ledger, purchased `training` ranks,
and budgets computed from them (attribute points 2 x level + 10, TP `CombatRules.tp_earned`, +1 to
all five every fifth level). `HeroTraining` holds the TP options and rank prices (Mana Capacity,
Agility). `PlayerStats.max_health()` / `max_mana()` read `HeroSheet.max_hp()` / `max_mp()` when a
hero is linked (`SurvivalFeature.setup` links it), so maximum mana is the Codex MP
(floor(END) + 10 + 5 per Mana Capacity rank), not a survival setting.

Hooks other features expose for combat: `SurvivalFeature.set_combat_mode(bool)`,
`StructureFeature.turn_based` / `collapse_handler`, `Rascal.input_enabled`,
`Events.combat_started/combat_ended`.

Combat HUD (S04): `CombatInspectPanel` (`features/combat/combat_inspect_panel.gd`) is the R1
hud_info panel at 300x240 under the initiative row, pointing at the hovered or pinned portrait
(click pins). Exact HP, mana and stats show only for the selected character
(`CombatHud.is_selected_character`, Group Q); everyone else gets condition text. Initiative
portraits carry a rising health or Shimmer fill. When the log window would cover the hotbar's
End Turn, `_place_log()` raises it above the hotbar frame.
### Shop (`features/shop/`)
`Shop` holds the rules (prices, buy, sell) as plain logic; `ShopFeature` places Mel's stall in
the start area (`config.stall_map_kinds`) and opens `ShopScreen` with E. Prices and stock are in
`data/config/crafting/shop.tres` (`ShopConfig` with `ShopEntry` lines), explained in
`docs/SHOP_TUNING.md`. Silver (two decimals) is `CraftProgress.silver`, reached through
`ShopFeature.progress()` (which uses `CraftingFeature.progress()` when present). Stock and the
starting-silver flag live in `ShopFeature.state()`, which survives map changes and restocks after
a productive expedition (`Events.item_collected` between `expedition_started` and
`expedition_ended`). Announces `Events.shop_bought` / `shop_sold`.
`ShopScreen` (S07) is native at 1080p (no scaled legacy root) on a `UiFrame` in a CanvasLayer: the
shared `UiFilterBar` over both lists, rows with a `UiItemSlot` (rich `ItemInspection` tooltip),
price / tariff / offer / appraisal lines, stock as ∞ (stock < 0) or "N left", and an ivory deal
card with the quantity selector and a preview (`preview_lines()`: appraisal, price or offer,
tariff, total, silver before → after). Row buttons trade the deal quantity through `Shop`;
`buy_buttons` / `sell_buttons` / `sell_all_buttons` stay keyed "item_id|grade". An offer with
`favor_gated` shows the gate only. Repair and shop-accessible storage wait for their rules.

## Battlefield environment (Assignment 002, Milestone 3, non-spell part)

`core/environment/` is pure simulation. `TacticalEnvironment` keeps independent layers over the
shared `TerrainMap`: STRUCTURE (the map itself, never duplicated), SURFACE, LIQUID (puddles, deep
water, rivers, in puddle units: one full water tile = 3), ICE, ATMOSPHERE (steam, smoke with seconds
left) and HAZARD (kinds such as `&"collapse"`). A tile turning solid clears its layers and displaces
its water. `WaterReservoir` is the implement's potable reservoir. `features/environment/` owns the
map's environment, Rascal's persistent reservoir, the placeholder view and the HUD line, advances
time in real seconds outside combat, and mirrors the structure feature's pending cave-ins into the
HAZARD layer. Tunables: `data/config/environment.tres` (`docs/ENVIRONMENT_TUNING.md`).

Combat hooks: `Encounter.set_environment(env)` (grid difficult terrain from deep water/rivers/ice,
steam/smoke Attack penalty and -10 vision block on attacks, one environment round per combat round
after the first), `EnvironmentFeature.turn_based`, `EnvironmentFeature.refill_along_path(path)`.
For AI and spells: `env.is_hazard(cell, &"collapse")`, `env.is_difficult(cell)`,
`env.concealment(from, to)`, `env.blocks_vision(from, to)`, and the medium plug-ins
`deposit_water`, `overshoot_cell`, `take_water`, `add_ice`, `freeze_puddle`, `melt_ice_within`,
`vaporize`, `make_steam`, `add_smoke`. `env.clone()` gives an independent copy for Flow Mode.

Milestone 2 (`docs/COMBAT_M2_PLAN.md`): `CombatAI` profiles (swarm / brawler / skirmisher),
ranged attacks and stray arrows in `Encounter`, `Encounter.capture()` and `Combatant.State.CAPTURED`,
`Ballistics` (overworld lead aim) and `EnemyStamina` (enemy sprint on MP) are pure core classes.
`BountyLedger` (persistent like `HeroSheet`) owns captives, delivery, sequential contracts and the
unique Kharak ids; contract XP goes through `Progression.award_contract`. `features/bounty/` draws
captive escorts, Dame Vespera's placeholder post, the bounty panel and the capture tutorial.
Its "E: ..." prompt is a native 1080p label (`hud.add_native_child`) above the hotbar; E at the
post opens Vespera's conversation (`data/dialogue/vespera_bounty.json`) in the dialogue panel, and
her yellow "?" / "!" choices call the unchanged `visit_vespera()`.
`features/combat/enemy_spawner.gd` stocks ordinary caves by contract (`CombatFeature.natural_spawns`
is switched off by the test runner). New events: `enemy_incapacitated`, `enemy_captured`,
`captives_delivered`, `bounty_contract_completed`.

### Dialogue (`ui/dialogue/`, `ui/components/ui_dialogue_*.gd`, `data/dialogue/`)
Proposal pending Quill/Stalker review; format in `docs/DIALOGUE_DATA.md`. `DialogueLibrary`
registers every `data/dialogue/*.json` as a `DialogueDef` by id (like `Defs`). `DialogueRunner`
(RefCounted) walks one conversation line by line; the owner feeds it `flags` (which choices are
offered) and `vars` ({name} text) and handles each choice's `event` from `choice_selected`; it
decides no game outcome. Highlight rules live in `DialogueRunner.highlight_of` / `symbols_of`
(yellow quest with ! or ?, violet temporary until chosen once, yellow wins and keeps both
symbols); `seen` is the owner's dictionary of chosen temporary choices. `DialogueView` is the
native 1080p screen: scrim, left `UiDialoguePortrait`, `UiDialoguePanel` (approved UI-DLG art
assembled live; optional tails), right portrait, anchored bottom centre. Add it with
`hud.add_native_child`. Input while open: E / Enter / click advance, 1-9 or E on the focused row
choose, Escape closes when `closable` (before the pause menu). The owner disables
`rascal.input_enabled` while it is open. Screenshots: `tests/capture_dialogue.tscn`.
