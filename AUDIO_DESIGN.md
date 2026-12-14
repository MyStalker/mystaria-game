# Vertical slice audio and music design
Approved author direction, 2026-12-11. Game-specific, not shared canon. Extend the existing event-driven audio foundation described in audio/README.md; no replacement architecture. No implementation or listening verification claimed.

## Soundtrack
12 core tracks plus one optional arrangement. Stable IDs; names/durations are planning targets, not final composition approvals.
| ID | Context | Minutes | Priority |
|---|---|---|---|
| MUS-001 | Briarreach town | 3–4 | P1 |
| MUS-002 | Sunday Plenty Day | 2–3 | P1 |
| MUS-003 | Crafting I | 3–4 | P1 |
| MUS-004 | Adventure I | 4–5 | P1 |
| MUS-005 | Underground exploration | 4–5 | P1 |
| MUS-006 | Dangerous combat | 3–4 | P1 |
| MUS-007 | Kharak variation (optional) | 3–4 | P2 |
| MUS-008 | Crafting II | 3–4 | P1 |
| MUS-009 | Crafting III | 3–4 | P1 |
| MUS-010 | Adventure II | 4–5 | P1 |
| MUS-011 | Adventure III | 4–5 | P1 |
| MUS-012 | Shared shop/home | 3–4 | P1 |
| MUS-013 | Title/main theme | 3–5 | P1, first composition priority |
Title theme is especially important: bedrock of marketing and representative of the entire game. Proposed creative approach: memorable original motif, reusable in town, festival, home, adventure, combat and trailer arrangements; no additional mandatory compositions. Preserve editable melody/MIDI, stems, masters and provenance where available. Human creative contribution and rights review particularly important for title and marketing. Exact instrumentation, melodies, tool and provider not yet approved.

## Music Director
Approved lightweight semi-dynamic approach: existing audio singleton/event architecture; add music bus and two playback channels with approximately 2-second crossfade. Track remembers playback position within session, resume rather than restart; loop naturally, reset on relaunch. Ordinary town / Sunday festival / active crafting / exploration / shop-home / title contexts. Menus and dialogue do not interrupt. Combat generally changes music when at least one engaged enemy is higher level than Rascal (proposed precise trigger); weaker/equal enemies and Flow Mode retain context music. Kharak use combat or optional variation (boss override proposed). Once dangerous combat music starts, retain until encounter ends; ~5-second post-combat grace to avoid rapid switches. Optional exploration silence 30–60 seconds after full track; ambience persists. No elaborate stems-based adaptive system.
Proposed extension for expanded catalogue: crafting and adventure shuffled playlists without immediate repeat, remembering track and position; underground theme can enter exploration pool as appropriate (exact weighting and context precedence pending). Shop/home same track; crafting overrides home; title only title screen. Timing/transition tuning in playtest. Save persistence not required. Test rapid transitions, menus, consecutive encounters, loop and resume, Sunday, shop/home and crafting; no abrupt restarts or stacked streams.

## SFX checklist
Stable family IDs; numbered entries follow listed order; each cue may share a source. Existing placeholders recorded in audio/README.md, not final. P0 core feedback and music director; P1 polished ambience/UI/narrative and six original plus six added tracks; P2 extra variants, optional boss arrangement and vocalizations. Conditional cues only where corresponding gameplay is implemented.
- AUD-MOV-001–004: walking*, sprinting*, wooden platform, water footsteps.
- AUD-MIN-001–012: pickaxe swing*, soft impact*, stone impact*, hard impact*, ore impact*, break/crumble*, resource collect*, support place/remove*, prospector readings*, structure warning*, cave-in*, exhausted tool*.
- AUD-CBT-001–015: light swing, heavy swing, hit, armor impact, shield block, parry, ranged release, projectile impact, player hurt*, enemy hurt, incapacitation, rope restraint, combat initiation, enemy escape, victory.
- AUD-MAG-001–015: water preparation, projectile, impact, large splash, implement refill, manipulation, ice formation, break, melt, steam, Shimmer deposit, retrieval, Guard activation, impact, depletion.
- AUD-SMH-001–017: furnace loop, bellows, fuel, ash/debris if retained, crucible handling, pouring, casting completion, light hammer, heavy hammer, chisel, tongs, repositioning, quench, cracking/failure, assembly, completion, transmutation if implemented. Smelting/assembly interaction artwork and cues subject to final minigame design.
- AUD-UI-001–014: selection, window open/close, item pickup/place, equipment, invalid action, silver transaction, page turn, quest accepted, quest complete, level, profession advancement, achievement, dialogue blip, notification.
- AUD-SUR-001–009: eat, drink, potion, refill, heal, mana restore, toxicity, bedroll, sleep/day transition.
- AUD-ENV-001–008: cave ambience*, canopy wind/leaves, forest wildlife, running water, market, workshop, wooden creaks, Plenty Day festivities.
- AUD-NAR-001–004: steak disappearance, Dewbell bloom, Brine milestone, hug cue.
* Existing placeholder documented, not auditioned or final. Reuse whooshes, metal impacts, splashes, steam hiss, creaks, chimes, paper and crumbling rock across related cues. Keep critical warnings distinguishable. No full voice acting. Estimate 35–50 SFX masters, 4–7 ambience loops, plus derivatives and music; revise after inventory.

## Production and integration
Keep existing audio/cues/*.tres, audio/sfx, audio/ambience; add audio/music. Stable semantic snake_case filenames. Source WAV 48 kHz/24 bit; runtime WAV or Ogg for SFX, Ogg for music; mono positional and stereo music/broad ambience; clean loops, 2–4 variants where useful. Reuse cue pitch/volume randomization, overlap limits, positional audio, event bus and saved settings. Add Music and Interface buses/sliders to Master/Effects/Ambience; default mix provisional. Claude owns deterministic processing and integration; Quill directs and tracks assets; Stalker approves. Record source, provider/model, generation date, license/plan, prompts, human edits and validation status; no unlicensed assets. Do not overwrite finished audio using placeholder generator. Title theme first, then town/Plenty Day/home, crafting/exploration/combat, missing SFX and final mix. Music/SFX generation tools are not selected yet. No implementation claimed.


## Current composition approval register

The initial 12-track composition table above remains the original design target. Current Suno-generation approvals, playlist inventory, exact clip references, outstanding creative work and production-readiness checklist are maintained separately in [MUSIC_PRODUCTION_LOG.md](MUSIC_PRODUCTION_LOG.md). Use that log for the live production ledger; do not infer a completion percentage from playlist count alone. Creative approval does not mean a recording is downloaded, rights-cleared, technically prepared or integrated.

Latest status recorded 2026-12-13:
- Approved short cues: understated minor-combat victory (*Small Victory*) and quest completion (*Mystaria Quest Complete*).
- Approved exploration: *Paths Beyond the Horizon* (surface exploration) and *Moonlit Footsteps* (nighttime exploration / stealth).
- Approved character defeat songs: Huntress, Runt and Miner.
- Still open: Emotional Story Theme and a distinct Suspense & Danger Theme. Nighttime stealth music is not a substitute for the latter.
- Suno playlist: 23 entries after adding *Moonlit Footsteps*.

The earlier conversational estimate of 26 core tracks is not verified by this document and must not be treated as authoritative. Reconcile the original 12-track plan against the approved recordings before reporting a definitive completion count.
