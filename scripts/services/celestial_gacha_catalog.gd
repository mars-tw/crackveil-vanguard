extends RefCounted

const RARITY_RATES := {
	"SSR": 10,
	"SR": 24,
	"R": 33,
	"N": 33,
}

const CORE_ITEMS: Array[Dictionary] = [
	# --- 星界覺醒隨從 (4 SSR) ---
	{"id": "celestial_follower_seraph_ssr", "category": "follower", "hero_id": "rift_sniper", "name": "星界天使長・神話", "rarity": "SSR", "damage": 0.28, "crit": 0.15, "move_speed": 0.10, "desc": "【星界開局出戰】傷害 +28%、爆擊 +15%、移速 +10%"},
	{"id": "celestial_follower_oracle_ssr", "category": "follower", "hero_id": "void_weaver", "name": "天穹星語者・神話", "rarity": "SSR", "damage": 0.25, "seal_speed": 0.30, "shard_bonus": 0.25, "desc": "【星界開局出戰】傷害 +25%、封隙 +30%、殘響 +25%"},
	{"id": "celestial_follower_aegis_ssr", "category": "follower", "hero_id": "orbit_guard", "name": "聖光護界者・神話", "rarity": "SSR", "max_hp": 0.35, "damage": 0.18, "pickup": 40.0, "desc": "【星界開局出戰】生命 +35%、傷害 +18%、拾取 +40"},
	{"id": "celestial_follower_lancer_ssr", "category": "follower", "hero_id": "ember_grenadier", "name": "星龍破曉槍・神話", "rarity": "SSR", "damage": 0.27, "crit": 0.14, "move_speed": 0.10, "desc": "【星界開局出戰】傷害 +27%、爆擊 +14%、移速 +10%"},
	# --- 星界秘傳技能 (2 SSR + 2 SR) ---
	{"id": "celestial_skill_supernova_ssr", "category": "skill", "skill_id": "meteor_rain", "name": "星界超新星・神話", "rarity": "SSR", "damage": 0.25, "crit": 0.14, "desc": "【星界開局流星雨】全隊傷害 +25%、爆擊 +14%"},
	{"id": "celestial_skill_halo_ssr", "category": "skill", "skill_id": "star_orbs", "name": "聖域星環陣・神話", "rarity": "SSR", "damage": 0.22, "move_speed": 0.14, "seal_speed": 0.20, "desc": "【星界開局星雷珠】傷害 +22%、移速 +14%、封隙 +20%"},
	{"id": "celestial_skill_comet_sr", "category": "skill", "skill_id": "frost_lances", "name": "蒼星冰彗陣・星界", "rarity": "SR", "damage": 0.17, "max_hp": 0.18, "desc": "【星界開局霜晶槍】傷害 +17%、生命 +18%"},
	{"id": "celestial_skill_arc_sr", "category": "skill", "skill_id": "shadow_blades", "name": "流光星弧刃・星界", "rarity": "SR", "crit": 0.13, "move_speed": 0.12, "desc": "【星界開局追影刃】爆擊 +13%、移速 +12%"},
	# --- 星界傳說神裝 (2 SSR + 2 SR) ---
	{"id": "celestial_gear_scepter_ssr", "category": "gear", "slot": "core", "name": "星穹神杖核・永恆", "rarity": "SSR", "damage": 0.28, "crit": 0.14, "shard_bonus": 0.18, "desc": "【星界神裝】傷害 +28%、爆擊 +14%、殘響 +18%"},
	{"id": "celestial_gear_mantle_ssr", "category": "gear", "slot": "guard", "name": "天界聖翼鎧・永恆", "rarity": "SSR", "max_hp": 0.38, "damage": 0.14, "move_speed": 0.10, "desc": "【星界神裝】生命 +38%、傷害 +14%、移速 +10%"},
	{"id": "celestial_gear_wings_sr", "category": "gear", "slot": "boots", "name": "流光疾翼靴・星界", "rarity": "SR", "move_speed": 0.18, "pickup": 56.0, "crit": 0.07, "desc": "【星界神裝】移速 +18%、拾取 +56、爆擊 +7%"},
	{"id": "celestial_gear_prism_sr", "category": "gear", "slot": "core", "name": "星輝晶鏡核・星界", "rarity": "SR", "damage": 0.20, "seal_speed": 0.18, "desc": "【星界神裝】傷害 +20%、封隙 +18%"},
]

const CEL_N_PREFIX: Array[String] = [
	"星界", "蒼穹", "聖光", "流光", "微光", "銀鋒", "月華", "雷爪", "疾風",
]
const CEL_N_NOUN: Array[String] = [
	"星石", "殘片", "鐵盾", "螺絲", "齒輪", "藥瓶", "護符", "指環", "吊墜",
	"胸針", "晶石", "透鏡", "羽飾", "海螺", "頭盔", "戰靴", "手套", "石板",
]

const CEL_R_PREFIX: Array[String] = [
	"天穹", "星界", "聖域", "流光", "蒼星",
]
const CEL_R_NOUN: Array[String] = [
	"星圖殘頁", "冷卻核心", "脈衝電池", "金屬護胸", "訊號天線",
	"補給鐵盒", "裂隙樣本", "斥候羅盤", "增壓護腕", "防震護膝",
]

const EXTRA_MILESTONES: Array[Dictionary] = [
	{"id": "codex_180", "target": 180, "name": "終極圖鑑 180 張", "shards": 4500, "tickets": 40},
	{"id": "codex_200", "target": 200, "name": "全圖鑑制霸 200 張", "shards": 8000, "tickets": 60},
]

static var _cache: Array[Dictionary] = []

static func all_items() -> Array[Dictionary]:
	if not _cache.is_empty():
		return _cache.duplicate(true)
	for c in CORE_ITEMS:
		_cache.append(c.duplicate(true))
	var stats: Array[String] = ["damage", "max_hp", "move_speed", "pickup"]
	for i in range(18):
		var st: String = stats[i % stats.size()]
		var nm: String = "%s%s" % [CEL_N_PREFIX[i % CEL_N_PREFIX.size()], CEL_N_NOUN[i]]
		var item: Dictionary = {
			"id": "celestial_trash_n_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "N",
			"desc": "星界裂隙散落的收藏小物（200 張圖鑑收藏＋微幅數值）",
		}
		if st == "pickup":
			item["pickup"] = 6.0
		else:
			item[st] = 0.01
		_cache.append(item)
	for i in range(10):
		var st: String = stats[i % stats.size()]
		var nm: String = "%s%s" % [CEL_R_PREFIX[i % CEL_R_PREFIX.size()], CEL_R_NOUN[i]]
		var item: Dictionary = {
			"id": "celestial_trash_r_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "R",
			"desc": "星界神殿遺留的精良收藏物（200 張圖鑑收藏＋加成）",
		}
		if st == "pickup":
			item["pickup"] = 10.0
		else:
			item[st] = 0.02
		_cache.append(item)
	return _cache.duplicate(true)

static func item_by_id(item_id: String) -> Dictionary:
	for it in all_items():
		if str(it.get("id", "")) == item_id:
			return it.duplicate(true)
	return {}

static func by_rarity(rarity: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in all_items():
		if str(it.get("rarity", "")) == rarity:
			out.append(it.duplicate(true))
	return out

static func roll_rarity(pity_sr: int, pity_ssr: int, rng: RandomNumberGenerator) -> String:
	if pity_ssr + 1 >= 10:
		return "SSR"
	if pity_sr + 1 >= 5:
		return "SSR" if rng.randi_range(1, 100) <= 25 else "SR"
	var roll := rng.randi_range(1, 100)
	if roll <= int(RARITY_RATES["SSR"]):
		return "SSR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]):
		return "SR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]) + int(RARITY_RATES["R"]):
		return "R"
	return "N"

static func extra_codex_milestones() -> Array[Dictionary]:
	return EXTRA_MILESTONES.duplicate(true)
