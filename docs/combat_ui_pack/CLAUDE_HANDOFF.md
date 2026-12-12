# Mystaria | Combat UI and inventory art integration handoff

Date: 2026-12-11. **Texture-level delivery complete for all requested asset IDs, with temporary question-mark portraits; engine integration untested.** No code, gameplay data or GitHub files changed. Final character portrait artwork intentionally deferred by Stalker pending character design. Use the supplied placeholders now; see `PORTRAIT_PLACEHOLDERS.md`.

## Contents and validation

65 stable asset IDs, each with a source and runtime RGBA PNG (130 PNG exports). All 50 IDs from the original combat request (four use temporary question marks) plus 15 resource bar/symbol assets. Existing 61 source/runtime pairs were preserved byte-for-byte and revalidated against the manifest; eight placeholder PNGs were added and checked for dimensions, RGBA mode, nonempty alpha and checksums. All eight inventory source/runtime pairs are byte-identical to the supplied approved inventory pack, with checksums reverified. Original approved sheets and individual inventory originals are retained under `originals/`; do not import those into the running game. `manifest.json` records per-file dimensions, alpha bounds and SHA-256, source provenance, and the bar composition contract. Review dark/light contact sheets and `review/hud_composition.png` (offline compositing at 1x, not a Godot screenshot). `references/CLAUDE_ORIGINAL_REQUEST.md` preserves exact original scope. `references/INVENTORY_HANDOFF.md` includes item mappings and migration caveats. All PNG exports inspected for mode, dimensions, nonempty alpha, checksum and appropriate padding; visual review on light and dark backgrounds and in a sample composite completed. No performance or engine behavior verified.

| Family | Count | Runtime / source px |
|---|---:|---|
| Action slots, normal/hover/pressed/selected/disabled/focused | 6 | 64×64 / 128×128 |
| Action symbols including End Turn and Cancel | 10 | 48×48 / 96×96 |
| Action and offensive pips, three states each | 6 | 32×32 / 64×64 |
| Small cost pip | 1 | 16×16 / 32×32 |
| Round End Turn buttons, five states | 5 | 96×96 / 192×192 |
| Initiative party/enemy frames and current-turn overlay | 3 | 72×72 / 144×144 |
| Temporary initiative portraits | 4 | 72×72 / 256×256 |
| State badges | 4 | 24×24 / 48×48 |
| Vertical divider | 1 | 8×96 / 16×192 |
| d20 log icon | 1 | 24×24 / 48×48 |
| Hit chance plate | 1 | 64×32 / 128×64 |
| Inventory item icons | 8 | 80×80 / 256×256 |
| Modular bar frame, track, six fills, sprint overlay | 9 | 256×24 / 512×48 |
| Resource symbols | 6 | 24×24 / 48×48 |

## Integration order

1. Inspect the local tree and existing UI theme/texture references. Copy `runtime/` files into existing UI and item directories grouped by family as appropriate; preserve filenames, use manifest IDs, and map names to existing code rather than duplicate definitions. `source/` stays outside the runtime tree for higher-DPI use. Import lossless RGBA, linear filtering for UI only. Use native logical sizes or responsive container sizing; no gameplay changes or world texture filtering changes. Normal, hover, pressed, selected, disabled, focused states are aligned to common canvas/pivot (0.5,0.5). Keep the hit region fixed regardless of rough painted edges. No glow animation required.
2. Place 48 px symbols centered in 64 px slots. Use existing action costs and live labels/tooltips, dynamic cost pips, and disable icon modulation along with disabled slot. Do not bake labels, costs, keybinds, counts or grades. The round End Turn buttons already contain the approved painted hourglass; do not draw `icon_action_end_turn` over it again. The separate icon remains available for other contexts. Static ivory focus ring differs from gold hover. Action pips are blue diamond, offensive pips red sunburst. Both preview interiors darkened in processing to communicate spending; empty and preview must stay readable without animation.
3. Use bannerless party/enemy frames with same 72 px canvas. Party backing is ivory; enemy backing dark charcoal. Both centers are transparent so a portrait can sit below the frame. Use the supplied `portrait_*` question-mark runtime PNGs beneath the corresponding frames until approved character artwork arrives; do not import rejected framed portraits. Ensure the symbol is readable against both party and enemy backing colors; use a separate dark backing if needed. See `PORTRAIT_PLACEHOLDERS.md`. Overlay gold current-turn frame above base; badges on top in corner; keep portrait mask independent. Different silhouettes convey faction without color alone. The sample HUD uses simple backing colors only for offline review.
4. Apply inventory assets to existing data-driven definitions; see inventory handoff for rope and legacy material migration caveats. Keep Boughsteel pickaxe and iron ore untouched, not included here. Do not silently rename legacy copper/ruby resources or alter saves. Reuse icons in hotbar, pack, inspection.
5. Use the divider as a single fixed narrow texture; standard 4 px side padding is impossible on an 8 px canvas, so this one has 1 px side and 4 px top/bottom padding at 1x. Shaft adapted to aspect, diamond caps preserved. Use d20 and hit plate with live dice/hit-chance data. No numbers baked.

## Minimalist resource bars (supersedes ornate pilot artwork)

Stalker approved small symbols and live numeric values, not visible resource names in the ordinary HUD. Keep resource names in accessible labels and tooltips. Replace ornate resources with separate quiet textures, no stars/leaves/glows/big icon medallions. `ui_bar_frame_gold` has a complete gold rim (upper and lower), `ui_bar_track_dark` is the separate dark track. All six fill files use exactly the same 512×48 source / 256×24 runtime canvas, 40 px source / 20 px runtime interior. Nominal frame thickness 2 logical px to preserve the 20 px interior; no extra external padding for these scalable textures. Source artwork pigments sampled from approved sheets and normalized into a common mask, with reconstructed symmetric rim. `ui_bar_overlay_sprint` is a reconstructed subtle translucent neutral overlay; use over mana only per existing sprint reserve behavior. Working stamina remains contextual for crafting. Shimmer is purple; mana blue, health red, hydration cyan, nourishment amber, working stamina green. Keep current rules for Shimmer Guard/HP switching and do not create any new resource or change resource semantics. Hydration leaf symbol retained from approved E02; no gameplay meaning change.

Draw order track → clipped resource fill → clipped sprint reserve overlay when applicable → frame → live symbol and number. Horizontally clip at real resource ratio, never scale a partial fill or use pre-rendered percentages. Preserve rounded mask at full width; at 0% show only track and frame. For variable width, stretch only middle area; keep 12 logical px ends (24 source texels) and 24 px nominal height. Symbol uses approximately 12–16 visible logical px (24×24 padded runtime canvas); numeric text remains live. Map new IDs to existing pilot bar references as needed rather than assuming all old filenames are identical.

## Acceptance tests / remaining blockers

- Check Godot import and actual HUD at 1920×1080, lower resolutions and UI/text scaling; compare 0/partial/full bars and all focus/hover/pressed/selected/disabled states, contrast, clipping, overlap and hit regions. Verify both pips distinguish full, preview, empty under reduced effects and grayscale. Verify initiative overlay aperture and badge positions with actual character portraits once available.
- `INTEGRATION_REPORT.md` could not be found at the main-branch root (404; filename search returned no results). Its original pilot button-state and slot-overlay issues were therefore not available to inspect. New combat slot and round button states are normalized; unrelated preexisting pilot buttons/overlays were not modified. Claude must reconcile the local report and existing texture paths; no broad old-pilot replacement is authorized by this incremental delivery.
- Four final character portraits remain deferred: `portrait_rascal`, `portrait_kobold_runt`, `portrait_kobold_miner`, `portrait_kobold_hunter`. Use the supplied question-mark textures now. No rejected portrait art included. Do not block UI integration on final portrait art.
- No local Godot executable/project available in this environment for engine tests; do not describe static preview as engine integration. Report actual import errors, changed files, regressions, screenshots and unresolved issues after integration. No GitHub changes in this delivery.
