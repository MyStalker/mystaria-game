class_name CraftSpeedConfig
extends Resource
## The "Minigame speed" accessibility slider (BLACKSMITHING_DESIGN.md section 14).
## Edit res://data/config/crafting/minigame_speed.tres.

## The choices offered, as shares of normal speed. Slower choices carry no XP, grade or record
## penalty: the whole minigame, its timers and the par clock all slow down together.
@export var speed_options: Array[float] = [1.0, 0.85, 0.7, 0.5]
## The choice used until the player picks another.
@export var default_speed: float = 1.0
