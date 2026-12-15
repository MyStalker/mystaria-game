class_name StatusCatalog
extends RefCounted
## Every status the game knows: display name, icon and colour. One shared lookup so the health-bar
## overlays, the combat log and the selected-character panel (R1) show the same art and colour.
## Pure data; rules for a status live in StatusRules / Encounter.
##
## Icons: res://assets/ui/status/status_<art>.png, cut from Stalker's 2026-12-14 sheets: the
## elemental icons (fire, frost snowflake, lightning) from the "fantasy" sheet, every other combat
## status from the 24-icon watercolor status sheet (Stalker: those are superior), and survival
## states from the 16-icon survival sheet. Most mappings are a BEST GUESS awaiting Stalker's confirmation (`art_confirmed` false);
## statuses with no art yet draw a coloured disc (`placeholder` true).

const ICON_DIR := "res://assets/ui/status/"

## Combat statuses that end when combat ends.
const FREEZE := &"freeze"

## id -> {name, art, color, combat, art_confirmed, placeholder}
## `combat`: ends when combat ends (Stalker, 2026-12-14: "After combat all statuses end").
const DEFS := {
	# Combat statuses with rules in this build.
	&"freeze": { "name": "Frost", "art": "frost", "color": Color(0.55, 0.85, 1.0), "combat": true, "art_confirmed": true, "placeholder": false },
	# Elemental statuses with art but no rules in this build yet (Codex 35: Burning, Lightning).
	&"burning": { "name": "Burning", "art": "fire", "color": Color(1.0, 0.5, 0.15), "combat": true, "art_confirmed": true, "placeholder": false },
	&"lightning": { "name": "Lightning", "art": "lightning", "color": Color(1.0, 0.88, 0.3), "combat": true, "art_confirmed": true, "placeholder": false },
	# The sixteen intended icons (Stalker's list). Rules arrive later; the art is wired now so
	# panels can show them.
	&"hungry": { "name": "Hungry", "art": "fork_knife", "color": Color(0.85, 0.65, 0.35), "combat": false, "art_confirmed": false, "placeholder": false },
	&"starving": { "name": "Starving", "art": "stomach", "color": Color(0.8, 0.4, 0.25), "combat": false, "art_confirmed": false, "placeholder": false },
	&"thirsty": { "name": "Thirsty", "art": "drop", "color": Color(0.55, 0.7, 0.95), "combat": false, "art_confirmed": false, "placeholder": false },
	&"parched": { "name": "Parched", "art": "drop_cracked", "color": Color(0.8, 0.55, 0.35), "combat": false, "art_confirmed": false, "placeholder": false },
	&"winded": { "name": "Winded", "art": "face_sweat", "color": Color(0.85, 0.85, 0.55), "combat": false, "art_confirmed": false, "placeholder": false },
	&"exhausted": { "name": "Exhausted", "art": "zz", "color": Color(0.6, 0.55, 0.8), "combat": false, "art_confirmed": false, "placeholder": false },
	&"burdened": { "name": "Burdened", "art": "backpack", "color": Color(0.7, 0.55, 0.4), "combat": false, "art_confirmed": false, "placeholder": false },
	&"bleeding": { "name": "Bleeding", "art": "drop_red_bubbles", "color": Color(0.85, 0.15, 0.15), "combat": true, "art_confirmed": false, "placeholder": false },
	&"poisoned": { "name": "Poisoned", "art": "skull_cloud", "color": Color(0.45, 0.8, 0.3), "combat": true, "art_confirmed": false, "placeholder": false },
	&"stunned": { "name": "Stunned", "art": "stunned_stars", "color": Color(1.0, 0.85, 0.3), "combat": true, "art_confirmed": false, "placeholder": false },
	&"incapacitated": { "name": "Incapacitated", "art": "", "color": Color(0.95, 0.12, 0.1), "combat": true, "art_confirmed": false, "placeholder": true },
	&"restrained": { "name": "Restrained", "art": "rope", "color": Color(0.8, 0.7, 0.45), "combat": true, "art_confirmed": false, "placeholder": false },
	&"shimmer_guard": { "name": "Shimmer Guard", "art": "", "color": Color(0.7, 0.5, 1.0), "combat": true, "art_confirmed": false, "placeholder": true },
	&"shimmerbreak": { "name": "Shimmerbreak", "art": "", "color": Color(0.5, 0.35, 0.75), "combat": true, "art_confirmed": false, "placeholder": true },
	&"well_fed": { "name": "Well Fed", "art": "apple", "color": Color(0.5, 0.85, 0.4), "combat": false, "art_confirmed": false, "placeholder": false },
	&"rested": { "name": "Rested", "art": "bed", "color": Color(0.6, 0.75, 1.0), "combat": false, "art_confirmed": false, "placeholder": false },
}

## Art cut from the sheets that no status uses yet (kept so nothing has to be cut twice). Status
## sheet: dazed, angry, frightened, charmed, asleep, drop_green_splash, drop_purple_fangs,
## drop_green_bubbles, drop_blue_bubbles, drop_purple_bubbles, drop_blue_shield, wind, star_purple_arrows,
## drop_green_wall, sound_waves, ear_crossed, body_lightning, buried, body_melting, potion_green.
## Survival sheet: drops, z, sack, chain_link, shackle, moon_stars, skull_fumes.
const SPARE_ART: Array[String] = ["dazed", "angry", "frightened", "charmed", "asleep", "drop_green_splash",
	"drop_purple_fangs", "drop_green_bubbles", "drop_blue_bubbles", "drop_purple_bubbles", "drop_blue_shield", "wind",
	"star_purple_arrows", "drop_green_wall", "sound_waves", "ear_crossed", "body_lightning", "buried",
	"body_melting", "potion_green", "drops", "z", "sack", "chain_link", "shackle", "moon_stars", "skull_fumes"]

static var _textures := {}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: StringName in DEFS:
		out.append(k)
	return out


static func has(id: StringName) -> bool:
	return DEFS.has(id)


## {id, name, icon (res:// path or ""), color, combat, art_confirmed, placeholder}
static func def(id: StringName) -> Dictionary:
	var d: Dictionary = DEFS.get(id, { "name": String(id).capitalize(), "art": "", "color": Color.WHITE, "combat": true, "art_confirmed": false, "placeholder": true })
	var out := d.duplicate()
	out.id = id
	out.icon = icon_path(id)
	return out


static func display_name(id: StringName) -> String:
	return def(id).name


static func color(id: StringName) -> Color:
	return def(id).color


static func is_combat(id: StringName) -> bool:
	return def(id).combat


## Path of the status icon, or "" when it has no art yet.
static func icon_path(id: StringName) -> String:
	var art: String = DEFS.get(id, {}).get("art", "")
	if art == "":
		return ""
	var p := "%sstatus_%s.png" % [ICON_DIR, art]
	return p if ResourceLoader.exists(p) else ""


## Icon texture, or null when the status has no art yet (callers draw a coloured disc instead).
static func icon_texture(id: StringName) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var p := icon_path(id)
	var t: Texture2D = load(p) if p != "" else null
	_textures[id] = t
	return t
