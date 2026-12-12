# Combat UI pack 1.1: integration report

Integration of the combat UI + inventory incremental pack (`CLAUDE_HANDOFF.md`,
`PORTRAIT_PLACEHOLDERS.md`, `INVENTORY_HANDOFF.md`, `manifest.json` in this folder) on the final
combined branch (`claude/project-thread-o855k8`: combined build + UI pilot + PRs 27 to 31).

Status: **in-engine checked** with Godot 4.7.2 (Compatibility renderer on a software rasteriser,
Linux) at 1280x720, 1920x1080 and 2560x1440. Not yet checked on Stalker's hardware.

## Where the runtime textures went

Only `runtime/` PNGs were imported (lossless, no mipmaps, linear filtering on UI nodes only; the
world keeps nearest). `source/`, `originals/` and `review/` stay out of the repository.

| Family | Folder | Notes |
|---|---|---|
| Action slots, pips, cost pip, End Turn, divider, hit plate | `assets/ui/hotbar/` | new family folder, found by `UiTheme.tex(id)` |
| Action symbols, d20 log mark | `assets/ui/icons/actions/` | |
| Resource symbols | `assets/ui/icons/resources/` | |
| Portrait frames, current-turn overlay, state badges | `assets/ui/initiative/` | |
| Question-mark portraits | `assets/portraits/portrait_<id>.png` | stable ids, see below |
| Bars (frame, track, six fills, sprint) | `assets/ui/bars/` | replace the pilot bars in place; `ui_bar_fill_shimmer_guard` is replaced by `ui_bar_fill_shimmer` |
| Inventory icons (8) | `assets/items/item_<id>.png` | resolve by convention; iron ore and Boughsteel pickaxe untouched |

## What uses them

- **Hotbar** (`features/combat/combat_hud.gd`, `ui/components/ui_action_slot.gd`): every action is a
  64x64 slot (six states, one shared canvas, fixed 64x64 hit region) with its 48x48 symbol centred,
  one `ui_cost_pip_small` per action it costs (live, from the rules: Capture shows 2), and the live
  name underneath. Tooltips carry the cost and why an action is unavailable. A Cancel slot (Esc /
  right click) drops the selected action. Disabled dims both the slot and the symbol.
- **Pips**: two blue `ui_pip_action_*` diamonds and the red `ui_pip_offensive_*` sunburst. Hovering
  or selecting an action switches the pips it would spend to the static *preview* look (no
  animation, so reduced effects are fine). The old sparkle animation is gone.
- **End Turn**: the round 96x96 button in five states. The painted hourglass is the button; the
  separate `icon_action_end_turn` is not drawn over it. "End Turn (Space)" stays live text.
- **Dividers**: the fixed 8x96 `ui_hotbar_divider_vertical`, never stretched.
- **Initiative row** (`ui/components/ui_initiative_portrait.gd`): dark backing → portrait →
  party / enemy frame → gold current-turn overlay → state badge (incapacitated, dead, knocked out,
  captured) in the bottom-right corner. Name and HP stay live text under each portrait. Hover still
  highlights the combatant, click still centres the camera.
- **Combat log**: lines with a d20 roll start with `icon_log_d20`; numbers stay live text.
- **Hit chance**: the "55%" over a target sits on `ui_hit_chance_plate`.
- **Vitals** (`features/survival/survival_hud.gd`, `ui/components/ui_resource_bar.gd`): the
  minimalist bars, drawn track → clipped fill → sprint overlay → frame, 3-sliced (12 px ends keep
  their shape, only the middle stretches), the fill clipped at the real ratio and never squashed.
  The HUD shows the small symbol and the live number; the resource name is the tooltip. Health
  switches to the purple Shimmer fill and symbol while the Shimmer Guard is active, as before. The
  sprint reserve is now the full-height translucent overlay over mana (was a thin strip).
- **Item icons**: hotbar, pack window, Shimmer slots and tooltips (all through `UiTheme.item_icon`),
  and the prospector's ore symbols over Rascal's head.
- **UI preview** (F10 > Actions > Interface): a new top section shows every new piece in every
  state, all portraits with badges and the missing-art fallback, the log mark, the hit plate and
  the eight item icons.

## Question-mark portraits

| Character | Asset id | Where it is set |
|---|---|---|
| Rascal | `portrait_rascal` | hero combatant (`CombatHud.portrait_id_for`) |
| Kobold runt | `portrait_kobold_runt` | `data/combat/enemies/runt.tres` → `portrait` |
| Kobold miner | `portrait_kobold_miner` | `data/combat/enemies/miner.tres` |
| Kobold hunter | `portrait_kobold_hunter` | `data/combat/enemies/hunter.tres` |
| Kharak leader | none yet | falls back to a question mark (`UiTheme.portrait`) |

`EnemyDef.portrait` is a new data field (asset id). To swap in final art: replace
`assets/portraits/portrait_<id>.png` with a 72x72 PNG of the same name and let Godot reimport.
No layout, id or code change is needed. A character without its own file falls back to
`portrait_rascal` (party) or `portrait_kobold_runt` (hostile), so once the runt gets real art,
give Kharak its own `portrait_kharak` file and set it in `kharak.tres`.

## Alignment issues (from the UI pilot report), re-checked

Measured on the alpha of the imported files, and looked at in engine.

| Issue | Now |
|---|---|
| New combat slot states jump | **No**: all six `ui_action_slot_*` share body 4..60 x 4..60. |
| End Turn states | Within 1 to 2 px (rough painted rim on a round button); not visible in engine. |
| Portrait frames / overlay | Party 5..68, enemy 4..68, overlay 5..67: lined up within 1 px. |
| Bar fills differ in height (pilot 3) | **Fixed**: every fill has the same 20 px interior. |
| Bar frame missing its bottom rim (pilot 3b) | **Fixed**: the new frame is closed; the mirroring workaround is removed. |
| Pilot primary / secondary / icon button states jump 4 to 7 px (pilot 1) | **Still there** (old pilot art, not part of this pack). Visible on the menu buttons, not in combat. |
| Pilot inventory slot overlays 2 to 5 px off the base (pilot 2) | **Still there** (old pilot art). Visible on pack window focus / selection. |
| Primary "selected" star over the label, toggle in one piece, unpadded effects (pilot 4 to 6) | Still there; not used in combat. |

## Acceptance checks run

- `tests/unit/test_combat_ui_pack.gd` (new, passes): every runtime id resolves at its size; the
  four portrait ids and the missing-art fallback; slot state logic and fixed hit region; bar clip
  at 0 / 50 / 100 %; in a real tactical fight: icons and live costs on every slot, the round End
  Turn, Cancel, two divider textures, Rascal and runt portrait ids in the row, exactly one
  current-turn overlay, the incapacitated badge following state, preview pips while hovering a
  two-action command, d20 lines in the log.
- Screenshots of the tactical HUD at 1280x720, 1920x1080 and 2560x1440, and of the preview, checked
  by eye: no clipping or overlap (the hotbar was narrowed and moved left so it clears the combat log
  at every size), labels readable down to 720p (about 9 px there: legible, small).
- Grayscale check of the pips: full / preview / empty are distinct for the offensive sunburst;
  for the action diamond, **preview and empty are close in grayscale** (both dark centres, preview
  slightly darker). A lighter rim or a different interior on one of them would help.
- Item icons at the prospector's 14 px: iron, Adamantite and Trufula read well; **coal is low
  contrast on dark ground** at that size (readable, but the weakest). Worth a dedicated symbol pass
  later; no scan mechanics changed.

## Not done / open

- Final character portraits (deferred by design).
- Performance on real hardware (software renderer numbers mean nothing).
- No game-wide UI / text scale setting yet (the preview has a slider).
- Old pilot button / slot-overlay alignment (above) needs corrected art; not touched here.
