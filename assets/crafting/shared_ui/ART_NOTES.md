# Shared crafting UI art (Morrie, December 17, 2026)

All files here are unchanged copies of Morrie's runtime exports. They are drawn through
`features/crafting/ui/craft_shared_art.gd` (CraftSharedArt); every user falls back to the old
code drawing when a file is missing, so headless tests do not depend on them.

| Files | Source pack | Used by |
|---|---|---|
| `crafting_step_chip.png`, `crafting_step_chip_active.png` | 09_workshop_ui/asset | step strip chips (craft_step_chip.gd), nine-sliced |
| `crafting_process_node.png`, `_active.png` | 09_workshop_ui/asset | recipe page process nodes (craft_process_node.gd) |
| `crafting_process_connector.png`, `_alt.png` | 09_workshop_ui/asset | links between process nodes (alt = branch) |
| `crafting_ledger_ring.png` | 09_workshop_ui/asset | records ledger ring round the operation icon |
| `crafting_guide_card_swatch.png` | 09_workshop_ui/asset | guide card colour swatches (tinted per line) |
| `crafting_tool_tray.png` | 09_workshop_ui/asset | carving / pressing tool tray backing |
| `craft_badge_<op>_{rest,lit}.png` (9 operations) | 09_shared_ui/runtime | step chips (lit when current or running) |
| `blacksmithing_title_{idle,lit}.png` | 09_shared_ui/runtime | header heading, cropped to the lettering (the canvas is mostly padding); lit on hover. The live "Blacksmithing" label stays underneath, transparent, for accessibility |
| `grade_{s,a,b,c,f}_{32,64,128}.png` | 09_shared_ui/grade/<size> | every grade disc via CraftSkin.draw_grade; the letter tooltip stays |
| `craft_icon_<op>.png` (9) | 09_craft_icons/runtime (`icon_<op>.png`) | CraftSkin.draw_operation |
| `craft_icon_material_{available,partial,missing}.png` | 09_craft_icons/runtime | CraftSkin.draw_status (material rows) |
| `forge_rack_{chisel,hammer,shovel,tongs}.png` | 09_shared_ui/runtime | copied for the forge worker; available as CraftSharedArt.rack_icon, not drawn yet |

Item icons from the same packs went to `assets/items/` by item id: 16 unchanged from
09_shared_ui/runtime (80 px) and 13 from 09_recipe_icons/source (256 px) resized to 80 px with
Lanczos, because that pack's runtime size is 64 px. Ids whose recipe icon disagrees with the
approved part silhouettes (pick heads, shovel, shovel blade, adamantite hammer and heads) were
left on the existing approved icons.
