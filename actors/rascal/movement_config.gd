class_name MovementConfig
extends Resource
## Tunable movement feel for Rascal. Edit res://data/config/rascal_movement.tres in the inspector.

## Walking speed in tiles per second.
@export var walk_speed_tiles: float = 4.0
## Sprint speed as a multiple of walking speed.
@export var sprint_multiplier: float = 1.7
## Acceleration toward the target velocity, in tiles/s². Higher = snappier.
@export var acceleration_tiles: float = 60.0
## Deceleration when there is no input, in tiles/s².
@export var deceleration_tiles: float = 80.0
## Distance in tiles between footstep events.
@export var stride_tiles: float = 0.55
## Collision radius in pixels (circle at Rascal's feet). Must stay under half a tile so he fits
## through one-tile tunnels, including diagonal gaps.
@export var collision_radius: float = 9.0
