class_name InteriorLightDef
extends Resource
## An environmental light in an illustrated interior: a lantern, a hearth, a shop's candle. Drawn
## as a soft radial sprite (assets/fx/fx_firelight_soft.png by default) added over the art, below
## the cursor glow and the HUD. Kept apart from the cursor glow on purpose: the cursor glow says
## "you can use this", these say "this is lit".
##
## Many painted interiors already bake their lights into the art (the attic's night lantern
## does). Leave `intensity` at 0 for those variants to avoid lighting the same thing twice.

@export var id: StringName
## Centre in source (art) pixels.
@export var position := Vector2.ZERO
## Radius in source pixels (the sprite is drawn 2 * radius across).
@export var radius: float = 120.0
@export var colour := Color(1.0, 0.72, 0.38)
## Variant id -> intensity (0 = off). Variants not listed use `default_intensity`.
@export var intensity: Dictionary = {}
@export var default_intensity: float = 0.0
## Flicker depth (0..1 of the intensity) and speed (cycles per second, roughly).
@export var flicker: float = 0.0
@export var flicker_speed: float = 3.0
## Falloff sprite. Empty: the shared soft firelight.
@export var texture: Texture2D


func intensity_for(variant: StringName) -> float:
	return float(intensity.get(variant, default_intensity))
