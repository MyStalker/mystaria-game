class_name DialogueRunner
extends RefCounted
## Walks a DialogueDef one line at a time for the dialogue UI. Presentation only: it decides
## which line or choices to show and how a choice is highlighted, never a game outcome. Game
## state comes in through `flags` (which choices are offered) and `vars` ({name} text fields),
## both set by the owning feature; a chosen choice's `event` goes back out through
## `choice_selected`, where that feature acts on it (and may update vars before the next line).
##
## Temporary choices draw violet until chosen once. `seen` records them by
## "<dialogue>/<node>/<choice>"; the owner keeps the dictionary if it should outlive the talk.

signal line_shown(line: Dictionary)
signal choices_shown(choices: Array)
signal choice_selected(choice: Dictionary)
signal finished

## Highlight of a choice row.
const HIGHLIGHT_NONE := &"none"
const HIGHLIGHT_QUEST := &"quest"
const HIGHLIGHT_TEMPORARY := &"temporary"
## Symbols shown beside a choice (in order).
const SYMBOL_QUEST_OFFER := &"quest_offer"
const SYMBOL_QUEST_TURN_IN := &"quest_turn_in"
const SYMBOL_TEMPORARY := &"temporary"
## Guard against node loops that never show anything.
const MAX_HOPS := 64

var def: DialogueDef
var flags: Dictionary = {}
var vars: Dictionary = {}
var seen: Dictionary = {}
var node_id: StringName = DialogueDef.END
var line_index := -1
var _choices: Array[Dictionary] = []
var _running := false


func _init(p_def: DialogueDef = null, p_flags: Dictionary = {}, p_vars: Dictionary = {}, p_seen: Dictionary = {}) -> void:
	def = p_def
	flags = p_flags
	vars = p_vars
	seen = p_seen


## Starts at the definition's start node (or `from`). Emits the first line or choices.
func start(from: StringName = &"") -> void:
	_running = def != null
	if not _running:
		finished.emit()
		return
	_enter(from if from != &"" else def.start)


func is_running() -> bool:
	return _running


## True while the player has to pick a choice (rather than advance a line).
func awaiting_choice() -> bool:
	return _running and not _choices.is_empty() and line_index >= _lines().size()


## The line on screen: { speaker, name, side, portrait, expression, text }; {} between lines.
func current_line() -> Dictionary:
	var lines := _lines()
	if not _running or line_index < 0 or line_index >= lines.size():
		return {}
	return resolve_line(lines[line_index])


## The choices on screen, resolved for display (see resolve_choice); empty while a line shows.
func current_choices() -> Array[Dictionary]:
	if not awaiting_choice():
		return []
	return _choices.duplicate()


## Next line; after the last line, the node's choices, or its `next` node when none is offered.
func advance() -> void:
	if not _running or awaiting_choice():
		return
	line_index += 1
	_show()


## Picks the index-th offered choice. Ignored unless choices are showing.
func choose(index: int) -> void:
	if not awaiting_choice() or index < 0 or index >= _choices.size():
		return
	var c := _choices[index]
	if c.temporary:
		seen[c.seen_key] = true
	choice_selected.emit(c)
	if _running:
		_enter(c.next)


## Closes the conversation where it is (Escape, or the owner leaving).
func stop() -> void:
	if not _running:
		return
	_running = false
	_choices.clear()
	finished.emit()


# --- Display rules ----------------------------------------------------------------------------

## Yellow quest highlight wins over violet; violet shows only until a temporary choice is chosen.
static func highlight_of(kind: StringName, temporary_active: bool) -> StringName:
	if kind == DialogueDef.KIND_QUEST_OFFER or kind == DialogueDef.KIND_QUEST_TURN_IN:
		return HIGHLIGHT_QUEST
	return HIGHLIGHT_TEMPORARY if temporary_active else HIGHLIGHT_NONE


## Symbols always accompany colour: the quest symbol first, then the temporary mark while the
## choice is still new (kept even when yellow wins the colour).
static func symbols_of(kind: StringName, temporary_active: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if kind == DialogueDef.KIND_QUEST_OFFER:
		out.append(SYMBOL_QUEST_OFFER)
	elif kind == DialogueDef.KIND_QUEST_TURN_IN:
		out.append(SYMBOL_QUEST_TURN_IN)
	if temporary_active:
		out.append(SYMBOL_TEMPORARY)
	return out


func resolve_line(l: Dictionary) -> Dictionary:
	var s := def.speaker(l.speaker)
	return {
		"speaker": l.speaker,
		"name": str(s.get("name", String(l.speaker))),
		"side": s.get("side", &"left"),
		"portrait": str(s.get("portrait", String(l.speaker))),
		"expression": l.expression,
		"text": fill(l.text),
	}


## A choice as the UI shows it: text filled, highlight and symbols worked out.
func resolve_choice(c: Dictionary) -> Dictionary:
	var key := "%s/%s/%s" % [def.id, node_id, c.id]
	var temporary_active: bool = c.temporary and not seen.has(key)
	var out := c.duplicate()
	out.text = fill(c.text)
	out.seen_key = key
	out.temporary_active = temporary_active
	out.highlight = highlight_of(c.kind, temporary_active)
	out.symbols = symbols_of(c.kind, temporary_active)
	return out


## Fills {name} fields from `vars`; unknown fields stay as written so gaps are visible.
func fill(text: String) -> String:
	return text.format(vars) if not vars.is_empty() else text


## Whether a choice's `requires` is met: "" always; "flag" when flags[flag] is truthy;
## "!flag" when it is not.
func offered(c: Dictionary) -> bool:
	var req: String = c.get("requires", "")
	if req == "":
		return true
	if req.begins_with("!"):
		return not bool(flags.get(req.substr(1), false))
	return bool(flags.get(req, false))


# --- Walking ----------------------------------------------------------------------------------

func _lines() -> Array:
	return def.node(node_id).get("lines", []) if def != null else []


func _enter(target: StringName) -> void:
	for hop in MAX_HOPS:
		if target == DialogueDef.END or not def.nodes.has(target):
			stop()
			return
		node_id = target
		line_index = 0
		_choices.clear()
		var n := def.node(node_id)
		for c: Dictionary in n.choices:
			if offered(c):
				_choices.append(resolve_choice(c))
		if not n.lines.is_empty() or not _choices.is_empty():
			_show()
			return
		target = n.next
	push_warning("Dialogue %s: too many empty nodes in a row" % def.id)
	stop()


func _show() -> void:
	var lines := _lines()
	if line_index < lines.size():
		line_shown.emit(current_line())
	elif not _choices.is_empty():
		choices_shown.emit(_choices.duplicate())
	else:
		_enter(def.node(node_id).next)
