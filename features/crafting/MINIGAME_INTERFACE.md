# Crafting minigame plug-in interface

This is the contract between the crafting core (`features/crafting/`) and every minigame:
smelting, casting, forging, quenching and the seven that come later. It also covers what the
shop thread needs (graded items, silver). Design source: `BLACKSMITHING_DESIGN.md` sections 4,
7, 9, 14 and 17.

**The short version.** A minigame is a scene whose root extends `CraftMinigame`. The core hands
it a `CraftMinigameContext` (the step, the implements with their power and precision, the
material, its own config, the shared clock, working stamina). It plays, then calls
`complete(precision)` or `fail(reason, text)`. It reports scores and costs. It never works out
a grade, XP or a record.

## The three rules that must not be broken

1. **Tool and station grade never caps the score.** A flawless player must be able to score
   about 100 with the grade C kit on Low stations. Grade may only make clean play harder: less
   work per action, smaller sweet spots, more sway to steer against. Never subtract from, scale
   or clamp `speed_score` or `precision_score` by an implement's grade, power or precision.
2. **Every sway is visible and can be countered.** No hidden random error. If a cruder tool
   makes the stream wobble, the wobble is drawn and the player can steer against it.
3. **All timing runs on the shared clock.** Use the `dt` given to `_tick(dt)` and `elapsed()`.
   Never use `_process` delta, `Time`, timers, tweens or `await get_tree().create_timer()` for
   anything that affects the simulation or the score. That is what makes the speed slider free
   of penalty and the Guide button a true pause.

## Where your files go

Nothing outside your own folder needs editing. The core finds you by convention.

| What | Where |
|---|---|
| Scene, scripts, placeholder art, sound cues | `features/crafting/minigames/<name>/` (e.g. `smelting/`) |
| Registration | `features/crafting/minigames/<name>/minigame.tres` (a `CraftMinigameDef`) |
| Your tunables | `data/config/crafting/<name>.tres` (a Resource class you define in your folder) |
| Tests | `tests/unit/test_crafting_<name>.gd` |
| Plain-language tuning notes | a section for `docs/CRAFTING_TUNING.md`; put it in your folder as `TUNING.md` and the integration pass merges it |

`minigame.tres`:

```
[gd_resource type="Resource" script_class="CraftMinigameDef" format=3]

[ext_resource type="Script" path="res://features/crafting/minigame/craft_minigame_def.gd" id="1_def"]
[ext_resource type="PackedScene" path="res://features/crafting/minigames/smelting/smelting_minigame.tscn" id="2_scene"]
[ext_resource type="Resource" path="res://data/config/crafting/smelting.tres" id="3_config"]

[resource]
script = ExtResource("1_def")
operation = &"smelt"
display_name = "Smelting"
scene = ExtResource("2_scene")
config = ExtResource("3_config")
guide_text = "Space pumps the bellows. Click the coal pile to add fuel. Click the ash door to shovel ash."
```

`operation` is the step operation you play: `&"smelt"`, `&"cast"`, `&"forge"`, `&"quench"`. As
soon as this file exists, every recipe step with that operation uses your scene instead of the
stand-in. Nothing else to wire.

## The base class: `CraftMinigame` (extends `Control`)

File: `features/crafting/minigame/craft_minigame.gd`.

Override:

| Method | When | What to do |
|---|---|---|
| `_start()` | once, when the step begins | read `context`, build the simulation and the visuals |
| `_tick(dt)` | every frame while running; `dt` is minigame seconds | advance the simulation |
| `_guide_lines()` | when the Guide card opens | return extra lines (controls, bands, tips) |

Call:

| Helper | What it does |
|---|---|
| `complete(precision, speed = -1)` | Ends the step. `precision` is 0 to 1. Leave `speed` out and it is par time ÷ time taken on the clock, capped at 1. |
| `fail(reason, text)` | Ends the step as an F. `reason` is a short name (`&"burned"`), `text` one plain sentence for the review card. |
| `elapsed()` | Minigame seconds since the step began. |
| `speed_score_now()` | What the speed score would be right now (for a live readout). |
| `spend_stamina(amount)` / `spend_stamina_for(&"bellows_pump")` | Pays working stamina for an action; the pool first, real mana when it is empty. Returns `false` and spends nothing when neither can pay: skip the action and show the player they must wait. |
| `consumable_count(item_id)` / `use_consumable(item_id, qty)` | Extra items used during play (more coal, oil). Taken from the inventory and written into the record. |
| `set_score_weights(speed, precision)` | Only if the design gives your minigame its own split (casting: 0.4 / 0.6). |
| `add_note(text)` | An extra line on the quality review ("Time near the ideal heat: 82%"). |
| `play_sound(cue_id)` | Plays a placeholder cue; unknown cues are silently ignored. |
| `accepting_input()` | `true` while running and not paused. Check it before reacting to input. |
| `CraftMinigame.is_space_press(event)` | A fresh Space press (there is no shared input action for Space). |

The core calls `begin(context)` once, listens for `finished(result)`, calls `set_paused()` when
the Guide opens and frees the scene after the result. A timeout (`context.timeout_seconds`, par
× 3) is applied for you by the base class as `fail(&"timeout")`.

Your root Control is added to the crafting screen's stage and stretched to fill it. The stage
is the screen below the step bar: at least 1280 × 620 at the base resolution. Lay out relative
to `size`, not to fixed screen coordinates. Input is mouse and Space only.

## What you receive: `CraftMinigameContext`

| Field | Meaning |
|---|---|
| `recipe`, `step`, `operation` | The `CraftRecipe` and `CraftStepDef` being worked. `step.params` holds values that belong to this one step, e.g. `{"shape": &"pickaxe_head"}` on forge steps, `{"charge_billets": 2}` on smelting, `{"moulds": 2}` on casting. |
| `inputs` | What the step consumed: `[{item_id, qty, grade}]`. |
| `input_cap` | The best grade the inputs allow. Information only (e.g. to show it); do not lower scores for it. |
| `material` | `CraftMaterialDef` of the workpiece. `material.value(&"smelt_ideal")` etc. Boughsteel has `smelt_band_min` 1250, `smelt_band_max` 1400, `smelt_ideal` 1325, `pour_max` 1400, `pour_min` 1250, `forge_band_min` 900, `forge_band_max` 1150, `forge_half_below` 800, `forge_burn_above` 1250, `quench_min_temperature` 800; `material.quench_medium` is `&"oil"`. These live in `data/config/crafting/materials.tres`. |
| `par_seconds`, `timeout_seconds` | Par for this step (fixed; never changes with tools) and when the base class fails it. |
| `config` | Your own settings resource from `minigame.tres`. Cast it to your class. |
| `implements` | `role -> CraftImplement`. Use `implement(role)`, `power(role)`, `precision(role)`, `sway(role)`. |
| `clock` | The shared `CraftClock`. You normally only need `dt` and `elapsed()`. |
| `stamina` | The working stamina pool (`stamina.current`, `stamina.capacity()`) for drawing a bar. Spend through the helpers above. |
| `station` | The `CraftStation` the step runs at. `station.state` is a dictionary that survives between crafts; use it for lasting state such as oil left in the quench tank. May be null in tests. |
| `store` | Where consumables come from. Use the helpers above. |
| `rules` | Every crafting config (`rules.grades`, `rules.stamina`, `rules.materials`...). |
| `rng_seed` | Seed any randomness from this so scripted runs repeat exactly. |
| `practice` | `true` on the bench and in practice mode: stamina and consumables are free. |
| `transmutation_known` | `true` once Rascal has learned this step's transmutation (`CraftProgress.knows_transmutation`). Alloying uses it for "Transmute it back apart". |

### Implement roles per step

Roles are the step's tool designs, its station kind, and that station's part slots.

| Operation | Station role | Part roles | Tool roles |
|---|---|---|---|
| `smelt` | `furnace` | `bellows` | `shovel` |
| `cast` | `casting_bench` | `crucible`, `mould` | `tongs` |
| `forge` | `forge` | `anvil`, `quench_tank` | `hammer`, `chisel` |
| `quench` | `forge` | `anvil`, `quench_tank` | `tongs` |

### `CraftImplement`

| Field | Meaning |
|---|---|
| `power` | Work one action achieves. 1.00 at grade S or a High station, 0.70 at grade C or Low. |
| `precision` | How forgiving the action is. Same scale. |
| `sway` | 0 (none) to 1 (strong): how much visible sway to add. 0 at the best precision, 1 at the worst. |
| `by_precision(at_best, at_worst)` | A setting scaled by this implement's precision. `anvil.by_precision(0.20, 0.14)` gives the timing window: 0.20 s with the best anvil, 0.14 s with the worst. |
| `by_power(at_best, at_worst)` | The same, scaled by power. |
| `value(name, default)` | Station tier values: `furnace_max_temperature` (1500 Low / 1900 High), `furnace_heat_loss_per_second` (25 / 15). Add more in `data/config/crafting/stations.tres`. |
| `material` | `CraftMaterialDef` of a hand tool: `weight_class` (`&"light"`, `&"standard"`, `&"heavy"`), `force_per_action`, `area`, `fine_control`, `stamina_per_action`, `safe_on_hot_work`, `safe_temperature`, `ignite_seconds`. The slice kit is all Boughsteel (standard). |
| `grade`, `grade_label`, `display_name`, `describe()` | For showing "Boughsteel hammer (C)". |

Typical uses, straight from the design:

```gdscript
var heat_per_pump := cfg.heat_per_pump * context.power(&"bellows")           # 40 at S, 28 at C
var ideal_half := cfg.ideal_half_width * context.precision(&"bellows")       # 30 at High, 21 at Low
var draught := cfg.draught_sway_max * context.sway(&"bellows")               # 0 to 12 degrees
var window := context.implement(&"anvil").by_precision(0.20, 0.14)           # seconds
```

## Smithing expansion additions (December 2026)

Design and thread split: `SMITHING_EXPANSION.md` at the repository root.

### Material handling: `context.handling()`

A `CraftHandling` built from the workpiece's material (`materials.tres`): `speed` (share of
normal manipulation speed, Adamantite 0.5), `mass` (Adamantite 2.0), `impact_pitch`. Use
`scale_speed()` on move and turn limits, `steer()`/`accel()` for acceleration (heavier pieces get
going more slowly and keep their momentum, see `damping()`), `impact()` for collisions, and
`play_impact(cue)` for impact sounds pitched to the material. Never halve gravity; never rely on
mass alone for the speed.

### Tool wear and replacement

Every crafting tool copy has durability (`CraftToolWear`, on the workshop; maximums in
`tools.tres` `crafting_tool_durability` x the tool material's `durability_multiplier`).

| Call | What it does |
|---|---|
| `wear_tool(role, units)` | Charges wear (times the workpiece's `tool_wear_on` table: Boughsteel on Trufula 4x). On breaking it plays `craft_tool_break`, adds a review note, emits `tool_broken(role)` and returns true. Stop that tool's interaction; keep the workpiece. Charge wear by material removed, not time, so a slower tool does not also wear faster. |
| `wear_action(role)` | One ordinary action's wear (`wear_per_action`). For minigames that cannot stop (hot metal): a spare is taken in hand automatically. |
| `context.tool_speed(role)` | Work speed of the tool on this workpiece (Boughsteel on Trufula 0.5). |
| `context.tool_copies(role)`, `swap_tool(role, item_id, grade, index)`, `context.swap_to_spare(role)` | List copies (equipped, durability, broken) and take another in hand. |
| `CraftToolTray` (`ui/craft_tool_tray.gd`) | Ready-made strip showing each role's copy in hand, its durability and every spare/broken copy; click to swap; `role_selected` for choosing the active tool. |

### Unfinished work: `suspend()`

Override `_supports_suspend()` (true), `_save_state() -> Dictionary` and
`_restore_state(state)`. Call `suspend(stage, progress, precision_so_far)` to put the work down
(for example when the last copy of a tool breaks, or from a "Put it down" button). The run keeps
the consumed inputs and your state as a `CraftWorkpiece` on the workshop; resuming hands it back in
`context.workpiece` and calls `_restore_state()` right after `_start()`. `elapsed()` includes the
earlier sittings, so the speed score covers the whole step. Several workpieces can wait at once.

### New operations

`alloy`, `press`, `sinter` and `carve` steps exist in the recipes and play the stand-in until a
minigame registers for them (see the thread split in `SMITHING_EXPANSION.md`). Step params:
`alloy` has `{"alloy": &"boughsteel" | &"adamantite"}`; `press` has `{"batch_units": 4}`;
`carve` has `{"shape": &"haft"}`.

## What you report: `CraftMinigameResult`

Filled in for you by the helpers; you rarely touch it directly.

| Field | Set by |
|---|---|
| `speed_score`, `precision_score` (0 to 1) | `complete()` |
| `failed`, `fail_reason`, `fail_text` | `fail()` |
| `seconds` | the clock |
| `stamina_spent`, `mana_spent` | `spend_stamina()` |
| `consumables` | `use_consumable()` |
| `speed_weight`, `precision_weight` | `set_score_weights()` |
| `notes` | `add_note()` |

What the core then does with it: score = 100 × (speed weight × speed + precision weight ×
precision); S from 90, A from 75, B from 55, C from 35, lower is F; the grade is limited by the
worst graded input; F stops the run and returns half the metal as scrap; a pass stores a record
and pays XP if it is a new best. All of those numbers are in `data/config/crafting/`.

## A complete, minimal minigame

```gdscript
class_name TapMinigame
extends CraftMinigame
## Tap Space when the marker is inside the zone, five times.

var cfg: TapConfig
var marker := 0.0          # 0 to 1, sweeps back and forth
var direction := 1.0
var hits := 0
var error_total := 0.0
var zone_half := 0.1

func _start() -> void:
    cfg = context.config as TapConfig
    # A cruder hammer has a smaller sweet spot. The best score is still reachable.
    zone_half = cfg.zone_half_width * context.precision(&"hammer")

func _tick(dt: float) -> void:
    marker += direction * cfg.sweep_per_second * dt
    if marker > 1.0 or marker < 0.0:
        direction = -direction
        marker = clampf(marker, 0.0, 1.0)
    queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
    if accepting_input() and CraftMinigame.is_space_press(event):
        tap()

## Actions are plain methods so scripted players can call them.
func tap() -> void:
    if not spend_stamina_for(&"blow_standard"):
        return                              # no stamina, no mana: the player has to wait
    play_sound(&"tap_hit")
    error_total += maxf(0.0, absf(marker - 0.5) - zone_half)
    hits += 1
    if hits >= cfg.hits_needed:
        complete(1.0 - clampf(error_total / cfg.error_for_zero, 0.0, 1.0))
```

The real stand-in (`features/crafting/standin/standin_minigame.gd`) is a second worked example.

## Scripted players and tests

Keep the simulation callable from code: every player action is a public method (`pump()`,
`add_coal()`, `strike(cell)`), and input handlers only call those. Then a scripted player is a
function that looks at your minigame's state and calls actions.

`CraftBench` (`features/crafting/minigame/craft_bench.gd`) runs a minigame headlessly:

```gdscript
extends TestCase

const DEF := preload("res://features/crafting/minigames/smelting/minigame.tres")

func _score(kit: int, tier: StringName, player: Callable, speed := 1.0) -> Dictionary:
    var ctx := CraftBench.context(&"boughsteel_billets", &"smelt",
            {"kit_grade": kit, "station_tier": tier, "speed": speed, "seed": 7})
    var game := CraftBench.open(DEF.scene, ctx, self)
    var result := CraftBench.play(game, player)      # player.call(game, dt) before each step
    game.queue_free()
    return CraftBench.judge(ctx.rules, result)       # {"score", "grade"}

func test_perfect_player_is_never_capped_by_grade() -> void:
    check(_score(CraftGrade.S, &"high", SmeltingBots.perfect).score >= 97.0, "S kit, High stations")
    check(_score(CraftGrade.C, &"low", SmeltingBots.perfect).score >= 97.0, "C kit, Low stations")
```

The checks every minigame thread owes (design section 17):

- The **perfect** player scores about 100 with the S kit on High stations **and** with the C
  kit on Low stations.
- The **typical** player (human-like timing and aim error, the error sizes being settings in
  your config) scores clearly lower with the C kit than with the S kit. Starting target: a B
  against a high A.
- A deliberately bad player gets an F by each route the design lists.
- `{"speed": 0.5}` gives the same score as `{"speed": 1.0}` (allow a small tolerance for step
  size).
- Changing a config value changes behaviour without code.

Run them with `godot --headless --path . res://tests/test_runner.tscn -- --filter=crafting_smelting`.

To play your minigame by hand before the workshop exists:

```
godot --path . res://features/crafting/bench/minigame_bench.tscn -- --operation=smelt --kit=c --tier=low --speed=1
```

or open that scene in the editor and press F6. Buttons along the top switch kit grade, station
tier and speed. The test workshop (this PR) adds a Practice button that does the same from
inside the game.

## Sound

Put `SoundCue` resources (`audio/sound_cue.gd`) and their WAV files in
`features/crafting/minigames/<name>/cues/`; the file name is the cue id. Register the folder
once in `_start()` and play by id:

```gdscript
CraftAudio.register_cues("res://features/crafting/minigames/smelting/cues/")
play_sound(&"smelt_bellows")
```

Prefix cue ids with your minigame (`smelt_`, `cast_`, `forge_`, `quench_`) so they cannot
collide. Do not edit `res://audio/`.

## Config

Define your own Resource class in your folder (`class_name SmeltingConfig extends Resource`)
with one `@export` per number in your design table and a `##` comment above each (it becomes
the Inspector tooltip). Save the values as `data/config/crafting/<name>.tres`. No number that
affects play lives in code. Stamina costs per action are in `data/config/crafting/stamina.tres`
(`action_costs`); the ones in the design are already there, and you may add entries.

## What a minigame must not do

- Work out or show a final grade as fact (a live "score so far" readout is fine).
- Award XP, write records, add or remove recipe inputs or outputs.
- Change `context.clock.speed`, or read real time.
- Lower a score because of a tool, station or part grade.
- Edit files outside its own folder, `data/config/crafting/<name>.tres` and its test file.

## For the shop thread: graded items and silver

- **Graded items** go through `CraftItems` (`features/crafting/core/craft_items.gd`):
  `CraftItems.grade_of(slot.item)` and `CraftItems.base_of(slot.item).id` for any inventory
  slot; `CraftItems.add(inventory, &"boughsteel_pickaxe", 1, CraftGrade.B)`,
  `CraftItems.count(inventory, id, grade)`, `CraftItems.remove(inventory, id, qty, grade)`,
  `CraftItems.all_stacks(inventory)`. Grades are ints: `CraftGrade.C` 1, `B` 2, `A` 3, `S` 4;
  `CraftGrade.NONE` (-1) for ore, coal and bought parts. Everything in the slice is Quality 1
  (`CraftItems.quality_of`).
- **Item facts** are on `CraftItemDef` (`data/items/*.tres`): `graded`, `tool_design`,
  `material`, `value_class` (`&"light_tool"` for every slice hand tool), `metal_units`.
- **Silver** lives on the shared progress object: `CraftProgress.silver` (with a
  `silver_changed` signal). In a running world get it with
  `CraftingFeature.progress()`. The shop owns the rules and its own `shop.tres`.
- `iron_ore` comes from the cave ore thread. Until it lands, `CraftItems.def(&"iron_ore")`
  falls back to a stand-in definition, so nothing breaks either way.

## Events

Announced on the shared bus (`autoload/events.gd`), for audio and HUD:
`craft_step_started`, `craft_step_finished`, `craft_run_finished`, `craft_record_set`,
`craft_xp_gained`. Grades are `CraftGrade` ints.
