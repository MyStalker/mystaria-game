# Blacksmithing: materials, routes, tools and the first pickaxe
Game-specific design, 2026-12-11. Stalker's decisions of that day are recorded in section 3 and
tagged [Approved]; the details and every number around them are untested starting points to be
tuned by playtesting. Design only: nothing here is implemented, and nothing here changes shared
tabletop canon. Read CREATIVE_STUDIO_GUIDE.md,
GAME_VISION.md and MINING_DESIGN.md first.

How to read the tags: **[Approved]** is a decision Stalker has already made (the metalworking
handoff and the answers of 2026-12-11). **[Proposed]** is this document's suggestion, open to
change. **[Canon]** is a fact from mystaria-codex, with its source. Every number is a prototype
starting point that lives in a plain-language config file (section 16), never in code.

## 1. The first playable loop in short

1. Rascal starts with a **grade C Boughsteel pickaxe** (today's basic pickaxe, renamed) and a
   small workshop beside his home: furnace, casting bench, forge with anvil and quench tank,
   workbench.
2. He mines **iron ore** and **coal** in a cave expedition and carries them home.
3. At the workshop he picks "Boughsteel pickaxe". A step bar across the top shows
   **Smelt, Cast, Forge, Quench, Assemble**. Each finished step turns gold (S), green (A),
   yellow (B) or red (C). An F stops the craft.
4. Five minigames: **smelting** (bellows, fuel, ash, temperature), **casting** (pour speed and
   aim), **forging** (hammer and chisel a billet into the pick head), **quenching** (cooling
   medium, immersion and timing) and **assembly** (drive the handle home with a charged hammer),
   the easiest of them.
5. The finished pickaxe is Quality 1 and carries the grade of its lowest step. B or better beats
   the starting pickaxe, and better grades break rock in clearly fewer strikes.
6. He equips it and goes back underground, or sells spare tools at the shop for silver and buys
   handles, ore or coal.
7. Every passed step leaves a record, so the same step can be repeated instantly later at that
   grade. First-time and improved grades pay blacksmithing XP; repeats pay none.

## 2. Canon check (mystaria-codex, read-only)

| Material | What the Codex says | Source |
|---|---|---|
| **Boughsteel** | Ordinary high-grade carbon steel, predominantly iron with carbon. The reliable, enchantment-friendly Centaur standard with no extraordinary property. Typical Quality I to III. It is the reference material: weapon factor ×1.00, Weight ×1. (Tabletop Junk gear is Boughsteel at Quality I; the game drops Junk, see below.) | `07` "Author-established industrial material origins" (Nov 24); `07` section VI; `09` Junk rulings |
| **Trufula** | **A wood, not a metal.** Slowly cultivated, fed almost only green-mana-rich Beanstock juice. Extremely light and physically virtually indestructible. Extremely flammable: ×4 Fire weakness, and an established Trufula blaze cannot be put out with ordinary water. Typical Quality III to V. Weapon factor ×0.95, support Strength ×0.5 to 0.6, working Weight factor 0.5 to 0.55. Abundant in the Canopy Kingdoms (regional price ×0.65). | `07` Nov 24 origins; `07` section VI; `07` "Trufula elemental vulnerability" (Nov 8); `09` weapon material factors (Nov 11 calibration); `39` regional markets |
| **Adamantite** | A naturally sourced, distinct metal. Virtually indestructible, exceptionally dense and heavy; above a dagger only very strong wielders handle full Adamantite arms. Typical Quality III to V. Weapon factor ×1.15 / 1.20 / 1.25 (Light / Medium / Heavy), Strength and Weight ×2.5. Refining Adamantite ore is Anvilcant metallurgy; Orbcraft alone cannot do it. Ores are scarce in the Canopy (×1.40). | `07` Nov 24 origins; `07` section VI; `09` material factors; `40` "Orbcraft Fabrication can use prepared exotic materials"; `39` regional markets |
| **Iron** | No entry of its own. It is the base of Boughsteel (with carbon), Springsteel (with aluminium and a little silver) and Hearthiron (with tungsten). | `07` Nov 24 origins |

Other canon this design leans on:

- **Smithing is ordinary Anvilcant.** At its common level Anvilcant is plain smithing, needs no
  personal mana, and is one of the most commonly studied foreign Crafts (`07`, Nov 24 "Ordinary
  Anvilcant"). So Rascal's blacksmithing profession is common Anvilcant in the world's terms.
- **Quality 1 to 5 is a separate thing from this design's grades.** Canon Quality I is ordinary
  competent manufacture; higher Quality needs Magical Tempering, which sacrifices far more of the
  same material (`07`, Nov 27). In the game, Quality is the item's overall tier and comes from its
  materials; C/B/A/S is the crafting grade *within* a Quality, with B as average [Approved
  2026-12-11]. **The slice crafts Quality 1 only.**
- **Junk is removed from the game** [Approved 2026-12-11]. The Codex keeps Junk for tabletop
  play; in the game the lowest gear is Quality 1 at grade C. This is a game-specific difference,
  not a Codex change.
- **A dedicated forge is required** for weapon-scale work (`07`, Nov 12 forge clock). The workshop
  satisfies this. The canon work-hours (8 / 16 / 24 for Light / Medium / Heavy) are tabletop
  pacing; the game replaces them with minigames, as the Studio Guide allows.
- **Two refining traditions** exist: Hearthiron forges and alchemy forges (`39`, Nov 24). The
  slice furnace is a plain coal furnace; the later chemical purification minigame is the natural
  home for the alchemy forge.
- **Prices.** Finished Quality I gear is 80 / 100 / 200 Gems for Light / Medium / Heavy (`37`
  section 3). The unapproved manufacturing draft puts a Quality I light pick at 66 silver (`41`),
  inside the 80 to 120% band canon prefers. Canon treats
  silver and Gems as equal in appraisal only, never exchangeable; this design uses silver alone,
  so nothing is exchanged.

Canon conflicts and gaps (also in section 18):

1. **Trufula cannot be an ore.** The approved cave change puts "trufula" where copper was. The
   Codex makes it a cultivated wood that burns fiercely, so it cannot be smelted. **Resolved
   2026-12-11:** Stalker chose cave Trufula as root seams that are worked cold (section 8.2).
2. **How Trufula is shaped is not in the Codex.** "Virtually indestructible wood" has no stated
   working method. Section 8 proposes one and labels it not canon.
3. **Trufula tools near hot metal.** The handoff gives Trufula the light, delicate tools. Canon
   fire rules mean a Trufula hammer on glowing steel should catch fire. Section 5 turns that into
   a rule instead of ignoring it.

## 3. Decisions recorded on 2026-12-11 [Approved]

- Cave ores become coal, trufula (in copper's place), iron (as rare as trufula) and adamantite (in
  ruby's place), with colours and prospector symbols swapped. Another thread makes that change.
- Cave Trufula is **Trufula root**: woody seams in the rock, washed and carved cold, never
  smelted, and it burns if heated. The Codex is unchanged (decision card, 2026-12-11).
- The first craftable pickaxe is Boughsteel. The starting pickaxe is a low-quality Boughsteel one
  (grade C, Quality 1).
- Use the shortest sensible minigame route to that pickaxe, **plus quenching** so more can be
  tested: smelt, cast, forge, quench (section 9).
- **Junk is removed.** Items have a Quality from 1 to 5 set by their materials, and a crafting
  grade of C, B, A or S, where B is average. All tools crafted in the slice are Quality 1.
- **An item's grade is its lowest step grade.**
- The light, standard and heavy tools are the Trufula, Boughsteel and Adamantite ones, and Trufula
  tools burn on hot work.
- **Tool and station grade never lowers the best possible score.** Worse tools make the minigame
  harder to play without mistakes; the amounts are tuned by playtesting (section 4.3).
- Everything in this slice is Quality 1; higher Quality comes later.
- **Transmutation bypasses tools and stations entirely.** It still cannot beat a lower-grade
  input.
- Item value by grade: C 50%, B 100%, A 150%, S 200%. The shop pays half of that. No price drop
  for repeated sales for now.
- **Tool quality affects both precision and power.** This overrides the handoff's "precision, not
  power".
- Workshop stations come pre-built for the slice, are designed to be flexible, and offer a
  low-quality and a high-quality version.
- Transmutation is unlocked later, not at the start.
- A simple shop exists, and finished items can be sold for silver. Silver is valued 1 to 1 with
  Gems, using the listed weapon prices.
- Step bar across the top of the screen; S gold, A green, B yellow, C red; an F stops crafting.
- S should be generally achievable with perfect tools and close to optimal play.
- Everything else in the handoff's "Approved universal mechanics", "Progression and repetition",
  "Transmutation", "Approved minigames", "Tools and professions" and "Accessibility" lists stands.
  Two points there replace older text in GAME_VISION.md ("Mastered Production"): any passed grade
  unlocks repetition at that grade, not only a perfect result, and repeats pay no XP. GAME_VISION
  should be updated when this document is approved.

## 4. Universal crafting rules

### 4.1 Recipes, steps and runs
- A **recipe** makes one item from listed inputs through an ordered list of **steps**. Each step
  names an operation (smelt, cast, forge...), the station it needs and the tools it uses.
- Choosing an item to craft starts a **run**. The step bar shows every step of the whole chain
  from what Rascal is holding to the finished item. If he already holds an intermediate (say, two
  billets), the steps that made it show as done in that item's colour and the run starts after
  them.
- Steps that end in something storable (a billet, a pick head) are safe stopping points. Molten
  metal is not storable, so smelting and casting always run back to back.

### 4.2 Scoring a step [Approved principle, proposed numbers]
Each manual step is scored 0 to 100: half **speed**, half **precision**.

- Speed score = par time ÷ actual time, capped at 1. Par is one fixed time per recipe step. It
  does not change with the tools used, and it is set so that clean, brisk play can meet it even
  with grade C tools.
- Precision score = how close the result is to the target (temperature held in the band, metal
  in the mould, shape matched), 0 to 1.
- Score = 100 × (speed weight × speed score + precision weight × precision score).

| Setting | Start value | What it does |
|---|---|---|
| `speed_weight` / `precision_weight` | 0.5 / 0.5 | The split. A minigame may override it slightly (casting leans to precision). |
| `grade_s_from` | 90 | Score needed for S (gold). |
| `grade_a_from` | 75 | Score needed for A (green). |
| `grade_b_from` | 55 | Score needed for B (yellow). |
| `grade_c_from` | 35 | Score needed for C (red). Below this is F. |
| `timeout_par_multiple` | 0 | Taking longer than this many par times ends the step as an F. 0 = no time limit (the setting since Dec 17, 2026). |

### 4.3 How tools and stations change the difficulty [Approved principle, numbers for playtesting]
Tool and station grade **never lowers the best possible score**. A flawless player can earn an S
with grade C tools. What a lower grade does is make the minigame harder to play without mistakes
[Approved 2026-12-11].

Every action in a minigame is done with one implement: a tool (hammer, shovel) or a station part
(bellows, anvil). The implement's grade changes that action in two ways, which is the approved
"quality affects precision and power":

- **Power**: how much one action achieves. A weaker tool needs more actions to do the same job in
  the same par time, so there is less room for a wasted or misplaced one.
- **Precision**: how forgiving the action is. A cruder tool has smaller sweet spots and more
  sway to steer against. The sway is always visible and can always be countered by the player;
  it is never hidden random error.

| Implement grade | Power (work per action) | Precision (size of sweet spots) | Sway to counter |
|---|---|---|---|
| S | 1.00 | 1.00 | none |
| A | 0.90 | 0.90 | slight |
| B | 0.80 | 0.80 | moderate |
| C | 0.70 | 0.70 | strong |

Stations use the same idea with two tiers for now: **Low** (like C) and **High** (like S). A
middle tier is one more row of data.

Each minigame is tuned against two scripted players. A **perfect** player must score about 100
with any tools, C kit on Low stations included: that proves grade is never a cap. A **typical**
player, with human-like timing and aim error, must score clearly lower with the C kit than with
the S kit: that proves grade matters. Starting target for the typical player: a B with the C kit
and a high A with the S kit. The table above and these targets are first guesses and are
expected to move once Stalker has played the minigames.

**Suitability.** Material and design decide what a tool can physically do (section 5): a light
tool cannot move much metal, a heavy one cannot make fine corrections, and some tools cannot touch
some workpieces at all. Suitability changes how the minigame plays; it is not a separate penalty.

### 4.4 Carrying quality forward [Approved]
- Every crafted item carries a Quality (1 in the slice) and a grade.
- A step's result can never be better than the worst input it consumed. Raw ore, coal and bought
  parts have no grade and never limit anything.
- So the finished item's grade is its **lowest step grade** [Approved 2026-12-11]. An S pickaxe
  needs S smelting, S casting, S forging and S quenching.
- Because intermediates are ordinary inventory items, a poor billet is not a dead end: make
  another and use the better one.

### 4.5 F and recycling [Approved principle, proposed numbers]
An F ends the run immediately. The step's inputs are consumed and nothing usable is made. Earlier
storable results are kept.

| Setting | Start value | What it does |
|---|---|---|
| `f_recovery_share` | 0.5 | Share of the metal that comes back as scrap after an F, rounded down. Fuel and bought parts are lost. |
| `scrap_as_ore` | 1 | One Boughsteel scrap replaces one iron ore in a smelting charge. |
| `recycle_item_share` | 0.5 | Share of metal returned when Rascal melts down a finished item he does not want. |

### 4.6 The step bar and the quality review [Approved]
- A row of chips across the top, one per step, in order: icon, step name, and the grade letter
  once done. Pending steps are grey, the current step has a bright outline, finished steps fill
  with their grade colour. An F chip goes dark with a cross and the row stops there.
- The letter is always shown with the colour, so nobody depends on telling gold from yellow.
- Each pending chip shows a small pip for the best grade currently possible there, with the reason
  on hover ("Best possible: A. Grade A billets."). Only inputs can limit a step; tools never do.
- Every step ends with a **quality review** card: speed bar, precision bar, score, grade, any
  input that limited it, the tools used and their grades, any XP earned, any new record, and the costs paid. Then Continue, or Stop here at a
  safe stopping point.
- A **Guide** button on the bar opens the recipe card at any time and pauses the minigame: inputs,
  steps, temperature bands by colour and number, and which tool suits which job.

| Setting | Start value |
|---|---|
| `colour_s` | gold `#E8B923` |
| `colour_a` | green `#3FA34D` |
| `colour_b` | yellow `#F2E24B` |
| `colour_c` | red `#D64541` |
| `colour_f` | near-black `#2B2B2B` with a cross |

## 5. Tools

### 5.1 What decides a tool's behaviour
- **Design** decides the job: hammer, chisel, tongs, anvil, shovel, pickaxe.
- **Material** decides the weight class and physical character [Approved]: Trufula is the light
  tool for delicate work, Boughsteel the standard general-purpose tool, Adamantite the heavy tool
  for resistant materials and bulk work. The "light, standard and heavy" hammers and chisels of
  the forging minigame are therefore the Trufula, Boughsteel and Adamantite ones [Proposed
  reading].
- **Grade** sets how hard the tool is to work well with (section 4.3) and, for the pickaxe,
  mining power and durability.

### 5.2 Material character [Proposed numbers, anchored to canon weight factors]

| | Trufula (light) | Boughsteel (standard) | Adamantite (heavy) |
|---|---|---|---|
| Canon weight factor | about 0.5 | 1 | 2.5 |
| Force per action | 0.6 | 1.0 | 1.8 |
| Area affected | small | medium | wide |
| Fine control (smallest useful correction) | finest | medium | coarse |
| Working stamina per action | 0.75 | 1.5 | 3.0 |
| Works on Adamantite and other resistant stock | no | at half force | yes |
| Safe on hot work | **no**, see below | yes | yes |
| Wear | practically none | normal | practically none |

**Trufula and heat [Proposed, from canon fire rules].** A Trufula tool may only touch a workpiece
below `trufula_safe_temperature` (start value 200). Above it the tool scorches and the action
loses precision; held there longer than `trufula_ignite_seconds` (start value 1.0) it catches fire
and is destroyed. In forging this makes the order matter: move the bulk while the piece is hot,
finish with the light tool as it cools. For cold jobs (crushing, washing, weighing alloy charges,
spreading powder) Trufula tools are simply the precise option.

### 5.3 Initial catalogue
Six designs in three materials, eighteen tools. All share one stat block, so adding one is a data
file. Values are Quality I at grade B, in silver; canon prices do not vary by material (`37`
section 3), and the slice only sells and makes Boughsteel.

| Design | Used in | Priced as (canon) | Value | In the first playable? |
|---|---|---|---|---|
| Pickaxe | Mining | Light weapon (light pick, Weight 3) | 80 | **Yes, the goal** |
| Hammer | Crushing, forging | Light weapon | 80 | Yes: grade C in the kit; craftable, to feel a better tool |
| Chisel | Crushing, forging | Light weapon | 80 | Grade C in the kit; craftable |
| Tongs | Casting, forging, quenching | Light weapon | 80 | Grade C in the kit; craftable |
| Shovel | Smelting (ash, fuel) | Light weapon | 80 | Grade C in the kit; craftable |
| Anvil | Forging (a station part) | Heavy rate | 200 | Comes with the forge; craftable later |

Starting kit: grade C, Quality 1 Boughsteel pickaxe, hammer, chisel, tongs and shovel. Trufula and
Adamantite tools are designed for but not required by the first playable.

Not made by blacksmithing and bought for now [Approved]: wooden handles (carpentry), crucibles and
moulds (ceramics), bellows leather and grips (leatherwork).

### 5.4 The pickaxe

| Boughsteel pickaxe | Mining power | Durability | Strikes: soft earth / stone / coal rock / ore rock / hard rock |
|---|---|---|---|
| C (start) | 1.00 | 200 | 2 / 4 / 5 / 6 / 8 (exactly today's basic pickaxe) |
| B | 1.35 | 280 | 2 / 3 / 4 / 5 / 6 |
| A | 1.70 | 340 | 2 / 3 / 3 / 4 / 5 |
| S | 2.00 | 400 | 1 / 2 / 3 / 3 / 4 |

All slice pickaxes are Quality 1; Quality 2 to 5 would multiply these later. Strikes are hardness
÷ mining power, rounded up, as now. Mining feels the same as today with the grade C pickaxe, and S breaks soft earth in one hit, which fits the approved "mastery leads toward
one-hit extraction".

Other materials, for later [Proposed]: a Trufula pickaxe swings faster for less work per strike
but has 0.7× power, good for soft ground; an Adamantite pickaxe has 1.8× power, swings slower and
costs double work per strike, for hard rock and Adamantite-bearing rock.

## 6. Stations [Approved: pre-built, flexible, low and high quality]

- A station is data: a kind (furnace, casting bench, forge, workbench...), a tier, and named
  **part slots**. The furnace has a bellows slot, the forge an anvil and a quench tank slot, the casting bench a
  crucible slot and a mould slot. Parts are items with grades, exactly like tools.
- A station's behaviour comes from its tier and parts, never from code that knows which station
  it is. So carpentry can later build and upgrade stations, and blacksmithing can forge a better
  anvil, with no new systems.
- For the slice the four stations stand beside Rascal's home. A workshop panel lets each be
  switched between **Low** and **High** quality freely, and a test toggle swaps the tool kit
  between grade C and grade S. That is how both ends of the difficulty get playtested.

| Station | Parts | What tier changes |
|---|---|---|
| Furnace | bellows | How fast heat leaks away, how evenly a pump heats, the highest reachable temperature |
| Casting bench | crucible, moulds | Stream wobble, how forgiving the fill line is |
| Forge | anvil, quench tank | How long the piece stays workable, how true each blow lands, how even the quench bath is |
| Workbench | none | How much lean a clean assembly blow takes out |

| Setting | Low | High |
|---|---|---|
| `station_power` / `station_precision` | 0.70 / 0.70 | 1.00 / 1.00 |
| `furnace_max_temperature` | 1,500 | 1,900 |
| `furnace_heat_loss_per_second` | 25 | 15 |

## 7. Working stamina and work costs

**[Approved]** Working stamina is a renewable fraction of maximum mana. Spending past it consumes
real mana.

**[Proposed]** It works like the sprint reserve already in the game, as a separate pool shown as a
second thin overlay on the mana bar while crafting.

| Setting | Start value | What it does |
|---|---|---|
| `working_stamina_fraction` | 0.30 | Pool size as a share of maximum mana (30 at 100 mana). |
| `working_stamina_regen_per_second` | 1.0 | Free regeneration, always on, measured in minigame time. |
| `stamina_overdraft_to_mana` | 1.0 | Mana paid per point of stamina the pool could not cover. |
| `stamina_bellows_pump` | 1.0 | Per pump. |
| `stamina_ash_scoop` / `stamina_add_fuel` | 1.5 / 0.5 | Per scoop, per lump of coal. |
| `stamina_pour_per_second` | 0.5 | While tilting the crucible. |
| `stamina_blow_light` / `standard` / `heavy` | 0.75 / 1.5 / 3.0 | Per hammer or chisel blow, by weight class. |
| `stamina_quench_per_second` | 0.5 | While the piece is held in the bath. |

Tuning target: with standard tools at par pace a whole pickaxe costs little or no mana. Rushing,
or swinging heavy tools, dips into mana. Working slowly costs no mana but loses speed score. That
trade is why keeping several records per step is useful (section 10). With no mana left, actions
that need stamina wait for it to regenerate.

Crafting is also **work** in the survival sense, so it uses food and water through the existing
`try_spend_work` call:

| Setting | Start value | What it does |
|---|---|---|
| `work_units_smelt` / `cast` / `forge` / `quench` / `assemble` | 4 / 2 / 6 / 1 / 1 | Work units charged when the step starts. One unit is one starting-pickaxe strike: 0.25 food and 0.5 water. A pickaxe is 14 units. |

## 8. Production routes and material characteristics

Principle [Proposed]: a recipe's steps are fixed and all shown on the bar. Raw ore is clean enough
for Quality 1 work. Higher Qualities and harder materials do not get optional extra steps; their
recipes simply *have* more steps (crushing, washing, roasting, alloying, heat treatment), which is
where the other seven approved minigames come in.

### 8.1 Boughsteel (carbon steel)
- **Slice route:** iron ore + coal → **Smelt** → **Cast** → Boughsteel billets → **Forge** →
  tool head → **Quench** → **Assemble** with a bought handle. The coal is both the fuel and the
  carbon. Pickaxe, hammer and chisel are quenched; shovel and tongs skip it.
- **Full route, for later Qualities:** Crush → Wash → Roast → Smelt → Cast iron billets → Alloy
  (iron billets with a weighed carbon charge) → Forge → Quench → Anneal → Assemble.
- **Character:** forgiving. Wide temperature bands, ordinary tools work it, no hazards. It is the
  teaching material, matching its canon role as the reliable standard.

| Recipe | Inputs | Output |
|---|---|---|
| Boughsteel billets | 6 iron ore, 3 coal | 2 billets |
| Boughsteel pickaxe | 6 iron ore, 3 coal (smelted and cast in the pickaxe head mould), 1 wooden handle | 1 pickaxe |
| Boughsteel hammer | 2 billets, 1 wooden handle | 1 hammer |
| Boughsteel chisel | 1 billet | 1 chisel |
| Boughsteel shovel | 1 billet, 1 wooden handle | 1 shovel |
| Boughsteel tongs | 2 billets | 1 tongs |

| Temperature guide (forge degrees) | Boughsteel |
|---|---|
| Smelting band / ideal centre | 1,250 to 1,400 / 1,325 |
| Pouring window | 1,400 down to 1,250, then it starts to freeze |
| Forging band | 900 to 1,150; below 800 blows do half; above 1,250 it burns |
| Quenching | Go in at 800 or hotter; oil is the right medium for Boughsteel tools |

### 8.2 Trufula (a wood) [Approved reading, proposed details]
Canon makes Trufula a cultivated wood that cannot go near fire. To honour both that and the
approved cave change, the cave deposit is **Trufula root** [Approved 2026-12-11]: pale green
woody seams that Canopy Trufula growth has pushed through the rock. The cave item is
`trufula_root`, drawn as wood, not as a metal ore. This is a game-specific reading and is not in
the Codex. The route and numbers below are still proposals.

- **Route, all cold:** Trufula root → **Wash** (clear the dirt without eroding the wood) →
  **Carve** (the forging minigame in cold mode: chisels and light taps, no heat clock) → tool
  head → Assemble. Later: a curing step using the chemical purification minigame.
- **Never** roasted, smelted, cast, annealed or quenched. Putting Trufula in a hot station
  starts a fire: the step is an F and the charge is lost.
- **Not canon, and a gap:** the Codex does not say how "virtually indestructible" wood is shaped.
  Proposal: it is workable while fresh and sap-wet and reaches full toughness as it cures.
- **Character:** precise and cheap on stamina, with fire as its one severe hazard.

### 8.3 Adamantite (dense natural metal)
- **Shortest route:** Adamantite ore → **Crush** (needs heavy tools; this is the "resistant
  material, bulk work" job) → **Smelt** → **Cast** → **Forge** → Assemble.
- **Full route:** Crush → Wash → Roast → Smelt → Cast → Forge → Quench → Anneal → Assemble.
- **Character:** demanding. Smelting band 1,700 to 1,800, which a Low furnace (maximum 1,500)
  cannot reach. Narrow bands. Stock is resistant: Boughsteel tools work it at half force, so the
  first Adamantite tools are slow to make and each one makes the next easier.
- **Canon notes:** refining Adamantite ore belongs to Anvilcant, which this design treats as
  Rascal's blacksmithing. Canon also allows low-Quality Adamantite to be alloyed or plated
  (`07`, Nov 27 "flexible manufacturing calibration"), which suits the alloying minigame later.
  No purity stat is added, as canon forbids one.

### 8.4 Iron
Iron is an input, not a tool material. In the slice it only becomes Boughsteel. Later it is also
the base for Springsteel and Hearthiron through alloying.

## 9. The route to the first pickaxe [Approved route, proposed details]

**Smelt → Cast → Forge → Quench → Assemble: five minigames.**

Why these: smelting and forging are the heart of the fantasy and cannot be skipped. Casting is
short, plays differently from both, and produces the **billet**, the unit that recipes count, the
shop trades and alloying will later combine. Quenching was added on 2026-12-11 so more minigames
get tested in the first playable; it is also the real final step of a hardened tool. The next
addition afterwards would be crushing.

All four share: mouse and Space only, the Guide button, the speed slider, stamina costs from
section 7, placeholder shapes for art, and a short strong sound for every action.

### 9.1 Smelting (furnace)
- **Goal:** melt the charge by keeping the furnace in the temperature band.
- **Play:** Space pumps the bellows; each pump adds heat. Heat leaks away constantly. The fire
  bed under the crucible is a small physics box. Hold left click on the coal pile to scoop a
  handful of coal pieces onto the shovel (a piece is not a whole lump of coal; the pack is drawn
  on a lump at a time), then one left click over the bed drops the lot; the pieces fall, tumble
  and settle, and cannot be picked up again. Each piece heats the area around it: coal piled on
  one side heats the crucible unevenly and cracks it. Coal burns down, faster when hotter, and
  drops ash particles that sift to the bottom of the bed; ash and powder choke the airflow so
  pumps do less, and left there they fill the box. Hold right click to brush: the bristle head
  sweeps the way the mouse last moved, shoves light coal, and destroys any ash or powder it
  touches. Big lumps (and too much coal at once) stop it. Shift + left click smacks the coal
  with the shovel, breaking lumps into smaller pieces and powder: a way to dig down to the ash,
  at the cost of fuel. One billet is easy; a bulk melt needs a steady routine of brushing. A melt
  bar fills only while the temperature is inside the band, fastest at the centre.
- **Speed:** time to fill the melt bar against par.
- **Precision:** share of the time spent near the ideal centre, minus time spent overheated and
  time with the fire lopsided.
- **F:** the burn meter fills from overheating, the crucible cracks from a lopsided fire, the fire
  dies with no coal left, or timeout.
- **Implements:** bellows (heat per pump, evenness), furnace tier (heat loss, maximum
  temperature), shovel (coal per shovelful, how far its blade swings from the mouse).
- **Sound:** bellows whoosh, fire roar that rises with heat, coal clatter, ash scrape, a bubbling
  cue when the melt completes.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 30 | Par time for a two-billet Boughsteel charge. |
| `band_half_width` / `ideal_half_width` | 75 / 30 | Degrees either side of the centre that count as in band, and as ideal. |
| `par_seconds` is fixed | | Par does not change with tools: weaker bellows mean more pumps inside the same par. |
| `heat_per_pump` | 40 | At power 1.00; scaled by the bellows' power (28 at grade C). |
| `ideal_width_scales_with_precision` | yes | The ideal zone shrinks with furnace and bellows precision (30 either side at High, 21 at Low). |
| `draught_sway` | 0 to 12 degrees | A slow, visible swing in furnace temperature that the player pumps against, growing as precision falls from 1.00 to 0.70. |
| `coal_burn_seconds` | 12 | How long one lump lasts at band temperature. |
| `ash_per_coal` / `airflow_loss_per_ash` / `ash_max` | 1 / 8% / 5 | Ash build-up and how much it weakens pumps. |
| `burn_seconds_to_fail` | 4 | Total seconds above the band before the charge is ruined. |
| `extra_coal_is_consumed` | yes | Lumps added during play come out of the inventory and are stored in the record. |

### 9.2 Casting (casting bench)
Reworked on 2026-12-11 after Stalker's playtest: the side-on view was the wrong perspective.
- **Goal:** fill every cell of the craft's mould before the metal freezes, without spilling.
- **View:** each craft has its own **mould**, seen from above (billets, a pickaxe head, ...). The
  mould is a grid of cells: thick, deep parts (dark) and thin, shallow edges and tips (light).
- **Play:** move the mouse to aim the crucible's spout. **W pours faster, S pours slower**; the
  flow stays where you leave it. A thick part takes a fast pour; a thin edge splashes metal out
  unless the stream over it is slow. Metal spreads into the rest of the mould by itself, deepest
  parts first, so the quick way is to pour fast into the body, then slowly into the thin parts
  the metal cannot reach in time, and ease off near the top so the pile under the stream does
  not spill over. Two billet moulds per charge for Boughsteel billets. The pickaxe pours straight
  into a pickaxe head mould that is the forge's target shape (from 2026-12-11 playtest), so its
  route is Smelt → Cast → Forge → Quench → Assemble without billets.
- **Speed:** time to fill every mould against par.
- **Precision:** how much of the poured metal stayed in the moulds (splashes, spills over the top
  and misses all count against it) and how full every cell is. Weights 0.4 speed, 0.6 precision.
- **F:** any mould under `min_fill` when the metal freezes or runs out.
- **Implements:** crucible (stream drifts in a figure of eight), tongs (how fast the spout
  follows the mouse; how fast W and S change the flow), moulds (how forgiving the fill band is).
- **Sound:** a thick glugging pour that changes pitch with flow, splash hiss, a clear "tink" when
  a mould reaches its band.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 12 | Par for two billet moulds. |
| `freeze_seconds` | 30 | Time from the first pour until the metal is too cold to pour. |
| `safe_flow_per_depth` | 0.3 | Fastest flow a cell takes without splashing: thin 0.3, medium 0.6, thick 0.9. |
| `fill_tolerance` | 5% (3% Low moulds) | How far from full still counts as perfect. |
| `min_fill` | 80% | Below this a casting is not usable. |
| `stream_sway_max` | 0 to 28 px | A visible figure-of-eight drift of the stream that the player steers against. |
| Mould shapes | `data/config/crafting/moulds/` | One text-drawn shape per craft, named by the recipe's cast step. |

### 9.3 Forging (forge and anvil)
- **Goal:** turn the billet into the target shape, shown as an outline over the workpiece.
- **Play:** the workpiece is a small grid of metal. Hammers drive metal away from the hammer
  (hit the top of a lump and the metal travels down); chisels cut metal away. Keys 1 to 6 pick
  the tool (the slice kit has one hammer and one chisel). Click to strike. The piece cools while
  worked and moves less when cold; hold Space and tongs carry it into the forge over a second,
  let go and they carry it back out. The fire raises a strain bar: above 75 % the piece quickly
  loses precision, and strain falls twice as fast as heat once out of the fire. A match
  percentage is always visible. Press Done when satisfied.
- **Speed:** time to Done against par. Par is fixed for the recipe and reachable with the standard
  hammer and chisel alone, at any grade.
- **Aiming:** hold the left mouse button to charge the swing and let go to strike. Letting go in
  the charge bar's sweet spot gives a full blow; too early carries less; holding past it makes
  the hammer rattle at random, fast, off the aim. Lower-grade tools sway the landing point along
  a slow, steady figure 8 (same speed for every tool: 1.2 cells at C, 0.6 at B, 0.3 at A, none at
  S), always drawn, so the player steers against it. Lower-grade anvils have a narrower sweet
  spot.
- **Precision:** final shape match, minus metal cut away that the target needed.
- **F:** too much metal removed to make the shape, the piece burned in the forge, or timeout.
- **Implements:** hammer and chisel (metal moved per blow, landing scatter), anvil (how true
  blows land), forge tier (how long the piece stays hot).
- **Sound:** the anvil ring is the star: bright when hot and well placed, dull when cold or off
  target. Chisel "chk", reheat roar, a rising chime as the match passes 90%.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 30 | Par for the pickaxe head. |
| `grid_size` | 14 × 8 | Workpiece resolution. |
| `match_for_full_precision` / `match_for_zero_precision` | 97% / 70% | Shape match that scores precision 1 and 0. |
| `metal_moved_per_blow` | 1.0 | At power 1.00; scaled by the tool's power, so a grade C hammer needs about 4 blows for every 3. |
| `sweet_half_width` | 0.10 down to 0.06 | Half the charge bar's sweet spot (centre 0.75), High anvil down to Low. Past it the hammer rattles up to 0.6 cells. |
| `sway_cells_c` / `_b` / `_a` | 1.2 / 0.6 / 0.3 | How far a tool sways along a steady figure 8 (grade S: no sway). |
| `cool_seconds` | 15 | Time from full heat to the bottom of the working band. |
| `reheat_seconds` | 1 | Time a reheat takes at a High forge. |
| `min_mass_share` | 85% | Cutting below this share of the needed metal is an F. |
| `burn_seconds_in_forge` | 0 | Leaving the piece in the fire longer than this burns it. 0 = off (Dec 17: no hard time limits). |
| `tongs_seconds` | 1 | Hold Space: the tongs take this long to carry the piece in, and the same back out on release. |
| `strain_limit` | 75% | Strain rises in the fire; above this it costs precision quickly. It falls twice as fast as heat. |

### 9.4 Quenching (forge, quench tank)
Reworked after the December 2026 playtest. Every number is in
`features/crafting/minigames/quenching/TUNING.md`.
- **Goal:** harden every part of the forged head evenly, without cracking it, by cooling each part
  in the right liquid for the right time.
- **The head** is large and built from blocks, like the forging grid. Thin blocks (the pick's
  tips) harden and cool fast; thick ones (the middle) slowly. Each block hardens only while it is
  under a liquid.
- **Open air** is not a choice any more: it is how the head cools whenever it is not dunked. A part
  that cools below the material's quench temperature (800 for Boughsteel) before its first dip can
  no longer harden.
- **Play:** the head starts on a shelf. Click it to grab it with the tongs at that spot; the grab
  point matters (grab one end and the other half dips down; the balance point in the middle holds
  it level). The head is a physics object with weight and momentum: it follows the mouse with a
  lag and swings. Hold A or D to turn it. The clean way to do a pickaxe is to dip the tips a little,
  lift out when they are done, flip the head over and dip the middle. Press Enter (or Done) to
  finish.
- **Buckets:** an oil tank and a water bucket sit on a rail, too wide to both fit on screen. When
  nothing is held, A and D slide them, building up speed the longer the key is held. The liquids
  are simulated: they slosh when the buckets move or the head moves through them, spill over the
  rim (the bucket is then less full), and rise with the head in them. The oil boils harder the
  more hot metal is in it; boiling slows hardening and, past a point, builds stress.
- **Media:** water hardens three times as fast and shocks the metal (stress); oil is the Guide's
  choice for Boughsteel. The wrong choice is allowed and plays worse.
- **Speed:** time from the start of the step to Done, against par (20 s).
- **Precision:** the average block score (full on the centre line, 0 outside the acceptable range),
  minus the stress built up.
- **F:** the stress gauge fills (crack), more than a quarter of the blocks are too soft or more
  than a quarter brittle at Done, or timeout.
- **Implements:** tongs (how firmly they grip, so how far an off-centre grab sags, and a visible
  bob the player cancels with the mouse), quench tank (how easily the oil boils).
- **Sound:** a hiss on entry, bubbling while in, a hiss on lift-out, a chime when a part enters
  the band, a splash when liquid spills, a sharp ping for a crack.

### 9.5 Assembly (workbench)
A played step, and the easiest of the chain. Hold the mouse button to charge the hammer, let go to
drive the handle home: in the sweet spot for a full, square blow that also straightens the handle,
early for a lighter tap to finish exactly home, too late and the hammer rattles, so the blow lands
off centre, cocks the handle and splits the wood. The step ends once the head is home. Precision
is lost for overdriving, lean and split; a handle split through is an F that keeps the head and
loses only the handle. The tool still takes no better grade than its head.

Two fits, chosen per recipe step (`fit`):
- **Haft:** the head has an eye; the handle runs through it and its swell is driven into the
  tapered eye until it locks. Pickaxes and hammers.
- **Tang:** the blade ends in a tapered spike; a handle with a ferrule is driven down onto it until
  the ferrule meets the shoulder. Wood splits more easily. Shovels, and later chisels and knives.

- **Implements:** hammer (sweet spot width, how fast the charge rises, drive per blow), workbench
  (how much lean a clean blow takes out).
- **Numbers:** `data/config/crafting/assembly.tres`, explained in
  `features/crafting/minigames/assembly/TUNING.md`.

## 10. Records and repetition [Approved, details proposed]

- Passing a manual step stores a **record** for that item and step: the grade, the grade of the
  inputs, the tools and station used with their grades, and the costs paid: mana, stamina, work
  units, consumables (such as extra coal) and minigame time.
- A record can be **repeated** instantly. It needs inputs at least as good as the recorded ones
  and tools and stations at least as good as the ones it was set with. It produces the recorded grade and charges the recorded costs.
  Recorded time credits the stamina that would have regenerated over it, so a repeat costs the
  same net mana as the original run.
- If every step of a chain has a usable record, the whole item can be repeated in one click, any
  number of times, as long as materials last. There is no batch-size mastery.
- Several records are kept per step so the player can choose, for example, a fast S that costs
  mana or a calm A that costs none.
- Repeats pay no XP and never change records.
- Time has no clock to advance yet. It is stored now so a day clock can charge it later without
  redesign. Repeats never make the player wait.

| Setting | Start value | What it does |
|---|---|---|
| `records_kept_per_step` | 3 | Records kept per item and step. The best grade and the cheapest at each grade are kept automatically; the player can pin others. |
| `repeat_needs_equal_or_better_equipment` | yes | A record is greyed out, with the reason, if a tool or station is worse than when it was set. |

## 11. XP and levels [Approved principle, proposed numbers]

- Blacksmithing has 300 levels. XP comes only from setting or improving a **manual** grade for an
  item and step. Total XP is therefore finite and decided by content.
- Each step of each recipe has an XP value. Reaching a grade pays that grade's share, minus what
  was already paid for lower grades.

| Setting | Start value | What it does |
|---|---|---|
| `xp_share_c` / `b` / `a` / `s` | 40% / 60% / 80% / 100% | Cumulative share of a step's XP paid at each grade. |
| `tier_unlock_share` | 0.90 | Share of a tier's total XP needed to reach the level that opens the next tier. At 0.90, straight A's (80%) are not enough: about half the work must be S. |
| `levels_per_tier` | 10 | Levels a tier spans. XP per level in a tier = tier total × unlock share ÷ levels. |

Slice tier, "Boughsteel basics", levels 1 to 10:

| Step | XP value |
|---|---|
| Smelt Boughsteel billets | 50 |
| Cast Boughsteel billets | 40 |
| Forge pickaxe head | 70 |
| Forge hammer head / chisel / shovel blade / tongs | 60 each |
| Quench pickaxe head | 40 |
| Quench hammer head / chisel | 30 each |
| Assemble anything | 0 |
| **Tier total** | **500** (450 opens the next tier; 45 per level) |

All of it can be earned with the starting kit by a good enough player. Better tools do not unlock
XP; they make the high grades that pay it easier to reach, which is the reason to forge them.

## 12. Transmutation [Approved, unlocked later]

- Each step can show a "Just fucking transmute it" button once Rascal has learned the matching
  transmutation ability. It is hidden until then and is not in the first playable.
- It replaces the player's speed and accuracy with perfect ones for that one step and **bypasses
  tools and stations entirely** [Approved 2026-12-11]: none are needed and their grades do not
  count. It still does not fix earlier steps or lift the limit set by its inputs (handoff rule),
  so a transmuted step is S unless a lower-grade input caps it.
- It costs real mana, pays no blacksmithing XP, and stores its own repeatable record that keeps
  the mana cost. Manual records and XP are untouched by it.
- The framework treats a step as finished by one of three interchangeable resolvers: play it,
  repeat a record, or transmute it. Adding transmutation later is switching one on.
- Canon touchpoint: transmutation belongs to Nymbrin Wetcraft, with equivalent exchange, so
  materials are still consumed. How Rascal learns it is story, not decided here.

| Setting | Start value | What it does |
|---|---|---|
| `transmute_mana_per_work_unit` | 3 | Mana cost = the step's work units × this. A forge step would cost 18 mana. |

## 13. Shop and silver [Approved: simple shop, sell finished items, silver 1 to 1 with Gems]

- **Silver** is the only currency here. One silver has the value of one Gem in the Codex price
  lists; the two are never exchanged.
- The shop is a stall in the start area. Pressing E opens a simple two-column buy and sell
  screen, in the approved "clickable illustration" style, with no extra menus.
- **Value** of a finished tool = the canon Quality I rate for its class × a grade factor.
- The shop buys anything Rascal made or mined, and sells common materials, bought parts and
  grade C Quality 1 tools only, matching the canon stock of a small settlement.
- **No price drop for repeated sales for now** [Approved 2026-12-11]. The approved "simple
  diminishing returns" can come back later as a setting if selling proves too lucrative.

| Setting | Start value | What it does |
|---|---|---|
| `starting_silver` | 10 | Rascal starts with almost nothing. |
| `value_light_tool` / `value_heavy_tool` / `value_anvil` | 80 / 100 / 200 | Canon Quality I rates (`37` section 3). All slice hand tools use 80. |
| `grade_value_c` / `b` / `a` / `s` | 0.5 / 1.0 / 1.5 / 2.0 | Value multiplier by grade [Approved]. B is the canon Quality I price. |
| `shop_buys_at` | 0.5 | Share of value the shop pays [Approved]. Pickaxe: C 20, B 40, A 60, S 80. |
| `shop_restock_per_expedition` | full | Limited stock refills on return from an expedition. |

| Item | Shop sells for | Shop buys for | Stock |
|---|---|---|---|
| Iron ore | 2 | 1 | 10 |
| Coal | 2 | 1 | 10 |
| Trufula (root) | not sold | 2 | |
| Adamantite ore | not sold | 10 | |
| Boughsteel billet (B) | not sold | 5 | |
| Wooden handle | 4 | not bought | unlimited |
| Crucible / billet mould | 10 / 6 | not bought | unlimited (the stations start with one each) |
| Quenching oil (flask) | 3 | not bought | unlimited |
| Grade C Boughsteel pickaxe or hand tool | 40 | 20 | 1 each |

Sanity check: bought materials for a pickaxe cost about 23 silver (with a fifth of an oil flask).
A C pickaxe sells for 20, a loss; a B for 40 and an S for 80, so skilled crafting adds value as it
should (canon prices are mostly labour). With no price drop, the shop's small ore and coal stock,
refilled once per expedition, is what stops an endless buy, craft and sell loop: it covers about
one pickaxe per trip. Mining remains the real supply.

## 14. Speed slider [Approved]

- One setting, "Minigame speed", in the options and on the Guide card: 100%, 85%, 70%, 50%.
- It slows the minigame's own clock. Everything inside runs on that clock: heat, cooling, fuel,
  freezing, stamina regeneration, and the timer that par is measured against.
- So a slowed run scores exactly as it would at full speed. No XP, grade or record penalty, and
  records do not note the setting.
- Sound keeps its normal pitch.

## 15. How this plugs into the existing game

Blacksmithing is one more feature folder, not a separate toy:

- **Place.** Stations and the shop stall are objects in the start area beside the home bedroll.
  Walk up, press E. Crafting screens are mouse-driven interfaces over the world, per the approved
  presentation.
- **Inventory.** The same inventory holds ore, billets and tools. Stacks need to tell grades
  apart: two B billets stack, a B and an S do not. Ore and coal have no grade.
- **Tools.** A tool instance gains a material and a grade; its stats come from design × material
  × grade. Mining reads the equipped pickaxe's effective mining power and durability, so a
  crafted pickaxe changes mining with no change to the mining rules.
- **Survival.** Crafting calls the existing `try_spend_work` for food and water, and survival
  gains the working stamina pool next to the sprint reserve.
- **Mining.** Iron ore and coal come from the cave change being made in parallel. Nothing in this
  design depends on its details beyond the item names `iron_ore` and `coal`. Cave Trufula should
  be named and drawn as Trufula root (`trufula_root`).
- **Feedback.** Steps, grades, records, XP and silver are announced on the shared event bus, so
  audio and HUD listen as they do for mining.
- **Progress.** Records, XP, level and silver live in one progress object that survives
  expeditions and is ready to be saved when saving exists.
- **Tuning.** Every number above goes in `data/config/crafting/` with a tooltip, plus a
  `docs/CRAFTING_TUNING.md` written like CAVE_TUNING.md.

## 16. Config files [Proposed layout]

| File in `data/config/crafting/` | Holds |
|---|---|
| `grades.tres` | Score weights, grade thresholds, colours, grade power and precision table, F recovery |
| `stamina.tres` | Working stamina pool, regeneration, action costs, work units per step |
| `materials.tres` | The material character table (force, area, control, stamina, heat safety) |
| `stations.tres` | Tiers and what they change |
| `smelting.tres`, `casting.tres`, `forging.tres`, `quenching.tres` | One per minigame |
| `records_xp.tres` | Records kept, XP shares, tier unlock share, levels per tier |
| `shop.tres` | Prices, stock, buy share, grade value factors |
| `transmutation.tres` | Mana cost (unused until unlocked) |

Recipes, tools and stations are one data file each under `data/recipes/`, `data/items/` and
`data/stations/`, so new content never needs code.

## 17. Implementation brief (for Claude Code)

Design requirements are sections 4 to 15. What follows is a suggested split; technical choices
inside each thread are the implementer's, but approved behaviour is not to be changed silently.
Stalker's answers of 2026-12-11 settle every open design question, so building can start.

**Thread 1, crafting core (first; publishes the contract the others build on).**
Recipes, steps, runs and the three resolvers (manual, repeat, transmute switched off). Grades,
score, carry-forward, F and scrap. Graded inventory stacks and tool instances with material and
grade. Stations with tiers and part slots. Working stamina. The minigame clock and speed slider.
Step bar, quality review and Guide card. Records and repetition. XP and levels. A test workshop
with the four stations, the Low/High switch and the grade C/S kit toggle. A **stand-in minigame**
(two sliders that set speed and precision) so every rule can be tested before real minigames
exist.
*Minigame contract (suggested):* a minigame scene receives the step's inputs, implements with
their power and precision, its config and the shared clock; it reports speed score, precision
score, consumables used, stamina and mana spent, minigame seconds, and whether it failed and why.
It never computes grades, XP or records.
*Done when:* a pickaxe can be crafted end to end with the stand-in minigame; grades, caps, F,
records, repeats and XP match this document in automated tests; changing any config value
changes behaviour without code.

**Threads 2, 3, 4 and 5, one minigame each (parallel, after the contract exists).**
Smelting (9.1), casting (9.2), forging (9.3), quenching (9.4). Each lives in its own folder with its own config,
placeholder art and audio cues, and includes two scripted players: a perfect one and a typical
one with human-like timing and aim error (the error sizes are settings).
*Done when:* the perfect player scores about 100 with the S kit on High stations **and** with the
grade C kit on Low stations, so grade is never a cap; the typical player scores clearly lower
with the C kit than with the S kit (starting target: B against a high A); every sway a tool adds
is visible on screen; a deliberately bad player gets an F by each listed route; the speed slider
at 50% produces the same score as at 100%; a human can reach S with the S kit. Each minigame ships
with its difficulty numbers exposed, because they will be retuned after Stalker plays.

**Thread 6, shop and silver (parallel, needs only graded items from thread 1).**
Wallet, stall, buy and sell screen, prices by class and grade, stock and restocking.
*Done when:* the tables in section 13 are reproduced in tests, including the grade values and the
half-value sale price.

**Thread 7, the loop (last).**
Place the workshop and stall in the start area. Rename the basic pickaxe to the grade C Boughsteel
pickaxe. Make mining read the equipped pickaxe's grade. Swap the stand-in for the four real
minigames. One automated test and one manual pass of: mine iron and coal, smelt, cast, forge,
quench, assemble, equip, mine faster; sell a spare tool; repeat a recorded step. Write
`docs/CRAFTING_TUNING.md`, update the README controls and the DEVLOG, and build the download.

**Depends on, from outside:** the cave ore change (items `iron_ore`, `coal`).

**Explicitly not in this round:** the other seven minigames, Trufula and Adamantite recipes,
Quality 2 and above, transmutation abilities, carpentry, tool wear for crafting tools, repair at
the anvil, a day clock, saving.

## 18. Answers and what is left to playtesting

Every design question was answered on 2026-12-11 and is recorded in section 3: cave Trufula is
root seams; an item's grade is its lowest step; quenching is added; Junk is removed, with Quality
1 to 5 and grades C to S (B average), and everything in the slice at Quality 1; light, standard
and heavy tools are Trufula, Boughsteel and Adamantite; tool grade adds difficulty and never caps
the score; transmutation bypasses tools and stations but not a lower-grade input; grade values
50 / 100 / 150 / 200%, sold at half, with no price drop.

Left to playtesting, not to more design:

1. How much harder each tool grade should feel (the table in 4.3 and the sway and window settings
   in section 9).
2. Grade thresholds and par times, so S is reachable with perfect tools and close to optimal play.
3. Working stamina size and action costs, so normal play costs little or no mana.
4. Pickaxe mining power by grade, XP values and shop prices.

## 19. Sources

mystaria-codex at `main`, 2026-12-11: `07_Centaurs_and_Smithcraft.md`,
`09_Equipment_and_Economy.md`, `37_Gem_Price_Catalogue.md`,
`39_Canopy_Kingdoms_and_Mana_Economy.md`, `40_Kobold_Technology_and_Orbcraft.md`,
`41_Manufacturing_Price_Calibration_DRAFT.md` (unapproved draft, used only as a cross-check),
`20_Nymbrin_Wetcraft_and_Hexen_Canon.md`, `public/players/materials.md`. The Codex was not
modified.

## Latest author revision: grade, quality and secret ingredients
Crafting minigame performance determines C/B/A/S grade. Higher Quality recipes for each material family change their ingredient composition, including exotic ingredients (examples ruby powder or dragon horn), rather than only multiplying quantities. Secret ingredients are required only for the highest letter grade (S) where applicable; skillful performance remains necessary. Higher-quality ore can be found deeper, bypassing bulk lower-tier ore mana tempering. Preserve material-specific production logic, including cold-worked Trufula roots. Exact recipes, ingredient sources, Quality I exemption (proposed only), how secret ingredients affect intermediate step grade ceilings, and direct high-quality feedstock versus tempering costs remain open. The existing Quality I prototype is not automatically expanded to all Quality tiers. Pickaxes retain mining power and gain multi-tile excavation at high grades (author examples A three squares ahead, S six at once); see MINING_DESIGN.md. Earlier single-tile-only assumptions superseded.

## Superseding author clarification: pickaxe coverage
Grade A strikes two tiles: the initial targeted square and the square immediately beyond it along the mining direction. Grade S strikes four: those two plus the squares immediately left and right of the initial square, relative to the mining direction. Higher grades also mine faster; exact swing speeds pending. Prior A three/S six examples superseded. C and B single-tile coverage is the working interpretation, not separately specified by the author. Preserve mining power and durability progression. See MINING_DESIGN.md for excavation rules; exact targeting at diagonals and cost tuning remain open.

## Latest author UI correction
Remove standalone working stamina bar; represent working stamina as a translucent overlay on the mana bar, using B02 row 9. This supersedes the separate green working stamina display. Whether underlying work and sprint reserves are the same pool or distinct reserves displayed contextually remains to reconcile; do not silently change numeric work costs or regeneration. No implementation claimed.

## Superseding author clarification: crafting stamina
Author retracts prior removal of standalone working stamina display. Retain the separate contextual working stamina gauge for crafting and existing approved work costs and regeneration. The translucent overlay on mana represents the sprint reserve, not a replacement for crafting stamina. Supersedes preceding author UI correction.
