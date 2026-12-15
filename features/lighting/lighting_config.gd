class_name LightingConfig
extends Resource
## Tunables for live lighting: which maps use it, whether sight needs light, the ambient level and
## actor shadows. Edit res://data/config/lighting.tres in the inspector.

## Map kinds that use live lighting (light field, carried lantern, actor shadows).
@export var enabled_kinds: Array[StringName] = [&"underground"]
## A cell must be lit (by any light, his own lantern included) for Rascal to see it. His own cell
## is always seen. Off: sight is line of sight alone, as before.
@export var sight_needs_light: bool = true
## An enemy notices or keeps track of Rascal only while his cell is lit.
@export var enemies_need_light: bool = true
## Darkness the lights add to (CanvasModulate). The HUD is not affected.
@export var ambient: Color = Color(0.56, 0.54, 0.62)
## Actors in group &"casts_shadow" cast soft shadows away from each light that reaches them.
@export var actor_shadows: bool = true
