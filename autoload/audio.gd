extends Node
## Audio service (autoload "Audio"). Listens to Events and plays SoundCues from res://audio/cues/
## (file name = cue id) on the "SFX" (effects) and "Ambience" buses, both sending to "Master".
## Gameplay code should emit Events rather than calling this directly; play() exists for one-offs
## and tests. How to replace sounds: audio/README.md.

## A cue started playing (tests and debug tools listen to this).
signal cue_played(cue_id: StringName, player: Node)
## A bus volume changed through set_volume() (the volume panel listens to stay in sync).
signal volume_changed(bus: StringName, linear: float)

const CUE_DIR := "res://audio/cues/"
const SETTINGS_PATH := "user://audio_settings.cfg"
const BUS_MASTER := &"Master"
const BUS_SFX := &"SFX"
const BUS_AMBIENCE := &"Ambience"
## Buses with a player-facing volume control, in display order.
const VOLUME_BUSES: Array[StringName] = [BUS_MASTER, BUS_SFX, BUS_AMBIENCE]

## TerrainDef.impact_category -> cue id. Categories not listed (e.g. &"none") make no sound.
const IMPACT_CUES := {
	&"soft": &"impact_soft",
	&"rubble": &"impact_soft",
	&"stone": &"impact_stone",
	&"hard": &"impact_hard",
	&"ore": &"impact_ore",
}
## Prospector signal strength (ProspectorScan.Strength: 1 faint, 2 moderate, 3 strong) -> cue.
## Stronger readings are louder and higher. Index 0 (no ore) uses the negative reading.
const PROSPECT_CUES: Array[StringName] = [
	&"prospect_negative", &"prospect_faint", &"prospect_moderate", &"prospect_strong",
]
## Strength assumed for a positive reading whose emitter sends none.
const DEFAULT_PROSPECT_STRENGTH := 2

## WorldContext.kind / expedition kind -> looping ambience cue. Kinds not listed are silent.
const AMBIENCE_BY_KIND := {
	&"underground": &"cave_ambience",
	&"sandbox": &"cave_ambience",
}

const POSITIONAL_VOICES := 16
const FLAT_VOICES := 8
## World pixels at which positional sounds fade out completely (about 37 tiles).
const MAX_DISTANCE := 1200.0
const AMBIENCE_FADE := 1.5
const RUMBLE_FADE := 0.4
## The cave-in rumble starts this quiet and swells to the cue's volume as the roof is about to fall
## (Stalker, 2026-12-11: "a sound that gets louder and louder").
const RUMBLE_QUIET_DB := -26.0
## Seconds before a collapse over which the rumble swells (the default cave-in warning time).
## Follows the time left, so a re-announced, partly braced cave-in keeps its loudness.
const RUMBLE_RAMP_SECONDS := 3.0
const SILENT_DB := -60.0
## Real time the mixer needs to release stopped sounds before the engine shuts down.
const QUIT_SILENCE_SECONDS := 0.15

## When true, a collapsed "Sound" volume panel is added to the HUD of every world.
var add_volume_panel_to_hud := true
## Looping ambience is skipped in headless runs (tests, CI) where nobody can hear it: Godot 4.7
## reports a leaked playback if any sound is still playing at the moment the engine quits, and
## ambience always is. Tests that check ambience switch this on.
var ambience_in_headless := false
var cues: Dictionary[StringName, SoundCue] = {}

var _positional: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []
var _last_variant: Dictionary[StringName, int] = {}
var _last_time_ms: Dictionary[StringName, int] = {}
var _volumes: Dictionary[StringName, float] = {}
var _rumble: AudioStreamPlayer
var _rumble_tween: Tween
## Active collapse warnings: hash of the cell list -> expiry time (ms), a safety net in case a
## warning is never cancelled or resolved.
var _warnings: Dictionary[int, int] = {}
var _ambience: AudioStreamPlayer
var _ambience_tween: Tween
var _ambience_cue: StringName = &""
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Closing the window goes through silence_and_quit() so no sound is mid-play at shutdown
	# (Godot 4.7 otherwise reports a leaked playback on exit).
	get_tree().auto_accept_quit = false
	_load_cues()
	_rumble = _make_flat_player()
	_ambience = _make_flat_player()
	load_settings()
	Events.world_ready.connect(_on_world_ready)
	Events.expedition_started.connect(func(kind: StringName, _seed: int) -> void: set_ambience_for_kind(kind))
	Events.expedition_ended.connect(func(_kind: StringName) -> void: _set_ambience(&""))
	Events.footstep.connect(func(pos: Vector2, sprinting: bool) -> void:
		play(&"footstep_sprint" if sprinting else &"footstep_walk", pos))
	Events.tool_swung.connect(func(_tool: StringName, pos: Vector2) -> void: play(&"pickaxe_swing", pos))
	Events.tile_struck.connect(_on_tile_struck)
	Events.tile_broken.connect(func(cell: Vector2i, _terrain: StringName) -> void:
		play(&"terrain_break", Grid.cell_to_world(cell)))
	Events.tool_exhausted.connect(func(_tool: StringName) -> void: play(&"tool_exhausted"))
	Events.item_collected.connect(func(_item: StringName, _qty: int, pos: Vector2) -> void:
		play(&"resource_collect", pos))
	Events.prospect_reading.connect(_on_prospect_reading)
	Events.support_placed.connect(func(cell: Vector2i) -> void: play(&"support_place", Grid.cell_to_world(cell)))
	Events.support_removed.connect(func(cell: Vector2i) -> void: play(&"support_remove", Grid.cell_to_world(cell)))
	Events.collapse_warning.connect(_on_collapse_warning)
	Events.collapse_cancelled.connect(_on_collapse_cancelled)
	Events.collapse_happened.connect(_on_collapse_happened)
	Events.player_damaged.connect(func(_amount: float, _source: StringName) -> void: play(&"player_hurt"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		silence_and_quit()


func _process(_delta: float) -> void:
	if _warnings.is_empty():
		return
	var now := Time.get_ticks_msec()
	for key in _warnings.keys():
		if now > _warnings[key]:
			_warnings.erase(key)
	if _warnings.is_empty():
		_stop_rumble()
		return
	if _rumble.playing and (_rumble_tween == null or not _rumble_tween.is_running()):
		_rumble.volume_db = rumble_volume_db()


## Volume the rumble should have now: quiet when the warning starts, the cue's full volume when the
## nearest pending collapse is due.
func rumble_volume_db() -> float:
	var cue: SoundCue = cues.get(&"structure_rumble")
	var full := cue.volume_db if cue != null else 0.0
	var now := Time.get_ticks_msec()
	var k := 0.0
	for key in _warnings:
		var left := float(_warnings[key] - 1000 - now) / 1000.0
		k = maxf(k, clampf(1.0 - left / RUMBLE_RAMP_SECONDS, 0.0, 1.0))
	# Ease in linear amplitude so the swell is heard all the way, not just at the end.
	var amp := lerpf(db_to_linear(RUMBLE_QUIET_DB), db_to_linear(full), k * k)
	return linear_to_db(amp)


# --- Public API -------------------------------------------------------------------------------

## Plays a cue once. `position` (world pixels) is used by positional cues; pass null for a flat
## sound. Returns the player used, or null if the cue is unknown or rate-limited.
func play(cue_id: StringName, position: Variant = null) -> Node:
	var cue: SoundCue = cues.get(cue_id)
	if cue == null or cue.streams.is_empty():
		push_warning("Audio: no sound for cue '%s'" % cue_id)
		return null
	var now := Time.get_ticks_msec()
	if cue.min_interval > 0.0 and _last_time_ms.has(cue_id) and now - _last_time_ms[cue_id] < cue.min_interval * 1000.0:
		return null
	_last_time_ms[cue_id] = now
	var positional := cue.positional and position is Vector2
	var player := _acquire(cue_id, cue.max_instances, positional)
	player.stop()
	player.stream = _pick_stream(cue_id, cue)
	player.bus = cue.bus
	player.volume_db = cue.volume_db + randf_range(-cue.volume_variation_db, cue.volume_variation_db)
	player.pitch_scale = 1.0 + randf_range(-cue.pitch_variation, cue.pitch_variation)
	if positional:
		(player as AudioStreamPlayer2D).global_position = position
	player.set_meta(&"cue", cue_id)
	player.set_meta(&"started_ms", now)
	player.play()
	cue_played.emit(cue_id, player)
	return player


## Sets a bus volume from 0.0 (muted) to 1.0 (full). Saves to user:// unless `save` is false.
func set_volume(bus: StringName, linear: float, save: bool = true) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		push_warning("Audio: unknown bus '%s'" % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	_volumes[bus] = linear
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))
	volume_changed.emit(bus, linear)
	if save:
		save_settings()


func get_volume(bus: StringName) -> float:
	if _volumes.has(bus):
		return _volumes[bus]
	var index := AudioServer.get_bus_index(bus)
	return db_to_linear(AudioServer.get_bus_volume_db(index)) if index >= 0 else 0.0


func save_settings() -> void:
	var config := ConfigFile.new()
	for bus in VOLUME_BUSES:
		config.set_value("volume", String(bus), get_volume(bus))
	config.save(SETTINGS_PATH)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for bus in VOLUME_BUSES:
		if config.has_section_key("volume", String(bus)):
			set_volume(bus, float(config.get_value("volume", String(bus))), false)


## Starts (fading) the ambience for a map kind, or fades ambience out if the kind has none.
## Stops every sound, gives the mixer a moment to let go of them, then quits. Use this instead of
## get_tree().quit() for a normal game exit (a future quit button or confirmation dialog).
func silence_and_quit(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	for tween in [_ambience_tween, _rumble_tween]:
		if tween:
			tween.kill()
	for p in get_children():
		p.stop()
	await get_tree().create_timer(QUIT_SILENCE_SECONDS, true, false, true).timeout
	get_tree().quit(exit_code)


func set_ambience_for_kind(kind: StringName) -> void:
	_set_ambience(AMBIENCE_BY_KIND.get(kind, &""))


func current_ambience() -> StringName:
	return _ambience_cue


func is_rumbling() -> bool:
	return _rumble.playing and not _warnings.is_empty()


# --- Event handlers -----------------------------------------------------------------------------

func _on_world_ready(context: WorldContext) -> void:
	set_ambience_for_kind(context.kind)
	if context.world:
		context.world.tree_exiting.connect(func() -> void: _set_ambience(&""), CONNECT_ONE_SHOT)
	if add_volume_panel_to_hud and context.hud:
		context.hud.add_footer(VolumePanel.new())


## `strength` is optional so this works with emitters that send only (positive, direction).
func _on_prospect_reading(positive: bool, _direction: Vector2, strength: int = -1) -> void:
	play(prospect_cue(positive, strength))


## The cue a prospector reading plays: louder and higher as the signal gets stronger.
func prospect_cue(positive: bool, strength: int = -1) -> StringName:
	if not positive:
		return PROSPECT_CUES[0]
	if strength < 1:
		strength = DEFAULT_PROSPECT_STRENGTH
	return PROSPECT_CUES[mini(strength, PROSPECT_CUES.size() - 1)]


func _on_tile_struck(cell: Vector2i, impact_category: StringName, _stage: int) -> void:
	var cue: StringName = IMPACT_CUES.get(impact_category, &"")
	if cue != &"":
		play(cue, Grid.cell_to_world(cell))


func _on_collapse_warning(cells: Array[Vector2i], seconds: float) -> void:
	_warnings[cells.hash()] = Time.get_ticks_msec() + int((seconds + 1.0) * 1000.0)
	_start_rumble()


func _on_collapse_cancelled(cells: Array[Vector2i]) -> void:
	_warnings.erase(cells.hash())
	if _warnings.is_empty():
		_stop_rumble()


func _on_collapse_happened(cells: Array[Vector2i]) -> void:
	_warnings.erase(cells.hash())
	if _warnings.is_empty():
		_stop_rumble()
	var centre := Vector2.ZERO
	for cell in cells:
		centre += Grid.cell_to_world(cell)
	play(&"cave_in", centre / maxf(cells.size(), 1) if not cells.is_empty() else null)


# --- Internals ------------------------------------------------------------------------------------

func _load_cues() -> void:
	for file in ResourceLoader.list_directory(CUE_DIR):
		if not file.ends_with(".tres"):
			continue
		var cue := load(CUE_DIR + file) as SoundCue
		if cue:
			cues[StringName(file.get_basename())] = cue


func _make_flat_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS_SFX
	add_child(p)
	return p


func _make_positional_player() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.bus = BUS_SFX
	p.max_distance = MAX_DISTANCE
	p.attenuation = 1.0
	p.panning_strength = 0.6
	add_child(p)
	return p


## Finds a player for a new sound: reuses the oldest instance of the same cue once it has
## max_instances playing, else a free voice, else a new one, else steals the oldest voice.
func _acquire(cue_id: StringName, max_instances: int, positional: bool) -> Node:
	var pool: Array = _positional if positional else _flat
	var same: Array = pool.filter(func(p: Node) -> bool: return p.playing and p.get_meta(&"cue", &"") == cue_id)
	if same.size() >= max_instances:
		return _oldest(same)
	for p in pool:
		if not p.playing:
			return p
	if pool.size() < (POSITIONAL_VOICES if positional else FLAT_VOICES):
		var p: Node = _make_positional_player() if positional else _make_flat_player()
		pool.append(p)
		return p
	return _oldest(pool)


func _oldest(players: Array) -> Node:
	var best: Node = players[0]
	for p in players:
		if p.get_meta(&"started_ms", 0) < best.get_meta(&"started_ms", 0):
			best = p
	return best


## Random variant, never the same one twice in a row.
func _pick_stream(cue_id: StringName, cue: SoundCue) -> AudioStream:
	var n := cue.streams.size()
	var i := randi() % n
	if n > 1 and i == _last_variant.get(cue_id, -1):
		i = (i + 1 + randi() % (n - 1)) % n
	_last_variant[cue_id] = i
	return cue.streams[i]


func _start_rumble() -> void:
	var cue: SoundCue = cues.get(&"structure_rumble")
	if cue == null or cue.streams.is_empty():
		return
	if _rumble_tween:
		_rumble_tween.kill()
	if not _rumble.playing:
		_rumble.stream = _pick_stream(&"structure_rumble", cue)
		_rumble.bus = cue.bus
		_rumble.volume_db = SILENT_DB
		_rumble.play()
		cue_played.emit(&"structure_rumble", _rumble)
	_rumble_tween = create_tween()
	_rumble_tween.tween_property(_rumble, "volume_db", rumble_volume_db(), RUMBLE_FADE)


func _stop_rumble() -> void:
	if not _rumble.playing:
		return
	if _rumble_tween:
		_rumble_tween.kill()
	_rumble_tween = create_tween()
	_rumble_tween.tween_property(_rumble, "volume_db", SILENT_DB, RUMBLE_FADE)
	_rumble_tween.tween_callback(_rumble.stop)


func _set_ambience(cue_id: StringName) -> void:
	if cue_id == _ambience_cue:
		return
	_ambience_cue = cue_id
	if _ambience_tween:
		_ambience_tween.kill()
		_ambience_tween = null
	var cue: SoundCue = cues.get(cue_id)
	var has_next := cue != null and not cue.streams.is_empty()
	if DisplayServer.get_name() == "headless" and not ambience_in_headless:
		has_next = false
	if not _ambience.playing and not has_next:
		return
	_ambience_tween = create_tween()
	if _ambience.playing:
		_ambience_tween.tween_property(_ambience, "volume_db", SILENT_DB, AMBIENCE_FADE * 0.5)
		_ambience_tween.tween_callback(_ambience.stop)
	if has_next:
		_ambience_tween.tween_callback(func() -> void:
			_ambience.stream = _pick_stream(cue_id, cue)
			_ambience.bus = cue.bus
			_ambience.volume_db = SILENT_DB
			_ambience.play()
			cue_played.emit(cue_id, _ambience))
		_ambience_tween.tween_property(_ambience, "volume_db", cue.volume_db, AMBIENCE_FADE)
