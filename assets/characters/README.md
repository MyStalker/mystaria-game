# Character sprites (four-way facing)

Every character faces four ways: **down** (toward the camera), **up** (away), **left** and
**right**. Each facing is one image with a stable asset ID:

```
char_<character>_<facing>        e.g. char_rascal_down, char_kobold_hunter_left
res://assets/characters/<character>/char_<character>_<facing>.png
```

The images here now are **simple placeholders** (plain shapes, a face only on the side the
character looks toward, one accessory per character, and a pale chevron on the ground that points
the way they face). They come from `tools/generate_character_placeholders.py`. Final art replaces
them **file for file**: keep the name, the canvas size and the foot point, and the game picks the
new art up with no code change. Left may be a mirror of right, or its own drawing.

| Character ID | Who | Footprint |
|---|---|---|
| `rascal` | Rascal, the player | 1 tile |
| `kobold_runt` | Kobold runt | 1 tile |
| `kobold_miner` | Kobold miner | 1 tile |
| `kobold_hunter` | Kobold hunter | 1 tile |
| `kharak` | Kharak, the kobold leader | 2 tiles |
| `vespera` | Dame Vespera | 1 tile |
| `mel` | Mel | 1 tile |

## Art spec

| | 1-tile character | 2-tile character |
|---|---|---|
| Canvas | 64 x 96 px | 128 x 192 px |
| Foot point (from top-left) | (32, 88) | (64, 176) |
| World size in game | 32 x 48 px | 64 x 96 px |

* Images are drawn at **2x** (two image pixels per world pixel) so they stay sharp when zoomed in.
* Transparent background, PNG. Feet on the foot point, centred left to right.
* **No ground shadow**: the game draws it, so it stays on the floor during the walk bob.
* Leave headroom above the head inside the canvas for horns, plumes and hats.
* Combat portraits are separate (`assets/portraits/`) and unchanged.

## Adding a character

1. Add an entry to `CHARACTERS` in `tools/generate_character_placeholders.py` and run it (or drop
   in four real images with the names above).
2. Add the ID to `CharacterSprites.CHARACTERS` (`actors/characters/character_sprites.gd`).
3. Draw it from any node with `CharacterSprites.draw_character(self, &"<id>", facing, feet)`.
   Enemies pick theirs from `character_id` in their `data/combat/enemies/*.tres`.

Animation frames come later. When they do, the plan is one strip per facing
(`char_<character>_<facing>_<animation>.png`) beside these still images, which stay as the idle
frame.
