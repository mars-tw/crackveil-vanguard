extends RefCounted

const RARITY_RATES := {
	"SSR": 8,
	"SR": 22,
	"R": 35,
	"N": 35,
}

const CORE_ITEMS: Array[Dictionary] = [
	# --- 深淵覺醒隨從 (4 SSR) ---
	{"id": "abyss_follower_valkyrie_ssr", "category": "follower", "hero_id": "rift_sniper", "name": "星界女武神・深淵", "rarity": "SSR", "damage": 0.25, "crit": 0.14, "move_speed": 0.08, "desc": "【深淵開局出戰】傷害 +25%、爆擊 +14%、移速 +8%"},
	{"id": "abyss_follower_archon_ssr", "category": "follower", "hero_id": "void_weaver", "name": "虛空執政官・深淵", "rarity": "SSR", "damage": 0.22, "seal_speed": 0.28, "shard_bonus": 0.24, "desc": "【深淵開局出戰】傷害 +22%、封隙 +28%、殘響 +24%"},
	{"id": "abyss_follower_titan_ssr", "category": "follower", "hero_id": "orbit_guard", "name": "星核守衛者・深淵", "rarity": "SSR", "max_hp": 0.30, "damage": 0.16, "pickup": 36.0, "desc": "【深淵開局出戰】生命 +30%、傷害 +16%、拾取 +36"},
	{"id": "abyss_follower_phantom_ssr", "category": "follower", "hero_id": "ember_grenadier", "name": "裂界影獵手・深淵", "rarity": "SSR", "damage": 0.24, "crit": 0.12, "move_speed": 0.10, "desc": "【深淵開局出戰】傷害 +24%、爆擊 +12%、移速 +10%"},
	# --- 深淵秘傳技能 (2 SSR + 2 SR) ---
	{"id": "abyss_skill_nova_ssr", "category": "skill", "skill_id": "meteor_rain", "name": "深淵星爆雨・真", "rarity": "SSR", "damage": 0.22, "crit": 0.12, "desc": "【深淵開局流星雨】全隊傷害 +22%、爆擊 +12%"},
	{"id": "abyss_skill_storm_ssr", "category": "skill", "skill_id": "star_orbs", "name": "蒼穹雷暴陣・真", "rarity": "SSR", "damage": 0.20, "move_speed": 0.12, "seal_speed": 0.18, "desc": "【深淵開局星雷珠】傷害 +20%、移速 +12%、封隙 +18%"},
	{"id": "abyss_skill_glacier_sr", "category": "skill", "skill_id": "frost_lances", "name": "極寒冰槍陣・深淵", "rarity": "SR", "damage": 0.15, "max_hp": 0.16, "desc": "【深淵開局霜晶槍】傷害 +15%、生命 +16%"},
	{"id": "abyss_skill_eclipse_sr", "category": "skill", "skill_id": "shadow_blades", "name": "蝕月影刃舞・深淵", "rarity": "SR", "crit": 0.11, "move_speed": 0.10, "desc": "【深淵開局追影刃】爆擊 +11%、移速 +10%"},
	# --- 深淵傳說神裝 (2 SSR + 2 SR) ---
	{"id": "abyss_gear_crown_ssr", "category": "gear", "slot": "core", "name": "深淵星王冠・神話", "rarity": "SSR", "damage": 0.26, "crit": 0.12, "shard_bonus": 0.15, "desc": "【深淵神裝】傷害 +26%、爆擊 +12%、殘響 +15%"},
	{"id": "abyss_gear_plate_ssr", "category": "gear", "slot": "guard", "name": "虛空霸主鎧・神話", "rarity": "SSR", "max_hp": 0.34, "damage": 0.12, "move_speed": 0.08, "desc": "【深淵神裝】生命 +34%、傷害 +12%、移速 +8%"},
	{"id": "abyss_gear_greaves_sr", "category": "gear", "slot": "boots", "name": "疾星戰靴・深淵", "rarity": "SR", "move_speed": 0.16, "pickup": 52.0, "crit": 0.06, "desc": "【深淵神裝】移速 +16%、拾取 +52、爆擊 +6%"},
	{"id": "abyss_gear_reactor_sr", "category": "gear", "slot": "core", "name": "星脈爐心・深淵", "rarity": "SR", "damage": 0.18, "seal_speed": 0.16, "desc": "【深淵神裝】傷害 +18%、封隙 +16%"},
]

const ABYSS_N_PREFIX: Array[String] = [
	"深淵", "裂界", "虛空", "失落", "焦黑", "殘破", "鬆脫", "沾灰", "生鏽",
]
const ABYSS_N_NOUN: Array[String] = [
	"星石", "殘片", "鐵盾", "螺絲", "齒輪", "藥瓶", "護符", "指環", "吊墜",
	"胸針", "晶石", "透鏡", "羽飾", "海螺", "頭盔", "戰靴", "手套", "石板",
]

const ABYSS_R_PREFIX: Array[String] = [
	"古塔", "深淵", "秘境", "星環", "裂隙",
]
const ABYSS_R_NOUN: Array[String] = [
	"星圖殘頁", "冷卻核心", "脈衝電池", "金屬護胸", "訊號天線",
	"補給鐵盒", "裂隙樣本", "斥候羅盤", "增壓護腕", "防震護膝",
]

const CODEX_MILESTONES: Array[Dictionary] = [
	{"id": "codex_15", "target": 15, "name": "圖鑑收藏 15 張", "shards": 300, "tickets": 5},
	{"id": "codex_35", "target": 35, "name": "圖鑑收藏 35 張", "shards": 500, "tickets": 8},
	{"id": "codex_60", "target": 60, "name": "圖鑑收藏 60 張", "shards": 800, "tickets": 10},
	{"id": "codex_90", "target": 90, "name": "圖鑑收藏 90 張", "shards": 1200, "tickets": 15},
	{"id": "codex_120", "target": 120, "name": "圖鑑收藏 120 張", "shards": 1800, "tickets": 20},
	{"id": "codex_150", "target": 150, "name": "圖鑑收藏 150 張", "shards": 3000, "tickets": 30},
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
		var nm: String = "%s%s" % [ABYSS_N_PREFIX[i % ABYSS_N_PREFIX.size()], ABYSS_N_NOUN[i]]
		var item: Dictionary = {
			"id": "abyss_trash_n_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "N",
			"desc": "深淵裂隙拾獲的收藏小廢物（圖鑑＋微幅戰力）",
		}
		if st == "pickup":
			item["pickup"] = 5.0
		else:
			item[st] = 0.01
		_cache.append(item)
	for i in range(10):
		var st: String = stats[i % stats.size()]
		var nm: String = "%s%s" % [ABYSS_R_PREFIX[i % ABYSS_R_PREFIX.size()], ABYSS_R_NOUN[i]]
		var item: Dictionary = {
			"id": "abyss_trash_r_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "R",
			"desc": "深淵前哨遺留的精良收藏物（圖鑑＋戰力加成）",
		}
		if st == "pickup":
			item["pickup"] = 9.0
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
	if pity_ssr + 1 >= 15:
		return "SSR"
	if pity_sr + 1 >= 5:
		return "SSR" if rng.randi_range(1, 100) <= 20 else "SR"
	var roll := rng.randi_range(1, 100)
	if roll <= int(RARITY_RATES["SSR"]):
		return "SSR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]):
		return "SR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]) + int(RARITY_RATES["R"]):
		return "R"
	return "N"

static func all_codex_milestones() -> Array[Dictionary]:
	return CODEX_MILESTONES.duplicate(true)

static func codex_milestone(milestone_id: String) -> Dictionary:
	for m in CODEX_MILESTONES:
		if str(m.id) == milestone_id:
			return m.duplicate(true)
	return {}
