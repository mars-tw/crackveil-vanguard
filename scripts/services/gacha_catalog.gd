extends RefCounted

const SINGLE_SHARD_COST := 60
const TEN_SHARD_COST := 540
const PITY_SR := 5
const PITY_SSR := 15
const SHARD_PITY_SR := 10
const SHARD_PITY_SSR := 30
const MAX_EQUIPPED := 3
const MAX_EQUIPPED_FOLLOWERS := 2
const MAX_EQUIPPED_SKILLS := 2
const MAX_EQUIPPED_GEAR := 3
const MAX_STAR := 5

const CATEGORY_LABELS := {
	"relic": "聖物",
	"follower": "祈願隨從",
	"skill": "祈願技能",
	"gear": "祈願裝備",
	"trash": "小廢物",
	"pet_junk": "小廢物寵物",
}

const TRASH_CATALOG := preload("res://scripts/services/gacha_trash_catalog.gd")
const ABYSS_CATALOG := preload("res://scripts/services/abyss_gacha_catalog.gd")
const CELESTIAL_CATALOG := preload("res://scripts/services/celestial_gacha_catalog.gd")
const PET_JUNK_AD := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
const ELEMENTAL_SSS := preload("res://scripts/services/elemental_sss_catalog.gd")

const RARITY_RATES := {
	"SSR": 6,
	"SR": 20,
	"R": 34,
	"N": 40,
}

const RARITY_LABELS := {
	"SSS": "神話 SSS",
	"SSR": "傳說 SSR",
	"SR": "史詩 SR",
	"R": "精良 R",
	"N": "普通 N",
}

const DUPLICATE_REFUND := {
	"SSS": 150,
	"SSR": 80,
	"SR": 35,
	"R": 16,
	"N": 8,
}

const RELICS: Array[Dictionary] = [
	# --- 聖物 (16) ---
	{"id": "moon_crown", "category": "relic", "name": "蒼月星冕", "rarity": "SSR", "damage": 0.12, "crit": 0.04, "desc": "全隊傷害 +12%、爆擊 +4%（升星強化）"},
	{"id": "chrono_core", "category": "relic", "name": "時輪核心", "rarity": "SSR", "seal_speed": 0.18, "move_speed": 0.08, "desc": "封隙加速 +18%、移速 +8%（升星強化）"},
	{"id": "rift_codex", "category": "relic", "name": "裂隙聖典", "rarity": "SSR", "crit": 0.08, "shard_bonus": 0.15, "desc": "爆擊 +8%、結算殘響 +15%（升星強化）"},
	{"id": "bloom_lantern", "category": "relic", "name": "月華靈燈", "rarity": "SR", "damage": 0.08, "desc": "全隊傷害 +8%（升星強化）"},
	{"id": "thunder_crest", "category": "relic", "name": "雷爪徽記", "rarity": "SR", "crit": 0.06, "desc": "全隊爆擊率 +6%（升星強化）"},
	{"id": "star_aegis", "category": "relic", "name": "星環聖盾", "rarity": "SR", "max_hp": 0.12, "desc": "最大生命 +12%（升星強化）"},
	{"id": "tide_conch", "category": "relic", "name": "潮紋海螺", "rarity": "SR", "move_speed": 0.08, "pickup": 24.0, "desc": "移速 +8%、拾取範圍 +24（升星強化）"},
	{"id": "ember_band", "category": "relic", "name": "熔火指環", "rarity": "SR", "damage": 0.07, "crit": 0.03, "desc": "全隊傷害 +7%、爆擊 +3%（升星強化）"},
	{"id": "silver_charm", "category": "relic", "name": "銀鋒護符", "rarity": "R", "damage": 0.05, "desc": "全隊傷害 +5%（升星強化）"},
	{"id": "jade_flask", "category": "relic", "name": "翡翠藥瓶", "rarity": "R", "max_hp": 0.07, "desc": "最大生命 +7%（升星強化）"},
	{"id": "gale_feather", "category": "relic", "name": "疾風羽飾", "rarity": "R", "move_speed": 0.06, "desc": "全隊移速 +6%（升星強化）"},
	{"id": "focus_lens", "category": "relic", "name": "聚光透鏡", "rarity": "R", "pickup": 20.0, "desc": "拾取範圍 +20（升星強化）"},
	{"id": "rift_pendant", "category": "relic", "name": "裂石吊墜", "rarity": "N", "max_hp": 0.04, "desc": "最大生命 +4%（升星強化）"},
	{"id": "iron_brooch", "category": "relic", "name": "鐵盾胸針", "rarity": "N", "damage": 0.03, "desc": "全隊傷害 +3%（升星強化）"},
	{"id": "strider_compass", "category": "relic", "name": "行者指南", "rarity": "N", "move_speed": 0.04, "desc": "全隊移速 +4%（升星強化）"},
	{"id": "glint_shard", "category": "relic", "name": "微光晶石", "rarity": "N", "pickup": 12.0, "desc": "拾取範圍 +12（升星強化）"},
	# --- 祈願隨從 (8：能力遠超一般關卡招募，多項光環＋開局直接出戰) ---
	{"id": "gacha_follower_sniper_ssr", "category": "follower", "hero_id": "rift_sniper", "name": "裂光狙擊手・覺醒", "rarity": "SSR", "damage": 0.22, "crit": 0.12, "move_speed": 0.08, "desc": "【開局出戰】傷害 +22%、爆擊 +12%、移速 +8%（遠超一般隨從）"},
	{"id": "gacha_follower_weaver_ssr", "category": "follower", "hero_id": "void_weaver", "name": "虛空織網者・覺醒", "rarity": "SSR", "damage": 0.20, "seal_speed": 0.25, "shard_bonus": 0.20, "desc": "【開局出戰】傷害 +20%、封隙 +25%、殘響 +20%（遠超一般隨從）"},
	{"id": "gacha_follower_ember_sr", "category": "follower", "hero_id": "ember_grenadier", "name": "燼焰擲彈兵・覺醒", "rarity": "SR", "damage": 0.15, "crit": 0.08, "max_hp": 0.10, "desc": "【開局出戰】傷害 +15%、爆擊 +8%、生命 +10%（覺醒三詞條）"},
	{"id": "gacha_follower_guard_sr", "category": "follower", "hero_id": "orbit_guard", "name": "星環護衛・覺醒", "rarity": "SR", "max_hp": 0.22, "move_speed": 0.06, "pickup": 30.0, "desc": "【開局出戰】生命 +22%、移速 +6%、拾取 +30（覺醒三詞條）"},
	{"id": "gacha_follower_singer_sr", "category": "follower", "hero_id": "echo_singer", "name": "迴響歌者・覺醒", "rarity": "SR", "damage": 0.12, "seal_speed": 0.18, "shard_bonus": 0.15, "desc": "【開局出戰】傷害 +12%、封隙 +18%、殘響 +15%（覺醒三詞條）"},
	{"id": "gacha_follower_pulse_r", "category": "follower", "hero_id": "pulse_artificer", "name": "脈衝工匠・覺醒", "rarity": "R", "damage": 0.10, "crit": 0.05, "desc": "【開局出戰】傷害 +10%、爆擊 +5%（強化隨從）"},
	{"id": "gacha_follower_shepherd_r", "category": "follower", "hero_id": "rift_shepherd", "name": "裂隙牧者・覺醒", "rarity": "R", "max_hp": 0.14, "pickup": 24.0, "desc": "【開局出戰】生命 +14%、拾取 +24（強化隨從）"},
	{"id": "gacha_follower_scout_n", "category": "follower", "hero_id": "arc_scout", "name": "裂弧斥候・覺醒", "rarity": "N", "move_speed": 0.08, "damage": 0.06, "desc": "【開局出戰】移速 +8%、傷害 +6%（強化隨從）"},
	# --- 祈願技能 (6：開局直接附帶高階技能＋全隊光環) ---
	{"id": "gacha_skill_meteor_ssr", "category": "skill", "skill_id": "meteor_rain", "name": "天穹流星雨・極", "rarity": "SSR", "damage": 0.18, "crit": 0.10, "desc": "【開局解鎖流星雨】全隊傷害 +18%、爆擊 +10%（升星倍增）"},
	{"id": "gacha_skill_orbs_ssr", "category": "skill", "skill_id": "star_orbs", "name": "九霄星雷陣・極", "rarity": "SSR", "damage": 0.16, "move_speed": 0.10, "seal_speed": 0.15, "desc": "【開局解鎖星雷珠】傷害 +16%、移速 +10%、封隙 +15%"},
	{"id": "gacha_skill_frost_sr", "category": "skill", "skill_id": "frost_lances", "name": "永凍霜晶槍・改", "rarity": "SR", "damage": 0.12, "max_hp": 0.12, "desc": "【開局解鎖霜晶槍】全隊傷害 +12%、生命 +12%"},
	{"id": "gacha_skill_blades_sr", "category": "skill", "skill_id": "shadow_blades", "name": "幻滅追影刃・改", "rarity": "SR", "crit": 0.09, "move_speed": 0.08, "desc": "【開局解鎖追影刃】爆擊 +9%、移速 +8%"},
	{"id": "gacha_skill_overload_r", "category": "skill", "skill_id": "meteor_rain", "name": "裂隙超載波", "rarity": "R", "damage": 0.09, "shard_bonus": 0.10, "desc": "【開局解鎖流星雨】傷害 +9%、殘響 +10%"},
	{"id": "gacha_skill_magnet_n", "category": "skill", "skill_id": "star_orbs", "name": "星輝磁力場", "rarity": "N", "pickup": 32.0, "move_speed": 0.06, "desc": "【開局解鎖星雷珠】拾取 +32、移速 +6%"},
	# --- 祈願裝備 (6：跨局永久保留＋遠超一般掉落數值) ---
	{"id": "gacha_gear_core_ssr", "category": "gear", "slot": "core", "name": "弒帷神核・永恆", "rarity": "SSR", "damage": 0.24, "crit": 0.10, "desc": "【永久神裝】傷害 +24%、爆擊 +10%（跨局保留、升星倍增）"},
	{"id": "gacha_gear_guard_ssr", "category": "gear", "slot": "guard", "name": "蒼穹聖鎧・永恆", "rarity": "SSR", "max_hp": 0.30, "move_speed": 0.08, "shard_bonus": 0.15, "desc": "【永久神裝】生命 +30%、移速 +8%、殘響 +15%"},
	{"id": "gacha_gear_boots_sr", "category": "gear", "slot": "boots", "name": "踏界神靴・永恆", "rarity": "SR", "move_speed": 0.14, "pickup": 48.0, "crit": 0.05, "desc": "【永久神裝】移速 +14%、拾取 +48、爆擊 +5%"},
	{"id": "gacha_gear_thunder_sr", "category": "gear", "slot": "core", "name": "雷鑄重核・永恆", "rarity": "SR", "damage": 0.16, "crit": 0.06, "desc": "【永久神裝】傷害 +16%、爆擊 +6%"},
	{"id": "gacha_gear_void_r", "category": "gear", "slot": "guard", "name": "虛界戰甲・永恆", "rarity": "R", "max_hp": 0.16, "seal_speed": 0.12, "desc": "【永久神裝】生命 +16%、封隙 +12%"},
	{"id": "gacha_gear_stride_n", "category": "gear", "slot": "boots", "name": "星行輕靴・永恆", "rarity": "N", "move_speed": 0.08, "pickup": 24.0, "desc": "【永久神裝】移速 +8%、拾取 +24"},
]

static func all_relics() -> Array[Dictionary]:
	return RELICS.duplicate(true)

static func all_pool_items() -> Array[Dictionary]:
	var combined := RELICS.duplicate(true)
	combined.append_array(TRASH_CATALOG.all_items())
	return combined

static func by_category(cat: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in all_pool_items():
		if str(item.get("category", "relic")) == cat:
			result.append(item.duplicate(true))
	return result

static func category_of(item_id: String) -> String:
	var d := relic(item_id)
	return str(d.get("category", "relic"))

static func category_label(cat: String) -> String:
	return str(CATEGORY_LABELS.get(cat, "聖物"))

static func max_equipped_for(cat: String) -> int:
	match cat:
		"follower":
			return MAX_EQUIPPED_FOLLOWERS
		"skill":
			return MAX_EQUIPPED_SKILLS
		"gear":
			return MAX_EQUIPPED_GEAR
		_:
			return MAX_EQUIPPED

static func relic(relic_id: String) -> Dictionary:
	for item in all_pool_items():
		if str(item.get("id", "")) == relic_id:
			return item.duplicate(true)
	var ab := ABYSS_CATALOG.item_by_id(relic_id)
	if not ab.is_empty():
		return ab
	var cel := CELESTIAL_CATALOG.item_by_id(relic_id)
	if not cel.is_empty():
		return cel
	var sss := ELEMENTAL_SSS.item_by_id(relic_id)
	if not sss.is_empty():
		return sss
	return PET_JUNK_AD.item_by_id(relic_id)

static func grand_pool_items() -> Array[Dictionary]:
	var combined := all_pool_items()
	combined.append_array(ABYSS_CATALOG.all_items())
	return combined

static func all_200_codex_items() -> Array[Dictionary]:
	var combined := grand_pool_items()
	combined.append_array(CELESTIAL_CATALOG.all_items())
	return combined

static func all_332_codex_items() -> Array[Dictionary]:
	var combined := all_200_codex_items()
	combined.append_array(PET_JUNK_AD.all_junk_pets())
	combined.append_array(PET_JUNK_AD.all_ad_exclusive())
	return combined

static func all_338_codex_items() -> Array[Dictionary]:
	var combined := all_332_codex_items()
	combined.append_array(ELEMENTAL_SSS.all_sss())
	return combined

static func by_rarity(rarity: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in all_pool_items():
		if str(item.get("rarity", "")) == rarity:
			result.append(item.duplicate(true))
	return result

static func standard_pool_by_rarity(rarity: String) -> Array[Dictionary]:
	var result := by_rarity(rarity)
	result.append_array(PET_JUNK_AD.junk_pets_by_rarity(rarity))
	# 限定池的 12 件一般召喚也抽得到，不必看廣告
	if rarity == "SSR":
		result.append_array(PET_JUNK_AD.all_ad_exclusive())
	return result

static func star_scale(level: int) -> float:
	return 1.0 + float(clampi(level, 1, MAX_STAR) - 1) * 0.35

static func rarity_color(rarity: String) -> Color:
	match rarity:
		"SSS":
			return Color("ff6b9d")
		"SSR":
			return Color("ffcf5c")
		"SR":
			return Color("c98bff")
		"R":
			return Color("5ec8ff")
		_:
			return Color("9cb6c9")

static func roll_rarity(pity_sr: int, pity_ssr: int, rng: RandomNumberGenerator) -> String:
	if pity_ssr + 1 >= PITY_SSR:
		return "SSR"
	if pity_sr + 1 >= PITY_SR:
		return "SSR" if rng.randi_range(1, 100) <= 15 else "SR"
	var roll := rng.randi_range(1, 100)
	if roll <= int(RARITY_RATES["SSR"]):
		return "SSR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]):
		return "SR"
	if roll <= int(RARITY_RATES["SSR"]) + int(RARITY_RATES["SR"]) + int(RARITY_RATES["R"]):
		return "R"
	return "N"

# R73: Gold/Shard pulls have NO SSR pity and strict 0.05% SSR rate (5/10000).
# 0.05% SSR, 3.0% SR (10-pull SR pity only), 22.0% R, 74.95% N.
static func roll_shard_rarity(pity_sr: int, _pity_ssr: int, rng: RandomNumberGenerator) -> String:
	if pity_sr + 1 >= SHARD_PITY_SR:
		return "SR"
	var roll := rng.randi_range(1, 10000)
	if roll <= 5:
		return "SSR"
	if roll <= 305:
		return "SR"
	if roll <= 2505:
		return "R"
	return "N"

static func aggregate_bonuses(equipped: Array, levels: Dictionary) -> Dictionary:
	var total := {
		"damage": 0.0,
		"max_hp": 0.0,
		"pickup": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
	}
	for rid in equipped:
		var def := relic(str(rid))
		if def.is_empty():
			continue
		var lv := int(levels.get(str(rid), 0))
		if lv <= 0:
			continue
		var mult := star_scale(lv)
		for k in total.keys():
			if def.has(k):
				total[k] = float(total[k]) + float(def[k]) * mult
	return total
