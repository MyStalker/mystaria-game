extends Node
## Global event bus (autoload "Events"). Gameplay systems announce what happened here; presentation
## (audio, particles, HUD) listens. Systems should not reach into each other just to trigger
## feedback. Emitters own the meaning of their signals; listeners must not assume ordering.
##
## Adding a signal: add it to the right section with a one-line comment naming its emitter.
## Positions are world (pixel) coordinates unless the parameter is named `cell`.

# --- World / expedition lifecycle ------------------------------------------------ (world, caves)
## A world scene finished building and every feature has been set up.
signal world_ready(context: WorldContext)
## A procedural expedition was generated (kind: &"underground" or &"surface").
signal expedition_started(kind: StringName, seed: int)
## The player left an expedition; its map is discarded.
signal expedition_ended(kind: StringName)
## The player used a way out of the current expedition (e.g. the cave's exit door). The scene
## that owns maps (scenes/main.gd) discards the expedition and returns to the start area.
signal expedition_exit_requested
## The player asked to go to the surface mining area (signpost in the start area). The scene
## that owns maps (scenes/main.gd) opens a fresh surface area. Emitter: features/surface/.
signal surface_area_requested

## The player asked to start an underground expedition (the hub's cave entrance). scenes/main.gd
## generates a new cave. Emitter: features/hub/.
signal underground_expedition_requested
## The player asked for the old hand-made practice room (hub door). Emitter: features/hub/.
signal practice_room_requested
## Open or close the test and debug panel (hub notice board; F10 does the same).
signal debug_panel_requested

# --- Rascal movement ---------------------------------------------------------------- (rascal)
## Emitted every physics frame Rascal actually moves. `distance` in pixels.
signal player_moved(distance: float, sprinting: bool)
## Emitted once per stride while moving; audio plays footsteps from this.
signal footstep(position: Vector2, sprinting: bool)

# --- Excavation & tools ---------------------------------------------------------- (excavation)
## A swing started (whether or not it hits anything).
signal tool_swung(tool_id: StringName, position: Vector2)
## A strike landed on a cell. `stage` is the damage stage after the strike: 1 lightly cracked,
## 2 heavily cracked, 3 nearly destroyed, 4 broken (the breaking strike; tile_broken follows).
## `impact_category` comes from TerrainDef (soft/stone/ore/hard/rubble).
signal tile_struck(cell: Vector2i, impact_category: StringName, stage: int)
## A cell was broken by a strike.
signal tile_broken(cell: Vector2i, terrain_id: StringName)
## A tool's durability reached zero.
signal tool_exhausted(tool_id: StringName)
## A tool was restored to full durability (debug repair for now).
signal tool_repaired(tool_id: StringName)
## Items entered the player's inventory.
signal item_collected(item_id: StringName, quantity: int, position: Vector2)

# --- Prospecting ----------------------------------------------------------------- (prospector)
## A prospector reading. `direction` is a unit vector (Vector2.ZERO when nothing was found).
## `strength` is ProspectorScan.Strength as an int: 0 none, 1 faint, 2 moderate, 3 strong.
## Surface readings report 2 when a deposit is found (no distance is conveyed there).
signal prospect_reading(positive: bool, direction: Vector2, strength: int)

# --- Crafting ---------------------------------------------------------------------- (crafting)
## `grade` is a CraftGrade int (0 F, 1 C, 2 B, 3 A, 4 S; -1 none). `how` is how the step was
## resolved: &"manual", &"repeat", &"transmute" or &"automatic".
## A step began.
signal craft_step_started(recipe_id: StringName, step_id: StringName, operation: StringName, how: StringName)
## A step ended with a grade (F = failed; the run stops).
signal craft_step_finished(recipe_id: StringName, step_id: StringName, operation: StringName, grade: int, how: StringName)
## A run ended. `outcome` is &"completed" (item made at `grade`), &"failed" or &"stopped".
signal craft_run_finished(recipe_id: StringName, item_id: StringName, grade: int, outcome: StringName)
## A new record was stored for a step.
signal craft_record_set(recipe_id: StringName, step_id: StringName, grade: int, how: StringName)
## Profession XP was earned (only by setting or improving a manual grade).
signal craft_xp_gained(profession: StringName, amount: int, total: int)

# --- Structure ---------------------------------------------------------------- (supports/cave-ins)
signal support_placed(cell: Vector2i)
signal support_removed(cell: Vector2i)
## A collapse was triggered; `cells` will collapse after `seconds` unless stabilised.
signal collapse_warning(cells: Array[Vector2i], seconds: float)
signal collapse_cancelled(cells: Array[Vector2i])
signal collapse_happened(cells: Array[Vector2i])

# --- Survival ------------------------------------------------------------------- (survival)
signal player_damaged(amount: float, source: StringName)
## Work energy (food/water/mana) ran out; mining is blocked until restored.
signal work_energy_exhausted
## Rascal slept and recovered. `location` is &"home" (later: &"camp", &"inn"...).
signal player_rested(location: StringName)

# --- Tactical combat ----------------------------------------------------------------- (combat)
## Tactical mode began on the current map. `opening` is Encounter.Opening as an int
## (0 party ambush, 1 normal, 2 enemy ambush).
signal combat_started(opening: int)
## Tactical mode ended. `outcome` is Encounter.Outcome as an int.
signal combat_ended(outcome: int)
# --- Shop ------------------------------------------------------------------------------- (shop)
## Rascal bought from the stall. `grade` is a CraftGrade int (-1 for ungraded items); `silver`
## is what he paid in total. Emitter: features/shop/.
signal shop_bought(item_id: StringName, grade: int, quantity: int, silver: float)
## Rascal sold to the stall; `silver` is what he was paid in total. Emitter: features/shop/.
signal shop_sold(item_id: StringName, grade: int, quantity: int, silver: float)

# --- Enemies, capture and bounties (Milestone 2) -------------------------------------- (combat)
## An enemy dropped to 0 HP and is incapacitated (eligible for capture). Emitter: features/combat.
signal enemy_incapacitated(position: Vector2)
## An incapacitated enemy was tied up and became a persistent captive. Emitter: features/combat.
signal enemy_captured(enemy_id: StringName, archetype: StringName)
## Captives were handed to Dame Vespera. Emitter: features/bounty.
signal captives_delivered(count: int)
## A bounty contract was completed (its one-time XP already awarded). Emitter: features/bounty.
signal bounty_contract_completed(contract_id: StringName)
