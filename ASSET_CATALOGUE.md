# Mystaria Game Asset Catalogue

This is the authoritative catalogue of approved game assets and their source records. Keep original artwork in the ChatGPT Library; the game repository records stable asset IDs, exact Library filenames and persistent identifiers, intended use, approval state, and technical requirements. Do not infer that a catalogue entry means the asset has been integrated into the game.

## Dialogue UI component family

**Family status:** Approved artwork; implementation handoff prepared. Godot import, runtime scaling, and in-engine visual validation remain pending. See [`docs/DIALOGUE_UI_IMPLEMENTATION_HANDOFF.md`](docs/DIALOGUE_UI_IMPLEMENTATION_HANDOFF.md) for Claude's implementation brief.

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
