class_name CraftGradesConfig
extends Resource
## Scoring, grade thresholds, colours and what each implement grade does.
## Edit res://data/config/crafting/grades.tres (docs/CRAFTING_TUNING.md explains every value).

@export_group("Score")
## Share of the step score that comes from speed (par time / actual time).
@export_range(0.0, 1.0) var speed_weight: float = 0.5
## Share of the step score that comes from precision (how close to the target).
@export_range(0.0, 1.0) var precision_weight: float = 0.5
## Score (0 to 100) needed for S, gold.
@export var grade_s_from: float = 90.0
## Score needed for A, green.
@export var grade_a_from: float = 75.0
## Score needed for B, yellow.
@export var grade_b_from: float = 55.0
## Score needed for C, red. Anything lower is an F and stops the craft.
@export var grade_c_from: float = 35.0
## Taking longer than this many par times ends the step as an F. 0 = no time limit (Stalker,
## 2026-12-17: "Remove all time limits from minigames for now"; the forge's soft limit is strain).
@export var timeout_par_multiple: float = 0.0


## Minigame seconds after which a step with this par fails as a timeout (INF: no limit).
func timeout_for(par_seconds: float) -> float:
	return par_seconds * timeout_par_multiple if timeout_par_multiple > 0.0 else INF

@export_group("Colours")
@export var colour_s: Color = Color("E8B923")
@export var colour_a: Color = Color("3FA34D")
@export var colour_b: Color = Color("F2E24B")
@export var colour_c: Color = Color("D64541")
## F chips go near-black with a cross.
@export var colour_f: Color = Color("2B2B2B")
## Steps that have not been done yet.
@export var colour_pending: Color = Color("6E6E78")

@export_group("Implement grades")
## Work one action achieves with a tool of each grade (S is the reference, 1.00). A weaker tool
## needs more actions inside the same par time. It never lowers the best possible score.
@export var power_c: float = 0.70
@export var power_b: float = 0.80
@export var power_a: float = 0.90
@export var power_s: float = 1.00
## Size of the sweet spots with a tool of each grade (S is the reference, 1.00). A cruder tool is
## less forgiving and adds visible sway to steer against. It never lowers the best possible score.
@export var precision_c: float = 0.70
@export var precision_b: float = 0.80
@export var precision_a: float = 0.90
@export var precision_s: float = 1.00

@export_group("F and recycling")
## Share of the metal that comes back as scrap after an F, rounded down. Fuel and bought parts
## are lost.
@export_range(0.0, 1.0) var f_recovery_share: float = 0.5
## How many units of ore one piece of scrap replaces in a smelting charge.
@export var scrap_as_ore: int = 1
## Share of the metal returned when a finished item is melted down.
@export_range(0.0, 1.0) var recycle_item_share: float = 0.5


## Step score, 0 to 100. `speed` and `precision` are 0 to 1. A minigame may pass its own weights
## (casting leans to precision); they are normalised so they always add up to 1.
func score(speed: float, precision: float, p_speed_weight: float = -1.0, p_precision_weight: float = -1.0) -> float:
	var sw := speed_weight if p_speed_weight < 0.0 else p_speed_weight
	var pw := precision_weight if p_precision_weight < 0.0 else p_precision_weight
	var total := sw + pw
	if total <= 0.0:
		return 0.0
	return 100.0 * (sw * clampf(speed, 0.0, 1.0) + pw * clampf(precision, 0.0, 1.0)) / total


## Grade for a score. Tool and station grades play no part here, by design.
func grade_for_score(p_score: float) -> int:
	# A hair of tolerance so 0.9 * 100 counts as 90.
	var s := p_score + 0.0001
	if s >= grade_s_from:
		return CraftGrade.S
	if s >= grade_a_from:
		return CraftGrade.A
	if s >= grade_b_from:
		return CraftGrade.B
	if s >= grade_c_from:
		return CraftGrade.C
	return CraftGrade.F


## The grade a minigame result earns: F if it failed, otherwise the grade for its score, raised
## to the result's grade_floor and lowered to its grade_cap when the minigame set them.
func grade_for_result(result: CraftMinigameResult, p_score: float) -> int:
	if result.failed:
		return CraftGrade.F
	var g := grade_for_score(p_score)
	if result.grade_floor != CraftGrade.NONE:
		g = maxi(g, result.grade_floor)
	if result.grade_cap != CraftGrade.NONE:
		g = mini(g, result.grade_cap)
	return g


func colour(grade: int) -> Color:
	match grade:
		CraftGrade.S: return colour_s
		CraftGrade.A: return colour_a
		CraftGrade.B: return colour_b
		CraftGrade.C: return colour_c
		CraftGrade.F: return colour_f
	return colour_pending


func power(grade: int) -> float:
	match grade:
		CraftGrade.S: return power_s
		CraftGrade.A: return power_a
		CraftGrade.B: return power_b
	return power_c


func precision(grade: int) -> float:
	match grade:
		CraftGrade.S: return precision_s
		CraftGrade.A: return precision_a
		CraftGrade.B: return precision_b
	return precision_c


## 0 (no sway, the best precision) to 1 (strong sway, the worst precision in the table).
func sway_for_precision(p_precision: float) -> float:
	if is_equal_approx(precision_s, precision_c):
		return 0.0
	return clampf((precision_s - p_precision) / (precision_s - precision_c), 0.0, 1.0)
