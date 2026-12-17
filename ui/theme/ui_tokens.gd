class_name UiTokens
extends RefCounted
## Shared look values for the dark watercolor UI (UI_REFERENCE_DIRECTION.md: technical UI asset
## specification, approved 2026-12-11). Everything that draws the new UI reads colours, sizes and
## asset paths from here, so tuning happens in one place.
##
## Sizes are logical pixels at the 1920x1080 base layout.

# --- Palette ------------------------------------------------------------------------------------
## TRIAL VALUES, final approval after the composited contrast check. These are the "candidate
## palette from component board" hexes of UI_REFERENCE_DIRECTION.md (technical UI asset
## specification), which the author approved as the production baseline on 2026-12-11 "subject to
## technical regression testing", and Morrie's Dec 14 brief confirmed them as the trial palette.
## tests/unit/test_ui_contrast.gd checks every text token on its intended surface (4.5:1 text,
## 3:1 shapes and large text); the open question (does the painted watercolor composite change
## the verdict?) is recorded in docs/DEVLOG.md under F1.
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
## Disabled text. Contrast rules exempt inactive controls (WCAG 1.4.3), but it still clears
## 3:1 on night and indigo so a disabled label stays legible.
const TEXT_DISABLED := Color(0.62, 0.6, 0.66, 0.75)

## Keyboard / controller focus ring: the violet of the approved B01 "focused" art (the art's corner
## brackets are used where a family has them; this colour draws the ring everywhere else).
const FOCUS_RING := SHIMMER
const FOCUS_RING_WIDTH := 2
## Ordinary (non-Shimmer) selection.
const SELECTION := GOLD

# --- Functional colours (these win over decoration) ---------------------------------------------
const HEALTH := Color("d86b79")
const MANA := Color("76afdf")
const HYDRATION := Color("6ac6d5")
const NOURISHMENT := Color("d4a965")
const STAMINA := Color("90c39c")
const QUEST := Color("f5d36b")
const TEMPORARY_DIALOGUE := Color("c8a7f3")
const WARNING := Color("f0a46c")

# --- HUD messages (F5) ---------------------------------------------------------------------------
## "E: ..." prompts, short hints, the controls line and the backing pill they sit on, so they stay
## readable over any part of the world.
const HUD_PROMPT := IVORY
const HUD_HINT := Color("ffd18c")
const HUD_CONTROLS := TEXT_DIM
const HUD_MESSAGE_BACKING := Color(0.059, 0.071, 0.125, 0.82)
## Alert levels for top-centre warnings: danger, nearby, caution.
const ALERT_DANGER := Color("ff6a5c")
const ALERT_NEARBY := WARNING
const ALERT_CAUTION := Color("ffd18c")

## Grade colours and letters. Always show the letter; F also gets a cross.
const GRADE_COLORS := {
	&"S": Color("e8b923"),
	&"A": Color("3fa34d"),
	&"B": Color("f2e24b"),
	&"C": Color("d64541"),
	&"F": Color("2b2b2b"),
}
## Letter colour on each grade ribbon (dark on light ribbons, light on dark ones). A takes ink:
## ivory on the A green is only 2.8:1, ink is 4.5:1 (F1 contrast check, 2026-12-15).
const GRADE_TEXT := {
	&"S": INK,
	&"A": INK,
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

# --- Nine-slice margins (logical px; technical UI production standard, approved 2026-12-11) ------
const SLICE_MAIN := 32
const SLICE_SUPPORT := 16
const SLICE_DIALOGUE := 24
const SLICE_TOOLTIP := 12
const BUTTON_PAD_H := 16
const BUTTON_PAD_V := 12

# --- Contrast minimums (WCAG 2.x ratios; text 4.5:1, large text and essential shapes 3:1) ---------
const CONTRAST_TEXT := 4.5
const CONTRAST_SHAPE := 3.0

# --- Component sizes -----------------------------------------------------------------------------
const INVENTORY_SLOT := Vector2(96, 96)
const SHIMMER_SLOT := Vector2(96, 96)
const EQUIPMENT_SLOT := Vector2(80, 80)
const ITEM_ICON := Vector2(80, 80)
const FUNCTIONAL_ICON := Vector2(32, 32)
const ACTION_SLOT := Vector2(64, 64)
const INITIATIVE_PORTRAIT := Vector2(72, 72)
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
## Blacksmithing face (recipe names and the smithing headings). Interim: Metamorphous (OFL, see
## assets/fonts/Metamorphous-OFL.txt) until Morrie's own smithing letterforms are traced, as
## Lanternwood was. To swap it, change this one path.
const FONT_SMITHING := "res://assets/fonts/Metamorphous-Regular.ttf"
## Smithing letters at rest (ash) and lit when their thing is chosen (ember, with a glow).
const SMITH_TEXT_REST := Color("b9aa9a")
const SMITH_TEXT_LIT := Color("ffd27a")
const SMITH_GLOW := Color(1.0, 0.45, 0.12, 0.85)
const SMITH_GLOW_SIZE := 6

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

## Quest tracker J1 (approved): 480x320 source, 32 px nine-slice margins, shown at half scale (per ASSET_CATALOGUE).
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


## Every text colour token, the surface it is meant to sit on, and whether it is only used for
## large text (24 px and up, or 19 px bold; 3:1 then). tests/unit/test_ui_contrast.gd checks
## each pair against CONTRAST_TEXT / CONTRAST_SHAPE. Add a row when you add a text token.
const TEXT_PAIRS := [
	# [name, text colour, background, large-only]
	["text on night", TEXT, NIGHT, false],
	["text on indigo", TEXT, INDIGO, false],
	["text on twilight", TEXT, TWILIGHT, false],
	["dim text on night", TEXT_DIM, NIGHT, false],
	["dim text on indigo", TEXT_DIM, INDIGO, false],
	["gold section on night", GOLD, NIGHT, false],
	["gold section on indigo", GOLD, INDIGO, false],
	["ink on ivory", TEXT_ON_IVORY, IVORY, false],
	["ink on mist", TEXT_ON_IVORY, MIST, false],
	["dim ink on ivory", TEXT_ON_IVORY_DIM, IVORY, false],
	["dim ink on mist", TEXT_ON_IVORY_DIM, MIST, false],
	["quest marker on night", QUEST, NIGHT, false],
	["warning on night", WARNING, NIGHT, false],
	["temporary dialogue on night", TEMPORARY_DIALOGUE, NIGHT, false],
	["health text on night", HEALTH, NIGHT, false],
	["danger alert on night", ALERT_DANGER, NIGHT, false],
	["nearby alert on night", ALERT_NEARBY, NIGHT, false],
	["caution alert on night", ALERT_CAUTION, NIGHT, false],
	["mana text on night", MANA, NIGHT, false],
	["stamina text on night", STAMINA, NIGHT, false],
	["skill XP on night", XP_SKILL, NIGHT, false],
	["prompt on its backing", HUD_PROMPT, HUD_MESSAGE_BACKING, false],
	["hint on its backing", HUD_HINT, HUD_MESSAGE_BACKING, false],
	["controls line on its backing", HUD_CONTROLS, HUD_MESSAGE_BACKING, false],
	["disabled text on night", TEXT_DISABLED, NIGHT, true],
	["grade S letter", GRADE_TEXT[&"S"], GRADE_COLORS[&"S"], true],
	["grade A letter", GRADE_TEXT[&"A"], GRADE_COLORS[&"A"], true],
	["grade B letter", GRADE_TEXT[&"B"], GRADE_COLORS[&"B"], true],
	["grade C letter", GRADE_TEXT[&"C"], GRADE_COLORS[&"C"], true],
	["grade F letter", GRADE_TEXT[&"F"], GRADE_COLORS[&"F"], true],
]

## Essential shapes (focus ring, selection, bar fills) against the surfaces they sit on: 3:1.
const SHAPE_PAIRS := [
	["focus ring on night", FOCUS_RING, NIGHT],
	["focus ring on indigo", FOCUS_RING, INDIGO],
	["selection on night", SELECTION, NIGHT],
	["health fill on track", HEALTH, NIGHT],
	["mana fill on track", MANA, NIGHT],
	["hydration fill on track", HYDRATION, NIGHT],
	["nourishment fill on track", NOURISHMENT, NIGHT],
	["stamina fill on track", STAMINA, NIGHT],
	["Shimmer fill on track", SHIMMER, NIGHT],
]


static func grade_color(grade: StringName) -> Color:
	return GRADE_COLORS.get(grade, MIST)


## WCAG relative luminance of an sRGB colour (alpha ignored).
static func luminance(c: Color) -> float:
	var ch := func(v: float) -> float:
		return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


## WCAG contrast ratio of `fg` over `bg`. A translucent `bg` (a backing pill over the world) is
## taken over white, its worst case; a translucent `fg` is then composited over that.
static func contrast(fg: Color, bg: Color) -> float:
	var under := bg if bg.a >= 1.0 else Color.WHITE.lerp(Color(bg.r, bg.g, bg.b), bg.a)
	var solid := under.lerp(Color(fg.r, fg.g, fg.b), fg.a)
	var a := luminance(solid)
	var b := luminance(under)
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
# --- S02 S01 S03 S04 (HUD worker) ---------------------------------------------------------------
## Quest tracker on J1: the catalogue's intended display is 240x160 (2x source, 16 px margins), so
## the backing draws at half scale and stretches to the tracker's width and content height. The
## top band (hairline and star, 56 source rows) never stretches vertically; its star block keeps
## its width.
const QUEST_TRACKER_WIDTH := 340.0
const QUEST_TRACKER_ART_SCALE := 0.5
const QUEST_TRACKER_SLICE := [32, 56, 32, 32]  # left, top, right, bottom (source px)
const QUEST_TRACKER_STAR_BLOCK := 64.0  # source px kept unstretched around the centred star
## Text inset inside the backing (display px): left, top (clears the hairline), right, bottom.
const QUEST_TRACKER_PAD := [20, 26, 16, 16]
const QUEST_TRACKER_TITLE := 19
const QUEST_TRACKER_OBJECTIVE := 16
const QUEST_TRACKER_FOOTER := 14
const QUEST_TRACKER_TEXT := Color("ece4d0")
const QUEST_TRACKER_DONE := Color("9fd88a")
const QUEST_TRACKER_FOOTER_TEXT := Color("c9c2b3")
## Minimap markers: how often the marker list is rebuilt (s), how far inside the disc edge an
## out-of-range quest or turn-in marker is pinned (px), and the player arrow's turn rate (1/s).
const MINIMAP_MARKER_REFRESH := 0.2
const MINIMAP_MARKER_RIM_INSET := 14.0
const MINIMAP_ARROW_TURN_RATE := 14.0
## Hotbar: size of the offensive sunburst on attack slots, and the radius of the centre dot that
## marks a preview pip (shape cue for grayscale).
const HOTBAR_OFFENSIVE_MARK := 18.0
const HOTBAR_PREVIEW_DOT := 2.5
## Combat HUD: gap between the combat log window and the screen edge.
const COMBAT_LOG_MARGIN := 18.0
## Combat inspect panel on R1 (300x240 logical): name band, divider rule, body, bars, icons, and
## where the half-scale up pointer sits relative to the panel's top edge.
const INSPECT_NAME_SIZE := 20
const INSPECT_HEADER_TOP := 12.0
const INSPECT_HEADER_HEIGHT := 30.0
const INSPECT_RULE_Y := 48.0
const INSPECT_BODY_TOP := 60.0
const INSPECT_BAR_HEIGHT := 22.0
const INSPECT_STATUS_ICON := 20.0
const INSPECT_POINTER_TOP := -7.0
## Gap between the initiative row's banner and the inspect panel.
const INSPECT_GAP := 6.0
## Group Q rising fill inside initiative portraits (opacity of the health / Shimmer wash).
const INITIATIVE_FILL_ALPHA := 0.32
## Flow Mode toggle on the hotbar's top row.
const FLOW_BUTTON := Vector2(120, 38)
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
# --- S08, S09 (crafting screen and its step bar, review and Guide) -------------------------------
## Native 1080p layout of the full-screen profession page. The art ids are the CRAFT_* tokens
## above; these are the sizes the screen draws them at.
const CRAFT_PAGE_MARGIN := 32
const CRAFT_HEADER_HEIGHT := 112.0
## The painted BLACKSMITHING heading's height on the A02 banner (Morrie's 09 shared UI art, cut to
## its lettering and glow; the letters are about 40% of this).
const CRAFT_HEADING_ART_HEIGHT := 84.0
const CRAFT_FOOTER_HEIGHT := 92.0
const CRAFT_CATALOGUE_WIDTH := 440.0
## The finished-item illustration takes this share of the body (the right third).
const CRAFT_ART_SHARE := 0.3
const CRAFT_ART_ICON := 320.0
const CRAFT_ROW_HEIGHT := 56.0
const CRAFT_ROW_ICON := 40.0
const CRAFT_MATERIAL_SLOT := Vector2(64, 64)
const CRAFT_NODE_SIZE := Vector2(148, 132)
const CRAFT_NODE_ICON := 48.0
const CRAFT_GRADE_BADGE := 28.0
const CRAFT_TAB_SIZE := Vector2(250, 56)
const CRAFT_CONTROL_HEIGHT := 56.0
const CRAFT_ACTION_BUTTON := Vector2(208, 56)
const CRAFT_QUANTITY_SIZE := Vector2(184, 56)
## Display limit of the quantity selector (a field width, not a rule: repeats stop on their own
## when materials or mana run out).
const CRAFT_QUANTITY_MAX := 99
const CRAFT_SEARCH_ICON := 28.0
const CRAFT_SCROLL_WIDTH := 24.0
## A08 handle length as a share of the usable track (approved: 20 to 25 %).
const CRAFT_SCROLL_HANDLE_SHARE := 0.22
const CRAFT_DIVIDER_HEIGHT := 14.0
const CRAFT_DIVIDER_ALPHA := 0.8
const CRAFT_CATEGORY_DIVIDER_ALPHA := 0.45
const CRAFT_BAR_SIZE := Vector2(300, 26)
const CRAFT_DRAWER_WIDTH := 460.0
const CRAFT_CARD_WIDTH := 760.0
const CRAFT_GUIDE_WIDTH := 1000.0
const CRAFT_STEP_CHIP := Vector2(208, 76)
const CRAFT_STEP_BAR_HEIGHT := 104.0
## Card / tooltip backing (B10) and other painted controls are drawn at these scales of their
## runtime derivative (their source pixels are 3x to 6x the logical size).
const CRAFT_CARD_SCALE := 0.5
const CRAFT_SELECTION_ALPHA := 0.85
const CRAFT_ROW_ALPHA := 0.9
## Overlay behind the Guide and the dim over the backdrop behind open cards.
const CRAFT_SHADE := Color(0.03, 0.02, 0.03, 0.72)
## Required-material status (always with its word and marker shape, never colour alone).
const CRAFT_STATUS_READY := STAMINA
const CRAFT_STATUS_SHORT := WARNING
const CRAFT_STATUS_MISSING := HEALTH
## Text on the closed dropdown (B05a, ivory parchment) and the title banner (A02).
const CRAFT_PARCHMENT_TEXT := INK
## Guide temperature band swatches (always beside their numbers).
const CRAFT_BAND_SMELT := Color("ffd14d")
const CRAFT_BAND_POUR := Color("ff9e40")
const CRAFT_BAND_FORGE := Color("f26b33")
const CRAFT_BAND_QUENCH := Color("73b3f2")
## Width of the Unfinished Projects and Records ledgers.
const CRAFT_LEDGER_WIDTH := 1240.0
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
# --- S05 S07 S10 ---------------------------------------------------------------------------------
## Equipment slots on the pack window (2 hands, 10 accessories, 1 armour ensemble) use
## EQUIPMENT_SLOT from the component sizes section.
## Tool belt (professional shortcut references) and small slots in shop rows.
const SMALL_SLOT := Vector2(72, 72)
## Filter symbol toggle (UiFilterBar) and the symbol glyph drawn inside it.
const FILTER_SYMBOL := Vector2(56, 48)
const FILTER_GLYPH := 26.0
## Placeholder character figure behind the equipment slots (no portrait art yet).
const EQUIPMENT_FIGURE := Vector2(208, 432)
## Rich item tooltip (UiItemTooltip): body width, the diagram's icon size and the grade chip.
const TOOLTIP_WIDTH := 340.0
const TOOLTIP_DIAGRAM_ICON := Vector2(32, 32)
const TOOLTIP_GRADE_CHIP := Vector2(28, 28)
## Comparison colours in tooltips (better / worse than what is equipped).
const COMPARE_BETTER := STAMINA
const COMPARE_WORSE := HEALTH
## Infinity mark for unlimited shop stock.
const INFINITY_GLYPH := "∞"
## Shop screen (S07): the two list columns and a row's height.
const SHOP_LIST_WIDTH := 640.0
const SHOP_ROW_HEIGHT := 88.0
## Illustrated interiors (S10): the object caption is the DisplayTitle size times this, so it
## follows the theme's text size; outline and the transition's dark.
const INTERIOR_CAPTION_SCALE := 1.2
const INTERIOR_CAPTION_OUTLINE := Color(0.06, 0.04, 0.05, 0.9)
const INTERIOR_CAPTION_OUTLINE_SIZE := 8
const INTERIOR_HINT_OUTLINE_SIZE := 6
const INTERIOR_FADE := Color(0.02, 0.015, 0.02, 1.0)
# --- S06 ---------------------------------------------------------------------------------------
## Pause menu (S06): window width, its stacked buttons, the dim over the game and its dividers.
const PAUSE_WINDOW_WIDTH := 520.0
const PAUSE_BUTTON := Vector2(280, 52)
const PAUSE_DIM := Color(0.02, 0.02, 0.04, 0.62)
const PAUSE_RULE := Color(GOLD, 0.35)
## Settings screen (S06). The window is at most SETTINGS_WINDOW; on a smaller visible area (large
## UI scale) it shrinks to fit with SETTINGS_MARGIN around it and its page scrolls.
const SETTINGS_WINDOW := Vector2(1200, 800)
const SETTINGS_MARGIN := 32.0
const SETTINGS_TAB_WIDTH := 260.0
## A setting's name column, its slider and the value after it ("100%").
const SETTINGS_LABEL_WIDTH := 240.0
const SETTINGS_SLIDER_WIDTH := 420.0
const SETTINGS_VALUE_WIDTH := 72.0
## One choice of a row of choices (minigame speed 100 / 85 / 70 / 50 %).
const SETTINGS_CHOICE := Vector2(120, 48)
## Key reference grids (Controls): the name column and the key column (long key lists wrap).
const SETTINGS_KEY_NAME_WIDTH := 200.0
const SETTINGS_KEY_WIDTH := 160.0
# --- N03 (Hero and Professions pages of the pack window) ----------------------------------------
## Ivory character card on the Hero page.
const CHAR_CARD_WIDTH := 360.0
## The list of derived numbers (one selectable row each) beside the breakdown panel.
const CHAR_STAT_LIST_WIDTH := 300.0
const CHAR_STAT_ROW_HEIGHT := 44.0
## Selectable rows and tiles: hover wash, selected wash and its gold edge, the breakdown panel.
const CHAR_ROW_HOVER := Color(0.29, 0.259, 0.431, 0.45)
const CHAR_ROW_SELECTED := Color(0.137, 0.165, 0.275, 0.92)
const CHAR_ROW_EDGE := GOLD
const CHAR_ROW_RADIUS := 8
const CHAR_PANEL_BG := Color(0.059, 0.071, 0.125, 0.72)
const CHAR_PANEL_BORDER := Color(0.29, 0.259, 0.431, 0.9)
## "What one more point would do" lines in the breakdown.
const CHAR_PER_POINT := STAMINA
## Symbol-first profession tiles: tile width, badge (symbol ring) size.
const PROFESSION_TILE_WIDTH := 420.0
const PROFESSION_BADGE := Vector2(84, 84)
## Step record chips on the Professions page (grade letter chip, the chip's cell width).
const RECORD_GRADE_CHIP := Vector2(36, 36)
const RECORD_STEP_WIDTH := 132.0
const RECORD_NONE := Color(0.29, 0.259, 0.431, 0.6)
# --- N05 N04 -------------------------------------------------------------------------------------
## Flow Mode settings panel (N05): width, limit rows (check label column, slider, value column),
## the thin gold rule between its parts, and how long the Flow Mode hotkey must be held to open it
## (a shorter press is a tap, which toggles Flow Mode).
const FLOW_PANEL_WIDTH := 620.0
const FLOW_LIMIT_LABEL_WIDTH := 236.0
const FLOW_SLIDER_WIDTH := 180.0
const FLOW_LIMIT_VALUE_WIDTH := 120.0
const FLOW_RULE := Color(GOLD, 0.35)
const FLOW_HOLD_SECONDS := 0.4
## Attic bed panel (N04): width, the stat-name column and the value columns of its preview.
const HOME_BED_PANEL_WIDTH := 560.0
const HOME_BED_NAME_WIDTH := 180.0
const HOME_BED_VALUE_WIDTH := 120.0
## How far above the screen's middle the attic's home storage window sits (clear of the vitals).
const HOME_OVERLAY_LIFT := 72.0
# --- S12 -----------------------------------------------------------------------------------------
## Developer tools (DevTheme: F10 debug panel, UI preview tool bar): plain flat boxes, no art.
const DEV_PANEL_BG := Color(0.059, 0.071, 0.125, 1.0)
const DEV_EDGE := Color(0.29, 0.259, 0.431, 0.9)
const DEV_RADIUS := 4
## The F10 panel's width and its gap from the screen edges (native 1080p px).
const DEV_PANEL_WIDTH := 720.0
const DEV_PANEL_MARGIN := 16.0
## Width of a balance value box, and of the seed box.
const DEV_SPIN_WIDTH := 150.0
const DEV_SEED_WIDTH := 190.0
# --- prog: Level Up page and level-up notice ----------------------------------------------------
## Level Up page (pack window): the spending card's width, a stepper button, the pending-points and
## value columns, and the before/after table's columns.
const LEVEL_CARD_WIDTH := 600.0
const LEVEL_STEP_BUTTON := Vector2(44, 44)
## Half the stroke length of the stepper's drawn +/- glyph, as a share of the button's side.
const LEVEL_STEP_GLYPH := 0.2
## The Level Up page's minimum width, so the window does not resize while planning.
const LEVEL_PAGE_MIN_WIDTH := 1620.0
const LEVEL_NAME_WIDTH := 190.0
const LEVEL_VALUE_WIDTH := 64.0
const LEVEL_PENDING_WIDTH := 56.0
const LEVEL_TABLE_NAME_WIDTH := 230.0
const LEVEL_TABLE_VALUE_WIDTH := 110.0
## Rows the preview changes, and the "work in progress" tag.
const LEVEL_CHANGED := COMPARE_BETTER
const LEVEL_CHANGED_ROW := Color(COMPARE_BETTER, 0.16)
const LEVEL_WIP := WARNING
## The level-up notice at the top of the screen: its width.
const LEVEL_NOTICE_WIDTH := 640.0
# --- Attic smithy (Stalker 2026-12-15: workshop door, room, forge flow) -------------------------
## The step strip across the top of the attic while crafting: its shade band (over the painted
## room, so the chips read) and the gap under it before the object caption.
const ATTIC_STRIP_SHADE := Color(0.02, 0.015, 0.03, 0.62)
const ATTIC_STRIP_GAP := 12.0
## The selector arrow over the station to click next (placeholder shape): its width, how far it
## bobs, how fast, the soft gold disc behind it, its fill and its drop shadow.
const ATTIC_ARROW_WIDTH := 72.0
const ATTIC_ARROW_BOB := 12.0
const ATTIC_ARROW_BOB_SPEED := 3.2
const ATTIC_ARROW_GLOW := Color(1.0, 0.82, 0.45, 0.35)
const ATTIC_ARROW_TINT := Color(1.0, 0.9, 0.62, 1.0)
const ATTIC_ARROW_SHADOW := Color(0.05, 0.03, 0.04, 0.55)
## Gap between the arrow's tip and the top of the station it points at.
const ATTIC_ARROW_GAP := 6.0
## The step card in the bottom-right corner and the finished card in the middle.
const ATTIC_STEP_PANEL_WIDTH := 560.0
const ATTIC_FINISHED_WIDTH := 640.0
const ATTIC_FINISHED_ICON := 96.0
## Sleeping in the bed: fade to black, hold, fade back (reduced effects: the short values).
const ATTIC_SLEEP_FADE := Color(0, 0, 0, 1)
const ATTIC_SLEEP_FADE_SECONDS := 0.6
const ATTIC_SLEEP_HOLD_SECONDS := 0.6
const ATTIC_SLEEP_REDUCED_SECONDS := 0.15
## How long a message line (a step's grade, what sleeping did) stays before it fades.
const ATTIC_MESSAGE_SECONDS := 5.0
## The workshop door in the overworld (placeholder: no door or anvil-sign art yet).
const WORKSHOP_DOOR_WOOD := Color("6e4a2c")
const WORKSHOP_DOOR_WOOD_DARK := Color("4a3020")
const WORKSHOP_DOOR_FRAME := Color("3a2a22")
const WORKSHOP_SIGN_BOARD := Color("8a6a44")
const WORKSHOP_SIGN_IRON := Color("2e2c34")
const WORKSHOP_SIGN_IRON_LIGHT := Color("5c5a66")
const WORKSHOP_DOOR_HIGHLIGHT := Color(1, 0.95, 0.6, 0.95)

# --- R3 cauldron ---
## The smelting crucible as one pot (Stalker, Dec 15: "broken and unnatural in the back"). The
## approved rear is the back of a taller, straighter pot than the front, so drawn at 90% it showed
## as a second rim inside the front's horns. Now the rear is widened and squashed to the front's
## perspective so its back rim continues the front's rim, and the front is a derived copy whose
## horn tips fade into that rim (tools/art/derive_crucible_front_joined.py; keep FIT in step).
## [scale x, scale y, offset x, offset y] of the rear in the 1312x1199 crucible canvas.
const SMELT_CRUCIBLE_REAR_FIT := [1.035, 0.706, -17.0, -64.0]
const SMELT_CRUCIBLE_FRONT_JOINED := "smelt_crucible_foreground_joined"

# --- R3 shovel ---
## The physics coal shovel (Stalker, Dec 15) drawn side-on from the assembled painting, mirrored so
## the tip points into the furnace. In the painting's 2088x470 canvas: the tip and the heel (where
## the scoop meets the socket) along x, and the line the coal rests on along y. The painting is a
## top-down view, so it is squashed vertically to read as side-on.
const SMELT_SHOVEL_TIP_X := 40.0
const SMELT_SHOVEL_HEEL_X := 720.0
const SMELT_SHOVEL_FLOOR_Y := 330.0
const SMELT_SHOVEL_SIDE_SQUASH := 0.55
## The mark where the mouse holds the shovel (it follows a little behind) and the pour line.
const SMELT_SHOVEL_HAND := Color("e8b923")
const SMELT_SHOVEL_POUR := Color(1.0, 0.9, 0.6, 0.5)

# --- HUD dock ---
## The v05 painted dock (Morrie's handoff, assets/ui/hud_v05/00_README.md, checkpoints 1-2),
## logical 1080p pixels. Slots are sized to the v05 reference (12 a row, two rows visible).
const DOCK_SLOT := 56.0
const DOCK_SLOT_GAP := 6.0
const DOCK_HAND_MAIN := 64.0
const DOCK_HAND_OFF := 46.0
## Padding inside the washed window: left, top, right, bottom. The painted edge ramps in over
## about 10 px, so content keeps clear of it (the bottom gets more: the End Turn key label).
const DOCK_PAD := Vector4(22, 12, 22, 18)
const DOCK_HEADER_HEIGHT := 32.0
const DOCK_CHIP_HEIGHT := 30.0
## Cost pips: the 40 px canvas (halo included) drawn at these sizes in the action pool and
## under an ability's icon.
const DOCK_POOL_PIP := 46.0
const DOCK_POOL_PIP_STEP := 34.0
const DOCK_ICON_PIP := 27.0
const DOCK_ICON_PIP_STEP := 13.0
## End Turn: the painted hourglass, its inner box (hourglass, title and key label laid out
## together, never against the ragged edge) and the box's own bottom inset.
const DOCK_END_TURN := 68.0
const DOCK_END_TURN_BOX_WIDTH := 104.0
const DOCK_END_TURN_INSET := 4.0
const DOCK_CANCEL := 44.0
const DOCK_SCROLLBAR_WIDTH := 14.0
## The message / hint plate above the dock.
const DOCK_MESSAGE_MIN_WIDTH := 720.0
const DOCK_MESSAGE_HEIGHT := 34.0
## Seconds a row scroll eases over (instant with reduced effects).
const DOCK_SCROLL_SECONDS := 0.12
const DOCK_RULE := Color(GOLD, 0.32)
const DOCK_ROWS_TEXT := Color("cbbbdc")
const DOCK_SCROLL_TRACK := Color(0.08, 0.06, 0.12, 0.7)
const DOCK_SCROLL_THUMB := Color("8d76b3")
const DOCK_SCROLL_THUMB_HOVER := Color("b29bd8")
## Key plate inside a tab chip.
const DOCK_KEY_PLATE := Color(0.06, 0.05, 0.1, 0.85)
const DOCK_KEY_PLATE_EDGE := Color(GOLD, 0.45)
## A missing cost in a tooltip (on the ivory card): the pip reference's red, dark enough to read.
const DOCK_MISSING_TEXT := Color("b0283f")
# --- HUD portraits ---
## v05 painted HUD, checkpoint 3 (portraits, vitals, combatants). The injury fill inside a portrait
## aperture: red rising from the bottom as HP is lost (a translucent wash over the portrait).
const HUD_INJURY := Color("c8323c")
const HUD_INJURY_ALPHA := 0.5
## Top-left vitals: the value centred on a slim bar on hover, the name in the cursor plate.
const HUD_VITAL_VALUE_FONT := 18
const HUD_VITAL_NAME_FONT := 18
## Level badge on Rascal's vitals portrait (placeholder in the v05 look: no painted badge yet).
const HUD_LEVEL_BADGE_FONT := 18
const HUD_LEVEL_BADGE_BG := Color(0.07, 0.06, 0.11, 0.82)
const HUD_LEVEL_BADGE_SIZE := Vector2(22, 22)
## Initiative row: the name under each portrait and the "Your turn" plate.
const HUD_INITIATIVE_NAME_FONT := 18
const HUD_TURN_PLATE_FONT := 19
const HUD_TURN_PLATE_SIZE := Vector2(150, 34)
## Under-feet HP / Mana bars on every visible combatant, in world pixels per tile of footprint
## (the default camera zoom draws a world pixel as 3 screen pixels at 1080p).
const FOOT_BAR_WIDTH := 24.0
const FOOT_BAR_HEIGHT := 2.0
const FOOT_BAR_GAP := 0.8
## Status buildup strip under the Mana bar (only while a status builds).
const FOOT_BAR_STATUS := 1.2
const FOOT_BAR_DROP := 3.5
const FOOT_BAR_TRACK := Color(0.05, 0.04, 0.08, 0.85)
const FOOT_BAR_RIM := Color(0.86, 0.72, 0.42, 0.75)
const FOOT_BAR_HP := Color("d2525c")
const FOOT_BAR_MP := Color("5f9fe0")
const FOOT_BAR_ICON := 7.0

# --- R4 toasts ---
## Room kept between a HUD notification (XP feed, alerts, hints) and an open panel it slides past
## (HudPlacement).
const HUD_PLACEMENT_GAP := 8.0

# --- R4 lantern ---
## A hotbar light button while it gives light (lantern shutter open, torch held): glow behind the
## art and the ring round the slot (UiHotbarSlot.lit). Placeholder colours until a painted state.
const LIT_SLOT_GLOW := Color(1.0, 0.74, 0.36, 0.7)
const LIT_SLOT_RING := Color(1.0, 0.78, 0.42, 0.95)
# --- R4 alloy ---
## Both shovels (smelting and alloying) face left, as the painting does (Stalker, Dec 15 R4): drawn
## at one uniform scale (no squash), with the scoop's floor at this height in the 2088x470 canvas
## (the line the coal or the grains rest on, through the middle of the scoop's inside).
const SHOVEL_LEFT_SQUASH := 1.0
const SHOVEL_LEFT_FLOOR_Y := 330.0
## Alloying's bench (placeholder art drawn in code): the supply tubs, the grains on the shovel and
## the dashed line under the tip that shows where a tip-out would pour.
const ALLOY_TUB := Color(0.24, 0.19, 0.15)
const ALLOY_TUB_RIM := Color(0.5, 0.42, 0.34)
const ALLOY_POUR_LINE := Color(1.0, 0.9, 0.6, 0.55)
const ALLOY_HAND := Color("e8b923")
const ALLOY_HINT := Color(0.86, 0.84, 0.78)
