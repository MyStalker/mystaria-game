# World generation rules

Rules for every cave and outdoor level in Mystaria, whether a generator or a person places the tiles.
They exist to keep one thing true: **the world looks solid and three-dimensional, and it behaves the
way it looks.** If a rule and a nice idea conflict, the rule wins until Stalker changes it.

**MUST** means a map that breaks it is a bug: the generator repairs the map or throws it away.
**SHOULD** means break it only on purpose, and say why in the map's notes.

Where each rule comes from is marked:

- **[S]** Stalker's decision.
- **[M]** measured in the level data of Grimshire and Stardew Valley (see "Where the numbers come from").
- **[E]** Mystaria's engine or art needs it.
- **[P]** proposed number, a starting point to tune. Stalker has not signed it off.

## The short list

1. A face never just stops. It runs until it meets rock, a corner or a stair. **[S] [M]**
2. Upper levels are two blocks tall. You dig the block on your own level; the block above stays. **[S]**
3. Digging never makes a way up. Only stairs, ramps and abilities change your level upwards. **[S]**
4. What looks closed is closed, and what looks open is open, from both sides. **[M] [E]**
5. Nothing is drawn over floor you can stand on, except a low rim at its edge. **[E]**
6. Shadow belongs to a wall. It follows the wall's foot without a gap and is never drawn twice. **[M] [E]**
7. Check the finished map by machine before a player sees it (last section). **[E]**

## 1. Words and sizes

- One cell is one tile: 32 world pixels. Painted art is 384 px per tile as a master and 192 px in game.
- **Level**: a whole number for floor height. One cell has one surface floor.
- **Block**: two levels, one tile of drawn height.
- **Shelf**: a raised floor. **Lip**: the rim along its edge. **Face**: the rock below the lip.
  **Foot**: the first floor cell below the face.
- **Wall**: rock with no floor on top that you can reach. **Cap**: the dark top of a wall.
- **Surface**: what everybody meets. **Lower storey**: floor dug out under a surface.

## 2. Levels and shelves

- **2.1 MUST** Every floor cell has exactly one surface level. All walking cells that touch have the same
  level, unless a ramp, a stair or a listed step joins them. **[E]**
- **2.2 MUST** A shelf stands exactly one block (2 levels) above the floor at its foot. For a higher one,
  stack shelves: each needs its own floor, at least 2 cells deep, before the next face. Outdoor cliffs in
  Grimshire vary freely in height, Stardew's keep one standard height; a world you can dig needs the
  standard height, so that a block always means the same thing. **[S] [M] [P]**
- **2.3 MUST** A single level of difference (half a block) is only for ramps and wading banks. It is never
  an edge without a face that the player must guess at. **[E]**
- **2.4 SHOULD** A shelf is at least 3 x 3 cells of open floor. **[P]**
- **2.5 SHOULD** Keep a straight lip to 2 to 8 cells, then step it by one row. Half of the straight runs
  in both games are 2 to 4 cells; up to 23 occurs, but only as a deliberate long cliff. **[M]**
- **2.6 MUST** The back (north) edge and the sides of a shelf are marked too: a thin rim at the back, a
  one-cell side strip at east and west. Never a bare change of floor. **[M]**

## 3. Cliff faces and ledges

- **3.1 MUST** A south face is built from top to bottom as lip, face, foot. Each face owns its own map
  cells. Those cells are never walkable: of 4,255 face cells in Stardew's outdoor maps, none is. **[M]**
- **3.2 MUST** In Mystaria the face of one block is one row of cells. **[S] [E]**
- **3.3 MUST** A face runs on until it meets one of: rock, a corner piece that turns it, a stair's edge
  column, or the edge of the map. A straight, flat cut is a bug. Stardew has 6 such cuts in 1,818 face
  ends, and 4 of those are covered by something in front. **[S] [M]**
- **3.4 MUST** If the shelf runs to an end wall, so does its face, even where the cell below is solid rock
  and nobody could ever jump down there. Whether a spot can be reached or dropped from never shortens a
  face. Such a cell stays solid rock and only looks like the face beside it. **[S] [M]**
- **3.5 MUST** Every one-row jog in a lip uses its corner pieces, inner and outer. In Stardew's mines 96%
  of jogs do. **[M]**
- **3.6 MUST** A face cell lies between a higher floor and a lower floor. A face with equal floors on both
  sides, or with rock at its foot and nothing beside it, is a mistake. **[E]**
- **3.7 SHOULD** A face is at least 2 cells wide. **[P]**
- **3.8** Dropping off a lip is one-way and allowed wherever the foot is free floor. Getting up needs
  stairs, a ramp or an ability such as a vault. **[E]**

## 4. Walls and cave rooms

- **4.1 MUST** Every wall with floor to its south shows its face. Floor never touches a dark cap directly.
  **[M]**
- **4.2 MUST** Two open areas have either at least 2 rows of rock between them (one row of cap, one row of
  face), or exactly 1 row drawn with the low "single row" piece. Stardew's faces take 4 to 5 rows, so its
  rooms are never 2 or 3 rows apart. Scale this rule with the height of the face you draw. **[M] [E]**
- **4.3 MUST** A generated map's outer ring cannot be dug: at least 3 cells on every side. **[M]**
- **4.4 SHOULD** 30% to 55% of a cave map is open floor. Measured medians are 32% to 34%, the extremes 17%
  and 56%. **[M]**
- **4.5 SHOULD** Every cave has at least one clear space of 8 x 8 cells for a fight. Medians are 8 to 10.
  **[M]**
- **4.6 SHOULD** Paths are at least 2 cells wide. One-wide passages are for secrets and for what players
  dig: under 1% of floor in Stardew's mines is that narrow. **[M]**
- **4.7 SHOULD** A north wall jogs by one row every 2 to 8 cells. Long ruler-straight walls look built.
  **[M]**
- **4.8 MUST** Two floor cells never touch only at a corner. Fill one cell or open one. **[M]**
- **4.9 SHOULD** No spikes (a rock cell with floor on three sides) in the generated map. Digging may make
  them, so the art must still have a piece for every one of the 47 neighbour patterns, and a pattern
  without a piece shows a bright marker instead of a guess. **[M] [E]**
- **4.10 MUST** Everything the player needs (entrance, exit, stairs, required ore) is joined by walking,
  without digging or jumping. Grimshire skips this check because all its inner walls can be dug; Mystaria
  has levels, so it must check. **[M] [P]**

## 5. Stairs and ramps

- **5.1 MUST** A stair joins two floors exactly one block apart, and has a landing at both ends. **[E]**
- **5.2 MUST** You enter a stair at its top or its bottom, never from the side. Its two sides are closed
  by face, rock or an edge column: 15 of 16 stairs measured are closed on both sides. **[M]**
- **5.3 MUST** The rock on both sides of a stair belongs to the stair's shelf. If it is dug, rule 7.4 keeps
  the upper half closed. **[S]**
- **5.4 MUST** The rock a stair rests on cannot be dug: the stair itself, the landing above it, and
  anything dug while standing on the steps. **[P]**
- **5.5 SHOULD** Leave at least 3 clear cells, as wide as the stair, above and below it. 13 of 16 and 14
  of 16 do. **[M]**
- **5.6 SHOULD** Main-route stairs are 2 cells wide, side routes 1. Measured widths: mostly 2 or 3. **[M]**
- **5.7 SHOULD** Every shelf that matters has a way up by walking within one screen of where you first see
  it. **[P]**
- **5.8** A ramp changes one level per step, has rock or a drop on both sides, and lists every step it
  allows, in both directions. Nothing else in the map may count as a step. **[E]**

## 6. Water

- **6.1 MUST** Water never paints over a higher floor, a lip or a face. Its edge keeps a narrow, wandering
  shore in front of rock, and a ledge face counts as rock. **[E]**
- **6.2 MUST** The shoreline is one unbroken curve. It never jumps where one tile ends and the next
  begins, and it looks the same whether or not the player has seen the bank yet. **[E]**
- **6.3 SHOULD** Keep at least 1 dry cell between the foot of a south face and a pool. In Stardew's one
  mine lake that is never 0. Where water must touch a face, use a wet-foot piece: Grimshire does in 84 of
  121 places. **[M]**
- **6.4 SHOULD** A pool covers at least 30 cells, unless it is clearly a puddle or a spring. The smallest
  deliberate pools measured are 33 and 103 cells. **[M]**
- **6.5 MUST** A channel between two shelves is at least 1 cell wide, as low as the basin it runs into,
  and shaded along both sides for its whole length, up to the end of the faces beside it. **[E]**
- **6.6 MUST** Water flows down the levels: it may fall from a shelf, never climb to one. **[E]**

## 7. Digging and tunnels

Neither game has raised floors in its mines, and neither lets you dig into a shelf. These rules are
Mystaria's own.

- **7.1 MUST** Upper levels are two blocks tall: the block at your own level, and the block above it that
  the upper floor lies on. You dig only the block on your own level. **[S]**
- **7.2 MUST** That holds everywhere rock rises in front of you: plain walls, ledge faces, and the rock
  under an upper floor. The upper floor, its lip and its face stay for everybody who stands on them. A
  ledge face that has been dug shows a tunnel mouth. **[S]**
- **7.3 MUST** A dug cell takes the level of the floor it was dug from. It joins other floor on that level
  and nothing else. **[S]**
- **7.4 MUST** Towards a higher floor the rock stays closed on both levels: from inside you see a wall,
  from above the edge of the upper level stays whole. Digging never adds a walkable step between two
  levels. **[S]**
- **7.5 MUST** Towards a lower floor the tunnel opens as a ledge: a drop with a visible sill, one way.
  **[P]**
- **7.6 MUST** Two tunnels on different levels never share a cell. The second dig is refused, with a
  reason. **[P]**
- **7.7 MUST** A cave-in brings down one block at a time. Beside a higher floor the last block never falls,
  so a cave-in cannot open a ramp either. Floor under a shelf does not cave in. **[P]**
- **7.8 MUST** Inside a tunnel, all rock at that level is solid for walking, jumping, blinking and shots.
  **[P]**
- **7.9 MUST** The picture fills in after every dig: new lips, faces, corners and shadows in the same
  moment, with no bare cell and no leftover piece. **[S]**
- **7.10 MUST** A refused dig says why in a few words. **[P]**

## 8. Light and shadow

- **8.1 MUST** The foot of every south-facing wall and face throws a soft shadow on the floor: about 25%
  darker, at most 1 cell deep, fading out in its last quarter. Stardew has it under 92% to 99% of its
  north faces. **[M]**
- **8.2 MUST** That shadow follows every jog, with its own inner and outer corners, and never has a gap
  where two pieces meet. **[M]**
- **8.3 MUST** Shadows do not add up. Where a wall's foot shadow and a channel's side shade meet, one eases
  into the other. **[E]**
- **8.4 MUST** No shadow above a lip on the upper floor, and none along the back edge of a shelf. A narrow
  side shade (a third of a cell) is allowed only in channels and tunnels, where the floor really is
  sunken. **[M] [P]**
- **8.5 MUST** No hard vertical or horizontal brightness edge in open floor. Light changes only at an
  object you can see. **[E]**
- **8.6 MUST** Painted light comes from the same side in every piece. Lips are lighter than their face,
  faces lighter than caps (Grimshire's caps are about 40% as bright as its faces). **[M]**
- **8.7 SHOULD** Caves are dark: the player's light reaches about 4 cells, and exits, ladders and stairs
  that lead on have a light of their own. **[M]**

## 9. What is drawn over what

- **9.1 MUST** Back to front: floor, floor shadow, water, faces and walls, then people and things sorted
  by how far south they stand. Anything the player can walk behind is sorted with them. **[M] [E]**
- **9.2 MUST** A face is drawn under the player. Standing at its foot, all of the player is visible. **[M]**
- **9.3 SHOULD** A south rim may cover the player's feet by at most a third of a cell. Never place an
  item, an ore or an enemy on a cell that a wall in front would hide. Both games forbid it. **[M]**
- **9.4 MUST** Rock above the player's own level fades or is cut away when it would hide where they can
  walk. **[E]**

## 10. Variety and props

- **10.1 SHOULD** About 60% plain floor. The rest comes from at least 5 speckled variants at 1% to 5%
  each, and larger patches of dirt or gravel. **[M]**
- **10.2 SHOULD** At least 3 centre pieces for faces, used roughly 65 / 22 / 13. Never the same marked
  piece twice in a row. **[M]**
- **10.3 SHOULD** Loose stones on 10% to 30% of the cells that can have them, denser along walls than in
  the middle. **[M] [P]**
- **10.4 MUST** Nothing stands on a stair, on a landing, in a one-wide passage, or within 1 cell of an
  entrance. Keep 3 wide by 5 tall clear around a ladder or exit. **[M]**
- **10.5 SHOULD** Enemies start more than 5 cells from the entrance. **[M]**

## 11. Order of work for a generator

1. Levels first: place the rooms and shelves as whole rectangles or blobs, with their level.
2. Cut the routes: stairs and ramps, then check that everything needed is joined (4.10).
3. Clean the rock: corner touches, spikes, wall thickness (4.2, 4.8, 4.9).
4. Place faces, then carry every face on to what ends it (3.3, 3.4).
5. Water, from high to low (section 6).
6. Shadows and lips from the finished shape. Never by hand.
7. Props and enemies last (section 10).
8. Run the checks. If a MUST fails and cannot be repaired, use another seed.

## 12. Checks before a map is used

| Check | Rule |
|---|---|
| Every face cell is open, not solid, and has a higher floor behind it and a lower one at its foot | 3.6 |
| No face ends beside bare rock while its shelf runs on | 3.3, 3.4 |
| No floor drops south by a block or more without a face, a stair or a gap | 2.1, 4.1 |
| Every stair climbs and has a landing at both ends | 5.1 |
| For every rock that can be dug beside a higher floor: closed both ways after digging | 7.4 |
| No two floor cells touch only at a corner | 4.8 |
| Entrance, exit, stairs and required ore are joined by walking | 4.10 |
| No neighbour pattern without a piece | 4.9 |
| Nothing hidden behind a wall or standing on a stair | 9.3, 10.4 |

The cave playtest build R9 (not on this branch yet) has the first five as code and tests, in
`core/grid/ledge_rules.gd` and `tests/unit/test_r9_levels.gd`. The others still have to be written.

## Where the numbers come from

Measured on 2026-12-18 in installed copies of both games, by reading level data and counting. Nothing
was judged from screenshots, and this file contains no art, map or code from either game.

- **Stardew Valley**: 56 mine floors (about 33,000 floor cells) and 8 outdoor maps, plus all 16 outdoor
  stairs found.
- **Grimshire**: the cliff layers of 5 outdoor maps (1,207 cliff columns), and the settings and method its
  mines are generated with. Its mine floors are made while playing, so there are no finished ones to count.

Know their limits:

- Neither game's mines have a second level, a ledge or a stair. Every rule about levels comes from their
  outdoor maps or from Stalker.
- Stardew's outdoor cliffs were sorted by tile number and neighbours, so those counts are good but not
  exact.
- Not measured: how many ways up each shelf has, the spacing of outdoor lights, and Stardew's channel
  widths.
