class_name CraftAudio
## Placeholder sound for crafting. Cues are ordinary SoundCue resources played by the Audio
## autoload; crafting folders register theirs here so nobody edits res://audio/.
##
##     CraftAudio.register_cues("res://features/crafting/minigames/smelting/cues/")
##     CraftAudio.play(&"bellows_pump")

## Headless runs (automated tests, scripted players) stay silent so no sound is still playing
## when the test runner quits. Tests that check sounds set this to true.
static var play_in_headless: bool = false

static var _registered_dirs: Dictionary = {}


## Registers every SoundCue .tres in a folder. The file name is the cue id. Safe to call often.
static func register_cues(dir: String) -> void:
	if _registered_dirs.has(dir):
		return
	_registered_dirs[dir] = true
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tres"):
			continue
		var cue := load(dir.path_join(file)) as SoundCue
		if cue != null:
			Audio.cues[StringName(file.get_basename())] = cue


## Plays a cue if it exists; silently does nothing otherwise. `pitch` scales the cue's own pitch
## (below 1 is deeper: heavy Adamantite work).
static func play(cue_id: StringName, pitch: float = 1.0) -> void:
	if not play_in_headless and DisplayServer.get_name() == "headless":
		return
	var cue: SoundCue = Audio.cues.get(cue_id)
	if cue != null and not cue.streams.is_empty():
		var player := Audio.play(cue_id)
		if player != null and not is_equal_approx(pitch, 1.0):
			player.pitch_scale *= pitch
