class_name SoundCue
extends Resource
## One named sound event (e.g. "impact_stone"). Lives in res://audio/cues/<id>.tres and is loaded
## by the Audio autoload; the file name is the cue id. To replace a placeholder, either overwrite
## the referenced audio file with one of the same name, or point `streams` at new files here.

## Interchangeable variants. One is picked at random each time, never the same one twice in a row.
@export var streams: Array[AudioStream] = []
## Bus to play on: "SFX" (effects) or "Ambience".
@export var bus: StringName = &"SFX"
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Random volume offset, ± this many dB per play.
@export_range(0.0, 6.0, 0.1, "suffix:dB") var volume_variation_db: float = 0.0
## Random pitch scale, 1 ± this fraction per play (0.06 = ±6 %). Keeps repeats from sounding canned.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.0
## Positional cues pan and fade with their world position; others play flat (UI-like readings).
@export var positional: bool = true
## Most simultaneous plays of this cue; the oldest is cut off to make room.
@export_range(1, 16) var max_instances: int = 4
## Ignore triggers that arrive sooner than this after the previous one.
@export_range(0.0, 2.0, 0.01, "suffix:s") var min_interval: float = 0.0
