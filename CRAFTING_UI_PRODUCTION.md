# Crafting UI production
2026-12-12. Author-approved layout direction and production planning; no assets or implementation verified by this record. Read CREATIVE_STUDIO_GUIDE.md, UI_REFERENCE_DIRECTION.md and BLACKSMITHING_DESIGN.md alongside this document. Existing approved mechanics and Living Shimmer visual direction remain authoritative; exact new asset styling awaits review.

## Layout
Reusable across blacksmithing, carpentry, cooking and other professions. Replace the temporary testing workshop presentation, not its underlying mechanics. Reference influences: RuneScape recipe browsing/progression; Monster Hunter item presentation; FFXIV recipe catalogue/actions; Valheim ingredient readability; Guild Wars 2 filtering.

- Header: profession icon/name, level, XP progress bar.
- Navigation: Crafting, Unfinished Projects, Records.
- Left catalogue: material tier dropdown, search, collapsible recipe categories, icon/name rows and selection highlight.
- Main details: large finished item preview and information; required materials with recognizable icons, names, owned/required counts and missing/insufficient/available indicators; dynamic manufacturing process; quantity selector, primary crafting action, Guide and Practice.
- Footer: separately labeled mana and working stamina bars with numerical current/max values; leave control. Resource bars remain visible throughout crafting interface.
- Developer testing controls: separate collapsible drawer, plain functional styling, no permanently reserved player-facing space.
- Material icons remain visible even at zero owned; never replace missing ingredients with empty slots. Use count and status indicator (not color alone). Hover information and future recipe navigation should follow existing inspection conventions.
- Process nodes show operation icons, first-time XP, recorded grades, current completion and bypass status when applicable. Interactive details/practice/guide. Support variable-length and branching processes, independent components, pre-made inputs. Do not hardcode five steps or introduce artificial project caps. Unfinished Projects reflects actual component/project state; Records reflects recorded mastery. Preserve existing grade scheme and costs; do not invent mechanics.
- Example pickaxe display: iron ore, coal, wooden handle; smelt, cast, forge, quench, assemble. Actual current recipe data controls quantities, steps and XP, not this illustration.

## Production queue
All entries initially pending audit/production; reuse existing suitable assets rather than regenerate. Status vocabulary: pending, in production, candidate, approved, integrated, verified. Keep approved asset references/filenames and chat handoffs here. No asset approved merely by inclusion.

### A — Foundation (main window first; blocking shared reference)
- [ ] A01 Main crafting window: landscape, most of 16:9 viewport; transparent exterior, spacious quiet interior; no baked text, icons, bars, buttons, internal columns or dividers; profession-neutral; scalable/nine-slice compatible where practical.
- [ ] A02 Recipe catalogue panel
- [ ] A03 Recipe details panel
- [ ] A04 Section divider
- [ ] A05 Header
- [ ] A06 Footer
- [ ] A07 Scrollbar track
- [ ] A08 Scrollbar handle

### B — Interactive controls
- [ ] B01 Navigation tabs
- [ ] B02 Recipe row backing
- [ ] B03 Selection highlight
- [ ] B04 Collapsible category header
- [ ] B05 Dropdown
- [ ] B06 Search field
- [ ] B07 Primary button
- [ ] B08 Secondary button
- [ ] B09 Quantity selector
- [ ] B10 Tooltip backing
- [ ] B11 Expand/collapse arrow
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
Author requests main window first in the originating chat, then split remaining production across multiple chats for efficiency. Suggested split after A01 approval: A02–A08 foundations; B controls; C bars; D crafting-specific components; E operation icons; F item art. Group or subdivide as desired. Each chat retrieves this document and current studio/UI guidance, receives the approved A01 image as a shared visual reference, owns its assigned IDs, audits existing assets, and obtains author approval before marking assets approved. Do not independently redesign the window or change shared style. Keep text and dynamic data out of baked art; transparent exterior where needed; independent movable/fill elements. Record exact asset references and unresolved issues. Re-fetch latest queue before edits to avoid overwriting other chats' progress. Claude handles integration and functional validation.

## Shared reference and progress
- A01 approved reference: pending.
- Exact dimensions, edge insets, final palette/style application and asset export paths: pending A01 review.
- Existing asset coverage: not yet audited.
- No binary assets committed by this planning record.
