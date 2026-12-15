class_name AtticScreen
extends Control
## Rascal's attic, the illustrated smithy above the shop: the painted room (day or night) with
## seven usable things traced on it. The view (InteriorView) does the light and the input; this
## screen names the destinations and owns the day / night choice. What each destination does is
## the caller's (CraftingFeature): this screen only says which one was chosen.
##
##   smelting, casting, forging, quenching   the crafting screen (existing smithing rules)
##   bed                                     the bed panel (HomeBedPanel): sleep, with a preview
##   storage                                 home storage (HomeStorageWindow): pack and rack
##   exit                                    back down to the shop floor (leaves the attic)
## The mirror is painted decoration, not a hotspot.

## A destination was chosen and its transition finished.
signal destination_chosen(id: StringName)
## Esc with nothing in flight: leave, same as the trapdoor.
signal leave_requested

const DEF_PATH := "res://data/interiors/attic.tres"
const SMITHING := [&"smelting", &"casting", &"forging", &"quenching"]
## Destinations that open over the attic rather than replacing it (no fade to dark).
const OVERLAY_DESTINATIONS := [&"storage", &"bed"]

## Day or night art. Kept between visits. There is no game clock yet, so N switches it (test).
static var variant_choice: StringName = &"day"

var view: InteriorView
## Home screens that open over the room (N04). The caller opens them (it has the stats and the
## inventories); the room's input waits while either is open (overlay_open()).
var bed_panel: HomeBedPanel
var storage_window: HomeStorageWindow
var _hint: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view = InteriorView.new()
	view.name = "View"
	add_child(view)
	_hint = Label.new()
	_hint.name = "Hint"
	# Plain Label (body size from the theme, so text scaling reaches it), over the art.
	_hint.modulate = Color(1, 1, 1, 0.85)
	_hint.add_theme_color_override("font_outline_color", UiTokens.INTERIOR_CAPTION_OUTLINE)
	_hint.add_theme_constant_override("outline_size", UiTokens.INTERIOR_HINT_OUTLINE_SIZE)
	_hint.text = "Click to use  ·  arrows + Enter  ·  N: day / night (test)  ·  Esc: leave"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(UiTokens.SPACE_XXL, UiTokens.SPACE_XL)
	add_child(_hint)
	bed_panel = HomeBedPanel.new()
	add_child(bed_panel)
	storage_window = HomeStorageWindow.new()
	add_child(storage_window)


func _ready() -> void:
	UiTheme.apply(self)
	view.setup(load(DEF_PATH) as InteriorDef, variant_choice)
	for id in OVERLAY_DESTINATIONS:
		view.transitions[id] = InteriorView.Transition.NONE
	view.activated.connect(func(id: StringName) -> void: destination_chosen.emit(id))
	view.back_requested.connect(func() -> void: leave_requested.emit())


## The bed panel over the room, for the survival feature (group &"player_stats").
func open_bed(survival: Node) -> void:
	storage_window.close()
	bed_panel.open(survival)


## Home storage over the room: the pack beside the workshop rack.
func open_storage(inventory: Inventory, rack: Inventory, load: CarryLoad = null) -> void:
	bed_panel.close()
	storage_window.open(inventory, rack, load)


## True while a home screen (bed, storage) is open over the room.
func overlay_open() -> bool:
	return bed_panel.visible or storage_window.visible


func set_variant(v: StringName) -> void:
	variant_choice = v
	view.set_variant(v)


func toggle_variant() -> void:
	set_variant(&"night" if view.variant == &"day" else &"day")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or view.input_locked or overlay_open():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_N:
		toggle_variant()
		get_viewport().set_input_as_handled()
