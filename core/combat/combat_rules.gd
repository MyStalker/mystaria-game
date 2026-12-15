class_name CombatRules
extends RefCounted
## Pure additive HP/d20 arithmetic (current Codex rules). No state, no nodes, no randomness: callers
## pass rolls in. Every formula names its Codex source so it can be re-checked when canon moves.
## Values the Codex leaves open live in CombatConfig and are marked provisional there.

## Combat equipment grade multipliers (approved slice balance, TACTICAL_COMBAT_DESIGN.md Dec 11).
## Applied to equipment-derived ratings only (WR, AR), never to attributes, training or total damage.
const GRADE_MULTIPLIER := { &"C": 0.75, &"B": 1.0, &"A": 1.25, &"S": 1.5 }

## Attack commitment (Codex 22, Nov 27 "universal attack commitment").
const QUICK_ATTACK_PENALTY := -2
const QUICK_ACTIONS := 1
const FULL_ACTIONS := 2

## Each effective Pressure Point reduces direct evasive defense and Reflex by 2, max 3 net points.
const PRESSURE_STEP := 2
const PRESSURE_CAP := 3


# --- Attributes and derived numbers ---------------------------------------------------------

## Marginal curve shared by the Nov 26 rebase (END->HP and STR->damage): rates per point through 50,
## through 100, and above; extended linearly below zero with the first band. Mirrors Combat Lab
## `character_rules.marginal`.
static func marginal(value: float, r1: float, r2: float, r3: float) -> float:
	if value < 0.0:
		return value * r1
	return minf(value, 50.0) * r1 + maxf(0.0, minf(value - 50.0, 50.0)) * r2 + maxf(0.0, value - 100.0) * r3


## Natural ordinary HP: max(1, floor(115 + marginal END 4 / 3.5 / 3)). Codex 22 Nov 26 rebase.
## END 9 -> 151, END 14 -> 171, END 60 -> 350, END 120 -> 550 (public health guide examples).
static func natural_hp(end_attr: float) -> int:
	return maxi(1, floori(115.0 + marginal(end_attr, 4.0, 3.5, 3.0)))


## Conventional STR-derived damage contribution: 10 + marginal STR 1 / 1.5 / 2. Codex 22 Nov 26 rebase.
static func strength_contribution(str_attr: float) -> float:
	return 10.0 + marginal(str_attr, 1.0, 1.5, 2.0)


## Normal unmodified raw damage of a STR weapon: floor(contribution + Weapon Rating). Batch 1 step 4.
static func raw_damage_str(str_attr: float, weapon_rating: float) -> int:
	return maxi(0, floori(strength_contribution(str_attr) + weapon_rating))


## +10 natural-MP compensation of the November 26 rebase (Codex 01_World_and_Shimmer.md
## "rebase compensation finalization", applied before racial capacity multipliers).
const MP_COMPENSATION := 10


## Natural maximum MP of an ordinarily mana-generating Hero: floor(effective END) + 10.
## Codex 01_World_and_Shimmer.md: "Natural MP = floor(new effective END)" (Nov 5 global rebasing,
## line ~989) plus the +10 natural-MP compensation (Nov 26, lines ~52 and ~78). Kobold has no END
## modifier and no racial capacity multiplier in this game, so nothing else applies. END 9 -> 19,
## END 14 -> 24 (the approved benchmark table's MP column, TACTICAL_COMBAT_DESIGN.md).
static func natural_mp(end_attr: float) -> int:
	return maxi(0, floori(end_attr + 0.000001) + MP_COMPENSATION)


## Maximum MP: natural MP plus purchased Mana Capacity (+5 MP per rank, added after the
## compensation; Codex 01 Nov 26 "Mana Capacity training", public training guide).
static func max_mp(end_attr: float, mana_capacity_ranks: int) -> int:
	return natural_mp(end_attr) + HeroTraining.MANA_PER_RANK * maxi(0, mana_capacity_ranks)


## Agility: the attribute bonus plus purchased Agility ranks (+1 per rank; Codex 22 Nov 23
## "Approved evasion experiment", which the Nov 27 unification makes Agility training).
## Purchased bonuses add separately from the attribute foundation and its +10 ceiling.
static func agility_total(end_attr: float, dex_attr: float, trained_ranks: int) -> int:
	return agility_attribute_bonus(end_attr, dex_attr) + maxi(0, trained_ranks)


## Martial Attack attribute bonus min(10, floor((STR + DEX/2) / 20)). Codex 22 Nov 22 (+10 ceiling).
static func attack_attribute_bonus(str_attr: float, dex_attr: float) -> int:
	return mini(10, floori((str_attr + dex_attr / 2.0) / 20.0))


## Agility (former Evasion) attribute bonus min(10, floor((END + DEX/2) / 20)). Codex 22 Nov 22 + Nov 27.
static func agility_attribute_bonus(end_attr: float, dex_attr: float) -> int:
	return mini(10, floori((end_attr + dex_attr / 2.0) / 20.0))


## Equipment-derived rating after the combat grade multiplier, rounded down.
static func graded_rating(base_rating_at_b: float, grade: StringName) -> int:
	return floori(base_rating_at_b * float(GRADE_MULTIPLIER.get(grade, 1.0)) + 0.00001)


## Fixed AP of one weapon mode: floor(minimum-stat damage x rate). Slashing 0, Blunt 0.25,
## Piercing 0.5. Batch 1 step 5. Computed once per constructed profile.
static func fixed_ap(minimum_stat_damage: int, form: StringName) -> int:
	var rate: float = { &"slashing": 0.0, &"blunt": 0.25, &"piercing": 0.5 }.get(form, 0.0)
	return floori(minimum_stat_damage * rate)


# --- Resolution -----------------------------------------------------------------------------

## Defense target of a direct attack: 10 + Agility - 2 per net Pressure Point (+ prepared bonuses).
static func defense_target(agility: int, pressure_points: int, bonus: int = 0) -> int:
	return 10 + agility - PRESSURE_STEP * clampi(pressure_points, 0, PRESSURE_CAP) + bonus


## One d20 attack check. Natural 1 misses; natural 20 hits and threatens a critical (public combat
## guide, "selected training rules"). Otherwise d20 + bonus >= target (inclusive).
static func attack_hits(natural: int, attack_bonus: int, target: int) -> bool:
	if natural <= 1:
		return false
	if natural >= 20:
		return true
	return natural + attack_bonus >= target


## Critical confirmation reuses the primary attack's snapshotted bonus and defense target (Codex 22
## Nov 23). Natural 1 fails, natural 20 succeeds.
static func confirms(natural: int, attack_bonus: int, target: int) -> bool:
	return attack_hits(natural, attack_bonus, target)


## Subtractive armor after fixed AP, floor 0; a confirmed critical doubles post-armor damage.
## Batch 1 steps 7-8. Mirrors Combat Lab `hp_d20_rules.mitigate`.
static func mitigate(raw: int, ap: int, armor: int, critical: bool = false) -> int:
	return maxi(0, raw - maxi(0, armor - ap)) * (2 if critical else 1)


## Probability (0..1) that one attack check hits, counting natural 1/20.
static func hit_chance(attack_bonus: int, target: int) -> float:
	var hits := 0
	for n in range(1, 21):
		if attack_hits(n, attack_bonus, target):
			hits += 1
	return hits / 20.0


## Shimmer emergency Break threshold: ceil(51% of full combined maximum HP). Codex 22 Nov 22.
static func emergency_break_threshold(max_hp: int, max_shimmer: int) -> int:
	return ceili(0.51 * float(max_hp + max_shimmer) - 0.000001)


# --- Progression ----------------------------------------------------------------------------

## XP needed to go from level L to L+1: 10 x L x (L+1). Approved slice balance.
static func xp_to_next(level: int) -> int:
	return 10 * level * (level + 1)


## Cumulative XP needed to reach `level` (L1 0, L2 20, L3 80, L4 200, L5 400).
static func xp_for_level(level: int) -> int:
	var total := 0
	for l in range(1, level):
		total += xp_to_next(l)
	return total


## Allocatable base attribute points a Hero has earned by `level`: 2 per level including level 1
## (Codex public training guide, "Improving attributes"), plus the author's starting bonus
## (PROGRESSION_RECOVERY_DESIGN.md "Author approval: starting attributes": 10 bonus points).
static func attribute_points_earned(level: int, starting_bonus: int) -> int:
	return 2 * maxi(1, level) + starting_bonus


## TP per invested (allocated) Skill point at `level`: 0.5 through level 10, 1 at 25, 2 at 50, 2.5 at
## 75 and 100, linear between anchors (Codex 01 Nov 26 "refined Skill training progression"). Past
## level 100 the last anchor holds (the Codex table ends there).
static func tp_per_invested_skill(level: int) -> float:
	var anchors := [[10, 0.5], [25, 1.0], [50, 2.0], [75, 2.5], [100, 2.5]]
	if level <= 10:
		return 0.5
	for i in range(1, anchors.size()):
		var a: Array = anchors[i - 1]
		var b: Array = anchors[i]
		if level <= b[0]:
			return lerpf(a[1], b[1], float(level - a[0]) / float(b[0] - a[0]))
	return 2.5


## Total ordinary earned TP: floor(2L + S x t(L)), S = allocated Skill points (innate Skill, racial
## multipliers and the fifth-level increases do not count). Codex 01 Nov 26; public training guide.
static func tp_earned(level: int, allocated_skill: int) -> int:
	return floori(2.0 * maxi(1, level) + maxi(0, allocated_skill) * tp_per_invested_skill(level) + 0.000001)


static func level_for_xp(xp: int) -> int:
	var level := 1
	while xp >= xp_for_level(level + 1):
		level += 1
	return level
