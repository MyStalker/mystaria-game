# Mystaria Game Asset Catalogue

This is the authoritative catalogue of approved game assets and their source records. Keep original artwork in the ChatGPT Library; the game repository records stable asset IDs, exact Library filenames and persistent identifiers, intended use, approval state, and technical requirements. Do not infer that a catalogue entry means the asset has been integrated into the game.

## Dialogue UI component family

**Family status:** Approved artwork; ready for implementation handoff. Godot import, runtime scaling, and in-engine visual validation remain pending.

**Visual source:** `Ornate Indigo Dialogue Panel Set.png`  
**Source Library path:** `/Mystaria Development Studio/Ornate Indigo Dialogue Panel Set.png`  
**Source Library file ID:** `libfile_49fe3661bea08191b77aee98cf56aacf`  
**Source status:** Preserved original generation. It is RGB with a checkerboard baked into the pixels and must not be used as a runtime texture.

### Approved assets

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | Approval status |
|---|---|---|---|---|---|
| UI-DLG-001 | `ui_dialogue_panel_master.png` | `libfile_ea4cfdbca4dc8191acda6ef08d071dc0` | Preservation master with complete panel frame, header divider, and central star. | PNG, 1255×937, RGBA, 4px transparent safety padding. Reference/preservation use; modular parts are preferred at runtime. | Approved reference |
| UI-DLG-002 | `ui_dialogue_panel_base_nineslice.png` | `libfile_5bf35a0a87f8819187b9666c8fdc268d` | Divider-free panel base for scalable dialogue windows. | PNG, 1255×937, RGBA, 4px transparent safety padding. Nine-slice margins: left 100px, right 100px, top 180px, bottom 100px. | Approved art; runtime validation pending |
| UI-DLG-003 | `ui_dialogue_divider_left.png` | `libfile_fef22844aab48191baf276dad435a349` | Left horizontal header-divider rail. | PNG, 586×22, RGBA, 4px transparent safety padding. Horizontal stretch only. | Approved |
| UI-DLG-004 | `ui_dialogue_divider_right.png` | `libfile_27372bcab7f88191a14cc0d5197bb2b9` | Right horizontal header-divider rail. | PNG, 571×22, RGBA, 4px transparent safety padding. Horizontal stretch only. | Approved |
| UI-DLG-005 | `ui_dialogue_divider_star.png` | `libfile_8e57a5ad1ec08191bf82e54c782ab351` | Fixed central header ornament. | PNG, 86×81, RGBA, 4px transparent safety padding. Do not stretch. | Approved |
| UI-DLG-006 | `ui_dialogue_tail_left.png` | `libfile_fa5fb285625c8191b72f87b798e4f543` | Optional left-pointing dialogue/speaker attachment. | PNG, 185×150, RGBA, 4px transparent safety padding. Draw behind the panel; overlap approximately 12px. | Approved |
| UI-DLG-007 | `ui_dialogue_tail_bottom.png` | `libfile_c9a965dc78a88191b083cd5a6625babf` | Optional upward-pointing dialogue/speaker attachment at the bottom edge. | PNG, 196×162, RGBA, 4px transparent safety padding. Draw behind the panel; overlap approximately 12px. | Approved |

### Assembly specification

- Use UI-DLG-002 as the nine-slice base with the margins listed above.
- Place UI-DLG-003 at (14, 153) relative to the panel's top-left; stretch horizontally only.
- Place UI-DLG-005 at `x = floor((panel_width - star_width) / 2) + 12`, `y = 124`; preserve native size.
- Place UI-DLG-004 at `x = star_x + star_width - 8`, `y = 153`; stretch horizontally only.
- Render a speech tail first, then the panel above it so the joining edge is concealed. Allow the tail to move along its corresponding panel edge.
- Do not bake text, portraits, speaker names, or dialogue into these textures.

Static compositing previews were checked at 1247×929, 1000×700, and 1600×900. Tail attachment previews were also assembled. These checks do not verify Godot's nine-slice behavior, import settings, renderer output, or hit-area behavior.

### Supporting Library records

- Preview: `preview_dialogue_panel_sizes.png` — `libfile_dd64ecf3f95881919031f127a6f0d354`
- Preview: `preview_dialogue_tail_attachments.png` — `libfile_1d42fc46ef8c8191a5e0103f81ac493f`
- Machine-readable manifest: `asset_manifest.json` — `libfile_be39b48936e481918d45ca8e533b9eec`
- Production README: `README.md` — `libfile_8c83b1f52eb88191b67fb7987a093e33`
- ZIP package: `Mystaria_Dialogue_UI_Approved_Asset_Package.zip` — `libfile_9b1755131d8c8191b34804e15dce57a6`

All records above are stored in `/Mystaria Development Studio/Dialogue UI Production/Approved Components/`, except the preserved source artwork, which remains in the parent Mystaria Development Studio folder.

## Catalogue maintenance

- Assign every approved asset a unique, stable asset ID.
- Record the exact Library filename and persistent Library file ID, purpose, approval state, and relevant technical requirements.
- Preserve original generations and useful experimental versions; do not overwrite approved originals without explicit authorization.
- Distinguish approved artwork, implementation-ready assets, implemented assets, and verified runtime behavior.
- Keep game-specific assets and records in `mystaria-game`. Do not update shared tabletop canon for game-only UI work.

## Repository transfer status — 2026-12-13

The Dialogue UI family above has a prepared, integrity-checked transfer package in the ChatGPT Library:

- Package: `mystaria_dialogue_ui_repo_transfer.zip`
- Library path: `/Mystaria Development Studio/Asset Packages/mystaria_dialogue_ui_repo_transfer.zip`
- Persistent Library file ID: `libfile_88ebd99402b081918f337e74b798b2e3`
- Target repository folder: `assets/ui/dialogue/`

The package contains the six runtime components, the preservation master under `reference/`, two static previews, an enriched manifest, checksums, and Claude import instructions. The PNG dimensions, RGBA mode, and alpha-channel presence were checked. The package has **not yet been imported into this repository**. Keep that distinction explicit; do not mark the family implementation-ready, integrated, or verified until the files are present and checked in GitHub/Godot.

## Additional Library reference records

These records preserve known approved work and useful source references while component-level export/mapping is pending. They are not runtime files and are not evidence of repository transfer.

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Approval / preparation status |
|---|---|---|---|---|
| UI-HUD-Q-REF-001 | `Fantasy RPG Character HUD Asset Sheet.png` | `libfile_d348aac4ac8c8191b69788447bc6d258` | Group Q bespoke HUD source sheet; source for portrait/HUD components. | Approved Group Q artwork reference; individual component export and repository paths pending. |
| UI-STATUS-REF-001 | `Watercolor Survival Status Icon Sheet.png` | `libfile_7c59da7dca7c8191bc12b155b3ab27c8` | Archived status UI source sheet. | Related to approved R2/R3 work; exact final component mapping requires reconciliation. |
| UI-STATUS-REF-002 | `Mystaria Status Icon Expansion Sheet.png` | `libfile_3a4fdf257e6081918f50fbac6417e174` | Archived status icon expansion sheet. | Related to approved R2/R3 work; exact final component mapping requires reconciliation. |
| FONT-LW-BOLD-REF-001 | `Lanternwood Bold Letterform Specimen.png` | `libfile_6470d08b9ef4819182bbe53211c348ec` | Approved visual-weight reference for Lanternwood Bold. | Approved reference only; not a completed font or a runtime font asset. |

The exact sheet-to-component mapping for the status records must be checked against the approved handoff before exporting individual status assets. The Lanternwood specimen must not be represented as a finished `.ttf` or `.otf` font.


## R1 — Selected-character information panel

**Family status:** Approved artwork; engine import, component integration, nine-slice behavior, responsive layout, and runtime validation remain pending.

**Visual source:** `Ornate Indigo Dialogue Panel Set.png`  
**Source Library path:** `/Mystaria Development Studio/Ornate Indigo Dialogue Panel Set.png`  
**Source Library file ID:** `libfile_49fe3661bea08191b77aee98cf56aacf`  
**Source status:** Preserved original generation. RGB with checkerboard baked into pixels; never use as a runtime texture.

**Approved component folder:** `/Mystaria Development Studio/R1 Selected Character Panel/Approved Components/`  
**Preparation record:** `Mystaria_R1_Production_Candidate_v1.zip` remains preserved in `/Mystaria Development Studio/R1 Selected Character Panel/Production Candidates/`.

### Approved assets

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | SHA-256 | Approval status |
|---|---|---|---|---|---|---|
| R1-001 | `ui_hud_info_panel.png` | `libfile_d73b54c308b88191bd518bd112cc12a3` | Runtime nine-slice panel base, with header star and divider rails removed for independent assembly. | PNG, 600×480, RGBA. Visible source artwork is 600×448, centred with 16px transparent padding above and below. Nine-slice candidate margins: 40px on each side. Preserve the visible frame's 1246:929 source ratio; do not non-uniformly stretch or crop the frame. | `2720d4f2ee46ed72a06a6647eb9166f2d1d33e3a59a0bfdf6f365235f4c2f4fe` | Approved art; engine validation pending |
| R1-001-M | `ui_hud_info_panel_master.png` | `libfile_e4f3488c163881919419779ca4424d56` | Preservation/reference master with original header star and divider retained. | PNG, 600×480, RGBA. Reference only; do not use as the scalable runtime base. | `53b4a21c10e0a6c5ac10678ae9b08d02668a190720d73bd9157d5de75f8389f8` | Approved reference |
| R1-002 | `ui_hud_info_pointer_left.png` | `libfile_d5542ee5dfe881918d3defcc81e95082` | Left-facing panel attachment. | PNG, 32×48, RGBA. Preserve source artwork proportions; visible artwork approximately 28×22px within the legacy canvas. Attach behind the panel and overlap the joining edge. | `54679a63e67e540801f09df515673cc8fcd41c4a5e952df3d02930446e42cdeb` | Approved art; engine validation pending |
| R1-003 | `ui_hud_info_pointer_up.png` | `libfile_50577e3624a88191818b41a4ede3e18d` | Upward-facing panel attachment. | PNG, 48×32, RGBA. Preserve source artwork proportions; visible artwork approximately 35×28px within the legacy canvas. Attach behind the panel and overlap the joining edge. | `f8bffa85b616c067b7322c2b35336974d6be9a59349bf606a118f4c00e3fd501` | Approved art; engine validation pending |
| R1-004 | `ui_hud_info_header_left.png` | `libfile_a359c2d75184819187f608dc52525bdb` | Independent left header divider rail. | PNG, 280×11, RGBA. Horizontal stretch only. | `3c4bbd12ca80c824e09b0269e4698608b622e711e194d0f65fcc03543d58b81f` | Approved art |
| R1-005 | `ui_hud_info_header_right.png` | `libfile_7a3b1f306e18819185909c2523fe3259` | Independent right header divider rail. | PNG, 273×11, RGBA. Horizontal stretch only. | `05ae1a25904a984aa8ba1e2596f8485bef8456afb37e84d26b6f5c98c9df7b84` | Approved art |
| R1-006 | `ui_hud_info_header_star.png` | `libfile_0f5d9e4a35b48191ba26b34025885610` | Fixed-size central header ornament. | PNG, 41×39, RGBA. Do not stretch. | `097b8506c95e358260f767d710df81228fdda9dbe2a58ac6a3da0b36ffd26066` | Approved art |

### Assembly and approval decisions

- Logical panel canvas: 300×240 at 1×; source artwork canvas: 600×480 at 2×.
- The original visible panel crop is 1246×929 (ratio approximately 1.3412), while the canvas is 600×480 (ratio 1.25). The visible art is uniformly scaled to 600×448 and centred, leaving 16 transparent pixels at the top and bottom. Stalker approved preserving the source ratio rather than distorting or cropping the frame.
- Candidate nine-slice margins are 40 source pixels on all four sides (20 logical pixels at half scale). Godot NinePatchRect behavior and final margins still require engine testing.
- Keep the header star as a fixed-size overlay. Divider rails stretch horizontally only.
- Preserve the left pointer's natural proportions inside its 32×48 canvas, despite not filling the legacy canvas height. Preserve the upward pointer's natural proportions inside its 48×32 canvas.
- Draw pointer attachments first and the panel above them to conceal the join.
- Keep character name, level, resource icons/values/bars, and up to fourteen status icons dynamic. Do not bake text, numbers, values, status durations, or controls into artwork.
- The current gameplay model must determine displayed resources. Do not introduce a separate working-stamina resource merely to match a stale four/five-row discrepancy. Reconcile with current survival and tactical designs.
- Static preparation and alpha verification are complete. Godot import, NinePatchRect behavior, responsive scaling, focus/hit areas, and actual runtime appearance are not yet verified.

### Supporting Library records

- Production package: `Mystaria_R1_Production_Candidate_v1.zip` — `libfile_34fa53c4e1b48191a70631107578cd96`
- Candidate README: `README.md` — `libfile_eb1a5dd9df508191be18111d499dbf00`
- Candidate machine-readable manifest: `asset_manifest.json` — `libfile_5389390cfb90819182e96c86a2264f9a`
- Alpha/dimension verification: `verification.json` — `libfile_bb6b4b9756e48191954c89bd63506f28`
- Panel size preview: `preview_r1_nineslice_sizes.png` — `libfile_183c062e06f88191a9162c480a8803d3`
- Pointer scale comparison: `preview_r1_pointer_scale_comparison.png` — `libfile_8fedb127c4888191ace5d0388dd443c6`
- Natural pointer-scale preview: `preview_r1_natural_pointer_scale.png` — `libfile_278736a2c4ac8191c0b6ec81eeec29`
- Legacy-canvas pointer-scale preview: `preview_r1_spec_pointer_scale.png` — `libfile_d15d207b31b4819186118f512f5aeab1`

All approved runtime/reference components are now stored in `/Mystaria Development Studio/R1 Selected Character Panel/Approved Components/`. Original source and candidate/experimental records remain preserved.

## I1 — Minimap border

**Family status:** Approved artwork; prepared at 2× source resolution. Godot import, map overlap, renderer appearance, and runtime verification remain pending.

**Asset ID:** `I1-001`  
**Runtime filename:** `ui_minimap_border.png`  
**Runtime Library path:** `/Mystaria Development Studio/Minimap UI/Approved Components/ui_minimap_border.png`  
**Runtime Library file ID:** `libfile_b0e2d91552c88191aa58acff13a6daad`  
**Runtime dimensions:** 568×568 PNG RGBA  
**SHA-256:** `56da526118b5afaa23dfd56869861b5463c871de2ae5321f449b20af62f547fc`  
**Purpose:** Decorative circular frame around the live 264 px minimap disc. The art replaces the code-drawn gold-ring stand-in; map rendering and gameplay logic remain dynamic.

### Approved visual and preparation decisions

- Stalker approved the slim charcoal-indigo watercolor band with a fine double gold outline.
- The approved generation intentionally has no compass-point stars or crescent notch. Do not add these without a new approval; the latest explicit artwork approval takes precedence over optional embellishments in the earlier prompt.
- The original generated image is preserved untouched as `Indigo Watercolor Ring with Gold Edges.png` — Library file ID `libfile_fe31316fb8288191b0e9533915a66a44` — at 1254×1254 RGBA.
- The runtime derivative was centered and uniformly downscaled to 568×568. No non-uniform distortion was applied.
- The prepared ring's measured inner opening is slightly smaller than the 528 px target in the original handoff. Confirm the actual overlap with the 264 px live map disc in Godot before changing the art or map clipping.
- The interior and exterior are genuinely transparent. Terrain, map cells, fog, and remembered cells are drawn dynamically by the game.
- Intended runtime canvas: 284×284 at 1×, using the 568×568 source at 2×.

### Supporting Library records

All files are stored in `/Mystaria Development Studio/Minimap UI/Approved Components/`.

- Original generation: `Indigo Watercolor Ring with Gold Edges.png` — `libfile_fe31316fb8288191b0e9533915a66a44` (preserved in the parent Mystaria Development Studio folder).
- Transparency preview: `preview_ui_minimap_border_transparency.png` — `libfile_ed4e9a9665ec8191b71d8cfd54a5359c`.
- Machine-readable manifest: `asset_manifest.json` — `libfile_c71cc93b990c8191812e5fb51e312356`.
- Preparation README: `README.md` — `libfile_a60117adea3c8191a6084f31e5b8991a`.
- Package: `Mystaria_Minimap_I1_Approved_Asset_Package.zip` — `libfile_7fb1dc1d873c8191b5649ca7f05f71ca`.

The previous `Watercolor Gold and Indigo Compass Ring.png` generation is preserved as an earlier candidate and was not overwritten. No Godot integration is claimed.

## I2 — Minimap backing and vignette

**Family status:** Approved artwork; prepared at 2× source resolution. Godot import, layering, map alignment, renderer appearance, and runtime verification remain pending.

### Approved assets

| Asset ID | Runtime filename | Persistent Library file ID | Purpose | Technical requirements | SHA-256 | Approval status |
|---|---|---|---|---|---|---|
| I2-001 | `ui_minimap_backing.png` | `libfile_5ddfc05c57e481919600149eecc7d32f` | Dark night-indigo watercolor disc beneath unexplored or unseen map areas. | PNG, 528×528, RGBA. Intended display size 264×264. Genuine alpha; transparent outside the circular silhouette. | `274a62010d99bd0813e0f9c9e54d31bbcc596dc921f2c5d2791f98b1e6f5b79f` | Approved art; engine validation pending |
| I2-002 | `ui_minimap_vignette.png` | `libfile_8e06cf6771f48191a52e5cf772ab9fa1` | Soft dark-indigo edge wash over the live map, darkening toward the outer edge. | PNG, 528×528, RGBA. Intended display size 264×264. Genuine alpha; centre and exterior transparent; fade confined to outer 15%. | `9733d573fb7cf08666f7c375b007993c540f7d723688b6261d38ac83116a9a34` | Approved art; engine validation pending |

### Approved visual and preparation decisions

- Stalker approved both the dark night-indigo watercolor backing disc and the soft edge vignette as a paired I2 set.
- Both assets share a centred 528×528 circular canvas and are intended for 264×264 display.
- The backing uses a solid dark-indigo watercolor wash with soft granulation; the circular exterior is transparent.
- The vignette has a transparent centre and dark-indigo wash concentrated toward the edge, fading through the outer 15%. It is an overlay on the live map, not a replacement map texture.
- Terrain colours, explored/remembered cells, fog, and all map details remain dynamically rendered by the game.
- The original source sheet is preserved as `I2_source_sheet_generation_1c057d98.png` — Library file ID `libfile_66bd24f219b08191bbe62668b551375f`. The source is RGB with a baked checkerboard and is reference-only, not a runtime texture.
- Prepared components are genuine RGBA PNGs. The backing has 256 alpha levels (58,347 fully transparent pixels); the vignette has 169 alpha levels (213,740 fully transparent pixels). The vignette intentionally has no fully opaque pixels.
- The candidate files and review package remain preserved in the Production Candidates folder. Approved copies are stored separately.

### Supporting Library records

All approved files are stored in `/Mystaria Development Studio/Minimap UI/Approved Components/`.

- Backing: `ui_minimap_backing.png` — `libfile_5ddfc05c57e481919600149eecc7d32f`.
- Vignette: `ui_minimap_vignette.png` — `libfile_8e06cf6771f48191a52e5cf772ab9fa1`.
- Machine-readable manifest: `I2_asset_manifest.json` — `libfile_159fd86d32bc81919759276f51a05bc1`.
- Preparation README: `I2_README.md` — `libfile_efc5717afc5c8191ac038e2305fe8d02`.
- Transparency preview: `preview_I2_approved_transparency.png` — `libfile_7026479f327081919d99b9bb829f17a6`.
- Package: `Mystaria_Minimap_I2_Approved_Asset_Package.zip` — `libfile_ef2d9b317bf08191adb502785611ad81`.

### Runtime validation

Claude should confirm in Godot that the backing fills unseen areas cleanly, the live 264 px map aligns with the disc and I1 border, and the vignette darkens rather than lightens the map toward its edge. Check that the transparent centre does not obscure map details and that both assets retain clean edges at target scale.

No Godot integration or runtime verification is claimed.


## I3 — Minimap markers

**Family status:** Approved artwork; extracted, transparency-checked, packaged, and archived in the ChatGPT Library. Godot import, marker placement, map clipping, rotation, overlap, and runtime verification remain pending.

**Source generation:** `I3_source_sheet_generation_78409a91.png`  
**Source Library path:** `/Mystaria Development Studio/Minimap UI/Production Candidates/I3_source_sheet_generation_78409a91.png`  
**Source Library file ID:** `libfile_253c3aa624c88191a4cac0ca7356685c`  
**Source generation ID:** `78409a91-1f78-4ed8-ab3f-d1e24d09721c`  
**Source dimensions:** 1983×793 RGB. The original white background is baked into the pixels; this source is preserved for reference and must not be used as a runtime texture.

### Approved assets

| Asset ID | Runtime filename | Persistent Library file ID | Purpose | Technical requirements | SHA-256 | Approval status |
|---|---|---|---|---|---|---|
| I3-001 | `ui_minimap_player.png` | `libfile_8f9775fad94c8191a48b0b82d03cdc23` | Ivory north-pointing player arrowhead with a fine gold edge. | PNG, 32×32, RGBA, genuine transparency. Intended display size 16×16. Rotate at runtime to indicate facing. | `c336ddd0771fe297f390a07078fa7cd616406d2d254957933743c2a1ce3854b3` | Approved art; engine validation pending |
| I3-002 | `ui_minimap_marker_quest.png` | `libfile_dbdbc9eece148191a642afb473bf8ac3` | Quest-yellow four-point star for an active objective. | PNG, 32×32, RGBA, genuine transparency. Intended display size 16×16. | `cdf1571f15b2421c21ee32c0296441c6087e88626a1916cfa1d8acda7f978719` | Approved art; engine validation pending |
| I3-003 | `ui_minimap_marker_quest_turnin.png` | `libfile_d79892942054819195bedeb3c747ef25` | Quest-yellow open circle with a small filled centre dot for turn-in. | PNG, 32×32, RGBA, genuine transparency. Intended display size 16×16. | `c4694642f19509ca89ead49f81b7ac98a5136b91ef9a2a5e120a2dcd36b193bc` | Approved art; engine validation pending |
| I3-004 | `ui_minimap_marker_exit.png` | `libfile_563af7cf91b88191a0bf7fae86ed0ea7` | Ivory doorway arch for an exit or way out. | PNG, 32×32, RGBA, genuine transparency. Intended display size 16×16. | `c60543cf78400330f6701db2f0f536cce3786f73bb0d409d162482da5b9e6ac9` | Approved art; engine validation pending |
| I3-005 | `ui_minimap_marker_captive.png` | `libfile_363445c198488191b1edd62c47d39ece` | Tan coiled rope for a captive or escort marker. | PNG, 32×32, RGBA, genuine transparency. Intended display size 16×16. | `1d50635e35c9e08b92751f3770841622b264397df1d016af33495198e810b221` | Approved art; engine validation pending |

### Approved visual and preparation decisions

- Stalker approved the complete five-marker set on 2026-12-14, including the coiled-rope captive/escort marker, without further refinement.
- Preserve the approved artwork exactly. Do not regenerate, restyle, or modify these icons without explicit authorization.
- All five components use separate 32×32 PNG RGBA canvases with genuine transparency, 4 px transparent safety margin around the 28×28 icon content, and no text, labels, or backing plates.
- The assets are designed for nominal 16×16 display. The 32 px and 16 px contact sheet is a preparation preview only; actual small-scale legibility must still be checked in Godot.
- The player arrow points north in its source orientation and should be rotated by runtime code to indicate facing.
- Quest objective uses the four-point star; quest turn-in uses the open ring with centre dot; exit uses the doorway arch; captive/escort uses the coiled rope.
- Marker positioning, quest state, facing, visibility, map clipping, overlap, and interaction remain game-code responsibilities. No gameplay logic is embedded in the art.
- The source generation has a baked white background. Derived assets use real alpha; enclosed negative spaces in the turn-in ring and rope coil remain transparent.
- Two alternate experimental source generations and the original extracted candidate files remain preserved in the Production Candidates folder. They were not used for the approved components.

### Supporting Library records

All approved files are stored in `/Mystaria Development Studio/Minimap UI/Approved Components/`.

- Player arrow: `ui_minimap_player.png` — `libfile_8f9775fad94c8191a48b0b82d03cdc23`.
- Quest objective: `ui_minimap_marker_quest.png` — `libfile_dbdbc9eece148191a642afb473bf8ac3`.
- Quest turn-in: `ui_minimap_marker_quest_turnin.png` — `libfile_d79892942054819195bedeb3c747ef25`.
- Exit: `ui_minimap_marker_exit.png` — `libfile_563af7cf91b88191a0bf7fae86ed0ea7`.
- Captive/escort: `ui_minimap_marker_captive.png` — `libfile_363445c198488191b1edd62c47d39ece`.
- 32 px / 16 px contact sheet: `preview_I3_markers_32px_and_16px.png` — `libfile_09281464e18881918dddf96d0edca142`.
- Machine-readable manifest: `I3_asset_manifest.json` — `libfile_0d8e7144b8e0819193aae61b6f10a004`.
- Preparation README: `README_I3.md` — `libfile_d030c22becc081918de38a87347de46c`.
- Approved package: `Mystaria_Minimap_I3_Approved_Asset_Package.zip` — `libfile_7e0c8023dec0819189409c74ec9221d8`.

The original source sheet and all experimental generations remain in `/Mystaria Development Studio/Minimap UI/Production Candidates/`. Approved assets and candidates are separate; no source or rejected experiment was overwritten.

### Runtime validation

Claude should import the five approved icons and verify:
1. Transparency edges remain clean over light and dark map terrain.
2. Each marker is recognizable at 16×16 and relevant UI scales.
3. The player arrow rotates correctly with facing and remains centred on the player position.
4. Markers clip to the minimap circle and do not leak beyond its boundary.
5. Marker overlap and stacking are understandable when multiple markers occupy nearby map positions.
6. The icons remain visually distinct when displayed together with I1 and I2.
7. Import filtering and mipmap settings do not blur or halo the small icons.

No Godot integration or runtime verification is claimed.


## J1 — Quest tracker backing

**Family status:** Approved artwork; prepared as a genuine-alpha RGBA PNG and archived in the ChatGPT Library. Godot nine-slice import, renderer appearance, responsive stretching, and runtime verification remain pending.

| Asset ID | Runtime filename | Persistent Library file ID | Purpose | Technical requirements | SHA-256 | Approval status |
|---|---|---|---|---|---|---|
| J1-001 | `ui_quest_tracker_backing.png` | `libfile_86128f7222a8819183585fc5960823d8` | Translucent watercolor backing strip beneath the minimap for a compact live quest list. | PNG RGBA, 480×320; intended display 240×160; approximately 55% maximum opacity; genuine transparency; nine-slice margins 32 px source (16 px at 1× display), pending Godot validation. | `5ea86336a0479bcd7a6d2be185d3b124cae14c95ddedeb1560d3750d9a503f7e` | Approved artwork; engine validation pending |

### Approved visual and preparation decisions

- Stalker approved J1-001 on 2026-12-14.
- The backing is a translucent charcoal-indigo watercolor wash with natural pigment texture and soft, feathered dry-brush edges. It has no hard outer border.
- A fine, slightly irregular ochre-gold ink hairline runs along the top edge only, fading at both ends, with a tiny centred four-point star.
- The interior remains plain and even for dynamic quest titles and objective text. No text, objective markers, tick marks, labels, or quest information are baked into the artwork.
- The approved runtime PNG is a separately prepared RGBA derivative. The original generation is preserved untouched and is not a runtime texture because it contains a black matte rather than real alpha.
- The prepared PNG is 480×320 RGBA with 141 alpha levels, 7,762 fully transparent pixels, no fully opaque pixels, and maximum alpha 140 (approximately 55%).
- Begin with 32 px source nine-slice margins on all sides, matching the supplied 16 px display margin at 1×. Verify the top hairline/star and feathered perimeter in Godot before altering margins. The centre should stretch; the perimeter and top ornament must not distort.
- Quest titles, objective text, objective-state marks, and quest-type icons are separate dynamic UI content.

### Supporting Library records

All approved J1 records are stored in `/Mystaria Development Studio/Quest Tracker UI/Approved Components/`.

- Approved runtime backing: `ui_quest_tracker_backing.png` — `libfile_86128f7222a8819183585fc5960823d8`.
- Original generation: `J1_source_generation_aea37ddd.png` — `libfile_743f51b5c9588191a92f1f0298ec5928`.
- Transparency preview: `preview_J1_backing_transparency.png` — `libfile_6d2a3fe3b0c48191b38c1867ccdfb3ee`.
- Composite preview: `preview_J1_backing_composites.png` — `libfile_2a932bed060c81918cc6669b9282c73f`.
- Machine-readable manifest: `J1_asset_manifest.json` — `libfile_03bcba42d3908191aa7b61667ad38b8a`.
- Preparation README: `README_J1.md` — `libfile_5fa196312614819184ab02747698eb4c`.
- Approved package: `Mystaria_Quest_Tracker_J1_Approved_Asset_Package.zip` — `libfile_abf1504982e88191af485e2ad870e81f`.

The original source and pre-approval candidate records remain preserved in `/Mystaria Development Studio/Quest Tracker UI/Production Candidates/`. Approved artwork and source/candidate records are separate. No Godot integration or runtime verification is claimed.

### Runtime validation

Claude should verify:
1. The panel sits directly below the circular minimap with the intended compact spacing.
2. The 55%-opacity wash provides adequate contrast over the actual HUD background.
3. Feathered alpha edges remain clean, without a black fringe.
4. Nine-slice stretching preserves the top hairline, centred star, and organic perimeter.
5. Dynamic quest title and objective text remain legible at target scale and across supported viewport sizes.

No engine integration or runtime verification is claimed.


## Smelting Minigame — Forge Base

**Family status:** Approved source artwork; runtime assembly, import, and in-engine validation pending.

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | SHA-256 | Approval status |
|---|---|---|---|---|---|---|
| SMELT-FORGE-001 | `Mystaria_Forge_Base_Approved.png` | `libfile_76d0b4a743b48191a55670d4638a96d3` | Static front-facing forge base for the smelting minigame. Upper firebox and lower arched chamber are empty. Bellows, airflow, coals, and fire are intended as separate animated/runtime layers. | PNG, 1201×1310, RGBA with genuine alpha transparency. Original canvas dimensions preserved. SHA-256: `d92d4940690ed7c5c48a9f2f2756b30993f5bb30e4c9d84bb01bfaa21ed2dc99`. Runtime placement and scaling remain to be specified. | `d92d4940690ed7c5c48a9f2f2756b30993f5bb30e4c9d84bb01bfaa21ed2dc99` | Approved reference; production transfer and engine validation pending |

**Preserved source generation:** `Forge_Base_Checkerboard_Source.png`, Library file ID `libfile_a98cad691d1c8191b96b1b78ef5f70aa`, stored under `/Mystaria Development Studio/Forge Production/Source Generations/`. This RGB source has a checkerboard baked into its pixels and is preservation-only; do not use it as a runtime texture.

**Approved transparent master:** `/Mystaria Development Studio/Forge Production/Approved Components/Mystaria_Forge_Base_Approved.png`.


### Smelting bellows — expanded pose

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-001 | `Bellows_Expanded_Approved.png` | `libfile_e44febed53fc81918922c7cc797f4d07` | Expanded side-profile burgundy leather and wooden bellows, right-facing fixed nozzle. | Approved source art; alpha, dimensions, preparation and engine validation pending. |

Stored in `/Mystaria Development Studio/Forge Production/Approved Components/`. The latest (second) candidate is selected as the working approved master; preceding candidate is preserved as `Bellows_Side_Profile_Candidate_004.png` (`libfile_dbd2f6e66fa881918b9bba93be58c6bd`). Compressed and intermediate poses are pending. Keep nozzle fixed and preserve wooden component dimensions; leather compresses toward the center.

### Smelting bellows — compressed pose

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-002 | `Bellows_Compressed_Approved.png` | `libfile_f51e3e899a948191b4f5868487d246ec` | Fully compressed side-profile pose, upper and lower leather folds squeezed toward central axis; nozzle remains fixed. | Approved source art; alpha, frame registration, dimensions and engine validation pending. |

Intermediate poses remain pending. Preserve approved endpoints and register all frames to the same nozzle anchor.

### Smelting bellows — modular frame

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-003 | `Bellows_Wood_Metal_Frame_Approved.png` | `libfile_67b6704c259c8191b4aff1619fd6486f` | Wooden frame and metal nozzle assembly without leather; source for modular animation. | Approved source art; alpha, dimensions, layer separation and engine validation pending. |

Modular animation supersedes full-image frame generation. Preserve approved complete poses as references; isolate leather body and separate moving arms as needed.

### Smelting bellows — expanded leather layer

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-004 | `Bellows_Leather_Expanded_Approved.png` | `libfile_ddb31905f598819182b53bb54ccb1879` | Isolated expanded burgundy leather body, strict side profile, no wood or metal; independent deformable layer. | Approved source art; alpha, dimensions, anchor registration and engine validation pending. |

Compressed leather counterpart pending. Preserve horizontal length and right nozzle attachment anchor; compress vertically toward the centerline.

### Smelting bellows — compressed leather layer

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-005 | `Bellows_Leather_Compressed_Approved.png` | `libfile_f1fed837f6b48191af09090b0b2a98d9` | Isolated compressed burgundy leather body; endpoint for vertical compression animation. | Approved source art; alpha, dimensions, anchor registration and engine validation pending. |

Next visual asset: directional air gust; moving wooden arms and leather registration remain technical preparation tasks.

### Smelting bellows — compressed leather layer

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-BELLOWS-005 | `Bellows_Leather_Compressed_Approved(1).png` | `libfile_23843260c1a88191a0ab40372fbc5e59` | Isolated compressed burgundy leather body, independent of stationary wooden and metal frame. | Approved source art; alpha, dimensions, anchor registration and engine validation pending. |

Expanded and compressed leather endpoints approved. Air gust and fire effects remain pending; test assembled bellows alignment and deformation before runtime integration.

### Smelting forge — air gust

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-GUST-001 | `Forge_Air_Gust_Approved.png` | `libfile_0cc0bcae98f08191913dfe86512fb1b6` | Separate horizontal ivory watercolor airflow streaks triggered by pumping the bellows. | Approved source art; colored/white fringe cleanup, alpha and dimensions inspection, runtime validation pending. |

Suggested visual duration approximately 0.3 seconds; translate left to right, expand slightly and fade with restrained opacity. Do not obscure coal interaction targets. Timing is provisional.

### Fire band — approved alternate effect

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-FIRE-001 | `Fire_Band_Spritesheet_Approved.png` | `libfile_754cbeb080f8819195f6c4f0398d69f0` | Nine-frame horizontal flame band; preserved for alternate use, not the primary coal effect. | Approved source art; fringe cleanup, alpha, frame extraction and runtime validation pending. |

Stalker clarified that each individual coal must have its own upward-facing flame, which billows in response to bellows airflow. Use independently anchored flame instances driven by fuel state and pump feedback, not a continuous fire strip. Final alternate use of the approved band is undecided.

### Smelting — procedural flame particle

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-FIRE-002 | `Flame_Particle_Approved.png` | `libfile_2cc740e8d5148191b76f492a04c9fe9d` | Single tapered watercolor flame particle for independent coal emitters; upward motion and rightward airflow response. | Approved source art; halo reduction, alpha and dimensions verification, runtime testing pending. |

Procedural particles are the approved direction for per-coal fire. Ember, heat glow and smoke textures remain pending.

### Smelting forge — procedural flame particle

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-FIRE-002 | `Forge_Flame_Particle_Approved.png` | `libfile_639da24ccde48191868534a47fa9a114` | Individual tapered watercolor flame particle for per-coal procedural emitters. | Approved source art; reduce halo, inspect alpha and dimensions, test overlapping particles in Godot. |

Each burning coal emits upward flame particles independently, with intensity driven by simulation state and temporary rightward airflow during pumping. Ember, heat glow and smoke textures pending.

### Smelting forge — ember particle

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-EMBER-001 | `Forge_Ember_Particle_Approved.png` | `libfile_a135c50e513c8191b66e1515a47ed5d9` | Individual glowing watercolor ember for randomized per-coal particle emission and bellows-driven sparks. | Approved source art; alpha inspection, crop, small-size readability and runtime validation pending. |

### Smelting forge — heat glow

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-GLOW-001 | `Forge_Heat_Glow_Approved.png` | `libfile_77eeacee39588191b3e7e81ffed54c5a` | Soft watercolor orange-red heat wash beneath individual burning coals, with dynamic opacity and scale. | Approved source art; alpha inspection, resizing, overlap and engine validation pending. |

### Smelting forge — smoke particle

| Asset ID | Library filename | Persistent Library ID | Purpose | Status |
|---|---|---|---|---|
| SMELT-SMOKE-001 | `Forge_Smoke_Particle_Approved.png` | `libfile_b63e939be1b0819187c53d5422b7f40c` | Diffuse watercolor smoke puff for sparse rising particles affected by bellows airflow. | Approved source art; alpha inspection, preparation and engine validation pending. |


### Smelting forge — overarching flame shapes

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | Approval status |
|---|---|---|---|---|---|
| SMELT-FIRE-003 | `Forge_Overarching_Flame_Shapes_Approved.png` | `libfile_24bbb743d7308191ba90f79b155e5c9f` | Three larger shared flame shapes: tall, broad/short, and windswept/right-leaning. Used between coal groups to visually connect individual coal flames. | PNG, 1774×887, RGBA with alpha channel; SHA-256: `be004bd67809f2a6996ab98f23259b7a03c566140a580d84c0a29cd8e3985817`. Separate component crops, padding, edge/fringe cleanup and engine-scale checks remain pending. | Approved source artwork; technical preparation and Godot validation pending |

**Approved behavior:** Use a restrained number of larger shared flames (initial target: 2–3 across the coal bed) in addition to each coal's individual upward flame emitter. Vary shape, scale, timing and deformation so they do not move in unison. They should emerge from gaps between coal groups without obscuring individual coals. During bellows pumping, the shared flames briefly surge and lean right, then recover to their upward motion. Treat this as an approved visual direction; exact implementation and tuning remain Claude's responsibility.


### Smelting forge — overarching flame source sheet

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | Approval status |
|---|---|---|---|---|---|
| SMELT-FIRE-003 | `Forge_Overarching_Flame_Shapes_Approved.png` | `libfile_24bbb743d7308191ba90f79b155e5c9f` | Preserved source sheet containing tall, broad/short, and windswept/right-leaning shared flame shapes. | PNG, 1774×887, RGBA, genuine alpha. SHA-256: `be004bd67809f2a6996ab98f23259b7a03c566140a580d84c0a29cd8e3985817`. Source master is preserved; three individual component crops are archived below. | Approved source artwork/reference |

### Smelting forge — shared flame components

| Asset ID | Exact Library filename | Persistent Library file ID | Purpose | Technical requirements | Approval status |
|---|---|---|---|---|---|
| SMELT-FIRE-004A | `Forge_Overarching_Flame_Tall.png` | `libfile_c9382376e7cc8191836880778612fa88` | Tall shared flame for prominent fire tongues between coal groups. | PNG, 603×930, RGBA, 32 px transparent padding; SHA-256: `f2b218b8d0901d75abe599e0b04f15d032b82686d716b49b2d18ccee2847`. | Approved artwork; engine validation pending |
| SMELT-FIRE-004B | `Forge_Overarching_Flame_Broad.png` | `libfile_c51dbc395ce88191b7c2b2e4730e6262` | Short, broad shared flame to fill gaps between coal groups. | PNG, 649×896, RGBA, 32 px transparent padding; SHA-256: `5180f44844d6b63f5df25d4015997e427b1db5104e5bdd560ceb85531d900389`. | Approved artwork; engine validation pending |
| SMELT-FIRE-004C | `Forge_Overarching_Flame_Windswept.png` | `libfile_a68cba2b050081919a3ebc60f0e19127` | Right-leaning shared flame variant for directional airflow response and visual variation. | PNG, 661×882, RGBA, 32 px transparent padding; SHA-256: `f6d7a746af1c5f2bae7cde6cd186cd2735b37dbcf016d86607be53a91f604d97`. | Approved artwork; engine validation pending |

The three component files were extracted from the approved source sheet using alpha bounds, preserving the painted silhouettes and adding 32 px transparent safety padding. The original sheet remains preserved. These are reusable static shape textures, not animation frames. Use a restrained shared-flame layer (initial target 2–3 instances across the fuel bed, subject to in-engine tuning) in addition to independent per-coal flame emitters. Shared flames should rise from gaps between coal groups, remain behind/among rather than obscure the coals, and briefly surge/lean right during bellows airflow. Vary shape, scale and timing; avoid synchronized movement or a continuous wall of fire. Runtime animation is procedural and remains unimplemented.


### Smelting forge — updated handoff package

- Package: `Mystaria_Forge_Asset_Handoff_v2.zip`
- Library path: `/Mystaria Development Studio/Forge Production/Asset Packages/Mystaria_Forge_Asset_Handoff_v2.zip`
- Persistent Library file ID: `libfile_098707248b50819182862abcc4e3182e`
- Contents: previous preliminary forge handoff assets plus the approved overarching flame source sheet, three individually cropped flame textures, updated manifest/README, and a concise VFX handoff snapshot.
- Status: preliminary transfer package; binary repository import, source-to-export reconciliation for all earlier assets, Godot import, assembly, and runtime verification remain pending.
- Authoritative implementation brief: `docs/SMELTING_FORGE_VFX_HANDOFF.md` on main.

## Import status — 2026-12-15 (UI overhaul branch `claude/ui-overhaul`)

Imported into the repository. Each family folder holds an `asset_manifest.json` with the repo
path, approval state, dimensions and SHA-256 of every file.

| Family | Repo path | State |
|---|---|---|
| I1, I2, I3 minimap | `assets/ui/minimap/` | approved, imported (byte-identical) |
| J1 quest tracker | `assets/ui/quest_tracker/` | approved, imported (byte-identical) |
| R1 info panel | `assets/ui/hud_info/` | approved_art_pending_engine_validation (approved 2026-12-14; Candidate filename kept) |
| UI-DLG-001..007 dialogue | `assets/ui/dialogue/` | approved, imported (master stays in the Library) |
| Crafting A01..A08, B01..B11 | sources `art_source/crafting/`, runtime `assets/ui/crafting/` | approved_art_pending_engine_validation; A08 = Fiery Crystal; B05a = Morrie's fringe repair |
| Smelting delta v01 | `assets/ui/smelting/` | approved_art_pending_engine_validation (gauge, dial, backdrop, crucible rear approved 2026-12-14) |
| Forge VFX v2 | `assets/ui/smelting/forge/` | approved_art_pending_engine_validation; layered over the modular furnace pilot; Forge Base not imported (reference only) |
| Anvil v01 | `assets/ui/forging/` | approved_art_pending_engine_validation (approved 2026-12-14) |
| Quench liquid, mask, ripples | `assets/ui/quench/` | approved_reference (existing art; reuse check pending) |
