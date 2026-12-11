# UI pilot integration report

First integration of the approved UI pilot (Groups A + B) per `documentation/CLAUDE_HANDOFF.md`.
Built on the combined combat + blacksmithing branch. Status: **working preview, in-engine checked on
a software renderer; not yet checked on the author's hardware.**

## What was built

| Piece | Where | Notes |
|---|---|---|
| 1920x1080 base layout | `project.godot` | `canvas_items` / `expand` kept. Window opens at 1600x900 (`window_*_override`) so it fits a 1080p desktop with its title bar. |
| World framing kept | `actors/rascal/follow_camera.gd` | Zoom levels are still "as at 720p"; the camera multiplies them by 1.5, so the same tiles fit across the screen as before. Tile size, grid and simulation unchanged. |
| Older screens kept as they were | `ui/legacy_ui_root.gd` | The existing HUD widgets, combat HUD, bounty prompts, shop, workshop and F10 panel sit in a 1280x720 box scaled to the screen (x1.5 at 1080p), so their layout, text size and mouse mapping are unchanged. Each screen leaves it when it is reskinned. |
| Shared theme | `ui/theme/ui_theme.gd`, `ui/theme/ui_tokens.gd` | One Godot Theme built from the pilot art: main frame, ivory panel, primary / secondary / tab / icon buttons in all six states, checkbox, toggle, tooltips, search box, scroll bars, label styles. Linear filtering on UI roots only; the world keeps nearest. |
| Fonts | `assets/fonts/` | Alegreya and Source Sans 3 (variable), OFL 1.1, license files beside them. Headings semibold 600. |
| Components | `ui/components/` | `UiFrame` (wash + separate gold border layer), `UiItemSlot` (base, icon, live grade ribbon + letter, F cross, count, equipped / favourite / protected badges, selection, focus, filter, tints, Shimmer variant), `UiResourceBar` (track, clipped fill, frame; sprint as a bare overlay). |
| Pack window (Tab / I) | `world/hud/inventory_window.gd` | Reskinned at native 1080p: tools with durability, three Shimmer slots, scrolling pack grid, filter tabs and search (filters dim, never hide), close button, rich tooltips. Same behaviour as before (click moves stacks between pack and Shimmer). |
| Survival bars | `features/survival/survival_hud.gd` | Health / mana / food / water now use the painted bars; sprint is the translucent strip over mana; health switches to the Shimmer Guard fill while the guard is active. Layout unchanged. |
| Component preview | `ui/preview/` | Every component in every state, on dark and on ivory, bars at 0 / 3 / 50 / 100 %, mana + sprint, Shimmer Guard switch, long labels, a UI-scale slider and window-size buttons (720p, 1080p, 1440p, ultrawide). Open from F10 > Actions > Interface, or run `res://ui/preview/ui_preview.tscn`. Item stacks and grades there are sample data. |

| Vitals window | `features/survival/survival_hud.gd`, `world/hud.gd` | Second pass (author feedback): the bars sit in a watercolor HUD window at native 1080p; the bar frame is closed (see finding 3b). The top-left column is native; older panels under it keep their layout in a `LegacyBox`. |
| Tactical HUD | `features/combat/combat_hud.gd` | Second pass: native 1080p. One hotbar window at the bottom centre holds the action pips, all actions, the carried items (pack, then Shimmer) and End Turn; the combat log is a window at the bottom right; the pack summary hides during combat. Items only do what the rules already allow (the rope selects Capture); the rest are dimmed with their tooltip. Missing art: `HOTBAR_ASSET_REQUEST.md`. |

Not reskinned yet (old look): the tool bar, the pack summary panel, initiative portraits (placeholder
cards), shop, workshop / crafting screens, F10 panel.

## Processing decisions

- **Hit regions = painted body.** Button art carries transparent glow padding. It is drawn with
  StyleBoxTexture expand margins, so the control rect (and the clickable area) is the painted body.
- **One geometry per family.** Padding and slice margins are measured on the *normal* state and used
  for all six states. Margins (texture px): primary pad 7/13/8/14, caps 26/12; secondary pad 7/11/7/12,
  caps 26/12; tab pad 7/9/7/9, caps 38/10/28/10 (the angled ends and the left star never stretch,
  text starts after the star); icon pad 11/12/11/12, caps 20. Main frame and border slice 32, ivory
  panel 16, as in the manifest.
- **Bars** use one shared art region (x 4..252, y 4..28 of each 256x32 layer) so track, fill and
  frame line up; the fill is clipped to the value, never squashed.
- **Checkbox and toggle** art is larger than the spec's display size, so the theme resamples it once
  (Lanczos) to 38x37 and 72x41.
- **Grades** draw the recoloured ribbon plus a live letter (S/A/B/C/F); F also gets a drawn cross.
  Raw materials show no grade. Nothing is baked into icons.
- **Missing art** never breaks a screen: items without icons get a disc in their placeholder colour
  with initials; missing textures fall back to flat styles.
- **Item icons** resolve by convention (`assets/items/item_<id>.png`, then `_q1`), or `ItemDef.icon`.
  Only `boughsteel_pickaxe` and `iron_ore` have art; Rascal's starting pickaxe is `basic_pickaxe`, so
  it shows a placeholder.

## Asset findings (from the files and the in-engine render)

All 109 files present, RGBA, sizes match the manifest. Issues worth a fix in the art, roughly in order:

1. **Button states don't share geometry.** The painted body moves between states by up to 7 px
   (primary), 7 (secondary), 5 (tab), 5 (icon). Using the normal state's geometry for all, pressed
   and disabled look slightly smaller and focus slightly larger. One canvas and body per family would
   remove the jump.
2. **Slot overlays are offset from the slot base** by 2 to 5 px (e.g. focus overlay right edge at 87
   vs base 92; selected starts at x 8 vs 4). Visible as a slightly off-centre frame.
3. **Bar fills differ in height**: health 12 px, mana 14, nourishment 20, hydration 21, working
   stamina 24, Shimmer Guard 25, inside a 20 px frame. Health and mana read thin; Shimmer Guard pokes
   past the frame.
3b. **`ui_bar_frame_gold` has only its top rim** (the bottom edge was lost in extraction), so bars
   looked cut off in the middle. The game now draws the top half of the art and a mirrored copy for
   the bottom half; partial fills end with the art's rounded end instead of a hard cut.
4. **The primary "selected" star sits over the label** (bottom centre of the body).
5. **Toggle track and thumb are one painted piece per state**, so the thumb can't slide; the handoff
   asked for them separate.
6. **Effect pieces have no transparent padding** (most touch the canvas edge, spec asks for 4 px), so
   some glows may be clipped. They are not used yet.
7. Badges (lock, favourite, equipped, attention) are tiny silhouettes with approximate mattes; fine at
   24 px on ivory, untested elsewhere.
8. No Shimmer centre sigil (known; the celestial overlay is used for now).

## Test results

- Unit tests: see the PR for the run on this branch.
- Rendered with Godot 4.7.2, Compatibility renderer (OpenGL 3, Mesa llvmpipe software renderer) at
  1280x720, 1600x900, 1920x1080, 1920x1200 (16:10), 2560x1080 (ultrawide) and 2560x1440. No clipped or
  overlapping controls in the preview or pack window at any of them. At 720p the 16 px dense labels
  render at about 11 px: readable, but that is where the UI / text scale settings will matter.
- UI scale 75 to 150 % works in the preview (slider); there is no game-wide UI / text scale setting yet.
- **Not measured:** frame time and memory on real hardware. llvmpipe numbers mean nothing for that.
  Please try the build and report how the pack window and preview feel.

## Files changed outside the new folders

`project.godot` (viewport, window size), `actors/rascal/follow_camera.gd` (view scale),
`world/hud.gd` (legacy / native roots, `add_layer_child`), `world/hud/inventory_window.gd` (rewritten),
`features/survival/survival_hud.gd` (painted bars), `features/combat/combat_feature.gd` and
`features/bounty/bounty_feature.gd` (one line each: add to the HUD's legacy root),
`features/shop/shop_feature.gd`, `features/crafting/crafting_feature.gd` (one line each: wrap the
screen in the legacy root; **no crafting screen or minigame internals touched**),
`scenes/debug_panel.gd` (legacy root, preview button), `tests/unit/test_hud.gd` (slot check reads
the item instead of button text).
