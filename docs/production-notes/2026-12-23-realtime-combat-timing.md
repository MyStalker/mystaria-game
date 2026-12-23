# Real-time combat timing — 2026-12-23

Status: Stalker approved provisional weapon timing target for current real-time combat development. Implementation and playtest pending verification in the active real-time beta. This is game-specific experimental tuning, not a change to shared tabletop canon or a broad replacement of the existing tactical design.

## Approved provisional baseline — standard sword light swing (Profile B)

| Phase | Duration | Elapsed end | Equivalent frames at 60 FPS |
| --- | ---: | ---: | ---: |
| Windup | 350 ms | 350 ms | 21 |
| Active damage | 100 ms | 450 ms | 6 |
| Recovery | 300 ms | 750 ms | 18 |
| Complete unmodified cycle | 750 ms | 750 ms | 45 |

- Apply this first to ordinary sword light attacks in the active real-time prototype; preserve damage, progression, weapon identities, geometry and all unrelated mechanics. Other weapon families, heavy attacks, spells, and movement/dodge mechanics are not assigned these values by this decision.
- The first damage opportunity is at 350 ms; damage is possible during the following 100 ms. Avoid repeated damage from a single swing hitting the same target unless the move explicitly supports multiple hits. Recovery ends at 750 ms. No new combo or dodge cancel window is approved yet.
- These are elapsed-time durations, independent of render frame rate. Keep phase and cancel settings individually tunable. Existing animation and input behavior should be reconciled in the active build, not guessed from unrelated legacy code.
- Playtest against a stationary target, moving target, empty swing, attacks during recovery, and a low-frame-rate fixture; verify first hit, active interval, and full recovery. Do not claim implementation until the active build's actual configuration and behavior are confirmed.

## Reference and reason for change

The connected main branch's legacy overworld/tactical implementation has a 225 ms swing (damage resolves at the end) and 250 ms rooted recovery: 475 ms total; see `data/items/sword.tres` and `features/combat/combat_feature.gd`. This is not verified as the active real-time beta's timing.

Elden Ring's one-handed Longsword first light attack (animation `a023_030000`, patch 1.17.3, 30 FPS animation data) reports hitbox frames 14–16, attack cancel frame 18, dodge cancel frame 25, and movement cancel frame 30. Source: https://github.com/AtomechLLC/game-animation-library/blob/main/frame-data/elden-ring.json. Use as pacing research, not a target for copying its combat system. Mystaria's selected original Profile B is intermediate: 350 ms windup, 100 ms active, 300 ms recovery.

## Open design questions

Stalker is considering replacing step dodges with traditional rolls, with Space as the combat roll action while retaining exploration jumping and combat jumps to avoid ground attacks. Exact binding, roll timing, distance, invulnerability, jump interaction, and guard/dodge cancel rules remain unapproved. Do not implement changes to dodge or jump on the strength of this note.

## Integration status

The connected repository's main branch still exposes the older tactical sword implementation; a step-dodge implementation was not located there. No runtime files modified. Locate the active real-time beta checkout/branch and integrate the approved timing there, then verify in-game and update this record.

### December 23 source verification and isolated timer trial

Read-only inspection of the local 0.03 cave-water source (`b0850b0`), aquifer-ice (`e904419`) and trench-overflow (`f6262ff`) confirms that the real-time sword uses `Source/features/realtime_combat/realtime_combat_kit.gd`, rather than the legacy tactical/overworld timers above. In the gunplay sword mode the first light attack has windup 16/30 s (533.3 ms), active end 20/30 s (666.7 ms), full end 31/30 s (1,033.3 ms). The approved 750 ms Profile B is therefore **27.4% shorter** than the actual current unchained first light swing; it is not slower than that prototype. Existing first chain permission is 23/30 s and dodge cancel is 27/30 s.

An isolated Godot 4.8 script-only trial used the exact kit blob `ccaa6b2072a126d8f61f08922f59f9d6a9c86cb0` and changed only the first light attack's start, active end and full end constants. No source checkout, deployed build, save, damage, weapon, other combo timings or bindings were changed.

| Simulation step rate | First active sample | Last active sample | Unchained move ends |
| --- | ---: | ---: | ---: |
| 60 Hz | 350.0 ms | 450.0 ms | 750.0 ms |
| 30 Hz | 366.7 ms | 433.3 ms | 766.7 ms |
| 120 Hz | 350.0 ms | 441.7 ms | 758.3 ms |

These are samples of the kit's timer, **not** native combat or rendering measurements. Render FPS and physics tick rate are distinct. Floating-point boundary behavior and a synthetic oversized variable-delta step that skips the entire active window merit checking during integration. The existing feature uses a per-swing target set and tests line of sight and elevation. Verify stationary/moving targets, empty swing, held attack, guard, dodge and frame hitches through the actual playtest entry point before accepting a live patch. An earlier chain/dodge cancel setting must not be silently invented: with a shorter full duration, old cancel offsets may fall after the new end. Damage remains simulation-owned; art follows the 350/450/750 ms event markers. Continue the 45-degree animation and skeletal rig separately.

**Status:** source configuration verified, isolated timer proof complete; production integration and native gameplay acceptance remain pending.
