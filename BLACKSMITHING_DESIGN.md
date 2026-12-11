# Blacksmithing: materials, routes, tools and the first pickaxe
Proposed game-specific design, 2026-12-11. Awaiting Stalker's approval. Design only: nothing here is
implemented, and nothing here changes shared tabletop canon. Read CREATIVE_STUDIO_GUIDE.md,
GAME_VISION.md and MINING_DESIGN.md first.

How to read the tags: **[Approved]** is a decision Stalker has already made (the metalworking
handoff and the answers of 2026-12-11). **[Proposed]** is this document's suggestion and needs a
yes. **[Canon]** is a fact from mystaria-codex, with its source. Every number is a prototype
starting point that lives in a plain-language config file (section 16), never in code.

## 1. The first playable loop in short

1. Rascal starts with a **grade C Boughsteel pickaxe** (today's basic pickaxe, renamed) and a
   small workshop beside his home: furnace, casting bench, forge with anvil and quench tank,
   workbench.
2. He mines **iron ore** and **coal** in a cave expedition and carries them home.
3. At the workshop he picks "Boughsteel pickaxe". A step bar across the top shows
   **Smelt, Cast, Forge, Quench, Assemble**. Each finished step turns gold (S), green (A),
   yellow (B) or red (C). An F stops the craft.
4. Four minigames: **smelting** (bellows, fuel, ash, temperature), **casting** (pour speed and
   aim), **forging** (hammer and chisel a billet into the pick head), **quenching** (cooling
   medium, immersion and timing). Assembly is automatic.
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
- **Transmutation bypasses tools and stations entirely.**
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

- Speed score = par time ÷ actual time, capped at 1. Par is the time close-to-optimal play takes
  with S-grade tools of the right kind.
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
| `timeout_par_multiple` | 3 | Taking longer than this many par times ends the step as an F. |

### 4.3 How tools and stations limit the score [Proposed]
Every action in a minigame is done with one implement: a tool (hammer, shovel) or a station part
(bellows, anvil). The implement's grade scales that action in two ways, which is the approved
"quality affects precision and power":

- **Power**: how much one action achieves. A weaker tool needs more blows, so it is slower.
- **Precision**: how true the action is. A cruder tool adds wobble the player cannot remove.

| Implement grade | Power | Precision | Best score with perfect play | Best grade |
|---|---|---|---|---|
| S | 1.00 | 1.00 | 100 | S, with about 90% execution |
| A | 0.90 | 0.90 | 90 | S, only with perfect play |
| B | 0.80 | 0.80 | 80 | A |
| C | 0.70 | 0.70 | 70 | B |

Stations use the same idea with two tiers for now: **Low** (0.70, like C) and **High** (1.00, like
S). A middle tier is one more row of data.

This gives a ladder [Proposed, open question 1]. With the starting grade C kit the best result is B. B tools can
make A tools; A tools can, with flawless play, make S tools; S tools make S comfortably. Each
minigame is tuned against two checks: a scripted perfect player scores about 100 with all-S tools
on High stations, and about 70 with the C kit on Low stations.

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
  on hover ("Best possible: B. Grade C hammer.").
- Every step ends with a **quality review** card: speed bar, precision bar, score, grade, what
  limited it, any XP earned, any new record, and the costs paid. Then Continue, or Stop here at a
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
- **Grade** scales power and precision (section 4.3) and, for the pickaxe, mining power and
  durability.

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
| Hammer | Crushing, forging | Light weapon | 80 | Yes: grade C in the kit; craftable, to show the tool ladder |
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
  between grade C and grade S. That is how S gets tested before the tool ladder is climbed for real.

| Station | Parts | What tier changes |
|---|---|---|
| Furnace | bellows | How fast heat leaks away, how evenly a pump heats, the highest reachable temperature |
| Casting bench | crucible, moulds | Stream wobble, how forgiving the fill line is |
| Forge | anvil, quench tank | How long the piece stays workable, how true each blow lands, how even the quench bath is |
| Workbench | none | Nothing yet; assembly is automatic |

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
where the other eight approved minigames come in.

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
| Boughsteel pickaxe | 2 billets, 1 wooden handle | 1 pickaxe |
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

**Smelt → Cast → Forge → Quench → Assemble: four minigames and one automatic step.**

Why these: smelting and forging are the heart of the fantasy and cannot be skipped. Casting is
short, plays differently from both, and produces the **billet**, the unit that recipes count, the
shop trades and alloying will later combine. Quenching was added on 2026-12-11 so more minigames
get tested in the first playable; it is also the real final step of a hardened tool. The next
addition afterwards would be crushing.

All four share: mouse and Space only, the Guide button, the speed slider, stamina costs from
section 7, placeholder shapes for art, and a short strong sound for every action.

### 9.1 Smelting (furnace)
- **Goal:** melt the charge by keeping the furnace in the temperature band.
- **Play:** Space pumps the bellows; each pump adds heat. Heat leaks away constantly. Fuel burns
  down, faster when hotter; click the coal pile to add a lump. Ash builds up and chokes the
  airflow so pumps do less; click the ash door to shovel it out. A melt bar fills only while the
  temperature is inside the band, fastest at the centre.
- **Speed:** time to fill the melt bar against par.
- **Precision:** share of the time spent near the ideal centre, minus time spent overheated.
- **F:** the burn meter fills from overheating, or the fire dies with no coal left, or timeout.
- **Implements:** bellows (heat per pump, evenness), furnace tier (heat loss, maximum
  temperature), shovel (ash cleared per scoop, spill).
- **Sound:** bellows whoosh, fire roar that rises with heat, coal clatter, ash scrape, a bubbling
  cue when the melt completes.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 30 | Par time for a two-billet Boughsteel charge. |
| `band_half_width` / `ideal_half_width` | 75 / 30 | Degrees either side of the centre that count as in band, and as ideal. |
| `heat_per_pump` | 40 | At power 1.00. |
| `pump_wobble` | 0 to 12 | Random extra or missing degrees per pump as precision falls from 1.00 to 0.70. |
| `coal_burn_seconds` | 12 | How long one lump lasts at band temperature. |
| `ash_per_coal` / `airflow_loss_per_ash` / `ash_max` | 1 / 8% / 5 | Ash build-up and how much it weakens pumps. |
| `burn_seconds_to_fail` | 4 | Total seconds above the band before the charge is ruined. |
| `extra_coal_is_consumed` | yes | Lumps added during play come out of the inventory and are stored in the record. |

### 9.2 Casting (casting bench)
- **Goal:** fill each mould to its line before the metal freezes.
- **Play:** move the mouse to aim the stream; hold the button to tilt, harder for a faster pour.
  Too fast splashes and overfills; too slow lets the metal chill. Two billet moulds per charge.
- **Speed:** time to fill both moulds against par.
- **Precision:** metal landed in the moulds against metal poured, and how close each fill is to
  its line. Weights here are 0.4 speed, 0.6 precision.
- **F:** any mould under `min_fill` when the metal freezes or runs out.
- **Implements:** crucible (stream wobble), tongs (steadiness, tilt response), moulds (how
  forgiving the line is).
- **Sound:** a thick glugging pour that changes pitch with flow, splash hiss, a clear "tink" when
  a mould reaches the line.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 12 | Par for two moulds. |
| `freeze_seconds` | 30 | Time from the first tilt until the metal is too cold to pour. |
| `ideal_flow_min` / `ideal_flow_max` | 0.4 / 0.7 | The flow range (0 to 1) that neither chills nor splashes. |
| `fill_tolerance` | 5% | How far from the line still counts as perfect, at precision 1.00. |
| `min_fill` | 80% | Below this a billet is not usable. |
| `stream_wobble` | 0 to 10 px | Aim drift as precision falls from 1.00 to 0.70. |

### 9.3 Forging (forge and anvil)
- **Goal:** turn the billet into the target shape, shown as an outline over the workpiece.
- **Play:** the workpiece is a small grid of metal. Hammers push metal outward from where they
  land; chisels cut metal away. Keys 1 to 6 pick the tool (the slice kit has one hammer and one
  chisel). Click to strike. The piece cools while worked and moves less when cold; click the
  forge to reheat, which takes a moment. A match percentage is always visible. Press Done when
  satisfied.
- **Speed:** time to Done against par. Par assumes the best tools the recipe expects: for the
  pickaxe, an S standard hammer and chisel alone.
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
| `blow_scatter_cells` | 0 to 0.6 | Random landing offset as precision falls from 1.00 to 0.70. |
| `cool_seconds` | 10 | Time from full heat to the bottom of the working band. |
| `reheat_seconds` | 2 | Time a reheat takes at a High forge. |
| `min_mass_share` | 85% | Cutting below this share of the needed metal is an F. |
| `burn_seconds_in_forge` | 5 | Leaving the piece in the fire longer than this burns it. |

### 9.4 Quenching (forge, quench tank)
- **Goal:** harden the forged head evenly, without cracking it, by cooling it in the right medium
  for the right time.
- **Play:** the glowing head waits in the tongs. Click a medium: the water bucket, the oil tank or
  open air. Hold the mouse to lower the head in; the deeper and straighter it sits, the more evenly
  it cools. Move the mouse in small strokes to stir: stirring breaks up the steam jacket, while
  holding still lets one side cool slower. A **hardness gauge** climbs while the head is in. A
  **stress gauge** climbs when cooling is uneven (tilted, half in, not stirred) and climbs faster
  in a harsher medium. Release to lift the head out once hardness sits in the target band.
- **Media:** water hardens fast and builds stress fast; oil is slower and gentle, the Guide's
  choice for Boughsteel tools; air is too slow to reach the band for Boughsteel at all. The wrong
  choice is allowed and simply plays worse.
- **Speed:** time from the start of the step to lift-out against par.
- **Precision:** how close final hardness is to the band's centre, minus the stress built up.
- **F:** the stress gauge fills (the head cracks with a sharp ping), hardness is outside the
  acceptable range at lift-out, or timeout.
- **Implements:** tongs (how steady the piece is held, tilt wobble), quench tank (how even and
  stable the bath is).
- **Sound:** a violent hiss on entry that settles into bubbling as the head cools, a soft chime
  when hardness enters the band, a sharp ping for a crack.

| Setting | Start value | What it does |
|---|---|---|
| `par_seconds` | 8 | Par for the pickaxe head, including choosing the medium. |
| `hardening_rate_water` / `oil` / `air` | 3.0 / 1.0 / 0.1 | How fast each medium raises hardness. |
| `stress_rate_water` / `oil` / `air` | 2.5 / 1.0 / 0.2 | How fast uneven cooling builds stress in each medium. |
| `target_band` | 70 to 85 hardness, centre 78 | The hardness to aim for (0 to 100). |
| `acceptable_band` | 60 to 92 | Lifting out outside this is an F. |
| `stress_to_crack` | 100 | Stress at which the head cracks. |
| `tilt_wobble_degrees` | 0 to 8 | Random tilt as precision falls from 1.00 to 0.70. |
| `stir_needed_per_second` | 2 strokes | Stirring at least this often keeps cooling even. |
| `oil_flask_quenches` | 5 | Quenches one flask of oil lasts; the tank starts full. Records store the oil used. |

### 9.5 Assembly (workbench)
Automatic. Head plus handle becomes the tool, with a brief fit-and-wedge animation and a solid
"thunk". The tool takes the head's grade. It appears on the step bar so the row ends on the
finished item.

## 10. Records and repetition [Approved, details proposed]

- Passing a manual step stores a **record** for that item and step: the grade, the grade of the
  inputs, the tools and station used with their grades, and the costs paid: mana, stamina, work
  units, consumables (such as extra coal) and minigame time.
- A record can be **repeated** instantly. It needs inputs at least as good as the recorded ones
  and equipment at least as good. It produces the recorded grade and charges the recorded costs.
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

With the starting grade C kit the best possible is all B: 300 XP, level 7. Finishing the tier needs better
tools first, which is the intended pull up the tool ladder.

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
No thread starts until Stalker approves this document.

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
placeholder art and audio cues, and includes a scripted perfect player.
*Done when:* the perfect player scores about 100 with all-S implements on High stations and about
70 with the grade C kit on Low stations; a deliberately bad player gets an F by each listed route;
the speed slider at 50% produces the same score as at 100%; a human can reach S with the S kit.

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

**Explicitly not in this round:** the other eight minigames, Trufula and Adamantite recipes,
Quality 2 and above, transmutation abilities, carpentry, tool wear for crafting tools, repair at
the anvil, a day clock, saving.

## 18. Open questions for Stalker

Answered on 2026-12-11 and recorded above: cave Trufula is root seams; an item's grade is its
lowest step; quenching is added; Junk is removed, with Quality 1 to 5 and grades C to S (B
average); light, standard and heavy tools are Trufula, Boughsteel and Adamantite; transmutation
bypasses tools and stations; grade values 50 / 100 / 150 / 200%, sold at half, with no price drop.

Still open:

1. **The starting grade C kit tops out at B**, so the first crafted tools are at best B and S
   needs better tools first. Keep that ladder (recommended), or should the starting kit allow S?
2. **Quality comes from materials.** This document reads "all crafted tools should be Quality 1"
   as: everything crafted in the slice is Quality 1, and a higher Quality later comes from better
   materials (and canon Magical Tempering), never from the crafting grade. Is that right?
3. **Transmutation and inputs.** It bypasses tools and stations, but per the handoff it still
   cannot beat a lower-grade input (a B billet still makes at best a B head). Keep that limit?

## 19. Sources

mystaria-codex at `main`, 2026-12-11: `07_Centaurs_and_Smithcraft.md`,
`09_Equipment_and_Economy.md`, `37_Gem_Price_Catalogue.md`,
`39_Canopy_Kingdoms_and_Mana_Economy.md`, `40_Kobold_Technology_and_Orbcraft.md`,
`41_Manufacturing_Price_Calibration_DRAFT.md` (unapproved draft, used only as a cross-check),
`20_Nymbrin_Wetcraft_and_Hexen_Canon.md`, `public/players/materials.md`. The Codex was not
modified.
