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

# --- Weight and experience ----------------------------------------------------------------------
## Encumbrance tier colours (comfortable, burdened, overloaded, straining, too heavy).
const LOAD_COLORS := [Color("90c39c"), Color("e9c76a"), Color("f0a46c"), Color("d86b79"), Color("b8434f")]
## Bar fill art per tier (UiResourceBar kinds) until dedicated weight fills are painted.
const LOAD_FILLS := [&"working_stamina", &"nourishment", &"nourishment", &"health", &"health"]
const XP_COMBAT := Color("e9c76a")
const XP_SKILL := Color("8fd0c9")


static func grade_color(grade: StringName) -> Color:
	return GRADE_COLORS.get(grade, MIST)
