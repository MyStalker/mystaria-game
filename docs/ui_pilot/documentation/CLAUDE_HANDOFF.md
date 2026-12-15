# Claude Code: UI pilot implementation handoff

## Objective
Integrate and validate the approved UI pilot at 1920×1080 in the existing Godot project; do not redesign gameplay or generate the full asset library yet. Fetch current CREATIVE_STUDIO_GUIDE.md, UI_REFERENCE_DIRECTION.md, INVENTORY_DESIGN.md and TACTICAL_COMBAT_DESIGN.md from main. Check current project configuration before edits. Preserve world tile dimensions and simulation, regression-test camera, coordinate mapping and input after viewport change.

## Inputs and processing
Group A is already normalized; retain original source/runtime separation. Verify every asset in manifest, inspect alpha on dark AND ivory surfaces, match overlay geometry; some masks and background alpha are approximate per original documentation. Use the source PNGs for later higher-DPI exports. Group B originals are byte-preserved; two item icon candidates are supplied in runtime/assets/items. Inspect them at 80×80, retain transparent padding. Boughsteel pickaxe is Quality I; do not bake grades, quality, stack count or enchantments into artwork. Iron ore is ungraded. 

### B01 button family
Original sheet first four rows correspond to primary, secondary, tab and square-icon buttons. Columns left to right normal, hover, pressed, selected/active, disabled, focused. Lower rows are size examples, icon examples, checkboxes and toggles. Extract only needed blank bases; isolate icons, focus and glow where feasible. Current sheet has closely spaced overlapping glows; reject contaminated crops rather than claiming complete extraction. Normalize state geometry to one canvas per family. For 384×128 source, use initial 192×64 runtime texture and nine-slice margins 16 horizontal/12 vertical logical px (adjust after test), minimum button display 160×48. Tabs have fixed angled ends; square buttons retain aspect. Separate toggle thumb/track. Keep text live. Use static focus indicators and reduced-effects alternatives.

### B01S supplementary overlay sheet
Gold/violet/ivory stars, outlines, glow, dividers, corner decorations and foliage. Broad translucent fields overlap and original RGBA has almost no fully transparent pixels. Separate only if feasible without contamination; regenerate affected pieces in isolation or use procedural effects. Do not import sheet as a whole. Some Group A ornaments already cover these functions; prefer them instead of duplication.

### B02 resource bar sheet
RGB PNG: checkerboard is baked in, not alpha. Nine rows top-to-bottom: dark track, outline frame, HP red, MP blue, nourishment amber, hydration cyan, crafting stamina green, Shimmer Guard violet, translucent sprint overlay pale blue. Use separate track/frame/fill, fixed ends, dynamic clip/mask and actual resource state. Source target 512×48 per element, runtime 256×24; resource bar width variable. Extract from original only after careful background removal (including frame interior); otherwise regenerate clean isolated PNGs. Never import checkerboard pixels. Working stamina remains a distinct contextual crafting bar; sprint reserve is translucent over mana, not a separate standalone bar. Test zero, very low, partial and full fills, and Shimmer Guard transition. 

## Integration
Use shared Godot Theme and Control layouts; linear filtering for UI only, lossless PNG import. Nine-slice corners preserved; backgrounds and decorative layers separate and input pass-through. Group A main frame runtime slice 32px; ivory panel 16px; verify margins against actual image. Gold ordinary selection, yellow quest !/?, purple temporary dialogue until read, S gold/A green/B yellow/C red/F dark cross. Real fonts Alegreya and Source Sans 3 with licenses. Do not use illustration mockups as menu backgrounds with baked controls. Keep protected/favorite/equipped/grade/count overlays dynamic. Keep equipment slot mapping and Shimmer capacity as approved, use scrollable weight-limited physical inventory; no fixed storage capacity inferred from art. Use placeholders for missing icons/art.

## Acceptance and reporting
First produce a working inventory/control preview, with usable placeholder components for any still-missing extracted assets. Test 1280×720, 1920×1080, 2560×1440 and ultrawide, text/UI scaling, dynamic slots, focus, text overflow, alpha fringes, no decoration over controls, all state geometry and actual gameplay bindings. Validate the renderer and record performance on actual hardware. Report missing/failed assets, processing decisions, changed project files and test results. Keep originals private; do not commit assets without checking repo policy/size and author permission. Full vertical-slice asset manifest comes after pilot validation.


## Latest package revision (supersedes earlier extraction-pending instructions)
Use the replacement `item_boughsteel_pickaxe_q1.png` with bare branch shaft. The 70 previously processed Group B assets are now indexed in manifest.json; validate their quality rather than assuming extraction is still absent. Prior cleanup has not been revalidated. All files retain their existing asset IDs.
