class_name LightItemDef
extends ItemDef
## An item that gives light when worn in the off hand (Rascal's oil lantern). The lighting feature
## reads these numbers; see core/lighting/light_field.gd for what "lit" means for sight.

## Gameplay reach of the light, in tiles.
@export var light_radius_tiles: float = 4.5
## How high the flame hangs above the ground while carried, world pixels.
@export var light_height_px: float = 16.0
@export var light_color: Color = Color(1.0, 0.78, 0.48)
@export var light_energy: float = 0.95
