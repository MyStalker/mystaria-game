class_name LightItemDef
extends ItemDef
## An item that gives light when worn in the off hand (Rascal's oil lantern). The lighting feature
## reads these numbers; see core/lighting/light_field.gd for what "lit" means for sight.

## Gameplay reach of the light, in tiles. The oil lantern's 6.2 lights at least half the screen at
## the default zoom (20 x 11.25 tiles visible; a 6.2-tile disc is about 121 of those 225 tiles,
## Stalker 2026-12-15: "covers at least half the screen").
@export var light_radius_tiles: float = 6.2
## How high the flame hangs above the ground while carried, world pixels.
@export var light_height_px: float = 16.0
@export var light_color: Color = Color(1.0, 0.78, 0.48)
@export var light_energy: float = 0.95
