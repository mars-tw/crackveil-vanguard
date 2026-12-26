extends RefCounted

# R87: Story-Linked Outpost Village — Reconstruction Tiers, Dynamic NPC Story Dialogue, Campfire Buffs & Story Side-Quests.

const RECONSTRUCTION_TIERS: Array[Dictionary] = [
	{"level": 1, "min_chapters": 0, "name": "戒備前哨", "damage": 0.0, "max_hp": 0.0, "crit": 0.0, "desc": "天上多了一道縫，村子先拿木柵欄擋著。"},
	{"level": 2, "min_chapters": 1, "name": "淨化營地", "damage": 0.0, "max_hp": 0.05, "crit": 0.0, "desc": "第一波擋下來了，營火整晚都有人顧（全隊生命 +5%）。"},
	{"level": 3, "min_chapters": 3, "name": "鍛爐要塞", "damage": 0.08, "max_hp": 0.05, "crit": 0.0, "desc": "熔岩鍛爐搶回來，菜刀都變利了（全隊傷害 +8%・生命 +5%）。"},
	{"level": 4, "min_chapters": 5, "name": "破曉聖城", "damage": 0.12, "max_hp": 0.08, "crit": 0.05, "desc": "燈從村口亮到冰原了（傷害 +12%・生命 +8%・暴擊 +5%）。"},
]

const CAMPFIRE_BUFFS: Array[Dictionary] = [
	{
		"id": "buff_hearth_feast",
		"name": "前哨熱湯大餐",
		"req_chapter": "",
		"desc": "出擊時全隊生命 +15%（一開始就有）",
		"hp_mult": 1.15,
		"dmg_mult": 1.0,
		"shard_mult": 1.0,
	},
	{
		"id": "buff_forge_whetstone",
		"name": "熔岩磨刀石",
		"req_chapter": "ch3_forge_oath",
		"desc": "出擊時全隊傷害 +12%（通關第三章解鎖）",
		"hp_mult": 1.0,
		"dmg_mult": 1.12,
		"shard_mult": 1.0,
	},
	{
		"id": "buff_dawn_blessing",
		"name": "破曉星輝祈福",
		"req_chapter": "ch5_frost_light",
		"desc": "傷害 +10%・殘響掉落 +20%（第五章解鎖）",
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
		"title": "第一章支線：跟村長報平安",
		"desc": "通關第一章，回來跟村長說一聲石鬼倒了。",
		"shards": 350,
		"tickets": 2,
		"cores": 2,
	},
	{
		"id": "sq_ch2_herbs",
		"npc_id": "npc_merchant",
		"req_chapter": "ch2_bloom_mist",
		"title": "第二章支線：花園草藥到貨",
		"desc": "通關第二章，把花園採到的草藥交給莉雅。",
		"shards": 450,
		"tickets": 3,
		"cores": 2,
	},
	{
		"id": "sq_ch3_ember_core",
		"npc_id": "npc_blacksmith",
		"req_chapter": "ch3_forge_oath",
		"title": "第三章支線：幫剛鐵點火",
		"desc": "通關第三章，把爐心送回去，幫剛鐵點火。",
		"shards": 600,
		"tickets": 3,
		"cores": 5,
	},
	{
		"id": "sq_ch5_dawn_oath",
		"npc_id": "npc_commander",
		"req_chapter": "ch5_frost_light",
		"title": "第五章支線：王庭來回票",
		"desc": "通關第五章，找凱恩領一張去王庭的來回票。",
		"shards": 1000,
		"tickets": 6,
		"cores": 6,
	},
	{
		"id": "sq_ch4_storm_beacon",
		"npc_id": "npc_oracle",
		"req_chapter": "ch4_storm_tower",
		"title": "第四章支線：塔上撿的星紋",
		"desc": "通關第四章，把塔上的星紋拿給露娜讀。",
		"shards": 650,
		"tickets": 4,
		"cores": 4,
	},
	{
		"id": "sq_ch6_veil_seal",
		"npc_id": "npc_chief",
		"req_chapter": "ch6_final_dawn",
		"title": "第六章支線：村長的新單子",
		"desc": "通關第六章，跟村長拿後面四個地方的單子。",
		"shards": 900,
		"tickets": 5,
		"cores": 5,
	},
	{
		"id": "sq_ch8_tide_relic",
		"npc_id": "npc_merchant",
		"req_chapter": "ch8_tide_ruin",
		"title": "第八章支線：會唱歌的那箱",
		"desc": "通關第八章，把遺都撈上來的東西交給莉雅點貨。",
		"shards": 1100,
		"tickets": 6,
		"cores": 6,
	},
	{
		"id": "sq_ch10_forge_crown",
		"npc_id": "npc_blacksmith",
		"req_chapter": "ch10_forge_heart",
		"title": "第十章支線：剛鐵最好的一件",
		"desc": "通關第十章，把齒輪扛給剛鐵打一件紀念品。",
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

# 村民看到主線打到哪裡，就講那一章的事。每個人由新到舊排，取第一個已經通關的章節。
const STORY_GREETINGS := {
	"npc_chief": [
		["ch10_forge_heart", "鐘又走了，你聽！單子上的事全部劃掉了，我當村長到現在第一次。明天應該又會滿啦，喝湯。"],
		["ch9_bloom_forest", "森林那邊的人送我一盆花，普通的啦，我問了好幾遍。剩工坊那一間，全村的鐘都停在同一分鐘，拜託你了。"],
		["ch8_tide_ruin", "水退了，歌也停了。森林那邊花開得很美，可是去採花的人到現在還沒回來，你幫我看一下。"],
		["ch7_dunes_tomb", "鞋底的沙抖一抖再進來啦，我剛掃過。下一站靠水，聽說半夜有人在底下唱歌，聽了毛毛的。"],
		["ch6_final_dawn", "君主倒了！我拿大聲公從巷頭喊到巷尾，喊到沒聲音。外面還有四個地方要跑，明天再說，今天先坐。"],
		["ch5_frost_light", "冰原救回來那幾個，現在坐我家喝湯，第三碗了。剩下王庭，我不催，你們人回來最要緊。"],
		["ch4_storm_tower", "雷停了，巷口那盞燈總算不用天天修。冰原那邊還有人困著，厚衣服我放門口，穿了再走。"],
		["ch3_forge_oath", "爐子一點，整條巷子都暖的，衣服晾一下午就乾。可是那座塔又在打雷了，歹勢，又要找你。"],
		["ch2_bloom_mist", "花園能走了，採菜的天沒亮就出門，攔都攔不住。剛鐵整天在念他那座爐子，熔庭就拜託你啦。"],
		["ch1_moon_alert", "石鬼倒了喔？讚啦，昨晚全村第一次睡到天亮。再來是花園，霧大、狼又多，麻煩你跑一趟。"],
	],
	"npc_oracle": [
		["ch10_forge_heart", "昨晚有人敲門，問我燈怎麼還亮著。……湯在滾，我先過去一下，你自己抽，好嗎？"],
		["ch6_final_dawn", "他說去去就回，我就一直沒把燈熄掉。……不礙事，燈油還夠。你先忙你的。"],
		["ch4_storm_tower", "塔上的雷停了，祭壇的火總算不跳了。撿到的星紋拿來我看看，上面的字我認得一半。"],
	],
	"npc_blacksmith": [
		["ch10_forge_heart", "時輪工坊的齒輪你也扛得回來？夭壽喔，當我這邊回收場。放著啦，我打一件最好的給你。"],
		["ch3_forge_oath", "熔岩鍛爐點起來啦，你看這個火，水喔！營火邊那顆磨刀石拿去用，磨完放回去，上一顆到現在還沒回家。"],
	],
	"npc_merchant": [
		["ch8_tide_ruin", "遺都那批到貨了，每件都在滴水，還有一箱會自己唱歌。那箱我先不上架，你來點一下。"],
		["ch2_bloom_mist", "花園的路通了，我進貨快了半天。採到的草藥都拿來，我收。出門前去營火挑個祝福，那個真的不收錢。"],
	],
	"npc_commander": [
		["ch10_forge_heart", "全線通車。昨天末班車回來，多了一位。我數了又數，沒數錯。位子夠坐，不用擠。"],
		["ch6_final_dawn", "王庭站通車。往沙漠、遺都、森林、工坊的旅客往裡面走。回程不用票，回得來就好。"],
		["ch5_frost_light", "冰原站通車，下一站王庭。好，廣播完了。你們每次出去，我都數完人頭才下班。有一次少一個，我等到天亮。"],
	],
}

static func dynamic_npc_greeting(npc_id: String, default_greeting: String, cleared_chapters: Array) -> String:
	for row in STORY_GREETINGS.get(npc_id, []):
		if cleared_chapters.has(row[0]):
			return str(row[1])
	return default_greeting
