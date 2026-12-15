# Illustrated interiors

Painted rooms you use by pointing at things: Rascal's attic first; shops and other buildings
next. No button boxes: each usable object is traced by a mask, and a soft gold light surrounds
the object the cursor means.

| File | What it is |
|---|---|
| `interior_def.gd` | An interior: art per variant (day, night...), hotspots, environmental lights, glow settings, and the cover / contain layout rule. Data in `data/interiors/<id>.tres`. |
| `interior_hotspot_def.gd` | One usable object: id, caption, keyboard order, mask and distance-map paths per variant. |
| `interior_glow_config.gd` | Reach, rim, halo, falloff, fades, flare, transition, reduced-effects values. Logical (1920 x 1080 canvas) pixels. |
| `interior_hit_map.gd` | Which object the cursor means (pure logic, tested): direct hit wins, else nearest outline within reach, hysteresis between neighbours, exact outline distance past the distance map's range. |
| `interior_view.gd` | The Control: art, lights, glow, caption, fade; mouse / touch / keyboard / controller; click -> flare -> transition -> `activated(id)`; cancel; `input_locked` while a destination is open over it. |
| `interior_glow.gdshader` | The cursor glow: rim + halo from the signed distance map, times a soft spotlight round the cursor; two slots for cross-fades. |
| `interior_light_layer.gd` | Environmental lights (lantern, hearth): additive soft radial sprites, optional flicker, per-variant intensity. Off where the art already paints the light. |
| `lighting/lit_art.gdshader` | Painted layers lit by up to four point lights through a grayscale light-response map (the smelting furnace uses it). |
| `attic/attic_screen.gd` | Rascal's attic, the default room behind the workshop door: only the bed, storage and forge respond; forge mode, the selector arrow and the sleep fade (stages below). Day / night. Routed by `CraftingFeature`. |
| `attic/attic_forge_overlay.gd` | What forge mode draws over the room: the step strip across the top (`CraftStepBar`, grade letter and colour per finished step), the step card (bottom centre: step n of N, "Click the ...", best possible, repeat / transmute / stop), the finished card (item, grade, Exit / Continue crafting) and the message line. |
| `attic/attic_selector_arrow.gd` | The selector arrow over the station for the next step (drawn placeholder; bobs, still under reduced effects). |
| `attic/home_bed_panel.gd` | The N04 bed preview panel. The attic no longer opens it (the bed sleeps at once); kept for the UI preview. |
| `attic/home_storage_window.gd` | Home storage: the pack beside the storage rack (`CraftWorkshop.rack`, 40 slots, no weight limit, outside the carried load) on S05's grid, filters and tooltips. Drag moves a stack to a slot, right click moves one, shift + right click (or left click) the whole stack, both ways; carried tools stay in the pack. |

The workshop door (`features/crafting/workshop/workshop_door_prop.gd`, a placeholder door with
an anvil sign) stands beside Rascal's home in the overworld; E there opens the attic.

## The attic's stages

- **Room**: bed, chest and forge light; everything else stays dark. Bed: sleeps at once
  (survival's `rest_at_home()` at the darkest point of a fade to black and back; the bed's caption
  previews what it restores). Chest: home storage. Forge: forge mode. Esc leaves the attic.
- **Menu**: the Blacksmithing screen (`CraftScreen` with `plays_in_room`) over the room; bed and
  storage are disabled. Choosing a recipe hands the run back to the room. Esc: back to the room.
- **Work**: only the next step's station responds (`AtticScreen.hotspot_for`: furnace -> forge,
  casting -> casting bench, quench -> barrel, anvil and workbench steps -> anvil). The arrow points
  at it; clicking it runs that step's minigame on the craft screen, then the room comes back with
  the strip updated. Esc stops at a safe point and returns to the menu (only warns while a melt is
  waiting; Give up is a button).
- **Finished**: the item went to the pack (or the rack when the pack is full); Continue crafting
  goes back to the menu, Exit (Esc) to the room with bed and storage enabled again.

## Adding a new interior (a shop, a house)

1. Put the art in `assets/interiors/<id>/<variant>/`: the background PNG, and per object a
   full-canvas grayscale mask (`<id>_mask_<object>.png`, 255 inside) and signed distance map
   (`<id>_sdf_<object>.png`, 128 at the outline, positive inside, +-64 source px over 127
   levels). PNG import defaults are right (lossless, no mipmaps, read as linear data).
2. Write `data/interiors/<id>.tres` (copy `attic.tres`): `source_size`, `art`, one hotspot per
   object, optional lights (leave intensity 0 where the light is painted in).
3. Show it: `var view := InteriorView.new(); add_child(view); view.setup(load(def))`, and connect
   `activated(id)` to the destinations. `transitions[id] = InteriorView.Transition.NONE` for
   destinations that open over the room (a pack, a dialogue). Set `view.input_locked` while a
   destination screen is open over it. Put it on a CanvasLayer below the HUD (10) and call
   `hud.set_interior_mode(true)` while it shows.
4. Check the traces with `tests/capture_attic.tscn -- --overlay` (copy it for the new room).

## Rules carried from the art handoff

- Art, masks, distance maps and the cursor share one transform (`InteriorDef.art_rect`): cover
  when the window's shape is within 8 % of the art's, otherwise contain (letterbox), so nothing
  clickable is cut off. Never stretched independently.
- At most one object responds. Ineligible objects (`InteriorView.eligible`) never light.
- The glow has three looks (Stalker 2026-12-15). Near: light around the object, brightest at the
  edge nearest the cursor. On it (or under keyboard focus): even all round, like a button
  (`even`, faded over `even_fade_seconds`). Click: the light pulses once and a ring runs outward
  (`pulse_seconds`, `pulse_ring_*`). The object itself gets only a subtle warm wash. Deep inside a big object the spotlight widens by the depth so the
  nearest edge still lights.
- Cursor glow, environmental lights and painted (baked) light stay separate.
- Reduced effects (pause menu, `AccessibilitySettings`): static thin outline, near-instant fades,
  short flare and transition, no pulse ring. The flare is softened: the thin outline brightens steadily by
  `InteriorGlowConfig.reduced_flare_boost` instead of the whole silhouette pulsing.
- Captions use theme label types (DisplayTitle for the object, the plain Label for its hint and
  the attic's controls line). The caption size is the theme's DisplayTitle size times
  `UiTokens.INTERIOR_CAPTION_SCALE`, re-read on theme changes, so a theme-wide text size reaches it.
