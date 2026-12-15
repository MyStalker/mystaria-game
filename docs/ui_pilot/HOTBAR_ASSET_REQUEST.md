# Combat hotbar: asset request

**Delivered 2026-12-11 (combat UI pack 1.1) and integrated: see `docs/combat_ui_pack/INTEGRATION_REPORT.md`.**
Character portraits are question-mark placeholders until final art.

The tactical HUD now has a working hotbar: one window at the bottom centre with the action pips,
every action, the carried items and End Turn; the combat log sits bottom right. It runs on the pilot
art plus placeholders. These are the pieces still missing for a finished, icon-driven hotbar
(the common tactical-RPG layout, in Mystaria's own dark watercolor style).

Same conventions as the approved technical UI specification: transparent RGBA PNG, no baked text,
numbers, costs or grades, 4 px transparent padding at 1x (8 px at 2x), one canvas size per family so
every state lines up, sizes below are **display (1x) / source (2x)**.

## Needed (blocks the icon hotbar)

| # | Asset id(s) | Size | Notes |
|---|---|---|---|
| 1 | `ui_action_slot_{normal,hover,pressed,selected,disabled,focused}` | 64x64 / 128x128 | Blank square action slot, 6 states, **no star or icon baked in** (the pilot's icon button has a star in the middle, so it can't hold an icon). Same body position in every state. |
| 2 | `icon_action_quick_attack`, `icon_action_full_attack`, `icon_action_dash`, `icon_action_double_dash`, `icon_action_half_parry`, `icon_action_full_parry`, `icon_action_support`, `icon_action_capture` | 48x48 / 96x96 | Functional icon family: clear light silhouette that reads on the dark slot. Full Attack / Double Dash / Full Parry should read as the "bigger" version of their pair. |
| 3 | `icon_action_end_turn`, `icon_action_cancel` | 48x48 / 96x96 | Same family. |
| 4 | `ui_pip_action_{full,empty,preview}` | 32x32 / 64x64 | The two action points. "preview" is the state shown while hovering an action that would spend it (a static look, so it also works with reduced effects). |
| 5 | `ui_pip_offensive_{full,empty,preview}` | 32x32 / 64x64 | The separate offensive-attack marker; must be a different shape from the action pip, not only a different colour. |
| 6 | `ui_cost_pip_small` | 16x16 / 32x32 | Tiny cost marker drawn on each action slot (one per action it costs). |
| 7 | `ui_button_end_turn_{normal,hover,pressed,disabled,focused}` | 96x96 / 192x192 | Large round End Turn button, 5 states, no text (the label and key stay live). |

## Needed for the initiative row (top)

| # | Asset id(s) | Size | Notes |
|---|---|---|---|
| 8 | `ui_portrait_frame_party`, `ui_portrait_frame_enemy` | 72x72 / 144x144 | Frames around initiative portraits; party vs enemy readable by shape or trim, not colour alone. |
| 9 | `ui_portrait_overlay_current` | 72x72 / 144x144 | Whose turn it is (gold, static). |
| 10 | `ui_badge_state_{incapacitated,dead,knocked_out,captured}` | 24x24 / 48x48 | Status badges on portraits (today: ↓ ✕ KO ⛓ text). |
| 11 | `portrait_rascal`, `portrait_kobold_runt`, `portrait_kobold_miner`, `portrait_kobold_hunter` | 72x72 / 256x256 | Initiative portraits (character art, your call on style and anatomy). |

## Item icons the hotbar shows today

Only the Boughsteel pickaxe and iron ore have art; everything else shows a lettered placeholder.
Most visible in combat and the pack (80x80 / 256x256, natural colours, no grade or text):
`item_rope`, `item_wooden_support`, `item_sword`, `item_basic_pickaxe`, `item_prospector`,
`item_trufula_root`, `item_coal`, `item_adamantite_ore`.

## Nice to have (not blocking)

- `ui_hotbar_divider_vertical` (8x96 / 16x192): the line between actions, items and End Turn
  (today a thin gold line is drawn).
- `icon_log_d20` (24x24 / 48x48): marks dice rolls in the combat log.
- `ui_hit_chance_plate` (64x32 / 128x64): backing plate for the "55%" hit chance over a target.

## Fixes to the existing pilot art (found in engine)

- `ui_bar_frame_gold` only has its **top rim**; the bottom edge was lost in extraction. The game
  now mirrors the top rim to close the bar, but a full frame would look better.
- Bar fills vary from 12 to 25 px tall inside a 20 px frame; one common height would line them up.
- See `INTEGRATION_REPORT.md` for the button-state and slot-overlay alignment notes.
