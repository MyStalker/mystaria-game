# Dialogue UI Component Implementation Handoff

**Status:** Approved artwork and assembly specification; implementation not yet started.  
**Target repository:** `MyStalker/mystaria-game`, default branch `main`.  
**Design authority:** Stalker.  
**Implementation owner:** Claude Code.  
**Prepared by:** Quill.  
**Scope:** Integrate the approved dialogue-panel component family into the Godot project and validate it in-engine. This is a visual component task, not authorization to build the complete dialogue/narrative system.

## 1. Objective

Create a reusable, responsive Godot dialogue-panel component from the seven approved artwork assets catalogued as `UI-DLG-001` through `UI-DLG-007`.

The component must preserve the approved dark indigo watercolor artwork, its gold ornamental frame, independent header divider and star, and optional speech tails. It must be reusable by future dialogue layouts without baking text, portraits, speaker names, choice labels or dialogue content into textures.

Deliver:
1. A reusable panel scene/component.
2. A small isolated preview/test scene with placeholder content.
3. Responsive nine-slice and tail-attachment validation in the actual Godot renderer.
4. Updated implementation notes and asset status, distinguishing imported, implemented and verified.
5. A concise report of changed files, tests, screenshots and unresolved decisions.

Do not build the conversation database, branching logic, quest routing, persistent event queues, dialogue history or complete portrait presentation in this task.

## 2. Required references

Retrieve and follow the current `main` versions of:

- `CREATIVE_STUDIO_GUIDE.md` — project responsibilities, precedence and documentation workflow.
- `ASSET_CATALOGUE.md` — authoritative asset IDs, Library filenames, persistent Library IDs and assembly specification.
- `UI_REFERENCE_DIRECTION.md` — approved visual system, technical UI asset specification and dialogue UI decisions.
- `INTRODUCTORY_QUEST_DESIGN.md` — approved dialogue/journal presentation decisions and boundaries.
- `INTRODUCTORY_DIALOGUE_DRAFT.md` — draft dialogue only; **do not treat its prose as implementation-ready or final**.
- `docs/ARCHITECTURE.md` and `README.md` — current Godot project structure and test conventions.
- `project.godot` — current project settings.

There was no repository-root `AGENTS.md` at the time this handoff was prepared. Recheck the repository before implementation in case instructions have since been added.

## 3. Approved art assets

The authoritative records and persistent Library IDs are in `ASSET_CATALOGUE.md`. Source artwork is preserved in the ChatGPT Library:

- Original: `Ornate Indigo Dialogue Panel Set.png`
- Library path: `/Mystaria Development Studio/Ornate Indigo Dialogue Panel Set.png`
- Original Library file ID: `libfile_49fe3661bea08191b77aee98cf56aacf`

| Asset ID | Exact filename | Persistent Library file ID | Dimensions | Purpose |
|---|---|---|---:|---|
| UI-DLG-001 | `ui_dialogue_panel_master.png` | `libfile_ea4cfdbca4dc8191acda6ef08d071dc0` | 1255×937 | Preservation master; complete frame and header ornament |
| UI-DLG-002 | `ui_dialogue_panel_base_nineslice.png` | `libfile_5bf35a0a87f8819187b9666c8fdc268d` | 1255×937 | Runtime panel base, divider/star removed |
| UI-DLG-003 | `ui_dialogue_divider_left.png` | `libfile_fef22844aab48191baf276dad435a349` | 586×22 | Left header rail |
| UI-DLG-004 | `ui_dialogue_divider_right.png` | `libfile_27372bcab7f88191a14cc0d5197bb2b9` | 571×22 | Right header rail |
| UI-DLG-005 | `ui_dialogue_divider_star.png` | `libfile_8e57a5ad1ec08191bf82e54c782ab351` | 86×81 | Fixed central header ornament |
| UI-DLG-006 | `ui_dialogue_tail_left.png` | `libfile_fa5fb285625c8191b72f87b798e4f543` | 185×150 | Optional left-pointing tail |
| UI-DLG-007 | `ui_dialogue_tail_bottom.png` | `libfile_c9a965dc78a88191b083cd5a6625babf` | 196×162 | Optional upward-pointing bottom tail |

All seven production cutouts are lossless PNG with straight RGBA transparency and 4 px transparent safety padding. The original RGB generation has a checkerboard baked into its pixels and must never be used as a runtime texture.

A ZIP containing these seven production PNGs, two previews, `README.md` and `asset_manifest.json` was delivered in the ChatGPT conversation as `Mystaria_Dialogue_UI_Approved_Asset_Package.zip`. Use that package or retrieve the exact Library records. Do not substitute unrelated stock/search imagery or regenerate approved art.

### Public-repository restriction

The GitHub repository is **public**. Do not commit the PNGs, ZIP, original artwork or any private Library exports to this repository. Use the supplied package as local/private staging material for the implementation and test run. Keep the binaries outside Git or in an approved private asset store. Commit source code and documentation only. If a reproducible clean-clone build requires a permanent asset delivery location, report that dependency to Stalker rather than publishing the artwork.

## 4. Exact visual assembly requirements

### Nine-slice panel

Use `UI-DLG-002` as the runtime panel base.

Approved initial nine-slice margins, measured in source pixels:

- Left: **100 px**
- Right: **100 px**
- Top: **180 px**
- Bottom: **100 px**

The top margin protects the header and upper corner ornaments. Side and bottom margins protect the decorative frame corners. The central body is the stretchable area.

The source PNG includes 4 px transparent safety padding. Use the approved margins as the initial setting, inspect the actual rendered edge in Godot, and account for the padding if it creates an offset or clipped corner. Do not silently change the approved values: record any proposed correction and include a before/after preview.

### Header overlays

Place all elements relative to the panel's top-left:

- Left rail at `(14, 153)`; stretch horizontally only.
- Star at `x = floor((panel_width - star_width) / 2) + 12`, `y = 124`; preserve its native 86×81 size.
- Right rail at `x = star_x + star_width - 8`, `y = 153`; stretch horizontally only.

The star's slight right-of-center offset is intentional and preserves the approved source composition. Do not stretch the star or distort its shape.

### Speech tails

- Support the left tail and bottom tail as optional, independent attachments.
- Draw the selected tail **before** the main panel so the panel's frame conceals the join.
- Start with approximately 12 px overlap.
- Allow the attachment point to move along its corresponding edge so future speaker layouts can position it.
- Preserve the tail's aspect ratio and native artwork. Do not stretch it to fit.
- Do not show both tails simultaneously by default. The approved artwork establishes two alternatives; simultaneous use has not been approved.

### Content and interaction layers

Keep the art layer separate from all live controls. Expose clean content containers/anchors for future speaker/header text, dialogue body and choice controls. The component should be able to host live text without clipping or covering the gold divider/star.

The panel family does **not** include approved portrait art or choice-button art. Do not invent or generate either. If useful for the preview scene, use clearly temporary placeholder controls and label them as placeholders. Keep future portrait anchors/layout separate from the panel skin; the approved broader dialogue direction calls for a Hades-inspired two-character portrait composition, reusable expression variants and active-speaker highlighting, but that complete composition is outside this panel task.

Decorative textures and tails must not intercept mouse input. Interactive child controls must retain normal focus, pointer and keyboard behavior.

## 5. Dialogue presentation rules to preserve

These are approved system-level UI decisions from `INTRODUCTORY_QUEST_DESIGN.md`; this task should preserve room for them without implementing their narrative lifecycle:

- Dialogue choices use symbols as well as color.
- Quest-related choices use yellow highlighting and an exclamation mark.
- Quest turn-in choices use yellow highlighting and a question mark.
- Temporary/event dialogue uses purple highlighting until selected once for that eligible occurrence.
- If yellow quest highlighting overlaps temporary purple status, yellow takes visual priority while preserving the secondary symbol.
- The purple temporary highlight clears on first selection.
- Dialogue history and the broader two-character portrait composition remain future dialogue-system work.

Do not invent new choice semantics, priority rules, narrative state or event-queue behavior.

## 6. Engine and viewport context

Current project target from `README.md` is Godot **4.7.2-stable**, standard GDScript build, **GL Compatibility** renderer. Preserve the renderer.

The current `project.godot` still declares a **1280×720** viewport with `canvas_items` stretch and `expand` aspect. However, Stalker has explicitly approved **1920×1080** as the logical UI design base in `UI_REFERENCE_DIRECTION.md`, superseding the earlier 1280×720 design proposal. The same document requires migration and regression testing without rescaling world simulation or grid dimensions.

Before integrating the panel:
1. Recheck whether the 1920×1080 viewport migration has already landed on current `main`.
2. If not, treat the approved viewport migration as a separate, focused prerequisite change and regression-test it. Do not bundle unrelated HUD redesign into this dialogue component.
3. Preserve world simulation, camera logic, input mapping and `Grid.TILE_SIZE = 32`; changing logical viewport size must not change world tile dimensions or simulation values.
4. Retain `canvas_items` / `expand` unless a demonstrated regression requires a documented alternative.

The component's logical reference layout is 1920×1080. Test at least 1280×720, 1920×1080, 2560×1440 and 3840×2160, plus 16:10 and ultrawide aspect ratios. Use anchors/containers and responsive constraints; do not hardcode a single absolute screen position as the only usable layout.

## 7. Suggested implementation approach

Follow the existing architecture and naming conventions; inspect current folders before creating new ones.

- Build a reusable `Control`-based scene for the dialogue panel.
- Use Godot's `NinePatchRect` or equivalent native nine-slice mechanism for the panel base.
- Keep header rails, star and optional tails as independent texture nodes/resources.
- Use containers and anchors for live content areas.
- Keep the panel's visual skin independent from dialogue data and narrative state.
- Add a small isolated preview/test scene rather than wiring an unfinished dialogue system into the mining prototype.
- Reuse the project's shared theme if one exists; do not create a competing global theme or make broad font/palette changes.
- Follow the existing test conventions in `docs/ARCHITECTURE.md` and `README.md`.
- Avoid modifying `world/hud.gd` unless the preview/integration genuinely requires a small additive hook. Its current role is a minimal HUD host, not a dialogue manager.
- Keep implementation modular and replaceable. Claude may propose technical alternatives, but must not change approved visual behavior without reporting the reason and seeking approval.

## 8. Scope exclusions

Do not implement in this task:

- Full branching dialogue or dialogue data authoring.
- NPC interaction triggers, quest progression or narrative event routing.
- Persistent one-time dialogue queues or repeatable-conversation policy.
- Dialogue history/book/journal screens.
- Final character portraits, expression sets or two-character composition art.
- Final choice-button artwork or new choice semantics.
- New audio, animation or screen effects.
- Broad HUD redesign or unrelated menu work.
- Any changes to shared tabletop canon.

Use neutral placeholder text in the preview. The prose in `INTRODUCTORY_DIALOGUE_DRAFT.md` is explicitly draft material and must not be promoted to final content by using it as implementation copy.

## 9. Acceptance criteria

The task is complete only when all applicable checks pass and evidence is reported:

### Asset/import checks
- All seven approved asset files are the exact Library/package versions and match the catalogue dimensions.
- RGBA transparency is retained; no checkerboard, white/black matte or visible extraction fringe appears on light and dark backgrounds.
- Original source artwork remains untouched and is not imported as a runtime texture.
- Binary art remains out of the public Git repository.

### Visual checks
- Nine-slice corners and ornamental frame remain intact at all required aspect ratios and test resolutions.
- Panel center stretches without visible texture seams, awkward repetition or border distortion.
- Header rails meet the star cleanly; rails stretch horizontally only and the star remains fixed-size.
- Both tails attach cleanly with the panel drawn above them; neither tail is distorted.
- Live text/placeholder controls fit inside the intended content area and never collide with the divider/star or frame.
- Decorative nodes do not block input; test controls remain focusable and clickable.
- Test at 75–150% UI scale and 100–150% text scale, consistent with the approved technical UI specification.

### Regression and reporting
- The main project still launches.
- If viewport migration is performed, movement, camera framing/zoom, mouse targeting, input mapping, HUD placement and world-grid dimensions are regression-tested.
- Provide screenshots of the panel at the required sizes and both tail configurations.
- Run relevant automated tests and report exact commands/results.
- Update `ASSET_CATALOGUE.md` statuses only to the level actually verified: imported, implemented, or runtime-verified. Do not mark the assets implemented merely because the files were copied.
- Record changed files, commit SHA(s), tests, known limitations and any decisions requiring Stalker's approval.

## 10. Open decisions to report, not guess

- Final dialogue window screen position and size within the full two-character composition.
- Exact portrait placement, portrait dimensions and expression-selection behavior.
- Final header speaker-name alignment and typography treatment.
- Final choice-button art/layout and exact spacing for variable-length choice lists.
- Whether any future dialogue type needs both tails or additional tail orientations.
- Permanent private asset distribution path for reproducible builds, since the GitHub repository is public.

**Final authority:** Stalker. Preserve the approved art and behavior. Where this handoff does not specify a decision, keep the component flexible and report the gap rather than inventing a new design.
