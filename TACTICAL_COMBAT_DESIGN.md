# Tactical combat design
Approved game-specific decisions, December 10, 2026. Current additive d20 Codex rules only. Numerical calibration and implementation verification remain pending.

## Approved tactical combat design

### Combat foundations

- Seamless transition between free WASD overworld movement and mouse-driven, grid-based tactical combat on the same map.
- Five-foot tiles.
- Two actions per turn, with a maximum of one offensive attack.
- Preserve Quick and Full Attacks, current additive damage, critical confirmation, armor penetration, Agility, Pressure and defensive mechanics.
- Ordinary movement can be split around actions.
- Preserve Dash, Double Dash and hostile movement control.
- Initiative uses Agility.
- No artificial combat arena boundaries.
- Uninvolved distant enemies freeze during combat.
- Enemies can join encounters through actual perception.
- Reuse Combat Lab combat and AI logic where technically practical.

### Ambush and escape

- Sword swings are the default overworld combat initiation method.
- Ranged weapons and spells can initiate combat from a distance.
- An ambush requires the corresponding weapon or spell and original target for the opening tactical attack.
- The UI clearly explains this requirement.
- Opening attacks consume the first turn's offensive commitment. A successful strike on an unaware enemy grants the ambush turn; an aware target uses ordinary initiative.
- Missed overworld attacks do not automatically initiate tactical combat.
- Rascal must finish the missed attack animation.
- Escaping requires leaving all hostile vision and manually ending combat; enemies briefly stun for approximately 0.5 seconds on disengagement. Preserve HP, statuses, captives and escorts across disengagement; preserve initiative and combat state in saves.
- Reaching the expedition exit guarantees escape.
- Incapacitating every enemy enables an End Combat button rather than automatically ending tactical mode.

### Defensive actions

Select a defensive action, then choose its trigger by selecting a character:

- Friendly character: defend when that character is attacked.
- Enemy character: defend when that enemy attacks.

Actual equipment, resource and defensive eligibility requirements remain applicable.

### Shimmer Guard

- Preserve canonical Shimmer Guard and emergency Shimmerbreak mechanics.
- Both enemies and players can possess Shimmer Guard.
- When Rascal's reserve activates, his eyes glow, the screen gains a light purple effect, sounds become muffled and echo, and his health bar transitions to Shimmer HP.
- Enemy activation uses local effects.
- Shimmerbreak receives distinctive shattering effects and a contextual tutorial.

### Combat feedback and interface

- Fast, punchy damage animations.
- Floating damage numbers.
- Health bars smoothly transition to their new values.
- Enemies visibly move across the battlefield at a fast but readable speed.
- Configurable combat animation speed.
- Pathfinder: Wrath of the Righteous-inspired dice and combat log at the bottom of the screen.
- Attack success percentages appear above affected enemies during targeting, including area attacks.
- Baldur's Gate 3-inspired customizable action bars with flexible tabs.
- World of Warcraft Bartender-inspired bar placement and keybinding configuration.
- Every available action is accessible through the action-bar system.
- Separate offensive attack indicator and ordinary action indicators.
- Initiative portraits at the top are selectable.
- Action bars retain their positions between exploration and combat.
- During combat, food, water and sprint indicators disappear while health and mana become larger.

### Flow Mode

- Dedicated fixed-position UI button that can be hidden.
- Tapping its hotkey toggles Flow Mode.
- Holding its hotkey opens configuration.
- Clicking its UI button opens configuration.
- Configurable risk tolerance, resource preservation and consumable permissions.
- Uses actual combat resolution, costs and rewards.
- Interrupts when circumstances exceed acceptable risk.
- Boss enemies are always exempt.
- Former boss creatures introduced later as ordinary enemies can become eligible.
- An upgraded sword makes runts trivial, while moderate enemies still cause some damage.
- Flow Mode tutorial appears after completion of the first runt bounty.

## Wakecraft

Wakecraft is the vertical slice's representative magical discipline.

- Ordinary melee attacks can be empowered with personal mana.
- Wakecraft attacks originate from Rascal or eligible water tiles.
- Rascal possesses a Wakecraft implement with a water reservoir measured in water tiles.
- The UI displays stored water.
- Walking through deep water refills the implement.
- A dedicated ability can refill it from environmental water.
- Every river tile supplies up to three water units and refreshes each turn.
- Water used in an attack deposits at its impact location.
- Missed attacks travel beyond their target and deposit their medium at a randomized valid impact location, usually near a wall.
- Puddles cannot stack; excess water spreads into available squares.
- Rivers absorb deposited puddles.
- Puddles do not affect movement.
- Deep water is difficult terrain.

### Ability requirements

Include:

- Direct water attack.
- Water area attack.
- Water manipulation.
- Implement refill.
- Ice Guard.
- Freezing Pierce.
- Freeze status attack.
- Mana-empowered melee.
- A spell converting all ice within 30 feet into water.
- A spell converting water or ice into steam.

Reconcile exact abilities, names, mana costs and numerical profiles with current Codex Wakecraft rules.

### Environmental simulation

- Ice attacks deposit ice.
- Ice is difficult terrain.
- Ice terrain is separate from the Freeze status.
- Water or ice can be converted into steam, with eligible quantity scaling through mana investment and ordinary Wakecraft medium allowances.
- One puddle produces nine steam tiles, initially arranged in a 3×3 square.
- Excess steam spreads radially in a circular pattern, not a line.
- Steam lasts one minute.
- Steam imposes −1 Attack per tile along a sightline.
- Smoke imposes −2 Attack per tile.
- Combined environmental concealment blocks direct vision at −10.
- Compatible environmental effects coexist, including draped squares and water.
- Fire interacting with water generates steam.
- Use independent tile layers for structures, surface materials, liquids, ice, atmospheric effects and active hazards.
- Mining, combat, environmental magic and structural collapse share the same underlying terrain simulation.

## Introductory bounty questline

Rascal is hired to recapture escaped female slaves.

Four sequential quests:

1. Capture three escaped Kobold runts.
2. Capture three escaped Kobold miners.
3. Capture three escaped Kobold hunters.
4. Capture three Kharak leaders who organized the escape.

Twelve total targets.

### Capture

- At zero ordinary HP, resolve canonical Shimmer Guard first where applicable; incapacitated enemies are stunned on their first turn, suffer −4 to hit and deal half damage and status buildup. Direct damage can kill an incapacitated target; damage over time cannot. Incapacitated enemies can be captured through a contextual interaction using restraints.
- Rascal begins with one rope.
- The capture tutorial triggers immediately when the first enemy becomes eligible for capture.
- Captured enemies are persistent entities rather than stackable inventory items.
- Exact restraint pricing, prisoner transport capacity and delivery logistics remain to be designed. Deliver to Dame Vespera only; see COMMERCE_DESIGN.md.
- Flow Mode prioritizes living capture when resolving bounty encounters.

### Enemy behavior

- Runts are weak introductory opponents.
- Miners are strong close-range opponents.
- Hunters are quick ranged opponents.
- Hunters lead moving targets with their overworld arrows.
- Missed arrows can strike another creature.
- Enemies spend mana sprinting and generally stop sprinting at half mana.
- Preserve Rascal's separate sprint reserve and previously approved sprint rules.

## Kharak bosses

There are exactly three unique Kharak leaders using shared artwork, statistics, abilities and AI, with different dialogue.

All three are bosses and exempt from Flow Mode.

### Movement and destruction

- Occupies a 2×2 footprint.
- Can pursue Rascal through destructible terrain.
- Ordinary stone costs two movement units and is destroyed when traversed.
- Ore and the hardest stone cost three movement units.
- Supports and other destructible terrain can be damaged during combat.
- Structural destruction can trigger cave-ins.
- Players can exploit prepared supports and unstable terrain to bury and incapacitate the Kharak.

### Overworld charge

- Leads the target's anticipated movement.
- Charges rapidly.
- Cannot steer after commitment.
- Breaks walls upon collision.
- Hitting another creature deals approximately 25% of its health in damage and stuns it for six seconds.
- Friendly fire is possible.

### Tactical charge

- Clearly telegraphed danger zone.
- Telegraphing costs no action.
- The danger zone remains after the Kharak's turn ends.
- Charge direction is locked and cannot change.
- On her next turn, she spends both actions executing the charge.
- Terrain and creature collisions resolve against the actual battlefield.

### Encounter environments

Each leader spawns in a generated arena satisfying her environmental requirements:

- Tunnel Kharak: winding destructible passages, appearing like an ordinary mine rather than an obvious arena.
- River Kharak: underground river and Wakecraft opportunities.
- Collapse Kharak: unstable stone and structural supports.

Only three unique leaders may exist. Preserve their identities between expeditions; captured bosses must not respawn. Exact persistence implementation remains a technical detail.

Each has distinct introductory dialogue. All dialogues include approximately two branching choices that alter subsequent dialogue modestly without requiring substantial branching quest content.

## Inventory and recovery

- Carrying capacity: 20 lbs per STR and END point, 10 lbs per DEX and INT point.
- Physical inventory weight remains separate from canonical equipped Weight.
- Two hands, ten distinct accessories and one armor ensemble.
- Shimmer starts with three weightless slots.
- Ordinary inventory retrieval costs one combat action.
- Shimmer and eligible bandolier retrieval are free.
- Item use retains its own action cost.
- Tailoring produces bandoliers in the full game; manufacturing deferred for the slice.
- Unprocessed animal parts perish within 24 hours, simplified to expiration on sleep during the slice.
- Defeat permits checkpoint or manual save reload.
- Hero XP comes from combat and quests, not ordinary professional work.
- Flow Mode awards the same legitimate rewards as manual combat.

## Tutorials and manuals

Initial tutorial preference:

- I've never played a game like this before.
- I've played tactical RPG's before.
- No tutorial.

Contextual tutorials appear when relevant mechanics are encountered.

A comprehensive tutorial collection remains available through options. Present it as several illustrated manuals with distinct writing voices and visual styles, using shared underlying UI technology.

Working manual categories include combat, Heroes and Shimmer, Wakecraft, professions, survival, and controls.


## Author HUD wireframe revisions
- Remove the separate visible sprint bar; show the independent sprint reserve as a translucent overlay on the ordinary mana bar in exploration. This is presentation only, not removal of the underlying sprint reserve. Hide the overlay during tactical combat, preserving the previously approved combat resource visibility.
- Space in tactical mode ends Rascal's turn, as does the End Turn button. Clicking any selectable initiative portrait centers the camera on that combatant, including Rascal. This supersedes the earlier Space-to-recenter decision. Portrait navigation does not spend actions or end turns.
- Mark two-action commands clearly on their buttons. Selecting a two-action command makes both available action symbols sparkle; selecting a one-action command makes one sparkle. This previews the cost before commitment, without spending actions or overriding eligibility. Exact icon treatment and animation/accessibility behavior remain design details.
- Default tactical movement uses direct ground clicks, with path/allowance preview; no separate Move command required. Preserve split ordinary movement, action costs, grid legality, difficult terrain, hostile movement control, and WASD overworld controls. Ability targeting must take precedence over default ground movement while an ability is selected. Right-click/Escape to cancel targeting is a proposed binding, not yet approved.

## HUD review approval
Author approved the revised tactical HUD interaction direction and authorized proceeding to inventory wireframes. Hovering a selectable initiative portrait highlights the corresponding visible combatant on the battlefield and exposes inspectable combatant information; clicking centers the camera independently of the active turn. Space ends the turn. Preserve earlier approved action-cost previews, direct tactical movement and consolidated mana/sprint display. Exact artwork, pixel dimensions, accessibility animation treatment and cancellation keybindings remain open; no implementation claimed.

## Author revision: Wakecraft reservoir and drinking water
A carried Wakecraft implement's mobile reservoir is potable: Rascal can drink from it, and refill it from carried water containers. Drinking-water source interaction also replenishes carried implement water. Reservoir water adds substantial physical hauling weight, just as water in ordinary containers does; track dry equipment weight separately from actual stored-water mass. Preserve environmental refill and spell-medium consumption/deposition. Drinking, transfers and casting debit the corresponding real volume; never duplicate water through conversion. Exact conversion between hydration units and tile-medium units, mass per volume, combat transfer/use costs and source priority remain open. Do not silently change canonical equipped Weight/handling.

## Final Flow Mode settings revision
Author requires independently configurable interruption limits for HP damage, mana expenditure, or both. Preserve existing risk tolerance, resource preservation, consumable permissions, actual resolution, capture priorities and boss exclusion. Proposed interpretation: per-encounter cumulative expenditure, either enabled limit triggers interruption, predict before commitment where feasible and return control with clear explanation; stochastic outcomes cannot guarantee a hard damage ceiling. Exact accumulation (including Shimmer HP), risk estimator, defaults, ranges and threshold semantics remain to validate. Do not substitute untested estimates for actual resolution.

## Author revision: pre-combat Flow Mode resolution
Before displaying the tactical combat interface, Flow Mode evaluates the actual encounter with an effectively instantaneous simplified combat simulation including all participating combatants. Opening context must distinguish party ambush of enemies, ordinary combat, and enemies ambushing the party; opening context changes whether Flow Mode is appropriate and the simulated opening advantages/initiative. Preserve the master Flow toggle, boss exclusions, configured HP damage and MP expenditure limits, resource/consumable restrictions and legitimate rewards/capture priorities. The simulation can omit some fine tactical/presentation details, but cannot silently discard consequential costs, combatants or opening disadvantages. Proposed implementation: simulate on a copy of encounter state, commit one accepted outcome without rerolling; otherwise open ordinary tactical combat from the unchanged encounter state, preserving the actual initiation event. If a simplification cannot safely represent important terrain, abilities or capture constraints, fall back to tactical combat. Proposed separate eligibility checkboxes for each opening context, with defaults to be tested; exact simulation abstractions, participant discovery, stochastic risk evaluation, and mid-resolution handoff semantics remain open. No simulation implementation or benchmark verified.

## Final pre-combat Flow Mode approval
Author approved independent eligibility checkboxes for party ambush, normal encounter and enemy ambush (recommended initial defaults on/on/off), pre-combat simplified simulation of all participating combatants, temporary-state evaluation and atomic commitment of one acceptable outcome or unchanged tactical fallback preserving initiation context. Retain cumulative encounter HP damage and MP expenditure limits, actual costs/rewards, capture rules and boss exclusions; no tactical screen for accepted instant outcomes. Show concise result/resource/reward summary. Exact abstractions, performance targets, random resolution continuity, participant discovery and risk calibration require implementation/testing. No verified simulation results.


## Author revision: tactical cave-ins and spell implementation (December 11, 2026)
- In tactical combat, cave-ins take one turn to resolve after warning, or occur instantly when a load-bearing support is broken. Retain the approved overworld warning rules; exact round-boundary scheduling for the tactical warning is an implementation detail to validate so the player has a genuine opportunity to respond.
- Use the current additive spell Power formula and default, untuned implements for vertical-slice combat calibration. Do not resurrect historical squared Power formulas. The precise current MP-to-Power conversion must be sourced or clarified if missing from current canon; no new coefficient is approved here.
- Intended endpoint: Hero level 5 with Grade S weapon and armor. Expected calibration population: nine runts, nine miners, nine hunters and three unique Kharak defeated in total. Runts are Horde enemies, miners Minions, hunters initially Elites and Kharak Boss encounters; by Hero level 5 hunters should feel like Minions and Kharak like minibosses. These are balance targets, not approval of exact enemy profiles or XP awards.


## Author-approved initial vertical-slice combat balance (December 11, 2026)
Approved configurable game-specific values for first implementation and playtesting, not verified simulation results or shared tabletop canon. Supersedes the earlier statement that exact profiles and XP awards are unapproved. Enemy levels and statistics are fixed, not scaled to Rascal. These levels do not change the separate lore valuation examples in COMMERCE_DESIGN.md.

| Enemy | Level | Initial role | Ordinary HP | Raw normal hit | AR | Fixed AP | Full Attack bonus | Agility | MP | Ordinary movement (tiles) | Shimmer |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Kobold runt | 1 | Horde | 45 | 19 | 0 | 0 | 0 | 0 | 13 | 6 | None |
| Kobold miner | 2 | Minion | 100 | 40 | 8 | 8 | 1 | 0 | 20 | 6 | None |
| Kobold hunter | 4 | Elite | 125 | 46 | 8 | 18 | 3 | 3 | 18 | 7 | None |
| Kharak leader | 6 | Boss | 250 | 68 | 18 | 14 | 3 | 1 | 30 | 6 | None |

Use these as resolved NPC combat profiles; their HP is deliberately not generated from Hero natural HP, and do not infer unspecified attributes, Poise, MR, weapon construction minima, or other missing mechanics from the table. Preserve canonical Quick Attack -2, critical confirmation, mitigation and action rules; listed attack bonuses are pre-commitment and situational modifiers. Fixed AP belongs to the listed ordinary attack, not every ability. All three unique Kharak use the same profile, retain their individual identity, charge mechanics and 2x2 footprint. Do not apply the normal-hit profile to replace the special charge. No Shimmer Guard on these four archetypes; the system still supports it for other enemies. By level 5 with Grade S gear, hunters should feel like Minions and Kharak like minibosses; Kharak remain bosses for Flow Mode exclusion. Runt swarms use Pressure, miners are strong close-range opponents, hunters exploit range and cover. No automatic level scaling.

### Combat equipment grades and benchmark
Grade C/B/A/S multiply applicable equipment-derived combat ratings by 0.75/1.00/1.25/1.50. Do not multiply entire attack output, attributes, training, or character HP. Keep economic appraisal multipliers and Quality separate. Approved reference Quality I Boughsteel slashing sword WR and medium armor AR:
| Loadout | Sword WR | Armor AR |
|---|---:|---:|
| Exceptional starting equipment | 12 | 4 |
| C | 24 | 15 |
| B | 32 | 20 |
| A | 40 | 25 |
| S | 48 | 30 |

Starting equipment is exceptionally poor, not the ordinary C profile; this does not restore tabletop Junk or its penalties. Reference sword slashing AP 0. Do not infer other equipment classes, material coefficients or weights from this one benchmark. Keep construction-based AP and Weight/Handling rules; unresolved exact other profile values need review.

Approved illustrative STR build (not forced allocation): innate attributes all 5, allocate 8 STR and 4 END initially, add 1 STR and 1 END per level, +1 all attributes at L5. No training, enchantments or Soul Strain in benchmark; neutral MP capacity.
| Level | STR | END | DEX | INT | SKL | Ordinary HP | Shimmer HP | MP | Loadout | Raw sword hit | AR |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|
| 1 | 13 | 9 | 5 | 5 | 5 | 151 | 151 | 19 | Starting | 35 | 4 |
| 2 | 14 | 10 | 5 | 5 | 5 | 155 | 155 | 20 | C | 48 | 15 |
| 3 | 15 | 11 | 5 | 5 | 5 | 159 | 159 | 21 | B | 57 | 20 |
| 4 | 16 | 12 | 5 | 5 | 5 | 163 | 163 | 22 | A | 66 | 25 |
| 5 | 18 | 14 | 6 | 6 | 6 | 171 | 171 | 24 | S | 76 | 30 |

These gear milestones are illustrative, not forced level gates. Normal landed slashing hits required (no training, criticals, defenses, or magic): L1 runt/miner/hunter/Kharak = 2/4/5/15; L5 = 1/2/2/5. L5 normal incoming hit damage = 0/18/34/52; L1 = 15/40/46/68. These are arithmetic checks, not win probabilities. Existing 70 HP cave-in damage is a calibration reference, subject to applicable avoidance/mitigation; no automatic change to burial or charge mechanics.

### Fixed XP
Use fixed game rewards per defeated individual: runt 2, miner 8, hunter 16, Kharak 40. Capture and lethal defeat award identical combat XP once per individual; no duplicate XP on capture, later defeat, delivery, or Flow resolution. Quest completion rewards are distinct one-time awards in PROGRESSION_RECOVERY_DESIGN.md. Do not apply tabletop threat multipliers or guaranteed boss level-up to these rewards. Target 9/9/9/3 defeats, 354 combat XP plus 46 contract XP = 400 total. No forced level cap.

### Spell calculation boundary
Use current additive INT contribution (INT+10 at slice levels), current Channel Limit and default untuned implements. Full additive MP-to-Power conversion remains a documented source gap, not approval of a guessed coefficient or an old squared formula. Retrieve a verified newer current implementation if present; otherwise flag the gap before numeric Wakecraft implementation. No actual balance simulation or implementation verification yet.

## December 14, 2026 — Status effects and frost buildup (implemented, test configuration)

Stalker asked for a status effect system, an ice sword that deals frost buildup equal to its damage, runts that inflict frost for testing, a status icon plus a translucent bar in the status colour over the affected unit's health bar (light blue for frost), and every status ending when combat ends.

- **Engine** (Codex 35 unified status engine, Nov 22): effective status HP = current ordinary HP (Rascal floored at 25% of max). Standard at 1×, advanced at 2×, checked when an application lands; falling HP never escalates by itself. New contact refreshes a three-round window; with no contact for 3 rounds the buildup expires. Critical hits double buildup; incapacitated attackers deliver half. Armor does not reduce buildup.
- **Frost buildup**: equal to the raw hit (ice sword and test runts, ratio 1.0). Canon's halved Power for advanced-incapacitating effects is NOT applied, per Stalker's "equal" instruction.
- **Standard Freeze** (Codex 22, Nov 22): movement halved, two Pressure Points against the victim (net cap 3).
- **Advanced Freeze (frozen solid)**: loses its turns, cannot move, exerts no pressure or zone control. **Shatter** (Codex 13, Nov 19): a physical hit that would injure doubles its raw damage and removes the Freeze; the shattering blow adds no new frost (PROVISIONAL ordering).
- PROVISIONAL: advanced Freeze also melts on the three-round window (canon says real ice melts over many minutes), so two frozen sides can never stall a fight.
- All combat statuses end when combat ends, including escape (Stalker, 2026-12-14; overrides the earlier "preserve statuses across disengagement" note for now).
- Test toggles: `HeroSheet.TEST_ICE_SWORD`, and `hit_status` on `data/combat/enemies/runt.tres`.
- Code: `core/combat/status_set.gd`, `core/combat/status_catalog.gd`, `ui/components/ui_status_overlay.gd`; icons in `assets/ui/status/` (elemental fire, frost snowflake and lightning from the fantasy sheet; the rest from the 24-icon status sheet).
