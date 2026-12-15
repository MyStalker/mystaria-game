class_name CraftMinigameDef
extends Resource
## Registers a minigame. Put one, named `minigame.tres`, in the minigame's own folder under
## res://features/crafting/minigames/<name>/ and the crafting core finds it. No shared file
## needs editing.

## The operation it plays: &"smelt", &"cast", &"forge", &"quench"...
@export var operation: StringName
@export var display_name: String = ""
## The minigame scene. Its root must extend CraftMinigame.
@export var scene: PackedScene
## The minigame's own settings (a Resource of its own class, normally loaded from
## res://data/config/crafting/<name>.tres). Handed to the minigame as context.config.
@export var config: Resource
## Shown on the Guide card for steps that use this minigame: controls and tips.
@export_multiline var guide_text: String = ""
