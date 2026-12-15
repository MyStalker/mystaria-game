class_name CraftCatalogue
extends VBoxContainer
## Left column of the crafting page (S08): material tier dropdown (B05a closed, B05b open list),
## search (B06a field, B06b magnifier), collapsible categories (B04: B11 triangle, ivory label,
## A03 divider; no banner) and icon + name rows (B02 stone strip, B03 selection wash). The list
## scrolls with the A07 / A08 scroll bar. Presentation only: what is listed comes from the
## catalog, whether a recipe is open from CraftProgress.

signal recipe_selected(recipe_id: StringName)

const ALL_MATERIALS := &""

var session: CraftSession
var selected: StringName = &""
## Material filter (a recipe's `material`; ALL_MATERIALS for every one).
var material_filter: StringName = ALL_MATERIALS
var search_text := ""
## Category name -> true when folded away.
var collapsed := {}

var _dropdown: OptionButton
var _search: LineEdit
var _list: VBoxContainer
var _materials: Array[StringName] = []


func _init() -> void:
	custom_minimum_size = Vector2(UiTokens.CRAFT_CATALOGUE_WIDTH, 0)
	add_theme_constant_override("separation", UiTokens.SPACE_M)

	_dropdown = OptionButton.new()
	_dropdown.theme_type_variation = "CraftDropdown"
	_dropdown.custom_minimum_size = Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT)
	_dropdown.focus_mode = Control.FOCUS_NONE
	_dropdown.fit_to_longest_item = false
	_dropdown.tooltip_text = "Material tier\nShows the recipes of one material."
	_dropdown.item_selected.connect(_on_material_picked)
	add_child(_dropdown)
	CraftSkin.style_dropdown_list(_dropdown.get_popup())

	var search_box := Control.new()
	search_box.custom_minimum_size = Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT)
	add_child(search_box)
	_search = LineEdit.new()
	_search.theme_type_variation = "CraftSearch"
	_search.placeholder_text = "Search recipes"
	_search.clear_button_enabled = true
	_search.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_search.text_changed.connect(func(t: String) -> void:
		search_text = t
		_rebuild())
	search_box.add_child(_search)
	var glass := TextureRect.new()
	glass.texture = UiTheme.tex(UiTokens.CRAFT_MAGNIFIER)
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.anchor_top = 0.5
	glass.anchor_bottom = 0.5
	glass.offset_left = UiTokens.SPACE_L
	glass.offset_right = UiTokens.SPACE_L + UiTokens.CRAFT_SEARCH_ICON
	glass.offset_top = -UiTokens.CRAFT_SEARCH_ICON * 0.5
	glass.offset_bottom = UiTokens.CRAFT_SEARCH_ICON * 0.5
	search_box.add_child(glass)

	_list = CraftSkin.vbox(UiTokens.SPACE_S)
	var scroller := CraftScrollBar.wrap(_list)
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroller)


func bind(p_session: CraftSession, p_selected: StringName) -> void:
	session = p_session
	selected = p_selected
	_materials.clear()
	_dropdown.clear()
	_dropdown.add_item("All materials")
	for recipe in session.catalog.recipe_list(true):
		if not _materials.has(recipe.material):
			_materials.append(recipe.material)
	for m in _materials:
		_dropdown.add_item(material_name(m))
	var at := _materials.find(material_filter)
	_dropdown.select(at + 1 if at >= 0 else 0)
	_rebuild()


func material_name(material: StringName) -> String:
	var def := session.rules.materials.find(material) if session != null else null
	return def.display_name if def != null and def.display_name != "" else String(material).capitalize()


## The category a recipe is filed under: finished tools, or materials and parts.
static func category_of(recipe: CraftRecipe) -> String:
	var def := CraftItems.def(recipe.output_item())
	if def is CraftItemDef and (def as CraftItemDef).tool_design != &"":
		return "Tools"
	return "Materials and parts"


## The recipes shown with the current filter and search, in catalog order.
func visible_recipes() -> Array[CraftRecipe]:
	var out: Array[CraftRecipe] = []
	if session == null:
		return out
	var needle := search_text.strip_edges().to_lower()
	for recipe in session.catalog.recipe_list(true):
		if material_filter != ALL_MATERIALS and recipe.material != material_filter:
			continue
		if needle != "" and not recipe.display_name.to_lower().contains(needle):
			continue
		out.append(recipe)
	return out


## Sets the material filter (also used by tests and the dropdown).
func filter_material(material: StringName) -> void:
	material_filter = material
	var at := _materials.find(material)
	_dropdown.select(at + 1 if at >= 0 else 0)
	_rebuild()


func set_search(text: String) -> void:
	_search.text = text
	search_text = text
	_rebuild()


func toggle_category(category: String) -> void:
	collapsed[category] = not collapsed.get(category, false)
	_rebuild()


## The recipe rows currently built (for tests).
func rows() -> Array[CraftRecipeRow]:
	var out: Array[CraftRecipeRow] = []
	for child in _list.get_children():
		if child is CraftRecipeRow:
			out.append(child)
	return out


func _on_material_picked(index: int) -> void:
	material_filter = ALL_MATERIALS if index <= 0 else _materials[index - 1]
	_rebuild()


func _rebuild() -> void:
	if session == null:
		return
	CraftSkin.clear(_list)
	var groups := {}
	var order: Array[String] = []
	for recipe in visible_recipes():
		var cat := category_of(recipe)
		if not groups.has(cat):
			groups[cat] = []
			order.append(cat)
		groups[cat].append(recipe)
	if order.is_empty():
		_list.add_child(CraftSkin.label("No recipe matches.", "CraftDim", true))
		return
	for cat in order:
		_list.add_child(_category_header(cat, groups[cat].size()))
		if collapsed.get(cat, false):
			continue
		for recipe: CraftRecipe in groups[cat]:
			var unlocked := session.progress.tier_unlocked(session.rules, session.catalog, recipe.profession, recipe.tier)
			var row := CraftRecipeRow.new()
			row.setup(recipe, unlocked, session.rules.records_xp.tier_names.get(recipe.tier, String(recipe.tier).capitalize()))
			row.selected = recipe.id == selected
			row.pressed.connect(_on_row.bind(recipe.id))
			_list.add_child(row)


func _on_row(recipe_id: StringName) -> void:
	selected = recipe_id
	for row in rows():
		row.selected = row.recipe_id == recipe_id
	recipe_selected.emit(recipe_id)


## B04 category header: B11 triangle (rotated when folded), ivory label, fine A03 divider.
func _category_header(category: String, count: int) -> Control:
	var b := CraftSkin.TipButton.new()
	b.flat = true
	b.custom_minimum_size = Vector2(0, 40)
	b.tooltip_text = "%s\n%d recipe%s. Click to %s." % [category, count, "" if count == 1 else "s",
		"show them" if collapsed.get(category, false) else "fold them away"]
	b.pressed.connect(toggle_category.bind(category), CONNECT_DEFERRED)
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, empty)
	var row := CraftSkin.hbox(UiTokens.SPACE_S)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var tri := TextureRect.new()
	tri.texture = CraftSkin.disclosure_texture(not collapsed.get(category, false), UiTokens.CRAFT_DISCLOSURE_WIDTH)
	tri.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tri.custom_minimum_size = Vector2(UiTokens.CRAFT_DISCLOSURE_WIDTH, UiTokens.CRAFT_DISCLOSURE_WIDTH)
	tri.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tri)
	var l := CraftSkin.label(category, "CraftCategory")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	var line := CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA)
	line.custom_minimum_size.y = 8
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	return b
