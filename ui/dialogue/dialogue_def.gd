class_name DialogueDef
extends Resource
## One scripted conversation, loaded from res://data/dialogue/<id>.json by DialogueLibrary.
## PROPOSAL pending Quill/Stalker review: see docs/DIALOGUE_DATA.md for the format.
##
## A conversation is a set of named nodes. A node has lines (spoken in order), then either
## choices (the player picks one; each names the node it leads to) or `next`. "end" closes it.
## This is data only: DialogueRunner walks it, and the dialogue UI shows it. Game rules never
## live here; a choice may name an `event` that the owning feature handles.

## Choice kinds. Quest kinds draw yellow with "!" (offer) or "?" (turn-in).
const KIND_NONE := &""
const KIND_QUEST_OFFER := &"quest_offer"
const KIND_QUEST_TURN_IN := &"quest_turn_in"
const KINDS: Array[StringName] = [KIND_NONE, KIND_QUEST_OFFER, KIND_QUEST_TURN_IN]
const SIDES: Array[StringName] = [&"left", &"right"]
## Node id that closes the conversation.
const END := &"end"
const STATUSES: Array[StringName] = [&"draft", &"review", &"final"]

@export var id: StringName
@export var title := ""
## draft, review or final. Draft text is placeholder copy, not approved prose.
@export var status: StringName = &"draft"
## speaker id -> { "name": String, "portrait": String, "side": "left" | "right" }
@export var speakers: Dictionary = {}
@export var start: StringName
## node id -> { "lines": Array[Dictionary], "choices": Array[Dictionary], "next": StringName }
@export var nodes: Dictionary = {}


## Builds a definition from parsed JSON, filling defaults so the runner never has to.
static func from_dict(d: Dictionary) -> DialogueDef:
	var def := DialogueDef.new()
	def.id = StringName(str(d.get("id", "")))
	def.title = str(d.get("title", ""))
	def.status = StringName(str(d.get("status", "draft")))
	def.start = StringName(str(d.get("start", "")))
	var sp: Variant = d.get("speakers", {})
	if sp is Dictionary:
		for key: Variant in sp:
			var s: Variant = sp[key]
			if not s is Dictionary:
				s = {}
			def.speakers[StringName(str(key))] = {
				"name": str(s.get("name", str(key).capitalize())),
				"portrait": str(s.get("portrait", str(key))),
				"side": StringName(str(s.get("side", "left"))),
			}
	var ns: Variant = d.get("nodes", {})
	if ns is Dictionary:
		for key: Variant in ns:
			def.nodes[StringName(str(key))] = _node_from(ns[key])
	return def


static func _node_from(raw: Variant) -> Dictionary:
	var n: Dictionary = raw if raw is Dictionary else {}
	var lines: Array[Dictionary] = []
	for l: Variant in n.get("lines", []):
		if l is Dictionary:
			lines.append({
				"speaker": StringName(str(l.get("speaker", ""))),
				"expression": StringName(str(l.get("expression", "neutral"))),
				"text": str(l.get("text", "")),
			})
		else:
			lines.append({ "speaker": &"", "expression": &"neutral", "text": str(l), "invalid": true })
	var choices: Array[Dictionary] = []
	var i := 0
	for c: Variant in n.get("choices", []):
		var cd: Dictionary = c if c is Dictionary else { "text": str(c) }
		choices.append({
			"id": StringName(str(cd.get("id", "choice_%d" % i))),
			"text": str(cd.get("text", "")),
			"next": StringName(str(cd.get("next", END))),
			"kind": StringName(str(cd.get("kind", ""))),
			"temporary": bool(cd.get("temporary", false)),
			"event": StringName(str(cd.get("event", ""))),
			"requires": str(cd.get("requires", "")),
		})
		i += 1
	return { "lines": lines, "choices": choices, "next": StringName(str(n.get("next", END))) }


func node(node_id: StringName) -> Dictionary:
	return nodes.get(node_id, {})


func speaker(speaker_id: StringName) -> Dictionary:
	return speakers.get(speaker_id, {})


## Everything wrong with the definition, as readable messages (empty when it is valid).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("missing id")
	if not STATUSES.has(status):
		errors.append("status '%s' is not draft, review or final" % status)
	if speakers.is_empty():
		errors.append("no speakers")
	for sid: StringName in speakers:
		if not SIDES.has(speakers[sid].side):
			errors.append("speaker '%s': side must be left or right" % sid)
	if not nodes.has(start):
		errors.append("start node '%s' does not exist" % start)
	for nid: StringName in nodes:
		if nid == END:
			errors.append("'end' is reserved and cannot be a node id")
		var n: Dictionary = nodes[nid]
		var choice_ids := {}
		for l: Dictionary in n.lines:
			if l.has("invalid"):
				errors.append("node '%s': a line must be an object with speaker and text" % nid)
			elif not speakers.has(l.speaker):
				errors.append("node '%s': unknown speaker '%s'" % [nid, l.speaker])
			elif l.text.strip_edges() == "":
				errors.append("node '%s': empty line" % nid)
		for c: Dictionary in n.choices:
			if c.text.strip_edges() == "":
				errors.append("node '%s': choice '%s' has no text" % [nid, c.id])
			if not KINDS.has(c.kind):
				errors.append("node '%s': choice '%s' has unknown kind '%s'" % [nid, c.id, c.kind])
			if c.next != END and not nodes.has(c.next):
				errors.append("node '%s': choice '%s' leads to missing node '%s'" % [nid, c.id, c.next])
			if choice_ids.has(c.id):
				errors.append("node '%s': duplicate choice id '%s'" % [nid, c.id])
			choice_ids[c.id] = true
		if n.next != END and not nodes.has(n.next):
			errors.append("node '%s': next '%s' does not exist" % [nid, n.next])
		if n.lines.is_empty() and n.choices.is_empty() and n.next == END:
			errors.append("node '%s' is empty" % nid)
	return errors
