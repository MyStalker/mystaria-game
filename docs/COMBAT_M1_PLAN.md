# Assignment 002, Milestone 1 plan: seamless tactical combat foundation

Status: implementation plan, December 11, 2026. Not design canon. Scope is Milestone 1 only; nothing from
Milestones 2 to 6 is built except the cheap hooks named below.

## Sources read

- `docs/ASSIGNMENT_002_COMBAT.md` (revision 2), `TACTICAL_COMBAT_DESIGN.md` (all author revisions),
  `docs/ARCHITECTURE.md`, `docs/DEVLOG.md`, `PROGRESSION_RECOVERY_DESIGN.md`, `INVENTORY_DESIGN.md`.
- Codex `main` (`MyStalker/mystaria-codex`): `DM_Quickstart_Index.md`; `public/players/combat.md` and
  `health.md`; `22_Combat_Endurance_and_Shimmer_Guard.md` sections:
  - Nov 27 "unified Accuracy, Agility and derived Poise" (defense 10 + Agility, initiative uses Agility);
  - Nov 27 "universal attack commitment" (Quick -2 / Full 0, two actions, one offensive attack);
  - Nov 26 "rebase compensation finalization" (HP = 115 + 4/pt END to 50; STR contribution 10 + STR);
  - Nov 26 "collapse hazards, Buried status" (Reflex avoidance, natural hazard DC open);
  - Nov 23 "critical confirmation reuses primary attack values";
  - Nov 22 "Batch 1 linear foundation" (fixed AP, subtractive armor, post-armor crit doubling, attribute
    Attack/Evasion bonus formulas, rounding);
  - Nov 22 "movement and initiative ... 30-foot base and Double Dash escape";
  - Nov 22 "Shimmer Guard rules" (100% reserve, emergency Break at ceil(51% combined max));
  - Nov 16 "Reach distances and Technique-based movement control".
- Combat Lab (`MyStalker/mystaria-combat-lab`, read only): `combat_lab/hp_d20_rules.py` (Batch 1 kernel),
  `combat_lab/character_rules.py` (current rebased HP curve), `combat_lab/spellcasting.py`.

## Architecture

```
core/combat/            pure simulation (RefCounted, no nodes, no input, seeded dice)
  combat_rules.gd       CombatRules: d20 resolution, damage, crits, Pressure, HP curve, grades, XP curve
  combat_dice.gd        CombatDice: seeded RNG with a scripted-roll queue for tests
  combatant.gd          Combatant: one participant's tactical state (cell, footprint, actions, defenses)
  resource_pool.gd      ResourcePool (own HP/MP) and PlayerStatsPool (adapter over survival PlayerStats)
  tactical_grid.gd      TacticalGrid: legal cells, occupancy, path costs, difficult terrain, ZOC
  encounter.gd          Encounter: initiative, turns, actions, attacks, defenses, joins, ending, log, signals
  combat_ai.gd          CombatAI: enemy turn decisions (kept out of the rules)
  line_of_sight.gd      LineOfSight over TerrainMap (perception)
  hero_sheet.gd         HeroSheet: Rascal's attributes, level, equipment and derived combat numbers
  progression.gd        Progression: XP curve and once-per-individual award ledger
data/combat/            EnemyDef / CombatEquipmentDef / CombatConfig .tres (approved numbers live here)
features/combat/        presentation + integration (feature.tscn like every other feature)
  combat_feature.gd     overworld initiation, mode switch, input routing, cave-in scheduling, ending
  enemy_actor.gd        placeholder enemy body (overworld idle/notice/approach, tactical tweens)
  combat_hud.gd         initiative portraits, action bar, action pips, log, End Turn / End Combat
  tactical_overlay.gd   grid, reachable area, path preview, hit % labels, floating numbers
```

Simulation never touches nodes. The feature translates clicks into `Encounter` calls and animates the
signals that come back. Enemy decisions come from `CombatAI`, which only calls the same public
`Encounter` API the player uses, so AI can never do something illegal.

**One resource pool.** Rascal's HP and MP stay in survival's `PlayerStats` (the only authority).
`PlayerStatsPool` reads and writes it. Shimmer reserve is added to `PlayerStats` (additive fields), not
to combat. Survival's sprint regeneration pauses while tactical mode is active.

**Rascal's HP.** Survival's `max_health` becomes 151 (the approved level 1 benchmark: 115 + 4 x END 9).
`HeroSheet` derives the same number and a test asserts they agree. Survival mana stays on its own
100-point work-energy scale; Codex MP 19 is recorded on the sheet but no Milestone 1 action spends MP,
so the two scales are not merged yet (open decision, see below).

## Rules as implemented

| Rule | Implementation | Source |
|---|---|---|
| Turn | 2 actions, at most 1 offensive attack | Nov 27 commitment |
| Quick / Full | 1 action -2 Attack / 2 actions 0 | Nov 27 commitment |
| Hit | d20 + Attack >= 10 + Agility - 2 x net Pressure | Nov 27 Agility, public combat guide |
| Natural 1 / 20 | 1 misses; 20 hits and threatens | public combat guide ("selected training rules") |
| Confirmation | second d20 + same snapshotted bonus vs same snapshotted defense; nat 1 fails, nat 20 succeeds; fail = normal damage | Nov 23 clarification + guide |
| Damage | raw - max(0, AR - AP), floor 0; confirmed crit doubles post-armor damage | Batch 1 steps 7-8 |
| Rascal raw hit | floor(10 + STR) + weapon rating (STR 13 + WR 12 = 35) | Nov 26 rebase |
| NPC raw hit | fixed table value | approved slice balance |
| Grades | C/B/A/S x0.75/1/1.25/1.5 on equipment ratings only | approved slice balance |
| Attribute Attack / Agility | min(10, floor((STR + DEX/2)/20)) / min(10, floor((END + DEX/2)/20)) | Batch 1 + Nov 22 ceiling |
| Initiative | d20 + Agility; ties: higher Agility, then party, then seeded order | Nov 27 Agility |
| Movement | 6 tiles free allowance per turn, splittable; Dash (1 action) doubles to 12; Double Dash (2 actions) 24 | Nov 22 movement |
| Difficult terrain | entering costs 2 tiles; rubble marked difficult (provisional, configurable) | design doc |
| Shimmer | reserve = max HP; overflow carries into reserve; emergency Break negates a hit >= ceil(0.51 x combined max) while dormant | Nov 22 Shimmer |
| Enemies at 0 HP | incapacitated (no Shimmer on these four); further direct damage kills | design doc |
| XP | fixed per individual, once (incapacitation, capture or death); 10 x L x (L+1) to next | approved slice balance |

## Interpretations I chose (provisional, all configurable in `data/combat/combat_config.tres`)

1. **Opening attack.** An overworld sword swing that reaches a target is resolved once as a **Quick
   Attack** with the original weapon and target. It spends Rascal's first-turn offensive attack and one
   action. Hit on an unaware target: party ambush, Rascal takes an ambush turn before initiative.
   Hit on an aware target: ordinary initiative, but Rascal's first turn starts with the attack already
   spent. Miss: no combat, the swing animation completes, the target becomes aware.
2. **Opening context** is tracked as `PARTY_AMBUSH`, `NORMAL` or `ENEMY_AMBUSH` on the encounter (Flow
   Mode will need it). Milestone 1 enemies only start `NORMAL` combat by noticing Rascal.
3. **Cave-in turn boundary.** A natural cave-in warned during tactical combat comes down at the **end of
   Rascal's next complete turn** that starts after the warning (if it was warned during his own turn, he
   finishes that turn, the enemies act, he gets one more full turn, then it falls). Rascal always gets a
   genuine full turn to respond. Warnings already counting down when combat starts are converted the same
   way. Breaking a load-bearing support collapses at once (existing rule). Caught creatures roll a Reflex
   avoidance (d20 + Agility - 2 x Pressure vs hazard DC 12, provisional); success moves them to safety
   unhurt, failure takes 70 damage minus their armor. Burial status is not in Milestone 1.
4. **Hostile movement control.** Canon (Nov 16) says leaving a ready Short/Medium weapon's 1-tile zone needs
   a contested Technique check, and failure stops the move at the boundary. Technique was retired on Nov 27
   and its movement contest was explicitly left unmigrated. Placeholder: mover d20 + Agility vs strongest
   controller d20 + Poise-like Attack bonus, ties to the controller, one contest per move. Double Dash
   ignores the first tile. Flagged as a source gap.
5. **Prepared defense.** Parry is the only defense with a weapon-only requirement. Half Parry (1 action)
   and Full Parry (2 actions) exist in canon but their effect is written in the old "categories harder"
   scale with no d20 conversion. Placeholder: +2 / +4 to Rascal's defense against the triggering attack.
   Trigger: select Rascal (next attack on him) or an enemy (next attack by that enemy). Lasts until it
   triggers or Rascal's next turn starts. Parry cannot protect another character (needs to be the
   defender). Flagged as a source gap.
6. **Pressure.** Net Pressure Points = conscious hostiles adjacent to the target beyond the first, capped
   at 3, plus status Pressure. Provisional; canon says "count applicable advantages" without a formula.
7. **Diagonal steps** cost one tile; no corner cutting past solid cells.
8. **Incapacitated enemies** (canon, design doc): first turn stunned, then -4 Attack and half damage. Capture
   is Milestone 2.
9. **Rascal knocked out** (HP and Shimmer both 0): combat ends in defeat and the expedition is abandoned
   back to the start area (no save system exists yet).

## Milestone 1 work list

1. Pure core: rules, dice, combatant, pools, grid, encounter, AI, line of sight, hero sheet, progression.
2. Data: `runt/miner/hunter/kharak.tres` (approved table), starter/C/B/A/S sword and armor, config.
3. Feature: sword added to the tool belt as slot 3 (LMB swing), placeholder runt actors that idle,
   notice Rascal through line of sight and approach, overworld initiation, same-map snap to the 5-ft grid,
   freeze of uninvolved distant enemies, joins through perception, tactical input (ground click moves,
   ability targeting overrides), End Turn (Space and button), End Combat (contextual), 0.5 s disengage
   stun, expedition exit escape, defeat.
4. Shared touches (small, additive): `PlayerStats` Shimmer fields and `apply_combat_damage`; survival HUD
   combat layout (bigger HP/MP, hide food/water/sprint) and regen pause; structure hooks for tactical
   cave-in scheduling and collapse handling; `ToolType.WEAPON`; input actions `end_turn` (Space),
   `combat_cancel` (Escape) and `debug_spawn_enemy` (F12); `input_enabled` checks on the E/LMB features
   that lacked them; `--combat-test` launch flag.
5. Functional HUD: initiative portraits (hover highlights, click centers camera), two action pips plus a
   separate offensive marker with cost preview sparkle, action bar with every action (two-action buttons
   marked), hit % above targets, combat log with rolls/modifiers/damage, floating damage, smooth HP bars,
   fast readable movement with configurable animation speed, placeholder sounds via existing cues.
6. Tests (headless, seeded): reference damage arithmetic (L1 2/4/5/15 hits, L5 1/2/2/5, incoming 15/40/46/68
   and 0/18/34/52), Quick vs Full, fixed AP, natural 1/20 and confirmation, preview vs spend, blocked and
   difficult movement, ZOC, ambush/miss/no double commitment, freeze and join, resources across mode
   switches, cave-in timing and instant support break, Shimmer and emergency Break, incapacitation vs
   death, XP dedupe and the 400 XP route, Combat Lab parity fixtures. Full existing suite must still pass.
7. Repeatable scenario: `-- --combat-test` (cave seed 12345, combat dice seed 7, one test runt 5 tiles from
   Rascal, a second runt out of sight for freeze/join).
8. Devlog, architecture notes, PR.

## Known gaps to report (not guessed)

- Current d20 conversion of hostile movement control (Technique retired Nov 27, not migrated).
- Parry effect is in the old category scale; no d20 conversion.
- Natural hazard DC for collapses is GM-set; no approved value.
- Exact Shimmer overflow edge at activation ("needs table adjudication").
- Complete additive MP-to-Power conversion for spells: not in Codex, and Combat Lab's `spellcasting.py`
  still uses the squared `int_squared_plus_implement_test` policy. Milestone 3 must not start numeric
  casting until this is sourced.
- Combat Lab `hp-d20-1` predates the HP rebase, natural-20 confirmation and the Quick -2 rule; only its
  still-current arithmetic (subtractive armor, fixed AP, attribute bonuses) is ported with parity tests.
- Survival mana (100 work-energy units) vs Codex MP (19 at level 1) scale.
- No save system, so save/reload of combat state cannot be tested.

## Revision after Stalker's playtest (2026-12-11)

- Sword: blade about twice as long (44 px) and swing interval halved (0.45 s to 0.225 s). A swing stops
  Rascal's movement for its duration plus a 0.25 s recovery window, during which he cannot swing again.
- In combat the overworld tool keys (tool_1 to tool_3) are consumed and the overworld tool panels are hidden;
  both return when combat ends.
- Disengage (replaces interpretation #4's opposed roll): leaving a hostile controlled square shows a success
  chance. The roll is d20 + Agility + 2 per Dash level against 10 + the controller's Attack, using the same
  natural 1/20 handling as attacks. Base 55% for the test runt, 65% with Dash, 75% with Double Dash; the
  first square of a Dash or Double Dash is still free. Still provisional: the d20 movement-control rule is
  not in the Codex.
- Surface ore art has transparent backgrounds, drawn over the terrain it breaks into, and the mining crack
  overlay is masked to the rock so no dark square appears while it is mined.
