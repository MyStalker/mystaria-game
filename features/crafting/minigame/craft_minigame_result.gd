class_name CraftMinigameResult
extends RefCounted
## What a minigame reports when a step ends. It never contains a grade, XP or a record: the
## crafting core works those out.

## True if the step failed outright (burned, cracked, fire died, timeout...). A failed step is
## an F whatever the scores say.
var failed: bool = false
## Short machine name of the failure: &"timeout", &"burned", &"cracked", &"abandoned"...
var fail_reason: StringName = &""
## One plain sentence for the quality review: "The charge burned."
var fail_text: String = ""
## 0 to 1: par time / actual time, capped at 1.
var speed_score: float = 0.0
## 0 to 1: how close the result is to the target.
var precision_score: float = 0.0
## Optional override of the score weights for this minigame (casting: 0.4 / 0.6). -1 keeps the
## values in grades.tres.
var speed_weight: float = -1.0
var precision_weight: float = -1.0
## Minigame seconds the step took.
var seconds: float = 0.0
## Working stamina spent from the pool, and real mana spent on top when the pool ran dry.
var stamina_spent: float = 0.0
var mana_spent: float = 0.0
## Extra items used up during play: item id -> quantity (extra coal, oil).
var consumables: Dictionary = {}
## Optional extra lines for the quality review ("Time near the ideal heat: 82%").
var notes: Array[String] = []
## Optional limits a minigame puts on the grade its score earns, for rules the score cannot say
## on its own (quenching: every part in the green is needed for an S, half green and the rest
## just outside it is still an A). CraftGrade.NONE = no limit. Never applied to a failed step.
var grade_floor: int = CraftGrade.NONE
var grade_cap: int = CraftGrade.NONE

## True when the minigame put the work down part-way (suspend()): no grade, the workpiece and
## its consumed inputs are kept for later (CraftWorkpiece). Never set together with `failed`.
var suspended: bool = false
## The minigame's snapshot for resuming (from _save_state()).
var state: Dictionary = {}
## Stage label and 0-1 progress for the unfinished-work list.
var stage: String = ""
var progress: float = 0.0
## Precision measured so far, for the unfinished-work list (-1 = not measured).
var precision_so_far: float = -1.0
## Irreversible mistakes so far, carried with the workpiece.
var mistakes: Array[String] = []
