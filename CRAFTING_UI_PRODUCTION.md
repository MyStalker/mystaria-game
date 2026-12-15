# Crafting UI production
2026-12-12. Author-approved layout direction and production planning; no assets or implementation verified by this record. Read CREATIVE_STUDIO_GUIDE.md, UI_REFERENCE_DIRECTION.md and BLACKSMITHING_DESIGN.md alongside this document. Existing approved mechanics and Living Shimmer visual direction remain authoritative; blacksmithing-specific styling approved below.

## Layout
Reusable across blacksmithing, carpentry, cooking and other professions. Replace the temporary testing workshop presentation, not its underlying mechanics. Reference influences: RuneScape recipe browsing/progression; Monster Hunter item presentation; FFXIV recipe catalogue/actions; Valheim ingredient readability; Guild Wars 2 filtering.

- Header: profession icon/name, level, XP progress bar.
- Navigation: Crafting, Unfinished Projects, Records.
- Left catalogue: material tier dropdown, search, collapsible recipe categories, icon/name rows and selection highlight.
- Main details: large high-detail finished item illustration in the right third, with recipe information in the center; required materials with recognizable icons, names, owned/required counts and missing/insufficient/available indicators; dynamic manufacturing process; quantity selector, primary crafting action, Guide and Practice.
- Footer: separately labeled mana and working stamina bars with numerical current/max values; leave control. Resource bars remain visible throughout crafting interface.
- Developer testing controls: separate collapsible drawer, plain functional styling, no permanently reserved player-facing space.
- Material icons remain visible even at zero owned; never replace missing ingredients with empty slots. Use count and status indicator (not color alone). Hover information and future recipe navigation should follow existing inspection conventions.
- Process nodes show operation icons, first-time XP, recorded grades, current completion and bypass status when applicable. Interactive details/practice/guide. Support variable-length and branching processes, independent components, pre-made inputs. Do not hardcode five steps or introduce artificial project caps. Unfinished Projects reflects actual component/project state; Records reflects recorded mastery. Preserve existing grade scheme and costs; do not invent mechanics.
- Example pickaxe display: iron ore, coal, wooden handle; smelt, cast, forge, quench, assemble. Actual current recipe data controls quantities, steps and XP, not this illustration.

## Production queue
All entries initially pending audit/production; reuse existing suitable assets rather than regenerate. Status vocabulary: pending, in production, candidate, approved, integrated, verified. Keep approved asset references/filenames and chat handoffs here. No asset approved merely by inclusion.

### A — Foundation (borderless full-screen composition)
- [x] A01 Full-screen blacksmithing backdrop: approved first compact-anvil version, charcoal stone watercolor, red cloth upper left, chain upper right, fire and forge lower right, bare rocks lower left. No baked controls, text or item art. Not yet integrated.
- [x] A02 Ivory parchment title brushstroke, subtle warm edging, isolated artwork approved; alpha/crop verification and integration pending.
- [x] A03 Horizontal gold/ember brushstroke divider approved; alpha/crop verification and integration pending.
- [x] A04 Vertical divider: use A03 rotated 90 degrees; no separate generation required.
- [x] A05 Subtle borderless charcoal/russet watercolor wash approved; alpha/crop verification and integration pending.
- [x] A06 Dark watercolor footer backing approved; alpha/crop verification and integration pending.
- [x] A07 Empty vertical scrollbar track approved; prefer second, simpler variant with restrained end caps.
- [x] A08 Compact ember-crystal scrollbar handle approved as source art; trim residual halo, scale to roughly 20–25% of usable track length, fit within recessed channel; runtime resizing/positioning required.

### B — Interactive controls
- [x] B01 Navigation tabs: approved paired active crimson/inactive charcoal tabs with restrained bronze edging; source image generated 2026-12-12 (gen ID 343fe8ad-45d0-4553-854b-75cd31a542b3; file two_matching_horizontal_ui_tab_panels_on_a_transp.png). Alpha/transparency and crop still require verification.
- [x] B02 Recipe row backing: approved dark charcoal watercolor stone strip with subtle rust-red undertones, no frame/text/icons; source image generated 2026-12-12 (gen ID 48466684-b995-43eb-a10f-c5ed99fab7b3; file a_single_horizontal_rounded_rectangle_bar_a_dark.png). Use as a subtle row backing; runtime opacity may be adjusted. Alpha/crop verification remains pending.
- [x] B03 Selection highlight: approved muted deep-crimson watercolor brush wash with irregular edges and no button frame; source generation a5d31711-d01c-409b-b9ad-631e4ee0cd98, file a_transparent_png_isolated_watercolor_brushstroke.png (conversation file ID file_00000000e3a082128f841e75fa73cbd0). Layer over B02; alpha integrity, edge cleanup, crop and runtime opacity remain to verify.
- [x] B04 Collapsible category header: no standalone artwork required. Assemble dynamically from an ivory label, small separate B11 chevron and reused A03 divider at restrained scale/opacity; transparent background, no banner or enclosing panel. Implementation remains pending.
- [x] B05 Dropdown: approved as two independent watercolor backings in source generation 42349ec2-96d7-440b-b044-71aa66f2f398, file two_watercolor_style_ui_panel_textures_on_a_trans.png (conversation file ID file_000000004d388212bc5f7e7ea1292693). B05a closed ivory backing retains minor colored fringe for later alpha/edge cleanup; B05b open charcoal menu backing approved. No arrow, text, rows or selected state baked in; assemble with B11, dynamic options, B02 and B03. Alpha integrity, extraction/cropping, sizing and runtime fit remain unverified.
- [x] B06 Search field: approved as two independent watercolor assets. B06a empty charcoal search-field backing with warm bronze painted outline, source generation 3c79818c-06c5-4573-9b1a-e0bba51c2fe7, file a_standalone_ui_style_watercolor_banner_a_long_h.png (conversation file ID file_0000000091188212b6fda97d00e4f5a0). B06b standalone magnifying-glass icon with gray-violet lens, bronze rim and reddish-brown handle, source generation f5794685-04ea-474b-a38f-1c579323f7ab, file a_detailed_watercolor_style_illustration_of_a_sing.png (conversation file ID file_000000008af8821282bde531e4da4adb). Combined search-bar generation 07336ac4-d49e-42ba-9adf-fab507e33baf is reference-only, not the modular production pair. Alpha integrity, fringe cleanup, crop, dimensions and runtime fit remain unverified.
- [x] B07 Primary button: approved straight-edged horizontal crimson watercolor backing with thin bronze outline, no text/icons; source generation 08ee585d-1dc6-4995-8f88-de86f1edd57e, file a_clean_isolated_ui_style_horizontal_rounded_recta.png (conversation file ID file_00000000b79082129923ca5a3d48c054). Alpha integrity, edge cleanup, crop, dimensions, nine-slice suitability and runtime fit remain unverified.
- [x] B08 Secondary button: approved charcoal/russet watercolor fill with thin bronze outline, source generation f6523cd9-ba46-4e8e-970a-744048199963, file a_clean_isolated_ui_asset_a_long_horizontal_round.png (conversation file ID file_00000000bb34821290faab0e326423aa). Use for Guide/Practice and other secondary actions. Alpha integrity, edge cleanup, crop, dimensions and runtime fit remain unverified.
- [x] B09 Quantity selector: approved compact dark charcoal/russet watercolor capsule with thin bronze outline, no baked dividers, glyphs or number; source generation e067f331-9c68-45e5-81f7-dd68139a341d, file a_standalone_ui_style_button_label_background_on_t.png (conversation file ID file_00000000f0d08212be7f2444fd302d34). Intended as one backing with minus, dynamic quantity and plus rendered as separate runtime controls/hit zones. Alpha integrity, crop, dimensions, nine-slice suitability and runtime fit remain unverified.
- [x] B10 Tooltip backing: approved blank dark charcoal/maroon watercolor rounded-rectangle panel with thin bronze-copper outline; no text, icons or decorative additions. Source generation 0f766d59-5781-4850-9808-5f791bd296f4, file a_transparent_background_png_alpha_close_up_of_a.png (conversation file ID file_000000007b5c8212ae0a711755607ef0). Intended for variable tooltip content; alpha integrity, crop, dimensions, nine-slice suitability and runtime fit remain unverified.
- [ ] B11 Expand/collapse arrow (in production; no acceptable candidate yet): several candidates reviewed and rejected for persistent brown glow/halo, checkerboard-looking backgrounds, excessive canvas whitespace or overly chunky silhouettes. Do not use rejected generations as references in the next attempt; restart from the approved full-interface mockup. Target a small, simple ivory/cream watercolor disclosure triangle/chevron with restrained dark-brown contour, tightly cropped genuine transparency, and no glow, shadow, halo, panel or decoration. Rotate programmatically for collapsed state. Previous candidate provenance: df333383-b25d-4889-af92-72106db76137 and subsequent rejected attempts in the originating conversation; none approved.
Prefer programmatic hover, pressed, selected, disabled and focus variants where feasible.

### C — Resource/progression bars
- [ ] C01 Profession XP frame
- [ ] C02 XP fill
- [ ] C03 Mana frame
- [ ] C04 Mana fill
- [ ] C05 Working stamina frame
- [ ] C06 Working stamina fill
Audit existing combat HUD assets first; share frames/fills where appropriate; keep fill and frame independent.

### D — Crafting-specific components
- [ ] D01 Item preview backing
- [ ] D02 Material slot
- [ ] D03 Missing material indicator
- [ ] D04 Manufacturing step node
- [ ] D05 Sequential connector
- [ ] D06 Branch connector
- [ ] D07 Recorded grade badges (existing grade scheme including failure where relevant)
- [ ] D08 Completion indicator
- [ ] D09 Unfinished project row
- [ ] D10 Locked recipe indicator

### E — Operation icons
- [ ] E01 Furnace / smelting
- [ ] E02 Crucible / alloying
- [ ] E03 Ceramic mold / casting
- [ ] E04 Anvil / forging
- [ ] E05 Quenching barrel
- [ ] E06 Hammer and ore / crushing
- [ ] E07 Carving knife / whittling
- [ ] E08 Joined components / assembly
Reuse recognizable workshop artwork references.

### F — Material/component/equipment illustrations
Provisional inventory pending existing asset and actual recipe audit; high-resolution source usable for preview and downscaled inventory icon when legible.
- [ ] F01 Iron ore
- [ ] F02 Coal
- [ ] F03 Tungsten ore
- [ ] F04 Boughsteel billet
- [ ] F05 Wooden handle
- [ ] F06 Pickaxe head
- [ ] F07 Hammer head
- [ ] F08 Chisel blank
- [ ] F09 Shovel head
- [ ] F10 Tong components
- [ ] F11 Boughsteel pickaxe
- [ ] F12 Boughsteel hammer
- [ ] F13 Boughsteel chisel
- [ ] F14 Boughsteel shovel
- [ ] F15 Boughsteel tongs

## Parallel chat workflow
Author requests foundational backdrop first in the originating chat, then split remaining production across multiple chats for efficiency. Suggested split after A01 approval: A02–A08 foundations; B controls; C bars; D crafting-specific components; E operation icons; F item art. The originating chat has now completed A01–A08 at approval/source-art level; new chats can focus on B, C, D, E and F in parallel. Group or subdivide as desired. Each chat retrieves this document and current studio/UI guidance, receives the approved A01 image as a shared visual reference, owns its assigned IDs, audits existing assets, and obtains author approval before marking assets approved. Do not independently redesign the approved backdrop or change shared style. Keep text and dynamic data out of baked art; transparent exterior where needed; independent movable/fill elements. Record exact asset references and unresolved issues. Re-fetch latest queue before edits to avoid overwriting other chats' progress. Claude handles integration and functional validation.

## Shared reference and progress
- A01 approved backdrop reference: first compact-anvil version, generation ID 74eb1e6e-c3ed-44b2-873e-530ab2fbc7e4; source filename a_high_detail_watercolor_dark_stone_background_lik.png. Later duplicate is not the production reference.
- Approved full-interface blacksmithing reference: generation ID 3fb9e83f-e9f4-4c4c-a734-7db5520ccad1; source filename identical_scene_as_before_but_with_one_change_ev.png. Reference only, not a baked UI.
- Component reference v2: generation ID 60f6c549-b13a-47df-b8b6-cacdc55e7303; supplementary, not approved production assets. Generation identifiers are provenance, not guaranteed retrievable links.
- A01–A08 are approved at source-art/design level; A04 reuses A03 rotated 90 degrees. Technical alpha/crop/export checks and integration remain outstanding.
- B01–B10 are approved at source-art/design level. B04 requires no standalone artwork and is assembled dynamically. B05a closed dropdown backing has a known residual colored fringe for later technical cleanup; B05b open charcoal backing is approved. B09 uses a single backing with dynamic minus, quantity and plus controls.
- B11 is unfinished. Multiple arrow candidates were rejected for glow/halo, checkerboard-looking backgrounds, excess canvas whitespace or chunky proportions. The next attempt should restart from the approved full-interface mockup without attaching rejected arrow generations.
- No binary assets have been committed by this planning record. Approval does not imply Library archival, technical preparation, integration or in-engine verification. Confirm alpha integrity, crop, dimensions, asset paths, nine-slice behavior where applicable and in-engine fit before marking assets integrated/verified.
- B01 navigation tabs and B02 recipe-row backing are approved; preserve their existing generation references above and do not regenerate them unnecessarily.
- Next after B11 approval: audit existing combat HUD assets before producing C01–C06 resource/progression bars.

## Approved visual revision and production corrections
The traditional framed window is superseded by a full-screen watercolor page. Blacksmithing uses charcoal-black stone, red/ember highlights, fire and metal peripheral motifs instead of lunar foliage. Retain shared painterly UI language and restrained gold brushstroke dividers, ivory parchment slots/title strokes, open recipe rows, and large independently rendered item preview on the right. Other professions may use their own thematic backdrops; universal resource and grade semantics do not change.
- Component reference corrections: S gold, A green, B distinctly yellow, C red, F dark with cross; favor compact legible letter badges without oversized ribbons.
- Mana uses existing spiral symbol and blue resource color; working stamina distinct from red profession XP (amber candidate, verify against existing universal HUD assets).
- Reduce selected-state glow; normal recipe rows and category labels have no enclosing frame or heavy parchment backing. Categories use simple arrows and fine dividers.
- Distinguish interactive manufacturing nodes from ingredient slots; disabled controls are muted versions of the same design.
- Eliminate redundant bordered panels; section washes only where readability demands them. Keep preview art separate from its optional atmospheric backing.
- Production artwork is isolated and text-free with transparency where needed; use independently rendered bar frames/fills and dynamic labels. Mockups and labeled sheets are not game-ready assets.
- Existing asset coverage: not yet audited.
- A02–A08 approval status updated 2026-12-12; none of these assets are yet verified as integrated/game-ready.
- B01 and B02 source artwork approved 2026-12-12; alpha integrity, cropping, export dimensions, asset paths and in-engine fit remain unverified. B03 latest generation was reviewed and rejected; regenerate per notes above.
- No binary assets committed by this planning record.
