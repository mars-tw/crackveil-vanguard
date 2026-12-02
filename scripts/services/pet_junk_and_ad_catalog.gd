extends RefCounted

# R73: 120 quirky "小廢物寵物" (N/R) + 12 Ad-Exclusive Top-Tier Limited Pets/Relics (SSR+)
# Designed so Gold/Shard pulls cannot clear the pool quickly and top-tier limited items require Ads.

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

const AD_EXCLUSIVE_LIMITED: Array[Dictionary] = [
	{
		"id": "ad_pet_star_dragon",
		"category": "follower",
		"hero_id": "rift_sniper",
		"name": "【限定神寵】星穹金龍・創世",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.38,
		"crit": 0.16,
		"move_speed": 0.12,
		"desc": "【廣告限定頂級】傷害 +38%、爆擊 +16%、移速 +12%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_pet_eclipse_phoenix",
		"category": "follower",
		"hero_id": "ember_grenadier",
		"name": "【限定神寵】日蝕鳳凰・永生",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.36,
		"max_hp": 0.35,
		"shard_bonus": 0.25,
		"desc": "【廣告限定頂級】傷害 +36%、生命 +35%、殘響 +25%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_pet_void_unicorn",
		"category": "follower",
		"hero_id": "void_weaver",
		"name": "【限定神寵】虛空靈獸・極",
		"rarity": "SSR",
		"ad_exclusive": true,
		"crit": 0.18,
		"seal_speed": 0.30,
		"move_speed": 0.14,
		"desc": "【廣告限定頂級】爆擊 +18%、封隙 +30%、移速 +14%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_pet_thunder_kirin",
		"category": "follower",
		"hero_id": "orbit_guard",
		"name": "【限定神寵】九霄雷麟・霸主",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.40,
		"crit": 0.15,
		"pickup": 60.0,
		"desc": "【廣告限定頂級】傷害 +40%、爆擊 +15%、拾取 +60（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_pet_frost_dragon",
		"category": "follower",
		"hero_id": "echo_singer",
		"name": "【限定神寵】極凍巨龍・霜皇",
		"rarity": "SSR",
		"ad_exclusive": true,
		"max_hp": 0.45,
		"damage": 0.30,
		"seal_speed": 0.25,
		"desc": "【廣告限定頂級】生命 +45%、傷害 +30%、封隙 +25%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_pet_abyss_owl",
		"category": "follower",
		"hero_id": "pulse_artificer",
		"name": "【限定神寵】深淵靈鷹・全知",
		"rarity": "SSR",
		"ad_exclusive": true,
		"crit": 0.20,
		"shard_bonus": 0.30,
		"pickup": 70.0,
		"desc": "【廣告限定頂級】爆擊 +20%、殘響 +30%、拾取 +70（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_relic_crown_eternity",
		"category": "relic",
		"name": "【限定頂級】永恆帝冠",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.32,
		"crit": 0.14,
		"shard_bonus": 0.25,
		"desc": "【廣告限定頂級】傷害 +32%、爆擊 +14%、殘響 +25%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_relic_heart_cosmos",
		"category": "relic",
		"name": "【限定頂級】星界之心",
		"rarity": "SSR",
		"ad_exclusive": true,
		"max_hp": 0.40,
		"seal_speed": 0.28,
		"move_speed": 0.12,
		"desc": "【廣告限定頂級】生命 +40%、封隙 +28%、移速 +12%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_gear_blade_genesis",
		"category": "gear",
		"slot": "core",
		"name": "【限定神裝】創世神核・終極",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.42,
		"crit": 0.16,
		"desc": "【廣告限定頂級】傷害 +42%、爆擊 +16%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_gear_aegis_celestial",
		"category": "gear",
		"slot": "guard",
		"name": "【限定神裝】天穹神鎧・終極",
		"rarity": "SSR",
		"ad_exclusive": true,
		"max_hp": 0.48,
		"shard_bonus": 0.24,
		"desc": "【廣告限定頂級】生命 +48%、殘響 +24%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_gear_wings_horizon",
		"category": "gear",
		"slot": "boots",
		"name": "【限定神裝】御風神翼・終極",
		"rarity": "SSR",
		"ad_exclusive": true,
		"move_speed": 0.22,
		"pickup": 80.0,
		"crit": 0.10,
		"desc": "【廣告限定頂級】移速 +22%、拾取 +80、爆擊 +10%（僅限廣告限定池獲得）",
	},
	{
		"id": "ad_skill_supernova_ex",
		"category": "skill",
		"skill_id": "meteor_rain",
		"name": "【限定絕技】超新星終結・極",
		"rarity": "SSR",
		"ad_exclusive": true,
		"damage": 0.36,
		"crit": 0.15,
		"seal_speed": 0.22,
		"desc": "【廣告限定頂級】傷害 +36%、爆擊 +15%、封隙 +22%（僅限廣告限定池獲得）",
	},
]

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
			"desc": "裂隙撿到的可愛小廢物寵物（只會耍寶＋微幅圖鑑加成）",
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
			"desc": "稍微有用一點的搞笑小廢物寵物（圖鑑收藏＋些微屬性）",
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
	return AD_EXCLUSIVE_LIMITED.duplicate(true)

static func item_by_id(item_id: String) -> Dictionary:
	for item in AD_EXCLUSIVE_LIMITED:
		if str(item.get("id", "")) == item_id:
			return item.duplicate(true)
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
