class_name MiningConfig
extends Resource
## Tunables for excavation that are not tool or terrain stats (those live in ToolDef and
## TerrainDef). Prototype values, not balance. Edit features/mining/mining_config.tres.

## Durability a successful strike removes from the pickaxe. Missed or refused swings cost nothing.
@export var durability_per_strike: int = 1
## Work units requested from survival (PlayerStats.try_spend_work) for each successful strike.
## Survival converts units into food, water and mana.
@export var work_per_strike: float = 1.0
## Map kinds where the feature removes itself (no mining in the hub).
@export var excluded_kinds: Array[StringName] = [&"hub"]

@export_group("Crack overlay")
## Optional illustrated crack overlays for stages 1..3 (light, heavy, nearly destroyed). When
## fewer than three are given, placeholder cracks are generated at startup.
@export var crack_textures: Array[Texture2D] = []
## How much each damage stage darkens the tile underneath the cracks.
@export var stage_darkening: float = 0.07

@export_group("Impact feedback")
## Chips per strike, and debris per broken tile.
@export var chip_particles: int = 9
@export var break_particles: int = 26
@export var dust_particles: int = 10
## White flash over the struck tile.
@export var flash_seconds: float = 0.09
@export var flash_alpha: float = 0.45
## Brief camera nudge on each strike and on breaking a tile (pixels; 0 disables).
@export var strike_shake_pixels: float = 1.2
@export var break_shake_pixels: float = 3.0
@export var shake_seconds: float = 0.12
## Duration of the visible pickaxe swing arc. Kept shorter than any swing interval.
@export var swing_visual_seconds: float = 0.15
## Floating "+1 Iron ore" text.
@export var popup_seconds: float = 1.0
@export var popup_rise_pixels: float = 22.0

@export_group("Mining level (provisional curve, not designed yet)")
## XP from level 1 to level 2. Each later level needs xp_growth times the one before.
@export var xp_first_level: int = 100
@export var xp_growth: float = 1.5
