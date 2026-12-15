# Audio

Every sound is built from CC0 recordings or acoustic instrument samples (no synthesised blips).
Sources and licences: `LICENSES.md`. What each file sounds like and what it is made from:
`SOUND_AUDIT.md`. How each was cut and layered: `tools/build_natural_audio.py`.

## How it fits together

- **`autoload/audio.gd` (`Audio`)** listens to `Events` and plays cues. Gameplay code never calls
  it; it emits the event and the sound follows.
- **`cues/<id>.tres` (`SoundCue`)** describes one sound: its variant files, bus, volume, random
  pitch and volume spread, whether it is positional, how many may overlap, and a minimum gap.
  Edit these in the Godot inspector to tune the mix.
- **`sfx/`, `ambience/`** hold the WAV files the cues point at.
- **`volume_panel.gd` (`VolumePanel`)** is the "Sound" button at the bottom left of the HUD that opens
  Master / Effects / Ambience sliders. Settings are saved to `user://audio_settings.cfg`.

Buses (`default_bus_layout.tres`): **Master** (with a safety limiter at -0.5 dB) ← **SFX**
(all effects) and **Ambience** (background loops).

## Replacing a sound

Easiest: overwrite the WAV (or OGG) with a new file of the same name. Godot re-imports it and every
cue that uses it picks it up. To use a different file name, more or fewer variants, or a different
format, open the cue in `cues/` and edit its `streams` list. For a looping sound, set
**Loop Mode: Forward** in the Import dock (the three loops already do).

Record any new sound's source and licence in `LICENSES.md` and its line in `SOUND_AUDIT.md`. The
repository is public, so use audio whose licence allows redistribution (CC0 is simplest).

## Event → cue map

| Event | Cue | Notes |
|---|---|---|
| `footstep(pos, sprinting=false)` | `footstep_walk` | 4 variants, ±8 % pitch |
| `footstep(pos, sprinting=true)` | `footstep_sprint` | 4 variants, ±8 % pitch, heavier |
| `tool_swung` | `pickaxe_swing` | whoosh |
| `tile_struck` soft / rubble | `impact_soft` | dull thud, ±7 % pitch |
| `tile_struck` stone | `impact_stone` | sharp clack, ±6 % pitch |
| `tile_struck` hard | `impact_hard` | brighter ring, ±5 % pitch |
| `tile_struck` ore | `impact_ore` | clack plus a crystal chime, ±4 % pitch |
| `tile_struck` none | (silent) | |
| `tile_broken` | `terrain_break` | crack and crumble |
| `item_collected` | `resource_collect` | rising two-note chime |
| `support_placed` / `support_removed` | `support_place` / `support_remove` | wood knocks / creak |
| `prospect_reading` with ore | `prospect_faint` / `prospect_moderate` / `prospect_strong` | 1, 2 or 3 rising notes; louder (-12 / -7 / -2 dB) and higher (G5 / E6 / C7) as the signal strengthens. Picked by the optional third argument `strength` (1–3); without it, moderate |
| `prospect_reading` without ore | `prospect_negative` | low log drum and marimba |
| `collapse_warning` | `structure_rumble` (loop) | grinding rock, groans and pebbles; starts quiet (`Audio.RUMBLE_QUIET_DB`) and swells to the cue volume as the collapse comes due (`RUMBLE_RAMP_SECONDS`); plays until every warning is cancelled or collapses (safety stop after its time + 1 s) |
| `collapse_happened` | `cave_in` | at the centre of the collapsed cells |
| `player_damaged` | `player_hurt` | |
| `tool_exhausted` | `tool_exhausted` | dull clunk |
| `world_ready` / `expedition_started` | `cave_ambience` (loop) | underground and sandbox maps; fades out when the world closes or `expedition_ended` |

Impact categories map to cues in `Audio.IMPACT_CUES`; prospector strengths in `Audio.PROSPECT_CUES`; map kinds to ambience in
`Audio.AMBIENCE_BY_KIND`.
