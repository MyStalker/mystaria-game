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

# --- N01, S11 (dialogue panel, bounty prompt) -------------------------------------------------
## Dialogue panel assembly (ASSET_CATALOGUE.md UI-DLG-002..007). Positions are in SOURCE pixels,
## relative to the panel's top-left; the whole art layer is drawn at DIALOGUE_ART_SCALE, so the
## approved proportions hold at any panel size.
const DIALOGUE_ART_SCALE := 0.5
const DIALOGUE_RAIL_LEFT := Vector2(14, 153)
## The star sits at floor((w - star_w) / 2) + DIALOGUE_STAR_NUDGE_X, y DIALOGUE_STAR_Y (native size).
const DIALOGUE_STAR_NUDGE_X := 12
const DIALOGUE_STAR_Y := 124
## The right rail starts this far inside the star's right edge.
const DIALOGUE_RAIL_RIGHT_TUCK := 8
## Where the rails end, matching the approved master (left: under the star; right: frame inset).
const DIALOGUE_RAIL_LEFT_TUCK := 4
const DIALOGUE_RAIL_RIGHT_INSET := 10
## Tails render behind the panel and overlap it by about this much (source px).
const DIALOGUE_TAIL_OVERLAP := 12
## PROPOSED, not approved: at 12 px the tail's own rounded border shows beside the panel frame
## (see the tails capture); about 40 px tucks it under the frame. Not used by default.
const DIALOGUE_TAIL_OVERLAP_PROPOSED := 40
## The base PNG keeps a 1 px light extraction line just inside its 4 px transparent padding on
## the left, right and bottom edges (visible on dark ground). The art layer leaves out this many
## outer source px (padding, that line, and one more so linear filtering cannot sample the line);
## slice lines stay on the same source pixels, so the approved L100 T180 R100 B100 assembly is
## unchanged. Set 0 to draw the PNG whole.
const DIALOGUE_EDGE_TRIM := 6
## Header text band and body start (source px): the name sits in the band above the rails; the
## body starts under the star.
const DIALOGUE_HEADER_BAND := Vector2(22, 150)
const DIALOGUE_BODY_TOP := 214
## Logical (1080p) layout of the two-portrait composition.
const DIALOGUE_PANEL_MIN := Vector2(1200, 440)
const DIALOGUE_PORTRAIT_SIZE := Vector2(300, 420)
const DIALOGUE_PORTRAIT_GLYPH := Vector2(128, 128)
const DIALOGUE_GAP := 12
const DIALOGUE_SCREEN_MARGIN := 32
const DIALOGUE_SPEAKER_COLOR := GOLD
## Dims the world and HUD behind an open conversation (and keeps clicks off the world).
const DIALOGUE_SCRIM := Color(0.06, 0.07, 0.13, 0.62)
## Inactive speaker portraits are dimmed; the active one is full colour with a gold edge.
const DIALOGUE_INACTIVE_MODULATE := Color(0.52, 0.52, 0.6, 1.0)
const DIALOGUE_ACTIVE_BORDER := GOLD
const DIALOGUE_CHOICE_MIN_HEIGHT := 44
const DIALOGUE_CHOICE_HOVER := Color(0.29, 0.26, 0.43, 0.6)
const DIALOGUE_CHOICE_PRESSED := Color(0.16, 0.18, 0.3, 0.85)
## Keyboard focus on a choice row: ivory, not the shared violet ring, because violet on a choice
## means "temporary" here.
const DIALOGUE_FOCUS_RING := Color(0.96, 0.95, 0.9, 0.8)
const DIALOGUE_SYMBOL_SIZE := Vector2(30, 30)
## Choice symbols: quest offer "!", quest turn-in "?" (approved); the temporary-choice mark is a
## small violet diamond (proposed placeholder: no symbol was specified).
const DIALOGUE_SYMBOL_QUEST_OFFER := "!"
const DIALOGUE_SYMBOL_QUEST_TURN_IN := "?"
## Bounty "E: ..." prompt above the hotbar (native 1080p).
const PROMPT_OUTLINE := 6
const PROMPT_GAP := 12
