# UI pilot asset pack (stored for later integration)

The approved Group A + B UI pilot pack, committed so it's ready when the UI work starts. **Nothing in the
game uses these files yet.** No scenes, scripts, theme or `project.godot` settings were changed.

## What is here

| Path | Contents |
|---|---|
| `assets/ui/` | 107 runtime UI textures: frames, ivory panel, slots and overlays, grade ribbons, badges, buttons/tabs/checkbox/toggle (six states), resource bar track/frame/fills/sprint overlay, effects and ornaments |
| `assets/items/` | 2 runtime item icons, 80×80: `item_boughsteel_pickaxe_q1.png` (bare branch shaft revision), `item_iron_ore.png` |
| `docs/ui_pilot/manifest.json` | The pack's asset index (109 entries). `path` matches the files under `assets/` |
| `docs/ui_pilot/PACK_README.md` | The pack's own README |
| `docs/ui_pilot/documentation/CLAUDE_HANDOFF.md` | **The integration prompt.** Read this first when the UI work begins |
| `docs/ui_pilot/documentation/` | The Group A / Group B manifests and notes from earlier deliveries |

All 109 runtime PNGs were checked against the manifest on commit: every file present, RGBA, dimensions
matching `runtime_px`. Nothing else was validated (alpha fringes, nine-slice margins, state geometry and
in-engine appearance are still open, per the handoff).

## What is deliberately not here

By author decision (2026-12-11), only runtime art goes in this public repository. These stay private with
the author, and the manifest's `source_archive_path` entries point into that private pack:

- `source/`: the 2× normalized masters
- `originals/`: the unmodified Group B source sheets and the superseded bandaged pickaxe
- `references/`: the approved inventory, component sheet and B01 state layout references
- `documentation/supplement_preview.png`

## Notes for whoever integrates it

- Godot imports these with the project's default (pixel-art) filtering. The handoff asks for linear filtering
  scoped to UI only. Set that on the UI theme/controls, not globally.
- The handoff also asks for the 1920×1080 base viewport, Alegreya and Source Sans 3 fonts (OFL, licenses
  bundled), a shared Theme and an inventory/controls preview first. See `CLAUDE_HANDOFF.md`.
