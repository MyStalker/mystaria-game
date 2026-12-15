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
  `LightItemDef`: radius 6.2 tiles, flame height, colour, energy).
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

## Lamps, enemy lanterns and fire (Stalker, 2026-12-15)

What was asked: the lantern starts lit and covers at least half the screen; enemies carry
slightly dimmer lanterns; random lamps keep about a quarter of the map lit; lamps can be
attacked and have 10 hp; a destroyed lamp sets its tile and the adjacent tiles on fire; fire
gives light and, underground on stone, goes out after 18 s out of combat or 6 s in combat; each
lamp deals 50 fire damage to those in the area and 50 fire buildup each turn to those who move
through a fire tile.

- **Rascal's lantern** (`data/items/oil_lantern.tres`): starts lit, reach 6.2 tiles. At the
  default zoom (2.0 on the 1280x720 base) the screen shows 20 x 11.25 = 225 tiles; a 6.2-tile
  disc is about 121 of them. Walls cut the disc, so in a narrow tunnel it lights less.
- **Enemy lanterns** (`features/lighting/enemy_lantern.gd`): every enemy gets one when it
  appears, at `enemy_lantern_ratio` 0.85 of Rascal's reach and brightness (5.3 tiles). The glow
  shows even when the enemy itself is out of sight. PROVISIONAL: it goes out when its carrier is
  incapacitated, captured or dead. A light at the carrier's own feet throws no shadow of it.
- **Lamps** (`features/lighting/feature.gd`, `features/cave_art/cave_light.gd`): standing oil
  lanterns at random open cells, seeded by the cave seed (same cave, same lamps), kept 2 tiles
  from the spawn, ladder and exit and off props. Each must light mostly dark floor, so they
  spread out. They are added until torches, the exit lantern and lamps light 25% of the open
  floor (measured at each cell's centre; 26% and 29% on seeds 12345 and 777, which takes 3 and
  4 lamps). The exit lantern is a lamp too. Every lamp has 10 hp (`lamp_hp`).
- **Attacking a lamp**: out of combat the sword swing picks a lamp in reach when no enemy is in
  reach (it never starts combat). In combat the Attack actions accept a lamp as the target and
  spend the attack. The roll is the attacker's normal attack against `lamp_defense` 5
  (PROVISIONAL; objects wear no armour, no criticals). Rascal's sword does about 35, so one hit
  breaks a lamp.
- **Breaking**: the lamp tips over and goes out, and its cell and the 8 round it burn (rock never
  burns, so a lamp by a wall lights fewer). Everyone whose footprint is in that 3x3 block takes
  `lamp_burst_damage` 50 straight to HP (PROVISIONAL: armour does not reduce fire; through
  `Encounter.environment_damage`). Out of combat it does not start a fight; it alerts the enemy.
- **Fire** (`features/lighting/cave_fire.gd`): each burning tile is a light (2.5 tiles) with
  flames. Life: 18 s of overworld time, or 6 s of combat time, which is one full round; in
  combat each turn ages it by 1 / (turns in the round), so a fire lit mid-round burns to the
  same point of the next round. A fire lit out of combat keeps its share of life when a fight
  starts. The cave has one floor type ("Cave floor"), so the stone-floor timing applies to all
  of it; other floors (wood, grass) have no fire rules yet.
- **Burning buildup**: in combat, a creature whose move crosses a burning tile gains
  `fire_buildup` 50 Burning buildup, once per turn. Out of combat statuses do not exist in
  Mystaria, so walking through fire there does nothing. Burning has no effect rules yet
  (the status exists in the catalog only), so the buildup and its standard/advanced thresholds
  show in the log and on the portrait but do nothing more.
- **Water**: fire never starts on a tile with water or ice; the water flashes to steam
  (the existing water-and-fire-make-steam rule). Water reaching a burning tile puts it out.
- Not done: enemies do not avoid fire or attack lamps; stray arrows do not hit lamps; fire does
  not spread or make smoke. The flames reuse the wall torch flame frames (placeholder for a
  floor-fire set).

## Soft light and dark, no squares (Stalker, 2026-12-15)

What was asked: "We need to change the lighting to not display to the player in squares."

The squares were the fog (`features/visibility/fog.gdshader`): every cell was drawn fully lit,
fully remembered (grey) or fully black, so the edge of the light was the staircase of lit cells.
The PointLight2D glow itself was already smooth.

- **Gameplay stays per cell.** Which cells are lit (`LightField`), which are visible, remembered
  or unseen (`VisibilityMap`), sight needing light, enemies noticing Rascal, stealth, the minimap
  and the lamp coverage numbers are unchanged. Only the drawing changed.
- **The fog is now a smooth field** (one shader pass, no extra viewport; chosen over Godot 2D
  lights for the darkness because the darkness is the fog, which must stay exact about hidden
  cells). Per pixel:
  - *light reach*: each light (Rascal's lantern, enemy lanterns, lamps, wall torches, fire tiles,
    up to 64, nearest first) is fully seen out to `light_full_share` (0.55) of its radius and
    fades smoothly to nothing `light_edge_tiles` (0.25) past it. The lit area reads as each
    light's circle. Light positions are sent every frame, so the circle moves smoothly with a
    walking lantern;
  - *sight*: a soft edge against cells that are not visible: a narrow one (`soft_edge_tiles`
    0.3) that is exactly 0 inside every hidden cell, times a wide blurred one (bilinear over four
    taps `soft_blur_tiles` 0.35 apart, about 0.85 tile), so the outline no longer follows the
    cell steps;
  - *memory*: the same soft edge for remembered vs never-seen.
  Where less than all of the world shows, the fog paints darkness (seen cells beyond the light,
  never-seen cells) or memory grey (cells out of sight) over it.
- **Nothing shows through the fog.** No point inside a hidden cell shows the live world, and no
  point inside a never-seen cell shows memory (tested on every hidden cell). Enemies out of sight
  are still hidden by their cell (`hidden_when_unseen`).
- **Rascal's own cell** is always seen, as before: with no light at all a small soft disc round
  his feet shows (`eye_full_tiles` / `eye_reach_tiles`).
- **Actor shadows** fade out over the last 1.5 tiles of a light's reach instead of popping off
  when the actor's cell leaves it.
- Knobs: the Fog group of `data/config/visibility.tres` (script defaults; `VisibilityConfig`).
- Not changed: the rock tops beside the floor are drawn per cell by the cave ground art, so a
  floor/rock border is still a cell outline (it is the wall's shape, not light).

## Tuning

`data/config/lighting.tres`: which map kinds use it, whether sight and enemies need light, the
ambient colour, actor shadows on or off, the enemy lantern ratio, lamp coverage, count, spacing,
hp and defense, and the fire numbers (burst damage, buildup, seconds, light reach).

## Checks

- `tests/unit/test_lighting.gd`: the light field, walls blocking light, mining letting it
  through, the starting lantern, sight needing light and the shutter, unequipping, enemies
  needing light, and shadow direction, sweep, softness and two-light shadows for the runt.
- `tests/unit/test_lamps_fire.gd`: half-screen lantern, dimmer enemy lanterns, quarter
  coverage on two seeds, breaking a lamp (3x3 fire, 50 damage, fire light), the sword and the
  combat Attack on a lamp, 18 s and one-round burn-out, water to steam, and Burning buildup
  once per turn.
- `tests/unit/test_soft_fog.gd`: the light fades smoothly between cell centres with no step at a
  cell border, the soft edge is round (equal at equal distance from the lantern), nothing shows
  inside a hidden cell, memory fades into the never-seen dark, the shader gets the lights,
  Rascal's own disc with the lantern shut, sight alone on a sandbox map, and actor shadows
  fading at a light's reach.
- `tests/unit/test_cave_ore_face.gd`: the coal seam only on exposed faces, world-anchored,
  and mining one face.
- `tests/capture_cave_lighting.tscn`: Morrie's comparison shots for one or more seeds:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/capture_cave_lighting.tscn -- --seeds=12345,777 --out=/tmp/light`
  (add `--lamps` for the lamp and fire shots)
