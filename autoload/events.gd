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

# --- Enemies, capture and bounties (Milestone 2) -------------------------------------- (combat)
## An enemy dropped to 0 HP and is incapacitated (eligible for capture). Emitter: features/combat.
signal enemy_incapacitated(position: Vector2)
## An incapacitated enemy was tied up and became a persistent captive. Emitter: features/combat.
signal enemy_captured(enemy_id: StringName, archetype: StringName)
## Captives were handed to Dame Vespera. Emitter: features/bounty.
signal captives_delivered(count: int)
## A bounty contract was completed (its one-time XP already awarded). Emitter: features/bounty.
signal bounty_contract_completed(contract_id: StringName)
