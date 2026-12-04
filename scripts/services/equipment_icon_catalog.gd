extends RefCounted

# R88: Zero-Omission Equipment, Backpack & Loadout Icon Resolver (100% painted/shaded WebP + TrueAnimationLibrary portraits).

const TRUE_ANIM := preload("res://scripts/animation/true_animation_library.gd")
const FOLLOWER_SPRITES: Array[String] = [
	"hero_echo_singer", "hero_shepherd", "hero_ember_grenadier",
	"hero_rift_sniper", "hero_void_weaver", "hero_orbit_guard",
	"hero_arc_scout", "hero_line_mender", "hero_pulse_artificer",
]

static var _tex_cache: Dictionary = {}

static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			_tex_cache[path] = t
			return t
	return null

static func get_slot_icon(slot_id: String, rarity_tier: int) -> Texture2D:
	var s := slot_id if slot_id in ["core", "guard", "boots"] else "core"
	var suffix := "empty" if rarity_tier < 0 else str(clampi(rarity_tier, 0, 3))
	return _load_tex("res://assets/art/r88/slot_%s_%s.webp" % [s, suffix])

static func get_item_icon(category: String, rarity: String = "R", item_id: String = "") -> Texture2D:
	var cat := category.to_lower()
	var is_high := rarity in ["SSR", "SSS"]
	if cat == "follower":
		var idx := absi(item_id.hash()) % FOLLOWER_SPRITES.size()
		var sf: SpriteFrames = TRUE_ANIM.get_sprite_frames(FOLLOWER_SPRITES[idx])
		if sf != null and sf.has_animation(&"idle") and sf.get_frame_count(&"idle") > 0:
			return sf.get_frame_texture(&"idle", 0)
	if cat == "gear":
		return _load_tex("res://assets/art/r88/bag_gear_sss.webp" if is_high else "res://assets/art/r88/bag_gear_std.webp")
	if cat == "skill":
		return _load_tex("res://assets/art/r88/bag_skill_sss.webp" if is_high else "res://assets/art/r88/bag_skill_std.webp")
	if cat == "trash" or cat == "pet_junk":
		return _load_tex("res://assets/art/r88/bag_pet_junk.webp")
	return _load_tex("res://assets/art/r88/bag_relic_sss.webp" if is_high else "res://assets/art/r88/bag_relic_std.webp")
