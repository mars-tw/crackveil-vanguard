extends RefCounted

# 120 隻小廢物寵物（N、R）和限定池的 12 件 SSR

const AD_LIMITED_PITY_SSR := 5

const JUNK_PET_N_PREFIX: Array[String] = [
	"發呆", "愛睡覺", "愛偷懶", "常迷路", "怕冷", "翻肚", "掉毛", "裝死", "圓滾滾", "慢半拍",
	"貪吃", "傻笑", "發抖", "愛哭", "晃神", "漏氣", "歪頭", "亂跑", "愛睡", "卡牆",
]

const JUNK_PET_N_CREATURE: Array[String] = [
	"小貓", "小狗", "小龜", "小蛙", "小雞", "小熊", "小鳥", "小蟲", "小狐", "小狼",
	"小兔", "小蛇", "小魚", "胖鼠", "小鴨", "小羊", "小豆", "小蟹", "小鹿", "小豬",
]

const JUNK_PET_R_PREFIX: Array[String] = [
	"加班", "實習", "見習", "二手", "改造", "試作",
]

const JUNK_PET_R_CREATURE: Array[String] = [
	"石頭獸", "發條蛙", "氣球靈", "紙箱貓", "拖鞋龜",
	"木頭鴨", "棉花羊", "茶杯熊", "跳跳兔", "燈籠魚",
	"泥巴豬", "樹葉狐", "海綿蟹", "布偶狼", "草帽雞",
]

## 限定池的 12 件。以前只有看廣告才拿得到，能力還比其他頂級高一大截；1.2.10 起一般召喚的 SSR 也抽得到，
## 能力和其他頂級一樣。改版前已經擁有的玩家留著原本的能力（first），名單由 MetaProgress 存檔記住。
const AD_EXCLUSIVE_LIMITED: Array[Dictionary] = [
	{"id": "ad_pet_star_dragon", "category": "follower", "hero_id": "rift_sniper", "name": "星穹金龍・創世", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.22, "crit": 0.12, "move_speed": 0.08}, "first": {"damage": 0.38, "crit": 0.16, "move_speed": 0.12}},
	{"id": "ad_pet_eclipse_phoenix", "category": "follower", "hero_id": "ember_grenadier", "name": "日蝕鳳凰・永生", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.20, "max_hp": 0.22, "shard_bonus": 0.15}, "first": {"damage": 0.36, "max_hp": 0.35, "shard_bonus": 0.25}},
	{"id": "ad_pet_void_unicorn", "category": "follower", "hero_id": "void_weaver", "name": "虛空靈獸・極", "rarity": "SSR", "ad_exclusive": true,
		"now": {"crit": 0.12, "seal_speed": 0.25, "move_speed": 0.08}, "first": {"crit": 0.18, "seal_speed": 0.30, "move_speed": 0.14}},
	{"id": "ad_pet_thunder_kirin", "category": "follower", "hero_id": "orbit_guard", "name": "九霄雷麟・霸主", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.22, "crit": 0.10, "pickup": 30.0}, "first": {"damage": 0.40, "crit": 0.15, "pickup": 60.0}},
	{"id": "ad_pet_frost_dragon", "category": "follower", "hero_id": "echo_singer", "name": "極凍巨龍・霜皇", "rarity": "SSR", "ad_exclusive": true,
		"now": {"max_hp": 0.25, "damage": 0.16, "seal_speed": 0.18}, "first": {"max_hp": 0.45, "damage": 0.30, "seal_speed": 0.25}},
	{"id": "ad_pet_abyss_owl", "category": "follower", "hero_id": "pulse_artificer", "name": "深淵靈鷹・全知", "rarity": "SSR", "ad_exclusive": true,
		"now": {"crit": 0.12, "shard_bonus": 0.20, "pickup": 40.0}, "first": {"crit": 0.20, "shard_bonus": 0.30, "pickup": 70.0}},
	{"id": "ad_relic_crown_eternity", "category": "relic", "name": "永恆帝冠", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.12, "crit": 0.04, "shard_bonus": 0.08}, "first": {"damage": 0.32, "crit": 0.14, "shard_bonus": 0.25}},
	{"id": "ad_relic_heart_cosmos", "category": "relic", "name": "星界之心", "rarity": "SSR", "ad_exclusive": true,
		"now": {"max_hp": 0.12, "seal_speed": 0.18, "move_speed": 0.06}, "first": {"max_hp": 0.40, "seal_speed": 0.28, "move_speed": 0.12}},
	{"id": "ad_gear_blade_genesis", "category": "gear", "slot": "core", "name": "創世神核・終極", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.24, "crit": 0.10}, "first": {"damage": 0.42, "crit": 0.16}},
	{"id": "ad_gear_aegis_celestial", "category": "gear", "slot": "guard", "name": "天穹神鎧・終極", "rarity": "SSR", "ad_exclusive": true,
		"now": {"max_hp": 0.30, "shard_bonus": 0.15}, "first": {"max_hp": 0.48, "shard_bonus": 0.24}},
	{"id": "ad_gear_wings_horizon", "category": "gear", "slot": "boots", "name": "御風神翼・終極", "rarity": "SSR", "ad_exclusive": true,
		"now": {"move_speed": 0.16, "pickup": 50.0, "crit": 0.06}, "first": {"move_speed": 0.22, "pickup": 80.0, "crit": 0.10}},
	{"id": "ad_skill_supernova_ex", "category": "skill", "skill_id": "meteor_rain", "name": "超新星終結・極", "rarity": "SSR", "ad_exclusive": true,
		"now": {"damage": 0.18, "crit": 0.10, "seal_speed": 0.10}, "first": {"damage": 0.36, "crit": 0.15, "seal_speed": 0.22}},
]
const STAT_NAMES := {"damage": "傷害", "max_hp": "生命", "crit": "爆擊", "move_speed": "移速", "seal_speed": "封隙", "shard_bonus": "殘響", "pickup": "拾取"}
## 改版前就有的那幾件（編號 → true）
static var first_edition: Dictionary = {}

static var _junk_cache: Array[Dictionary] = []

static func all_junk_pets() -> Array[Dictionary]:
	if not _junk_cache.is_empty():
		return _junk_cache.duplicate(true)
	var stats: Array[String] = ["damage", "max_hp", "move_speed", "pickup"]
	# 90 N-tier funny junk pets
	for i in range(90):
		var st: String = stats[i % stats.size()]
		var p_idx: int = i % JUNK_PET_N_PREFIX.size()
		var c_idx: int = (i / JUNK_PET_N_PREFIX.size() + i * 3) % JUNK_PET_N_CREATURE.size()
		var nm: String = "%s的%s #%d" % [JUNK_PET_N_PREFIX[p_idx], JUNK_PET_N_CREATURE[c_idx], (i / 20) + 1]
		var item: Dictionary = {
			"id": "junk_pet_n_%03d" % (i + 1),
			"category": "trash",
			"sub_category": "pet_junk",
			"name": nm,
			"rarity": "N",
			"desc": "加入戰寵編隊後生效。可在編隊查看能力。",
		}
		if st == "pickup":
			item["pickup"] = 2.0
		else:
			item[st] = 0.005
		_junk_cache.append(item)
	# 30 R-tier quirky junk pets
	for i in range(30):
		var st: String = stats[i % stats.size()]
		var p_idx: int = i % JUNK_PET_R_PREFIX.size()
		var c_idx: int = i % JUNK_PET_R_CREATURE.size()
		var nm: String = "%s%s" % [JUNK_PET_R_PREFIX[p_idx], JUNK_PET_R_CREATURE[c_idx]]
		var item: Dictionary = {
			"id": "junk_pet_r_%02d" % (i + 1),
			"category": "trash",
			"sub_category": "pet_junk",
			"name": nm,
			"rarity": "R",
			"desc": "加入戰寵編隊後生效。可在編隊查看能力。",
		}
		if st == "pickup":
			item["pickup"] = 5.0
		else:
			item[st] = 0.015
		_junk_cache.append(item)
	return _junk_cache.duplicate(true)

static func junk_pets_by_rarity(rarity: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in all_junk_pets():
		if str(item.get("rarity", "")) == rarity:
			out.append(item)
	return out

static func all_ad_exclusive() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in AD_EXCLUSIVE_LIMITED:
		out.append(_with_stats(item))
	return out

static func _with_stats(item: Dictionary) -> Dictionary:
	var kept := first_edition.has(str(item.id))
	var stats: Dictionary = item.first if kept else item.now
	var out := item.duplicate(true)
	out.erase("now")
	out.erase("first")
	out.merge(stats)
	var words := PackedStringArray()
	for key in stats:
		words.append(("%s +%d" if key == "pickup" else "%s +%d%%") % [STAT_NAMES[key], roundi(float(stats[key]) * (1.0 if key == "pickup" else 100.0))])
	out["desc"] = "、".join(words) + ("（早期版本，保留原本能力）" if kept else "（升星強化）")
	return out

static func item_by_id(item_id: String) -> Dictionary:
	for item in AD_EXCLUSIVE_LIMITED:
		if str(item.get("id", "")) == item_id:
			return _with_stats(item)
	for item in all_junk_pets():
		if str(item.get("id", "")) == item_id:
			return item.duplicate(true)
	return {}

static func roll_ad_limited_rarity(ad_pity_ssr: int, rng: RandomNumberGenerator) -> String:
	if ad_pity_ssr + 1 >= AD_LIMITED_PITY_SSR:
		return "SSR"
	var roll := rng.randi_range(1, 100)
	if roll <= 25:
		return "SSR"
	if roll <= 65:
		return "SR"
	return "R"
