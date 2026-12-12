class_name CraftStepDef
extends Resource
## One step of a recipe: an operation at a station, with the tools it uses, what it consumes and
## what it leaves. Lives inside a CraftRecipe (.tres in res://data/recipes/).

## Unique inside the recipe (&"smelt", &"forge"...). Records and XP are kept per recipe + step.
@export var id: StringName
## Shown on the step bar chip.
@export var display_name: String = ""
## Which minigame plays it: &"smelt", &"cast", &"forge", &"quench", &"assemble"...
@export var operation: StringName
## Kind of station it needs (&"furnace", &"casting_bench", &"forge", &"workbench").
@export var station: StringName
## Tool designs it uses (&"hammer", &"chisel", &"tongs", &"shovel"). Rascal's best tool of each
## design is handed to the minigame.
@export var tools: Array[StringName] = []
## Items consumed when the step starts, by item id. A step that follows one with no storable
## output also takes over what that step was working on (molten metal).
@export var inputs: Dictionary[StringName, int] = {}
## Stand-ins allowed for an input: input item id -> item id that may replace it one for one
## (scrap for ore). The stand-in is used up first.
@export var input_substitutes: Dictionary[StringName, StringName] = {}
## The storable item the step leaves (empty = nothing storable, e.g. molten metal: the next
## step must follow straight away).
@export var output_item: StringName = &""
@export var output_quantity: int = 1
## True for steps that need no play: they take the grade of their inputs.
@export var automatic: bool = false
## Par time in minigame seconds. Fixed per step; it never changes with tools.
@export var par_seconds: float = 30.0
## Work units charged when the step starts. -1 uses the operation's value from stamina.tres.
@export var work_units: float = -1.0
## Profession XP this step is worth at grade S (see records_xp.tres for the shares).
@export var xp_value: int = 0
## Metal in the workpiece, in units of ore: decides the scrap an F gives back.
@export var metal_units: int = 0
## The scrap item an F gives back (empty = nothing recoverable).
@export var scrap_item: StringName = &""
## Inputs handed back unharmed when the step is an F, at the grade they went in (assembly: a
## split handle is lost, the head is not).
@export var f_returns_inputs: Array[StringName] = []
## Free-form settings for the minigame (target shape, charge size...). Minigames should prefer
## their own config file; this is for values that truly belong to one recipe step.
@export var params: Dictionary = {}


func has_storable_output() -> bool:
	return output_item != &"" and output_quantity > 0
