extends RefCounted

const SINGLE_SHARD_COST := 60
const TEN_SHARD_COST := 540
const PITY_SR := 10
const PITY_SSR := 30
const MAX_EQUIPPED := 3
const MAX_STAR := 5

const RARITY_RATES := {
	"SSR": 2,
	"SR": 10,
	"R": 28,
	"N": 60,
}

const RARITY_LABELS := {
	"SSR": "傳說 SSR",
	"SR": "史詩 SR",
	"R": "精良 R",
	"N": "普通 N",
}

const DUPLICATE_REFUND := {
	"SSR": 80,
	"SR": 35,
	"R": 16,
	"N": 8,
}

const RELICS: Array[Dictionary] = [
	{"id": "moon_crown", "name": "蒼月星冕", "rarity": "SSR", "damage": 0.12, "crit": 0.04, "desc": "全隊傷害 +12%、爆擊 +4%（升星強化）"},
	{"id": "chrono_core", "name": "時輪核心", "rarity": "SSR", "seal_speed": 0.18, "move_speed": 0.08, "desc": "封隙加速 +18%、移速 +8%（升星強化）"},
	{"id": "rift_codex", "name": "裂隙聖典", "rarity": "SSR", "crit": 0.08, "shard_bonus": 0.15, "desc": "爆擊 +8%、結算殘響 +15%（升星強化）"},
	{"id": "bloom_lantern", "name": "月華靈燈", "rarity": "SR", "damage": 0.08, "desc": "全隊傷害 +8%（升星強化）"},
	{"id": "thunder_crest", "name": "雷爪徽記", "rarity": "SR", "crit": 0.06, "desc": "全隊爆擊率 +6%（升星強化）"},
	{"id": "star_aegis", "name": "星環聖盾", "rarity": "SR", "max_hp": 0.12, "desc": "最大生命 +12%（升星強化）"},
	{"id": "tide_conch", "name": "潮紋海螺", "rarity": "SR", "move_speed": 0.08, "pickup": 24.0, "desc": "移速 +8%、拾取範圍 +24（升星強化）"},
	{"id": "ember_band", "name": "熔火指環", "rarity": "SR", "damage": 0.07, "crit": 0.03, "desc": "全隊傷害 +7%、爆擊 +3%（升星強化）"},
	{"id": "silver_charm", "name": "銀鋒護符", "rarity": "R", "damage": 0.05, "desc": "全隊傷害 +5%（升星強化）"},
	{"id": "jade_flask", "name": "翡翠藥瓶", "rarity": "R", "max_hp": 0.07, "desc": "最大生命 +7%（升星強化）"},
	{"id": "gale_feather", "name": "疾風羽飾", "rarity": "R", "move_speed": 0.06, "desc": "全隊移速 +6%（升星強化）"},
	{"id": "focus_lens", "name": "聚光透鏡", "rarity": "R", "pickup": 20.0, "desc": "拾取範圍 +20（升星強化）"},
	{"id": "rift_pendant", "name": "裂石吊墜", "rarity": "N", "max_hp": 0.04, "desc": "最大生命 +4%（升星強化）"},
	{"id": "iron_brooch", "name": "鐵盾胸針", "rarity": "N", "damage": 0.03, "desc": "全隊傷害 +3%（升星強化）"},
	{"id": "strider_compass", "name": "行者指南", "rarity": "N", "move_speed": 0.04, "desc": "全隊移速 +4%（升星強化）"},
	{"id": "glint_shard", "name": "微光晶石", "rarity": "N", "pickup": 12.0, "desc": "拾取範圍 +12（升星強化）"},
]

static func all_relics() -> Array[Dictionary]:
	return RELICS.duplicate(true)

static func relic(relic_id: String) -> Dictionary:
	for item in RELICS:
		if str(item.get("id", "")) == relic_id:
			return item.duplicate(true)
	return {}

static func by_rarity(rarity: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in RELICS:
		if str(item.get("rarity", "")) == rarity:
			result.append(item.duplicate(true))
	return result

static func star_scale(level: int) -> float:
	return 1.0 + float(clampi(level, 1, MAX_STAR) - 1) * 0.35

static func rarity_color(rarity: String) -> Color:
	match rarity:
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

static func aggregate_bonuses(equipped: Array, levels: Dictionary) -> Dictionary:
	var totals := {
		"damage": 0.0,
		"max_hp": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"pickup": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
	}
	for raw_id in equipped:
		var id := str(raw_id)
		var def := relic(id)
		var lv := int(levels.get(id, 0))
		if def.is_empty() or lv <= 0:
			continue
		var scale := star_scale(lv)
		for key in totals.keys():
			totals[key] = float(totals[key]) + float(def.get(key, 0.0)) * scale
	return totals
