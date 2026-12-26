extends RefCounted

# R88: Zero-Omission Equipment, Backpack & Loadout Icon Resolver (100% painted/shaded WebP + TrueAnimationLibrary portraits).

const TRUE_ANIM := preload("res://scripts/animation/true_animation_library.gd")
const SHEET := preload("res://assets/art/r105/equipment.png")
# One original transparent image. Store UVs only; no generated copies or
# painted fallbacks. The fourth row has intentionally narrow weapon cells.
const REGIONS := [
	Rect2(36,1,260,294),Rect2(329,1,284,294),Rect2(650,3,267,292),Rect2(955,1,285,294),
	Rect2(27,314,279,287),Rect2(337,314,275,287),Rect2(646,311,281,293),Rect2(950,313,287,294),
	Rect2(48,618,240,268),Rect2(362,618,243,268),Rect2(664,618,250,268),Rect2(951,618,275,268),
	Rect2(81,897,151,338),Rect2(401,897,141,338),Rect2(691,897,186,338),Rect2(1024,897,148,338)
]
const WEARABLES := {
	"gacha_gear_core_ssr":1, "gacha_gear_thunder_sr":0, "abyss_gear_crown_ssr":2,
	"abyss_gear_reactor_sr":3, "celestial_gear_scepter_ssr":1, "celestial_gear_prism_sr":0,
	"ad_gear_blade_genesis":3, "sss_dark_reaper":2,
	"gacha_gear_guard_ssr":6, "gacha_gear_void_r":4, "abyss_gear_plate_ssr":5,
	"celestial_gear_mantle_ssr":7, "ad_gear_aegis_celestial":5, "sss_light_paladin":7,
	"gacha_gear_stride_n":8, "abyss_gear_greaves_sr":9, "gacha_gear_boots_sr":10,
	"celestial_gear_wings_sr":11, "ad_gear_wings_horizon":11
}
const DROP_VARIANTS := {"core":[0,2,3,1],"guard":[5,4,6,7],"boots":[8,9,10,11]}
static var _atlas_cache: Dictionary = {}

static func part(index: int) -> AtlasTexture:
	if not _atlas_cache.has(index):
		var sprite := AtlasTexture.new()
		sprite.atlas = SHEET
		sprite.region = REGIONS[index]
		sprite.filter_clip = true
		_atlas_cache[index] = sprite
	return _atlas_cache[index]

static func worn(slot: String, id: String) -> Texture2D:
	if WEARABLES.has(id):
		return part(WEARABLES[id])
	return get_slot_icon(slot,0)
## R111：聖物、祈願技能、首領掉落、升級卡、商亭與契約，每一件都有自己的手繪圖，檔名就是物品代號。
const ICON_DIR := "res://assets/art/r111/icons/"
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

static func painted(icon_id: String) -> Texture2D:
	return _load_tex(ICON_DIR + icon_id + ".webp") if icon_id != "" else null


## 卡片左上角的手繪圖。文字置中、頭兩行很短，角落放得下。
static func corner_art(button: Button, icon_id: String, side := 48.0) -> void:
	var texture := painted(icon_id)
	if texture == null:
		return
	var art := TextureRect.new()
	art.name = "CornerArt"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2(7, 7)
	art.size = Vector2.ONE * side
	button.add_child(art)


## 徽章按鈕上方置中的圖；按鈕的字第一行留空，圖就放在那一行。
static func top_art(button: Button, icon_id: String, side := 26.0) -> void:
	var texture := painted(icon_id)
	if texture == null:
		return
	var art := TextureRect.new()
	art.name = "TopArt"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_CENTER_TOP)
	art.offset_left = -side * 0.5
	art.offset_right = side * 0.5
	art.offset_top = 5.0
	art.offset_bottom = 5.0 + side
	button.add_child(art)


static func get_slot_icon(slot_id: String, rarity_tier: int) -> Texture2D:
	var row: Array = DROP_VARIANTS.get(slot_id,DROP_VARIANTS.core)
	return part(row[clampi(rarity_tier,0,3)])

static func get_item_icon(category: String, rarity: String = "R", item_id: String = "") -> Texture2D:
	var cat := category.to_lower()
	var is_high := rarity in ["SSR", "SSS"]
	if cat == "follower":
		var idx := absi(item_id.hash()) % FOLLOWER_SPRITES.size()
		var sf: SpriteFrames = TRUE_ANIM.get_sprite_frames(FOLLOWER_SPRITES[idx])
		if sf != null and sf.has_animation(&"idle") and sf.get_frame_count(&"idle") > 0:
			return sf.get_frame_texture(&"idle", 0)
	if cat == "gear":
		return part(WEARABLES.get(item_id,1 if is_high else 0))
	if cat == "skill":
		var spell := painted(item_id)
		return spell if spell != null else painted("gacha_skill_orbs_ssr" if is_high else "star_orbs")
	if cat == "trash" or cat == "pet_junk":
		return _load_tex("res://assets/art/r88/bag_pet_junk.webp")
	var relic := painted(item_id)
	return relic if relic != null else painted("moon_crown" if is_high else "strider_compass")


# ---------- R94B：每件抽卡結果用自己的圖 ----------
## 原本隨從用名字雜湊隨便配一位英雄、小廢物與小廢物寵物全是同一張綠色小怪頭（手 072）。
## - 隨從與限定神寵：照它自己的 hero_id 用那位英雄的真動畫格；
## - 小廢物、小廢物寵物：每種物品／動物一張專屬圖（assets/art/r94b/junk/<key>.webp）。這批圖要用 gpt-image-2 產生，
##   本輪 API 額度用完產不出來，所以先照物品種類用現有的裝備圖示（戰靴→靴、護具→盾、晶石電池→核心、羅盤吊墜→聖物、刀劍→神裝），
##   寵物先沿用小怪頭；圖檔一放進去就自動換上，不必改程式。缺件清單見 docs/CODEX_RESPONSE_R94B.md。
const JUNK_ICON_DIR := "res://assets/art/r94b/junk/"
const HERO_SPRITE_FOR := {"rift_shepherd": "hero_shepherd"}
const TRASH_TYPE_ICON := {
	"戰靴": "boots", "備用戰靴": "boots",
	"鐵盾": "guard", "護腕": "guard", "護膝": "guard", "頭盔": "guard", "手套": "guard", "金屬護胸": "guard", "增壓護腕": "guard", "防震護膝": "guard", "磁力護扣": "guard",
	"晶石": "core", "電池": "core", "能源盒": "core", "脈衝電池": "core", "冷卻核心": "core", "裂隙樣本": "core", "半成符石": "core", "石板": "core",
	"指南針": "relic", "斥候羅盤": "relic", "星盤": "relic", "星圖殘頁": "relic", "胸針": "relic", "吊墜": "relic", "護符": "relic", "指環": "relic", "羽飾": "relic", "海螺": "relic", "徽章": "relic", "地圖": "relic", "透鏡": "relic", "雷射透鏡": "relic", "護目鏡": "relic", "夜視護鏡": "relic",
	"折刀": "gear", "訓練木劍": "gear", "工兵扳手": "gear",
}
static var _def_cache: Dictionary = {}


## 抽卡結果（或卡池裡的一件）的圖示。
static func get_item_icon_for(item: Dictionary) -> Texture2D:
	var item_id := str(item.get("id", ""))
	if WEARABLES.has(item_id):
		return part(WEARABLES[item_id])
	var summon_frames := get_item_frames(item) if str(item.get("pet_id", "")) != "" else null
	if summon_frames != null and summon_frames.has_animation(&"idle") and summon_frames.get_frame_count(&"idle") > 0:
		return summon_frames.get_frame_texture(&"idle", 0)
	var rarity := str(item.get("rarity", "R"))
	var category := str(item.get("category", "relic"))
	var hero_sprite := hero_sprite_for(item)
	if hero_sprite != "":
		var sf: SpriteFrames = TRUE_ANIM.get_sprite_frames(hero_sprite)
		if sf != null and sf.has_animation(&"idle") and sf.get_frame_count(&"idle") > 0:
			return sf.get_frame_texture(&"idle", 0)
	var key := junk_icon_key(item_id)
	if key != "":
		var own := _load_tex(JUNK_ICON_DIR + key + ".webp")
		if own != null:
			return own
		if key.begins_with("p"):
			return _load_tex("res://assets/art/r88/bag_pet_junk.webp")
		var noun := junk_noun(item_id)
		var kind := str(TRASH_TYPE_ICON.get(noun, ""))
		var tier := 1 if rarity == "R" else 0
		match kind:
			"boots", "guard", "core":
				return get_slot_icon(kind, tier)
			"gear":
				return part(12)
			"relic":
				return painted("strider_compass")
		return painted("strider_compass")
	return get_item_icon(category, rarity, item_id)


## 有真動畫格的抽卡結果（隨從、限定神寵）回傳那位英雄的 SpriteFrames；其他回傳 null。
static func get_item_frames(item: Dictionary) -> SpriteFrames:
	# 局內「星紋召喚」的寵物（焰尾靈狐、星雷羽鷹、翠玉靈兔）有自己的逐格圖集；傳 pet_id 就用它。
	var pet_id := str(item.get("pet_id", ""))
	if pet_id != "":
		return preload("res://scripts/services/pet_catalog.gd").get_frames(pet_id)
	var hero_sprite := hero_sprite_for(item)
	if hero_sprite == "":
		return null
	return TRUE_ANIM.get_sprite_frames(hero_sprite)


static func hero_sprite_for(item: Dictionary) -> String:
	var hero_id := str(item.get("hero_id", ""))
	if hero_id == "":
		hero_id = str(_find_def(str(item.get("id", ""))).get("hero_id", ""))
	if hero_id == "":
		return ""
	var sprite := str(HERO_SPRITE_FOR.get(hero_id, "hero_" + hero_id))
	return sprite if TRUE_ANIM.has_character(sprite) else ""


## 小廢物／小廢物寵物的圖示代號：tn_XX（一般小廢物）、tr_XX（稀有小廢物）、pn_XX（一般寵物）、pr_XX（稀有寵物）。
## 同一種物品或動物共用一張圖（例如「生鏽的螺絲」和「碎裂的螺絲」都是 tn_00）。
static func junk_icon_key(item_id: String) -> String:
	var trash := preload("res://scripts/services/gacha_trash_catalog.gd")
	var pets := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
	if item_id.begins_with("trash_n_"):
		return "tn_%02d" % ((int(item_id.trim_prefix("trash_n_")) - 1) % trash.N_NOUN.size())
	if item_id.begins_with("trash_r_"):
		return "tr_%02d" % ((int(item_id.trim_prefix("trash_r_")) - 1) % trash.R_NOUN.size())
	if item_id.begins_with("junk_pet_n_"):
		var i := int(item_id.trim_prefix("junk_pet_n_")) - 1
		return "pn_%02d" % ((i / pets.JUNK_PET_N_PREFIX.size() + i * 3) % pets.JUNK_PET_N_CREATURE.size())
	if item_id.begins_with("junk_pet_r_"):
		return "pr_%02d" % ((int(item_id.trim_prefix("junk_pet_r_")) - 1) % pets.JUNK_PET_R_CREATURE.size())
	return ""


## 圖示代號對應的物品或動物名稱（「螺絲」「小貓」）。
static func junk_noun(item_id: String) -> String:
	var key := junk_icon_key(item_id)
	if key == "":
		return ""
	var trash := preload("res://scripts/services/gacha_trash_catalog.gd")
	var pets := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
	var index := int(key.substr(3))
	match key.substr(0, 2):
		"tn":
			return trash.N_NOUN[index]
		"tr":
			return trash.R_NOUN[index]
		"pn":
			return pets.JUNK_PET_N_CREATURE[index]
		"pr":
			return pets.JUNK_PET_R_CREATURE[index]
	return ""


static func is_pet_item(item: Dictionary) -> bool:
	var item_id := str(item.get("id", ""))
	return item_id.begins_with("junk_pet_") or item_id.begins_with("ad_pet_") or str(item.get("sub_category", "")) == "pet_junk" or str(item.get("pet_id", "")) != ""


static func _find_def(item_id: String) -> Dictionary:
	if item_id == "":
		return {}
	if _def_cache.is_empty():
		var sources: Array = []
		sources.append_array(preload("res://scripts/services/gacha_catalog.gd").all_relics())
		sources.append_array(preload("res://scripts/services/abyss_gacha_catalog.gd").all_items())
		sources.append_array(preload("res://scripts/services/celestial_gacha_catalog.gd").all_items())
		sources.append_array(preload("res://scripts/services/pet_junk_and_ad_catalog.gd").all_ad_exclusive())
		for def in sources:
			_def_cache[str(def.get("id", ""))] = def
	return _def_cache.get(item_id, {})
