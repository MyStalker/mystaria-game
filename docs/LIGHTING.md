# Live lighting underground

Underground, light is live and unbaked, and it decides what can be seen.

## Rules

- A cell is seen only when it is in line of sight **and** lit. Rascal's own cell is always seen.
  Cells that drop out keep their monochrome memory as before.
- An enemy notices Rascal, keeps track of him or joins a fight only while his cell is lit (and
  in its line of sight, as before). So the lantern lets him see, and lets him be seen.
- Walls block light the same way they block sight. A dug hole lets it through at once.
- Lighting never changes mining, collision, the route or the minimap.

## Rascal's lantern

- He starts with the **Oil Lantern** lit in the off hand (`data/items/oil_lantern.tres`, a
  `LightItemDef`: radius 4.5 tiles, flame height, colour, energy).
- **L** opens or closes its shutter.
- Inventory (I): the off-hand slot shows it. Right-click takes it off into the pack;
  right-click it in the pack (or drag it onto the off-hand slot) to carry it again. It weighs
  1.5 lb either way.

## Shadows

- Rock: every PointLight2D shares one occluder set built from the terrain
  (`features/lighting/light_occluder_field.gd`), rebuilt after mining. Rock shadows are a soft
  violet-black at 72 %, never fully black.
- Actors: every node in group `casts_shadow` casts a blurred silhouette away from each light
  that reaches its feet (`features/lighting/actor_shadow_layer.gd`). The direction follows the
  light all the way round; the length comes from the flame height and distance; two lights give
  two shadows, each lighter. Rascal and every `EnemyActor` (the runt and any future enemy) are
  casters. A new caster joins the group and answers `shadow_caster_info()`.
- A new light (campfire, a torch-carrying enemy) joins group `light_source` and answers
  `light_origin()`, `light_height()`, `light_radius_tiles()`, `light_is_on()`;
  `core/lighting/point_light_source.gd` is the plain version.

## Tuning

`data/config/lighting.tres`: which map kinds use it, whether sight and enemies need light, the
ambient colour, and actor shadows on or off.

## Checks

- `tests/unit/test_lighting.gd`: the light field, walls blocking light, mining letting it
  through, the starting lantern, sight needing light and the shutter, unequipping, enemies
  needing light, and shadow direction, sweep, softness and two-light shadows for the runt.
- `tests/unit/test_cave_ore_face.gd`: the coal seam only on exposed faces, world-anchored,
  and mining one face.
- `tests/capture_cave_lighting.tscn`: Morrie's comparison shots for one or more seeds:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/capture_cave_lighting.tscn -- --seeds=12345,777 --out=/tmp/light`
