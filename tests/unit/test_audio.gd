extends TestCase
## Audio autoload: buses, cues, Events wiring, variation, volume control, rumble and ambience.

const MAIN := preload("res://scenes/main.tscn")
const WORLD := preload("res://world/world.tscn")
const REQUIRED_CUES := [
	&"footstep_walk", &"footstep_sprint", &"pickaxe_swing", &"impact_soft", &"impact_stone",
	&"impact_hard", &"impact_ore", &"terrain_break", &"resource_collect", &"support_place",
	&"support_remove", &"prospect_faint", &"prospect_moderate", &"prospect_strong", &"prospect_negative", &"structure_rumble", &"cave_in",
	&"player_hurt", &"tool_exhausted", &"cave_ambience",
]

var played: Array[StringName] = []
var players: Array[Node] = []


func _record(cue_id: StringName, player: Node) -> void:
	played.append(cue_id)
	players.append(player)


func _listen() -> void:
	played.clear()
	players.clear()
	Audio.cue_played.connect(_record)


func _unlisten() -> void:
	if Audio.cue_played.is_connected(_record):
		Audio.cue_played.disconnect(_record)


func test_buses_exist_and_route_to_master() -> void:
	for bus in [&"Master", &"SFX", &"Ambience"]:
		check(AudioServer.get_bus_index(bus) >= 0, "bus %s exists" % bus)
	check_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"SFX")), &"Master", "SFX sends to Master")
	check_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Ambience")), &"Master", "Ambience sends to Master")


func test_every_required_cue_loads() -> void:
	for id in REQUIRED_CUES:
		var cue: SoundCue = Audio.cues.get(id)
		check(cue != null, "cue %s exists" % id)
		if cue == null:
			continue
		check(not cue.streams.is_empty(), "cue %s has sounds" % id)
		for s in cue.streams:
			check(s != null and s.get_length() > 0.05, "cue %s stream is real audio" % id)
		check(AudioServer.get_bus_index(cue.bus) >= 0, "cue %s bus %s exists" % [id, cue.bus])
	check_eq(Audio.cues[&"cave_ambience"].bus, &"Ambience", "ambience on Ambience bus")
	check_eq(Audio.cues[&"impact_stone"].bus, &"SFX", "impacts on SFX bus")


func test_loops_are_marked_looping() -> void:
	for id in [&"structure_rumble", &"cave_ambience"]:
		var s := Audio.cues[id].streams[0] as AudioStreamWAV
		check(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops" % id)


func test_events_trigger_expected_cues() -> void:
	_listen()
	var cases := [
		[func() -> void: Events.footstep.emit(Vector2.ZERO, false), &"footstep_walk"],
		[func() -> void: Events.footstep.emit(Vector2.ZERO, true), &"footstep_sprint"],
		[func() -> void: Events.tool_swung.emit(&"basic_pickaxe", Vector2.ZERO), &"pickaxe_swing"],
		[func() -> void: Events.tile_struck.emit(Vector2i(1, 1), &"soft", 1), &"impact_soft"],
		[func() -> void: Events.tile_struck.emit(Vector2i(1, 1), &"rubble", 1), &"impact_soft"],
		[func() -> void: Events.tile_struck.emit(Vector2i(1, 1), &"stone", 1), &"impact_stone"],
		[func() -> void: Events.tile_struck.emit(Vector2i(1, 1), &"hard", 2), &"impact_hard"],
		[func() -> void: Events.tile_struck.emit(Vector2i(1, 1), &"ore", 3), &"impact_ore"],
		[func() -> void: Events.tile_broken.emit(Vector2i(1, 1), &"stone"), &"terrain_break"],
		[func() -> void: Events.item_collected.emit(&"iron_ore", 1, Vector2.ZERO), &"resource_collect"],
		[func() -> void: Events.support_placed.emit(Vector2i(2, 2)), &"support_place"],
		[func() -> void: Events.support_removed.emit(Vector2i(2, 2)), &"support_remove"],
		[func() -> void: Events.prospect_reading.emit(true, Vector2.RIGHT), &"prospect_moderate"],
		[func() -> void: Events.prospect_reading.emit(false, Vector2.ZERO), &"prospect_negative"],
		[func() -> void: Events.player_damaged.emit(10.0, &"cave_in"), &"player_hurt"],
		[func() -> void: Events.tool_exhausted.emit(&"basic_pickaxe"), &"tool_exhausted"],
	]
	for c in cases:
		played.clear()
		players.clear()
		(c[0] as Callable).call()
		check_eq(played, [c[1]] as Array[StringName], "event plays %s" % c[1])
		if players.size() == 1:
			check(players[0].playing, "%s is actually playing" % c[1])
	played.clear()
	Events.tile_struck.emit(Vector2i(1, 1), &"none", 0)
	check(played.is_empty(), "impact category 'none' is silent")
	_unlisten()


func test_prospect_readings_rise_with_strength() -> void:
	_listen()
	var expected := [&"prospect_faint", &"prospect_moderate", &"prospect_strong"]
	for strength in [1, 2, 3]:
		played.clear()
		Audio._on_prospect_reading(true, Vector2.RIGHT, strength)
		check_eq(played, [expected[strength - 1]] as Array[StringName], "strength %d plays %s" % [strength, expected[strength - 1]])
	played.clear()
	Audio._on_prospect_reading(false, Vector2.ZERO, 0)
	check_eq(played, [&"prospect_negative"] as Array[StringName], "no ore plays the negative reading")
	check_eq(Audio.prospect_cue(true, 9), &"prospect_strong", "out-of-range strength clamps to strong")
	check_eq(Audio.prospect_cue(true), &"prospect_moderate", "missing strength plays moderate")
	_unlisten()
	var faint: SoundCue = Audio.cues[&"prospect_faint"]
	var moderate: SoundCue = Audio.cues[&"prospect_moderate"]
	var strong: SoundCue = Audio.cues[&"prospect_strong"]
	check(faint.volume_db < moderate.volume_db and moderate.volume_db < strong.volume_db, "louder as strength rises")
	var tops := []
	for cue in [faint, moderate, strong]:
		tops.append(_dominant_frequency(cue.streams[0] as AudioStreamWAV))
	check(tops[0] < tops[1] and tops[1] < tops[2], "higher as strength rises (last-note pitch %s)" % str(tops))


## Rough pitch of the final note: counts zero crossings over the last 40 % of the sound.
func _dominant_frequency(stream: AudioStreamWAV) -> float:
	var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(stream.resource_path))
	var data := wav.data
	var frames := data.size() / 2
	var from := int(frames * 0.6)
	var crossings := 0
	var prev := data.decode_s16(from * 2)
	for i in range(from + 1, frames):
		var v := data.decode_s16(i * 2)
		if (prev < 0) != (v < 0):
			crossings += 1
		prev = v
	return crossings / 2.0 / (float(frames - from) / wav.mix_rate)


func test_impacts_play_at_the_struck_cell() -> void:
	_listen()
	Events.tile_struck.emit(Vector2i(5, -3), &"stone", 1)
	_unlisten()
	check(players.size() == 1 and players[0] is AudioStreamPlayer2D, "impact is positional")
	if players.size() == 1 and players[0] is AudioStreamPlayer2D:
		check_eq((players[0] as AudioStreamPlayer2D).global_position, Grid.cell_to_world(Vector2i(5, -3)), "at cell centre")


func test_pitch_variation_and_variant_rotation() -> void:
	_listen()
	var pitches: Array[float] = []
	var streams: Array[AudioStream] = []
	for i in 24:
		var p := Audio.play(&"footstep_walk", Vector2.ZERO)
		pitches.append(p.pitch_scale)
		streams.append(p.stream)
	_unlisten()
	var v: float = Audio.cues[&"footstep_walk"].pitch_variation
	check(v > 0.0, "footsteps have pitch variation")
	var distinct := {}
	for p in pitches:
		check(p >= 1.0 - v - 0.0001 and p <= 1.0 + v + 0.0001, "pitch %.3f within ±%.2f" % [p, v])
		distinct[snappedf(p, 0.0001)] = true
	check(distinct.size() > 10, "pitches vary (%d distinct of 24)" % distinct.size())
	for i in range(1, streams.size()):
		check(streams[i] != streams[i - 1], "variant %d differs from previous" % i)
	for id in [&"impact_soft", &"impact_stone", &"impact_hard", &"impact_ore"]:
		check(Audio.cues[id].pitch_variation > 0.0, "%s has pitch variation" % id)


func test_max_instances_limits_overlap() -> void:
	var cue: SoundCue = Audio.cues[&"footstep_sprint"]
	for i in 10:
		Audio.play(&"footstep_sprint", Vector2.ZERO)
	var active := 0
	for c in Audio.get_children():
		if c.playing and c.get_meta(&"cue", &"") == &"footstep_sprint":
			active += 1
	check(active <= cue.max_instances, "at most %d footsteps at once (got %d)" % [cue.max_instances, active])
	check(active >= 1, "still playing")


func test_volume_control() -> void:
	var before := {}
	for bus in Audio.VOLUME_BUSES:
		before[bus] = Audio.get_volume(bus)
	Audio.set_volume(&"Master", 0.5, false)
	check_near(AudioServer.get_bus_volume_db(0), linear_to_db(0.5), 0.01, "master at 50% ≈ -6 dB")
	check(not AudioServer.is_bus_mute(0), "master not muted at 50%")
	Audio.set_volume(&"SFX", 0.0, false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "SFX muted at 0")
	Audio.set_volume(&"Ambience", 2.0, false)
	check_near(Audio.get_volume(&"Ambience"), 1.0, 0.0001, "clamped to 1")
	for bus in before:
		Audio.set_volume(bus, before[bus], false)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "SFX restored")


func test_collapse_rumble_starts_and_stops() -> void:
	_listen()
	var a: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	var b: Array[Vector2i] = [Vector2i(9, 9)]
	Events.collapse_warning.emit(a, 3.0)
	Events.collapse_warning.emit(b, 3.0)
	await get_tree().process_frame
	check(Audio.is_rumbling(), "rumble during warning")
	check_eq(played.count(&"structure_rumble"), 1, "overlapping warnings share one rumble")
	Events.collapse_cancelled.emit(a)
	check(Audio.is_rumbling(), "still rumbling while another warning is active")
	Events.collapse_happened.emit(b)
	check(played.has(&"cave_in"), "cave-in plays when collapse happens")
	check(not Audio.is_rumbling(), "rumble stops when last warning resolves")
	await get_tree().create_timer(Audio.RUMBLE_FADE + 0.2).timeout
	var rumble_player: Node = players[played.find(&"structure_rumble")]
	check(not rumble_player.playing, "rumble player faded out and stopped")
	_unlisten()


func test_rumble_swells_as_collapse_nears() -> void:
	var fresh: Array[Vector2i] = [Vector2i(40, 40)]
	Events.collapse_warning.emit(fresh, 3.0)
	var quiet := Audio.rumble_volume_db()
	Events.collapse_cancelled.emit(fresh)
	var due: Array[Vector2i] = [Vector2i(41, 41)]
	Events.collapse_warning.emit(due, 0.3)
	var loud := Audio.rumble_volume_db()
	Events.collapse_cancelled.emit(due)
	check(quiet < loud - 10.0, "rumble starts quiet (%.1f dB) and swells near the collapse (%.1f dB)" % [quiet, loud])
	check_near(quiet, Audio.RUMBLE_QUIET_DB, 1.0, "starts at the quiet level")


func test_rumble_safety_timeout() -> void:
	var cells: Array[Vector2i] = [Vector2i(4, 4)]
	Events.collapse_warning.emit(cells, 0.1)
	await get_tree().process_frame
	check(Audio.is_rumbling(), "rumbling")
	await get_tree().create_timer(1.3).timeout
	check(not Audio.is_rumbling(), "an unresolved warning stops rumbling after its time + 1 s")


func test_ambience_follows_world_kind() -> void:
	_listen()
	Audio.ambience_in_headless = true
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	check_eq(Audio.current_ambience(), &"", "the test hub is quiet")
	main.start_expedition(12345)
	await physics_frames(3)
	check_eq(Audio.current_ambience(), &"cave_ambience", "a cave plays cave ambience")
	await get_tree().create_timer(0.2).timeout
	check(played.has(&"cave_ambience"), "ambience started")
	var amb_player: Node = players[played.find(&"cave_ambience")] if played.has(&"cave_ambience") else null
	check(amb_player != null and amb_player.playing and amb_player.bus == &"Ambience", "ambience on Ambience bus")
	main.queue_free()
	await get_tree().process_frame
	check_eq(Audio.current_ambience(), &"", "ambience stops when the world closes")
	Events.expedition_started.emit(&"underground", 7)
	check_eq(Audio.current_ambience(), &"cave_ambience", "underground expedition plays ambience")
	Events.expedition_ended.emit(&"underground")
	check_eq(Audio.current_ambience(), &"", "leaving the expedition stops it")
	Audio.set_ambience_for_kind(&"surface")
	check_eq(Audio.current_ambience(), &"", "surface has no cave ambience")
	Audio.ambience_in_headless = false
	await get_tree().create_timer(Audio.AMBIENCE_FADE).timeout
	check(amb_player == null or not amb_player.playing, "ambience player faded out and stopped")
	_unlisten()


func test_volume_panel_in_pause_menu_drives_buses() -> void:
	var panel: VolumePanel = PauseMenu.volume
	check(panel != null and PauseMenu.is_ancestor_of(panel), "the sound sliders live in the pause menu")
	if panel != null:
		check_eq(panel.sliders.size(), 3, "master, effects and ambience sliders")
		var before := Audio.get_volume(&"Ambience")
		Audio.set_volume(&"Ambience", 0.3, false)
		check_near(panel.sliders[&"Ambience"].value, 30.0, 0.5, "slider follows set_volume")
		Audio.set_volume(&"Ambience", before, false)
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	check_eq(main.find_children("*", "VolumePanel", true, false).size(), 0, "no sound button on the HUD")
	main.queue_free()


func test_footsteps_play_when_rascal_walks() -> void:
	_listen()
	var map := TerrainMap.from_rows(PackedStringArray(["#######", "#.....#", "#..S..#", "#.....#", "#######"]),
		{ ".": &"floor", "#": &"stone", "S": &"floor" })
	map.metadata["spawn_cell"] = Vector2i(3, 2)
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(map, &"test")
	world.rascal.move_intent_override = Vector2.RIGHT
	await physics_frames(20)
	check(played.has(&"footstep_walk"), "walking plays footsteps")
	played.clear()
	world.rascal.move_intent_override = Vector2.LEFT
	world.rascal.sprint_override = true
	await physics_frames(20)
	check(played.has(&"footstep_sprint"), "sprinting plays sprint footsteps")
	played.clear()
	world.rascal.move_intent_override = Vector2.ZERO
	world.rascal.sprint_override = false
	await physics_frames(20)
	played.clear()
	await physics_frames(20)
	check(not played.has(&"footstep_walk") and not played.has(&"footstep_sprint"), "no footsteps standing still")
	_unlisten()
	world.queue_free()
