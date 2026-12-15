class_name HudLevelUpNotice
extends PanelContainer
## The level-up notification at the top centre of the HUD: when Rascal's hero level rises it says
## so, how many attribute and training points wait, and opens the pack window's Level Up page
## ("Spend points"). "Later" hides it; the Level up tab keeps counting the waiting points.
## Polls the hero sheet a few times a second (like the XP feed), so no system has to call it.

const POLL_SECONDS := 0.25

## Opens the Level Up page (set by the HUD to the pack window's open_level_up).
var open_level_up: Callable
var message: Label
var open_button: Button
var later_button: Button

var _poll := 0.0
var _hero: HeroSheet
var _seen_level := 0


func _init(p_open_level_up: Callable = Callable()) -> void:
	name = "LevelUpNotice"
	open_level_up = p_open_level_up
	theme_type_variation = &"HudMessage"
	custom_minimum_size.x = UiTokens.LEVEL_NOTICE_WIDTH
	visible = false
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(line)
	message = Label.new()
	message.theme_type_variation = &"HudPrompt"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(message)
	open_button = Button.new()
	open_button.text = "Spend points"
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open_button.pressed.connect(_open)
	line.add_child(open_button)
	later_button = Button.new()
	later_button.text = "Later"
	later_button.theme_type_variation = &"SecondaryButton"
	later_button.focus_mode = Control.FOCUS_NONE
	later_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	later_button.pressed.connect(hide)
	line.add_child(later_button)


func _ready() -> void:
	_watch(HeroSheet.get_persistent())


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL_SECONDS
	check()


## Looks at the hero sheet now: shows the notice when its level rose since the last look.
func check() -> void:
	var hero := HeroSheet.get_persistent()
	if hero != _hero:
		_watch(hero)  # a new character (new game, tests): follow it silently
		return
	hero.sync_level()
	if hero.level > _seen_level:
		_seen_level = hero.level
		show_for(hero)
	elif visible and hero.unspent_attribute_points() + hero.unspent_tp() == 0:
		hide()


func show_for(hero: HeroSheet) -> void:
	message.text = "Hero level %d!  %d attribute point%s and %d training point%s to spend." % [
		hero.level, hero.unspent_attribute_points(), _s(hero.unspent_attribute_points()),
		hero.unspent_tp(), _s(hero.unspent_tp())]
	visible = true


func _watch(hero: HeroSheet) -> void:
	_hero = hero
	hero.sync_level()
	_seen_level = hero.level


func _open() -> void:
	hide()
	if open_level_up.is_valid():
		open_level_up.call()


static func _s(n: int) -> String:
	return "" if n == 1 else "s"
