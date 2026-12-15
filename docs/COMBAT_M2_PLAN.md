# Assignment 002, Milestone 2: enemy behavior and capture

Status: implemented on branch `claude/project-thread-j44jk2`, December 11, 2026. Not design canon.
Scope is Milestone 2 only. Kharak boss encounters (charge, arenas, tunnelling) are Milestone 4;
Wakecraft and environmental combat are Milestone 3 (a parallel thread; structural code untouched here).

## Sources read

- `docs/ASSIGNMENT_002_COMBAT.md` rev 2 (Milestone 2 section), `docs/COMBAT_M1_PLAN.md`.
- `TACTICAL_COMBAT_DESIGN.md`: introductory bounty questline, Capture, Enemy behavior, Kharak bosses,
  Inventory and recovery, approved slice balance and XP.
- `PROGRESSION_RECOVERY_DESIGN.md` (XP table, contract XP 4/8/14/20, once per individual),
  `COMMERCE_DESIGN.md` (Vespera sole contract giver, 75/120/180/300 silver),
  `INTRODUCTORY_QUEST_DESIGN.md` (pending proposals), `INVENTORY_DESIGN.md` (retrieval costs),
  `BRIARREACH_DESIGN.md` (Vespera).

## Architecture

```
core/combat/
  combat_ai.gd        profiles: swarm (runt), brawler (miner, Kharak stats), skirmisher (hunter)
  encounter.gd        + ranged attacks, stray arrows, capture (CAPTURE action, captured signal)
  combatant.gd        + State.CAPTURED, ranged_range, ai_profile, attack_range()
  enemy_def.gd        + behaviour block (profile, bow range, sprint MP, arrows, unique)
  ballistics.gd       lead aim for overworld arrows (pure math)
  enemy_stamina.gd    overworld sprint on MP, stop at half (pure)
  bounty_ledger.gd    persistent captives, delivery, sequential contracts, unique Kharak ids
  contract_def.gd / bounty_config.gd
data/combat/contracts/*.tres, data/combat/bounty_config.tres, data/items/rope.tres
features/combat/
  combat_feature.gd   + overworld hunters and arrows, enemy sprint, capture (tactical + E),
                        natural expedition spawns, --bounty-test scenario, session-unique ids
  enemy_spawner.gd    contract-driven group placement for ordinary caves
  arrow.gd            projectile / tracer
  enemy_actor.gd      per-archetype three-quarter placeholders, captive look, sprint lines
  combat_hud.gd       + Capture on the action bar
features/bounty/
  bounty_feature.gd   starting rope, captive escorts (breadcrumb trail), Vespera's post, HUD panel,
                        capture tutorial, delivery
  vespera_post.gd     placeholder Vespera + bounty board
```

The rules stay pure. Capture goes through `Encounter.capture()` (same turn/action checks as every other
action), XP through `Progression`, contracts through `BountyLedger`. The features only route input and
draw.

## Behavior as implemented

| Enemy | Tactical | Overworld |
|---|---|---|
| Runt (swarm) | Closes in, picks an adjacent cell away from other runts so a group surrounds Rascal and builds Pressure; Full Attack with both actions, otherwise Dash + Quick | Notices, sprints on MP to him, starts ordinary combat on contact |
| Miner (brawler) | Same approach, Full Attack whenever it can reach on ordinary movement | Same |
| Hunter (skirmisher) | Shoots from up to 10 tiles with a clear line (Full when both actions left). If a foe is adjacent it first steps to a firing position (one disengage attempt per turn). Without a line it moves to one. Missed arrows fly on | Holds at range and shoots arrows that lead Rascal's movement; backs off inside 4 tiles. An arrow that reaches Rascal is the hunter's opening attack (resolved once; hit starts combat, enemy ambush if Rascal couldn't see the hunter; miss flies on). Arrows can hit other creatures |
| Kharak stats | Brawler with the 2x2 footprint and approved numbers. Charge, tunnelling, arenas: Milestone 4 | Same as miner |
| Incapacitated (any) | Stunned first turn (M1). Afterwards attacks only a foe already in reach at -4 / half damage, does not move (AI choice) | Lies still |

Enemy sprint: overworld only. Sprints while chasing and MP is above half; stops at half (approved);
restarts at 75% (provisional hysteresis); 1 MP per tile; regains 0.5 MP/s when not sprinting.

## Capture, delivery and contracts

- An incapacitated enemy (0 HP; none of the four has Shimmer Guard) can be captured by an adjacent,
  able Rascal holding a rope. In combat: **Capture** on the action bar, then click her. Cost: 1 action
  to take the rope from the ordinary pack (INVENTORY_DESIGN) + 1 to tie = 2. Shimmer or bandolier
  retrieval would make it 1 (`restraint_retrieval_actions`; neither exists in the slice yet). Out of
  combat: **E** beside her, no action cost.
- Captured enemies leave the turn order, cannot be attacked or hit by stray arrows, and still count as
  down for End Combat. They become persistent `Captive` entities in `BountyLedger`, follow Rascal in a
  line along his path, stand still during tactical combat and travel with him between maps.
- Rascal begins with one rope. The capture tutorial shows once, the first time an enemy becomes
  eligible (incapacitated while Rascal has a rope).
- Delivery: Dame Vespera only, at a placeholder guard post in the start area (E). She takes every
  captive. Delivered captives are banked per archetype; the active contract completes when three of
  its archetype are banked (early captures of later archetypes count when their contract opens).
  Contract XP 4/8/14/20 and silver 75/120/180/300 are recorded once. The next contract is accepted on
  the same visit.
- XP: an enemy's XP is awarded once, when it is first incapacitated or killed (Milestone 1 ledger).
  Capture, later death, delivery and any later Flow resolution add nothing. Contract XP is separate,
  once per contract id. The full route test (9 runts, 9 miners, 9 hunters, 3 Kharak, four contracts)
  gives exactly 400 XP and level 5.
- The three Kharak leaders have fixed ids (`kharak_tunnel`, `kharak_river`, `kharak_collapse`); a
  captured one retires and never respawns. Kharak are never placed by the natural spawner.

## Interpretations I chose (provisional, all configurable)

1. **Hunter bow range 10 tiles** (`EnemyDef.ranged_range_tiles`), preferred distance 4, perception 10.
   The approved table gives the hunter's numbers but no range. The listed attack (46 raw, AP 18, +3) is
   used as the bow attack, and it also shoots at point-blank range rather than gaining an unlisted
   melee attack.
2. **Stray arrows** (`CombatConfig.stray_arrows`): a missed tactical shot continues along the line up to
   the bow's range; the first creature in the path, friend or foe, gets a fresh roll with the same
   bonus. A stray never strays again. Rock stops it. Overworld arrows are real projectiles: each
   creature they touch gets the roll; a miss flies on.
3. **Capture cost** 2 actions with a pack rope (retrieval 1 + use 1). The use cost of a restraint is
   not specified; 1 action chosen.
4. **Ropes**: start with 1 (approved). Accepting a contract gives 2 more and Vespera returns the ropes on
   delivery (`BountyConfig`). The first is a pending proposal in the intro quest design; the second is
   my choice to avoid punitive logistics until restraint pricing exists. Rope is consumed on capture.
5. **First contract pre-accepted** at the start (the intro has Rascal take it before the first
   expedition; the town scene is not built).
6. **No transport limit** on captives (open design question; not assumed).
7. **Natural spawns** (`features/combat/enemy_spawner.gd`): each ordinary cave gets three groups that
   suit the active contract, at least 14 path tiles from the arrival and 12 tiles apart. Tables are
   placeholders for level design.
8. **Kill vs capture of a Kharak leader**: only capture retires an identity in this milestone. What a
   killed unique leader means for contract 4 needs a design decision (see open questions).

## Open questions

- Sprint reserve: the revised assignment repeats "no drain outside 3x enemy vision", but on Dec 10
  Stalker directed that sprinting always drains the reserve. Current behavior keeps Stalker's playtest
  rule; nothing was changed.
- Restraint pricing, transport capacity, partial deliveries, escaped captives, rope logistics.
- Can a killed Kharak leader still be "captured" for contract 4, or does killing one fail it?
- Favor from captive transactions (amounts TBD in COMMERCE_DESIGN) is not tracked yet.
- XP from an enemy incapacitated by a hunter's stray arrow currently goes to Rascal (the individual
  is defeated in his encounter). Confirm.
