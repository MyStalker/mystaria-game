class_name UiTokens
extends RefCounted
## Shared look values for the dark watercolor UI (UI_REFERENCE_DIRECTION.md: technical UI asset
## specification, approved 2026-12-11). Everything that draws the new UI reads colours, sizes and
## asset paths from here, so tuning happens in one place.
##
## Sizes are logical pixels at the 1920x1080 base layout.

# --- Palette (candidate tokens from the approved component board) --------------------------------
const NIGHT := Color("0f1220")
const INDIGO := Color("232a46")
const TWILIGHT := Color("4a426e")
const SHIMMER := Color("b68bff")
const IVORY := Color("f6f1e6")
const MIST := Color("d8d1c9")
const GOLD := Color("e9c76a")
const INK := Color("252938")

## Text on dark surfaces / on ivory surfaces.
const TEXT := IVORY
const TEXT_DIM := Color("cbbbdc")
const TEXT_ON_IVORY := INK
const TEXT_ON_IVORY_DIM := Color("4d4a5c")
const TEXT_DISABLED := Color(0.62, 0.6, 0.66, 0.75)

# --- Functional colours (these win over decoration) ---------------------------------------------
const HEALTH := Color("d86b79")
const MANA := Color("76afdf")
const HYDRATION := Color("6ac6d5")
const NOURISHMENT := Color("d4a965")
const STAMINA := Color("90c39c")
const QUEST := Color("f5d36b")
const TEMPORARY_DIALOGUE := Color("c8a7f3")
const WARNING := Color("f0a46c")

## Grade colours and letters. Always show the letter; F also gets a cross.
const GRADE_COLORS := {
	&"S": Color("e8b923"),
	&"A": Color("3fa34d"),
	&"B": Color("f2e24b"),
	&"C": Color("d64541"),
	&"F": Color("2b2b2b"),
}
## Letter colour on each grade ribbon (dark on light ribbons, light on dark ones).
const GRADE_TEXT := {
	&"S": INK,
	&"A": IVORY,
	&"B": INK,
	&"C": IVORY,
	&"F": IVORY,
}

# --- Type scale (1080p) --------------------------------------------------------------------------
const FONT_TITLE := 32
const FONT_SECTION := 24
const FONT_BODY := 20
const FONT_DENSE := 16
const FONT_DIALOGUE := 24

# --- Spacing scale -------------------------------------------------------------------------------
const SPACE_XS := 4
const SPACE_S := 8
const SPACE_M := 12
const SPACE_L := 16
const SPACE_XL := 24
const SPACE_XXL := 32

# --- Component sizes -----------------------------------------------------------------------------
const INVENTORY_SLOT := Vector2(96, 96)
const SHIMMER_SLOT := Vector2(96, 96)
const ITEM_ICON := Vector2(80, 80)
const BUTTON_MIN := Vector2(160, 48)
const TAB_MIN := Vector2(140, 44)
const ICON_BUTTON := Vector2(56, 56)
const CHECKBOX := Vector2(28, 28)
const BAR_HEIGHT := 24.0

# --- Asset locations -----------------------------------------------------------------------------
const UI_DIR := "res://assets/ui/"
const ITEM_DIR := "res://assets/items/"
const FONT_HEADING := "res://assets/fonts/Alegreya-Variable.ttf"
const FONT_UI := "res://assets/fonts/SourceSans3-Variable.ttf"
## Display face for quest information, character stats and other "storybook" text: Lanternwood,
## Mystaria's own face (see assets/fonts/Lanternwood-LICENSE.txt). To swap it, drop the new
## .ttf/.otf in res://assets/fonts/ and change this one path. Variable fonts get
## FONT_DISPLAY_WEIGHT; static fonts (Lanternwood is one) ignore it. Characters the face lacks
## (such as $) fall back to the heading face.
const FONT_DISPLAY := "res://assets/fonts/Lanternwood-Regular.ttf"
## Lanternwood's silver currency mark, in the Private Use Area. Only the display face has it.
const SILVER_GLYPH := "\uE000"
const FONT_DISPLAY_WEIGHT := 600

# --- Imported art families (F4, 2026-12-15) -------------------------------------------------------
## Families under res://assets/ui/ that UiTheme.tex() searches. Each folder has an
## asset_manifest.json with the source, approval state and SHA-256 of every file.
const UI_FAMILIES := ["slots", "frames", "buttons", "bars", "hotbar", "initiative", "icons",
		"icons/actions", "icons/resources", "ornaments", "effects", "minimap", "quest_tracker",
		"hud_info", "dialogue", "crafting", "smelting", "smelting/forge", "forging", "quench"]

## Minimap I1 to I3 (approved). Live disc 264; I1 ring 568 source shown at 284; I2 backing and
## vignette 528 source shown at 264; I3 markers 32 source shown at 16. I1's clear centre is
## 508x509 source px, so the ring overlaps the disc edge by about 5 px per side at half scale.
const MINIMAP_DISC := 264.0
const MINIMAP_RING_DISPLAY := 284.0
const MINIMAP_MARKER := 16.0
const MINIMAP_BORDER := "ui_minimap_border"
const MINIMAP_BACKING := "ui_minimap_backing"
const MINIMAP_VIGNETTE := "ui_minimap_vignette"
const MINIMAP_PLAYER := "ui_minimap_player"
const MINIMAP_MARKER_QUEST := "ui_minimap_marker_quest"
const MINIMAP_MARKER_TURNIN := "ui_minimap_marker_quest_turnin"
const MINIMAP_MARKER_EXIT := "ui_minimap_marker_exit"
const MINIMAP_MARKER_CAPTIVE := "ui_minimap_marker_captive"

## Quest tracker J1 (approved): 480x320 source, 32 px nine-slice margins, shown at 1:1.
const QUEST_TRACKER_BACKING := "ui_quest_tracker_backing"
const QUEST_TRACKER_SIZE := Vector2(480, 320)
const QUEST_TRACKER_MARGIN := 32

## R1 selected-character panel (approved 2026-12-14; files keep their Candidate provenance).
## 600x480 source shown at 300x240 logical; 40 px source margins (20 logical); pointers at
## natural size.
const INFO_PANEL := "ui_hud_info_panel"
const INFO_PANEL_SIZE := Vector2(300, 240)
const INFO_PANEL_MARGIN := 40
const INFO_HEADER_LEFT := "ui_hud_info_header_left"
const INFO_HEADER_RIGHT := "ui_hud_info_header_right"
const INFO_HEADER_STAR := "ui_hud_info_header_star"
const INFO_POINTER_LEFT := "ui_hud_info_pointer_left"
const INFO_POINTER_UP := "ui_hud_info_pointer_up"

## Dialogue family UI-DLG-001..007 (approved). Nine-slice L100 R100 T180 B100 (source px).
const DIALOGUE_PANEL := "ui_dialogue_panel_base_nineslice"
const DIALOGUE_SLICE := [100, 180, 100, 100]  # left, top, right, bottom
const DIALOGUE_DIVIDER_LEFT := "ui_dialogue_divider_left"
const DIALOGUE_DIVIDER_RIGHT := "ui_dialogue_divider_right"
const DIALOGUE_DIVIDER_STAR := "ui_dialogue_divider_star"
const DIALOGUE_TAIL_BOTTOM := "ui_dialogue_tail_bottom"
const DIALOGUE_TAIL_LEFT := "ui_dialogue_tail_left"

## Crafting A and B families (runtime derivatives of the approved sources in art_source/crafting).
const CRAFT_BACKDROP := "crafting_a01_backdrop"
const CRAFT_TITLE_BANNER := "crafting_a02_title_banner"
const CRAFT_DIVIDER := "crafting_a03_divider"
const CRAFT_DIVIDER_VERTICAL := "crafting_a04_divider_vertical"
const CRAFT_WASH := "crafting_a05_wash"
const CRAFT_FOOTER := "crafting_a06_footer"
const CRAFT_SCROLL_TRACK := "crafting_a07_scroll_track"
const CRAFT_SCROLL_HANDLE := "crafting_a08_scroll_handle"
const CRAFT_TAB_ACTIVE := "crafting_b01_tab_active"
const CRAFT_TAB_INACTIVE := "crafting_b01_tab_inactive"
const CRAFT_STONE_BAR := "crafting_b02_stone_bar"
const CRAFT_SELECTION := "crafting_b03_selection_highlight"
const CRAFT_DROPDOWN_CLOSED := "crafting_b05a_dropdown_closed"
const CRAFT_DROPDOWN_OPEN := "crafting_b05b_dropdown_open"
const CRAFT_SEARCH_FIELD := "crafting_b06a_search_field"
const CRAFT_MAGNIFIER := "crafting_b06b_magnifier"
const CRAFT_BUTTON_PRIMARY := "crafting_b07_primary_button"
const CRAFT_BUTTON_SECONDARY := "crafting_b08_secondary_button"
const CRAFT_QUANTITY := "crafting_b09_quantity_selector"
const CRAFT_TOOLTIP := "crafting_b10_tooltip"
const CRAFT_DISCLOSURE := "crafting_b11_disclosure"
## B11 shows at about 14 to 16 px wide; rotate -90 degrees for the collapsed state.
const CRAFT_DISCLOSURE_WIDTH := 16.0

# --- Weight and experience ----------------------------------------------------------------------
## Encumbrance tier colours (comfortable, burdened, overloaded, straining, too heavy).
const LOAD_COLORS := [Color("90c39c"), Color("e9c76a"), Color("f0a46c"), Color("d86b79"), Color("b8434f")]
## Bar fill art per tier (UiResourceBar kinds) until dedicated weight fills are painted.
const LOAD_FILLS := [&"working_stamina", &"nourishment", &"nourishment", &"health", &"health"]
const XP_COMBAT := Color("e9c76a")
const XP_SKILL := Color("8fd0c9")


static func grade_color(grade: StringName) -> Color:
	return GRADE_COLORS.get(grade, MIST)


# --- S09-smelting, S09-forging, S09-quenching (crafting minigame views) -------------------------
## Smelting forge VFX v2 (assets/ui/smelting/forge), over the modular furnace pilot.
const SMELT_FX_FLAME := "flame_particle"
const SMELT_FX_EMBER := "ember_particle"
const SMELT_FX_SMOKE := "smoke_particle"
const SMELT_FX_GLOW := "heat_glow"
const SMELT_FX_GUST := "air_gust"
const SMELT_FX_SHARED := ["overarching_flame_tall", "overarching_flame_broad"]
const SMELT_FX_WINDSWEPT := "overarching_flame_windswept"
const SMELT_BELLOWS_FRAME := "bellows_frame"
const SMELT_BELLOWS_EXPANDED := "bellows_leather_expanded"
const SMELT_BELLOWS_COMPRESSED := "bellows_leather_compressed"
## Bellows layers share a 1774x887 canvas: nozzle flange tip and the leather's centreline.
const SMELT_BELLOWS_NOZZLE := Vector2(1724, 447)
## Leather height compressed / expanded (the leather squeezes toward its centreline).
const SMELT_BELLOWS_SQUEEZE := 0.35
## Smelting delta v01 (assets/ui/smelting). Shovel and crucible tongs are assembled fallbacks.
const SMELT_COAL := ["smelt_coal_01", "smelt_coal_02", "smelt_coal_03", "smelt_coal_04",
		"smelt_coal_05", "smelt_coal_06"]
const SMELT_ASH := ["smelt_ash_fragment_01", "smelt_ash_fragment_02", "smelt_ash_fragment_03",
		"smelt_ash_fragment_04", "smelt_ash_fragment_05", "smelt_ash_fragment_06"]
const SMELT_ASH_FLAKES := ["smelt_ash_flake_01", "smelt_ash_flake_02", "smelt_ash_flake_03",
		"smelt_ash_flake_04"]
const SMELT_DUST := ["smelt_ash_dust_01", "smelt_ash_dust_02", "smelt_ash_dust_03",
		"smelt_ash_dust_04", "smelt_ash_dust_05", "smelt_ash_dust_06"]
const SMELT_CRUCIBLE_REAR := "smelt_crucible_rear_alpha_candidate_full_canvas"
const SMELT_CRUCIBLE_FRONT := "smelt_crucible_foreground_full_canvas"
const SMELT_CRUCIBLE_LIQUID := "smelt_crucible_liquid"
## Crucible preview stack (handoff): 1312x1199 space, rear at 90% offset (65,7), liquid shown at
## 1000x420. The liquid's top edge runs from just under the front rim (empty) to FULL (melted).
const SMELT_CRUCIBLE_CANVAS := Vector2(1312, 1199)
const SMELT_CRUCIBLE_REAR_SCALE := 0.9
const SMELT_CRUCIBLE_REAR_OFFSET := Vector2(65, 7)
const SMELT_CRUCIBLE_LIQUID_SIZE := Vector2(1000, 420)
const SMELT_CRUCIBLE_LIQUID_TOP_EMPTY := 392.0
const SMELT_CRUCIBLE_LIQUID_TOP_FULL := 214.0
const SMELT_SHOVEL := "smelt_shovel_assembled"
## Middle of the shovel's scoop in its 2088x470 canvas (the blade point the simulation uses).
const SMELT_SHOVEL_BLADE := Vector2(360, 250)
const SMELT_SHOVEL_LENGTH := 230.0
const SMELT_CRUCIBLE_TONGS := "smelt_crucible_tongs_assembled"
const SMELT_BRUSH_HEAD := "smelt_brush_head"
const SMELT_BRUSH_HANDLE := "smelt_brush_handle"
## Ferrule end of the handle (its 1191x213 canvas), joined to the head's top centre.
const SMELT_BRUSH_FERRULE := Vector2(30, 107)
const SMELT_HEAT_FRAME := "smelt_heat_frame"
## Slot inside the heat gauge frame (251x1007 canvas) that the tintable strip fills.
const SMELT_HEAT_SLOT := Rect2(70, 102, 114, 801)
const SMELT_HEAT_STRIP := "smelt_heat_tintable_strip"
const SMELT_HEAT_POINTER := "smelt_heat_pointer"
const SMELT_HEAT_TREND_UP := "smelt_heat_trend_up"
const SMELT_HEAT_TREND_DOWN := "smelt_heat_trend_down"
const SMELT_DIAL_FACE := "smelt_draught_face"
const SMELT_DIAL_NEEDLE := "smelt_draught_needle"
const SMELT_DIAL_CAP := "smelt_draught_pivot_cap"
## Needle pivot (centre of its boss) in its 128x511 crop, and the face's centre in 502x517.
const SMELT_DIAL_PIVOT := Vector2(64, 454)
const SMELT_DIAL_CENTRE := Vector2(250, 259)
const SMELT_BACKDROP := "smelt_workshop_backdrop_candidate"
## Minigame panel text sizes at 1080p (dense readouts, labels, the step title).
const MINIGAME_TEXT_SMALL := FONT_DENSE
const MINIGAME_TEXT := FONT_DENSE + 2
const MINIGAME_TITLE := FONT_SECTION
## Translucent wash behind minigame readout panels (over painted backdrops).
const MINIGAME_PANEL := Color(0.06, 0.07, 0.12, 0.82)
const MINIGAME_TRACK := Color(0.16, 0.15, 0.2, 1.0)
## Anvil forging set v01 (assets/ui/forging, approved 2026-12-14).
const FORGE_ANVIL := "forge_anvil_northlight"
## The 14x8 work grid on the anvil's flat face, in the anvil's 1659x948 source px.
const FORGE_ANVIL_FACE := Rect2(400, 170, 1060, 606)
const FORGE_METAL_FLAT := "forge_metal_flat"
const FORGE_METAL_WORKED := "forge_metal_worked"
const FORGE_METAL_LUMP := "forge_metal_lump"
const FORGE_METAL_THIN := "forge_metal_thin"
## Cells per repeat of a metal texture across the grid (so the face reads as one sheet).
const FORGE_METAL_REPEAT := 4
const FORGE_TONGS_OPEN := "forge_tongs_open"
const FORGE_TONGS_GRIP := "forge_tongs_grip"
## Hinge rivet of each tongs painting (1768 wide; about 31% x), the shared anchor for the swap.
const FORGE_TONGS_HINGE_OPEN := Vector2(548, 171)
const FORGE_TONGS_HINGE_GRIP := Vector2(552, 138)
## Where the grip jaws hold the billet, relative to the hinge (grip painting px).
const FORGE_TONGS_JAW := Vector2(-470, 0)
const FORGE_TONGS_LENGTH := 360.0
const FORGE_BAR_TRACK := "forge_bar_track"
const FORGE_BAR_FILL := "forge_bar_tintable_fill"
const FORGE_BAR_MARKER := "forge_bar_marker"
const FORGE_ROUND_MARKER := "forge_round_marker"
const FORGE_RACK_SLOT := "forge_rack_slot_base"
const FORGE_BURN := "forge_burn_overlay"
const FORGE_FX_SPARK := "forge_fx_spark"
const FORGE_FX_CHIP := "forge_fx_chip"
const FORGE_FX_FLASH := "forge_fx_flash"
## Quench reference art (assets/ui/quench, approved_reference).
const QUENCH_BODY := "quench_liquid_body"
const QUENCH_BODY_NEUTRAL := "quench_liquid_body_neutral"
const QUENCH_SURFACE := "quench_liquid_surface"
const QUENCH_SURFACE_NEUTRAL := "quench_liquid_surface_neutral"
const QUENCH_SUBMERSION_MASK := "quench_submersion_mask"
const QUENCH_RIPPLES := ["quench_ripple_smooth", "quench_ripple_irregular", "quench_ripple_broken"]
