extends RefCounted

# R87: Story-Linked Outpost Village — Reconstruction Tiers, Dynamic NPC Story Dialogue, Campfire Buffs & Story Side-Quests.

const RECONSTRUCTION_TIERS: Array[Dictionary] = [
	{"level": 1, "min_chapters": 0, "name": "戒備前哨", "damage": 0.0, "max_hp": 0.0, "crit_chance": 0.0, "desc": "蒼月裂隙初現，先鋒小隊正集結守衛村莊。"},
	{"level": 2, "min_chapters": 1, "name": "淨化營地", "damage": 0.0, "max_hp": 0.05, "crit_chance": 0.0, "desc": "擊退初波魔潮，村莊點起溫暖營火（全隊生命 +5%）。"},
	{"level": 3, "min_chapters": 3, "name": "鍛爐要塞", "damage": 0.08, "max_hp": 0.05, "crit_chance": 0.0, "desc": "奪回古代熔岩鍛爐，軍備全面升級（全隊傷害 +8%・生命 +5%）。"},
	{"level": 4, "min_chapters": 5, "name": "破曉聖城", "damage": 0.12, "max_hp": 0.08, "crit_chance": 0.05, "desc": "光暗共鳴守護全境，迎向最終破曉（傷害 +12%・生命 +8%・暴擊 +5%）。"},
]

const CAMPFIRE_BUFFS: Array[Dictionary] = [
	{
		"id": "buff_hearth_feast",
		"name": "前哨熱湯大餐",
		"req_chapter": "",
		"desc": "出擊時全隊生命 +15%（初始開放）",
		"hp_mult": 1.15,
		"dmg_mult": 1.0,
		"shard_mult": 1.0,
	},
	{
		"id": "buff_forge_whetstone",
		"name": "熔岩磨刀石",
		"req_chapter": "ch3_forge_oath",
		"desc": "出擊時全隊傷害 +12%（通關主線第三章解鎖）",
		"hp_mult": 1.0,
		"dmg_mult": 1.12,
		"shard_mult": 1.0,
	},
	{
		"id": "buff_dawn_blessing",
		"name": "破曉星輝祈福",
		"req_chapter": "ch5_frost_light",
		"desc": "出擊時傷害 +10% 且殘響掉落 +20%（通關主線第五章解鎖）",
		"hp_mult": 1.0,
		"dmg_mult": 1.10,
		"shard_mult": 1.20,
	},
]

const STORY_SIDE_QUESTS: Array[Dictionary] = [
	{
		"id": "sq_ch1_report",
		"npc_id": "npc_chief",
		"req_chapter": "ch1_moon_alert",
		"title": "主線支線：蒼月防線捷報",
		"desc": "通關主線第一章後，向村長回報前線戰果。",
		"shards": 350,
		"tickets": 2,
		"cores": 2,
	},
	{
		"id": "sq_ch2_herbs",
		"npc_id": "npc_merchant",
		"req_chapter": "ch2_bloom_mist",
		"title": "主線支線：花海淨化草藥",
		"desc": "通關主線第二章後，將淨化花海的補給帶給補給商。",
		"shards": 450,
		"tickets": 3,
		"cores": 2,
	},
	{
		"id": "sq_ch3_ember_core",
		"npc_id": "npc_blacksmith",
		"req_chapter": "ch3_forge_oath",
		"title": "主線支線：重燃熔岩鍛爐",
		"desc": "通關主線第三章後，協助鐵匠啟動古代熔岩核心。",
		"shards": 600,
		"tickets": 3,
		"cores": 5,
	},
	{
		"id": "sq_ch5_dawn_oath",
		"npc_id": "npc_commander",
		"req_chapter": "ch5_frost_light",
		"title": "主線支線：破曉決戰誓約",
		"desc": "通關主線第五章後，與傳送官完成終戰誓約整備。",
		"shards": 1000,
		"tickets": 6,
		"cores": 6,
	},
	{
		"id": "sq_ch4_storm_beacon",
		"npc_id": "npc_oracle",
		"req_chapter": "ch4_storm_tower",
		"title": "主線支線：雷雲星紋共鳴",
		"desc": "通關主線第四章後，與祭司解讀雷暴高塔殘留星紋。",
		"shards": 650,
		"tickets": 4,
		"cores": 4,
	},
	{
		"id": "sq_ch6_veil_seal",
		"npc_id": "npc_chief",
		"req_chapter": "ch6_final_dawn",
		"title": "主線支線：遠征新境啟程",
		"desc": "通關第六章帷幕王庭後，向村長報備遠征新境路線。",
		"shards": 900,
		"tickets": 5,
		"cores": 5,
	},
	{
		"id": "sq_ch8_tide_relic",
		"npc_id": "npc_merchant",
		"req_chapter": "ch8_tide_ruin",
		"title": "主線支線：珊潮遺都補給",
		"desc": "通關第八章珊潮遺都後，將深潮秘寶交給補給商整備。",
		"shards": 1100,
		"tickets": 6,
		"cores": 6,
	},
	{
		"id": "sq_ch10_forge_crown",
		"npc_id": "npc_blacksmith",
		"req_chapter": "ch10_forge_heart",
		"title": "主線支線：時輪神裝鑄造",
		"desc": "通關終章時輪工坊後，與鐵匠完成全關卡制霸紀念鍛造。",
		"shards": 1500,
		"tickets": 10,
		"cores": 8,
	},
]

static func current_reconstruction_tier(cleared_chapters: Array) -> Dictionary:
	var cnt := cleared_chapters.size()
	var best: Dictionary = RECONSTRUCTION_TIERS[0]
	for t in RECONSTRUCTION_TIERS:
		if cnt >= int(t.min_chapters):
			best = t
	return best.duplicate(true)

static func all_campfire_buffs() -> Array[Dictionary]:
	return CAMPFIRE_BUFFS.duplicate(true)

static func campfire_buff_by_id(bid: String) -> Dictionary:
	for b in CAMPFIRE_BUFFS:
		if str(b.id) == bid:
			return b.duplicate(true)
	return {}

static func is_campfire_buff_unlocked(bid: String, cleared_chapters: Array) -> bool:
	var b := campfire_buff_by_id(bid)
	if b.is_empty():
		return false
	var req := str(b.get("req_chapter", ""))
	return req == "" or cleared_chapters.has(req)

static func side_quest_for_npc(npc_id: String, claimed: Array = [], cleared: Array = []) -> Dictionary:
	var fallback: Dictionary = {}
	for sq in STORY_SIDE_QUESTS:
		if str(sq.npc_id) == npc_id:
			if fallback.is_empty():
				fallback = sq.duplicate(true)
			var sqid := str(sq.id)
			var req := str(sq.get("req_chapter", ""))
			if not claimed.has(sqid) and (req == "" or cleared.has(req)):
				return sq.duplicate(true)
	for sq in STORY_SIDE_QUESTS:
		if str(sq.npc_id) == npc_id and not claimed.has(str(sq.id)):
			return sq.duplicate(true)
	return fallback

static func side_quest_by_id(sqid: String) -> Dictionary:
	for sq in STORY_SIDE_QUESTS:
		if str(sq.id) == sqid:
			return sq.duplicate(true)
	return {}

static func dynamic_npc_greeting(npc_id: String, default_greeting: String, cleared_chapters: Array) -> String:
	var n := cleared_chapters.size()
	if n <= 0:
		return default_greeting
	match npc_id:
		"npc_chief":
			if cleared_chapters.has("ch6_final_dawn"):
				return "破曉終於降臨！你帶領先鋒守住了整個前哨，村莊永遠銘記你的功績。"
			if cleared_chapters.has("ch1_moon_alert"):
				return "蒼月防線穩住了！但花海迷霧與熔岩鍛爐仍等著我們去光復，繼續前進吧。"
		"npc_oracle":
			if cleared_chapters.has("ch4_storm_tower"):
				return "雷暴高塔的能量已經平息，星輝祭壇的共鳴比以往更加明亮！"
		"npc_blacksmith":
			if cleared_chapters.has("ch3_forge_oath"):
				return "太棒了！熔岩鍛爐核心已經重燃，營火旁的熔岩磨刀石也已經為你備好！"
		"npc_merchant":
			if cleared_chapters.has("ch2_bloom_mist"):
				return "花海恢復寧靜後商路也暢通了！出征前別忘了到營火領取免費戰前祝福。"
		"npc_commander":
			if cleared_chapters.has("ch5_frost_light"):
				return "我們已經穿越極寒冰原！全隊士氣高昂，隨時準備迎接最終的破曉決戰！"
	return default_greeting
