class_name HotbarCost
extends RefCounted
## What a hotbar ability costs, shown as v05 pips (Morrie's cost-state board,
## art_source/hud_v05_reference/Mystaria_Pips_and_End_Turn_v05.png). Plain rules, no nodes, so
## the dock, its tooltips and the tests read the same answers.
##
## A requirement is { "actions": int, "attack": bool }: one diamond per regular action and a
## sunburst only when the ability uses the turn's one attack. The sunburst never charges a third
## action (Full Attack = 2 diamonds + sunburst; Double Dash = 2 diamonds, no sunburst). The real
## numbers come from the gameplay resolver (CombatFeature.action_requirement / item_requirement,
## which read Encounter, including the +1 to take an item or a rope out of the pack).
##
## A pool is { "left": int, "max": int, "attack_used": bool, "mine": bool }: the actions Rascal
## has left this turn, the actions a turn starts with, whether the attack is spent, and whether
## it is Rascal's turn at all.
##
## Pip states: "full" (have it), "empty" (spent), "preview" (the hovered / focused / selected
## ability would spend it; nothing is spent), "missing" (the ability needs it and it isn't there:
## red with an x). Only a missing requirement is ever "missing": a range or stance blocker is not
## a cost and never turns a pip red, and outside Rascal's turn nothing previews.

const FULL := "full"
const EMPTY := "empty"
const PREVIEW := "preview"
const MISSING := "missing"


static func requirement(actions: int, attack: bool) -> Dictionary:
	return { "actions": maxi(0, actions), "attack": attack }


static func pool(left: int, max_actions: int, attack_used: bool, mine: bool) -> Dictionary:
	return { "left": maxi(0, left), "max": maxi(0, max_actions), "attack_used": attack_used, "mine": mine }


## The action pool in the dock header: one state per action diamond (at least the turn's
## actions, more if the requirement asks for more), then the attack sunburst last. `req` may be
## {} (nothing hovered or selected). Available actions light from the left; spent ones the
## requirement still needs show as missing.
static func pool_states(req: Dictionary, p: Dictionary) -> PackedStringArray:
	var need := int(req.get("actions", 0))
	var wants_attack := bool(req.get("attack", false))
	var mine := bool(p.get("mine", false))
	var left := int(p.get("left", 0)) if mine else 0
	var n := maxi(int(p.get("max", 0)), need if mine else 0)
	var out := PackedStringArray()
	for i in n:
		if i < left:
			out.append(PREVIEW if mine and i < need else FULL)
		else:
			out.append(MISSING if mine and i < need else EMPTY)
	if not mine or bool(p.get("attack_used", false)):
		out.append(MISSING if mine and wants_attack else EMPTY)
	else:
		out.append(PREVIEW if wants_attack else FULL)
	return out


## The pips under an ability's icon: one per required action, then the sunburst if it uses the
## attack. Resting (`live` false), or outside Rascal's turn, every pip is "full" (the slot dims
## them when the ability can't be used). Hovered or focused (`live` true) they show the same
## preview / missing answer as the pool.
static func icon_states(req: Dictionary, p: Dictionary, live: bool) -> PackedStringArray:
	var need := int(req.get("actions", 0))
	var wants_attack := bool(req.get("attack", false))
	var out := PackedStringArray()
	var mine := bool(p.get("mine", false))
	var show := live and mine
	var left := int(p.get("left", 0))
	for i in need:
		out.append((PREVIEW if i < left else MISSING) if show else FULL)
	if wants_attack:
		out.append((MISSING if bool(p.get("attack_used", false)) else PREVIEW) if show else FULL)
	return out


## Actions the requirement needs that the pool doesn't have (0 when affordable).
static func actions_short(req: Dictionary, p: Dictionary) -> int:
	return maxi(0, int(req.get("actions", 0)) - int(p.get("left", 0)))


static func attack_missing(req: Dictionary, p: Dictionary) -> bool:
	return bool(req.get("attack", false)) and bool(p.get("attack_used", false))


static func affordable(req: Dictionary, p: Dictionary) -> bool:
	return actions_short(req, p) == 0 and not attack_missing(req, p)


## The cost line of a tooltip, in the words of the pip reference:
##   "Spends 2 actions and your attack for this turn."  (affordable, or outside Rascal's turn)
##   "1 more action needed."                             (short of actions)
##   "Already attacked this turn."                       (the attack is spent)
static func cost_line(req: Dictionary, p: Dictionary) -> String:
	var need := int(req.get("actions", 0))
	var wants_attack := bool(req.get("attack", false))
	if bool(p.get("mine", false)):
		var parts := PackedStringArray()
		var short := actions_short(req, p)
		if short > 0:
			parts.append("%d more action%s needed." % [short, "" if short == 1 else "s"])
		if attack_missing(req, p):
			parts.append("Already attacked this turn.")
		if not parts.is_empty():
			return " ".join(parts)
	if need <= 0 and not wants_attack:
		return "Free: spends no actions."
	var what := "%d action%s" % [need, "" if need == 1 else "s"]
	if wants_attack:
		return ("Spends %s and your attack for this turn." % what) if need > 0 else "Spends your attack for this turn."
	return "Spends %s." % what


## Whether cost_line() reads as a missing requirement (tooltips draw it in the warning colour).
static func is_missing_line(req: Dictionary, p: Dictionary) -> bool:
	return bool(p.get("mine", false)) and not affordable(req, p)
