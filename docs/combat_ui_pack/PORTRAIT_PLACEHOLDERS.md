# Mystaria | Temporary character portraits

**Status: intentional placeholders, not final character art.** Stalker has deferred character design so Claude can proceed with UI implementation now. The four transparent question-mark textures occupy the intended portrait slots without establishing any character appearance.

## Asset mapping

| Character | Runtime (72 × 72) | Source (256 × 256) |
|---|---|---|
| Rascal | `runtime/portrait_rascal.png` | `source/portrait_rascal.png` |
| Kobold Runt | `runtime/portrait_kobold_runt.png` | `source/portrait_kobold_runt.png` |
| Kobold Miner | `runtime/portrait_kobold_miner.png` | `source/portrait_kobold_miner.png` |
| Kobold Hunter | `runtime/portrait_kobold_hunter.png` | `source/portrait_kobold_hunter.png` |

All four use the same ivory question mark on transparent RGBA. The different filenames are intentional: each is a stable character-specific asset ID ready for later replacement. The question mark is the sole temporary graphic, not a UI status indicator or a change to the character's identity.

## Godot integration

- Import runtime PNGs alongside the existing combat UI assets. Keep source PNGs outside the runtime tree.
- Assign the appropriate portrait to each character's existing portrait reference. For any additional character lacking art (including Kharak if applicable), reuse a question-mark texture as a fallback; no extra bespoke portrait is required for now.
- Keep the same portrait canvas, aspect ratio, mask, anchor, and hit region when final art arrives. Do not bake frames, text labels, status badges, or turn indicators into the portraits.
- Layer the portrait beneath the appropriate `ui_portrait_frame_party` or `ui_portrait_frame_enemy`; draw `ui_portrait_overlay_current` and status badges above it. Ensure the mark remains legible on both faction backings; a separate dark backing is acceptable where needed. Keep character names and gameplay state live.
- Verify all four portrait assignments, missing-art fallback, masking, faction frames, turn overlay and status badges in the running game. Check the original handoff for hotbar, bar-sizing, and button-state acceptance tests.

## Replacing the placeholders

Once Stalker approves a character's final artwork, replace that character's PNG pair using the same filenames and canvas sizes. Refresh its manifest metadata and reimport the runtime texture. Do not change IDs, resize the initiative row, or modify combat logic just to swap the art. Keep placeholders for all characters whose artwork remains unfinished.

## Scope and verification

This package contains 65 asset IDs: 61 previously supplied assets plus four temporary portraits, with 130 source/runtime PNGs. All original artwork files and existing previews are preserved; the previous HUD preview predates the question-mark portraits. The combined manifest and main handoff have been updated. Final character art, Godot import, in-engine visual checks, and reconciliation with the local `INTEGRATION_REPORT.md` remain outstanding. This is a texture delivery, not an implementation or gameplay change.
