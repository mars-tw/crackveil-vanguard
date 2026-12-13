extends RefCounted

## R94C：舊版「一次領 100 抽」的內容，介面已不再顯示（改成 7 天登入禮，見 login_gift_catalog.gd）。
## 數字保留給舊存檔判斷與舊測試的 claim_newbie_100_pack()。
const NEWBIE_PACK := {
	"name": "新手登入大禮包・全卡池免費 100 抽",
	"tickets": 100,
	"shards": 1000,
	"cores": 10,
	"desc": "進入遊戲即送 100 張裂隙契約券（全卡池通用）＋1,000 殘響＋10 顆鍛造核心，開局直接爽抽 SSR 隨從與神裝！",
}

const TUTORIAL_QUESTS: Array[Dictionary] = [
	{
		"id": "tut_claim_newbie",
		"step": 1,
		"name": "新手教學 1：領第 1 天登入禮",
		"metric": "newbie_pack",
		"target": 1,
		# R94.3B：原本再送 10 張券（領了登入禮又多一份登入禮），改送殘響；新手期的券由 7 天登入禮發。
		"shards": 600,
		"tickets": 0,
		"cores": 2,
		"desc": "到主選單上方的「新手登入禮」領第 1 天的禮物。",
	},
	{
		"id": "tut_first_10pull",
		"step": 2,
		"name": "新手教學 2：進行 10 次裂隙祈願",
		"metric": "gacha_pulls",
		"target": 10,
		# R94.3B：同上，10 張券改成殘響 +300（第 1 天一鍵全領原本有 20 張是這兩項）。
		"shards": 800,
		"tickets": 0,
		"cores": 5,
		"desc": "前往「祈願套裝」分頁完成 10 次抽卡（每 5 抽必 SR+、15 抽必 SSR）。",
	},
	{
		"id": "tut_reforge_relic",
		"step": 3,
		"name": "新手教學 3：精煉 1 次聖物詞條",
		"metric": "relic_reforges",
		"target": 1,
		"shards": 400,
		"tickets": 5,
		"cores": 5,
		"desc": "在祈願分頁點選已獲得聖物下方的「精煉」，洗出額外戰鬥詞條。",
	},
	{
		"id": "tut_dungeon_or_tower",
		"step": 4,
		"name": "新手教學 4：通關地宮或高塔 1 層",
		"metric": "dungeon_or_tower",
		"target": 1,
		"shards": 600,
		"tickets": 15,
		"cores": 5,
		"desc": "挑戰「地宮」或「裂隙高塔」並成功通關任一樓層。",
	},
	{
		"id": "tut_world_boss",
		"step": 5,
		"name": "新手教學 5：完成 1 場世界王討伐",
		"metric": "world_boss_clears",
		"target": 1,
		"shards": 1000,
		"tickets": 20,
		"cores": 10,
		"desc": "前往「世界王」分頁挑戰任一世界王，完成新手畢業試煉！",
	},
]

const LONG_QUESTS: Array[Dictionary] = [
	{
		"id": "long_gacha_100",
		"name": "長線里程碑：百抽傳奇",
		"metric": "gacha_pulls",
		"target": 100,
		"shards": 2000,
		"tickets": 30,
		"cores": 15,
		"desc": "累積進行 100 次裂隙祈願（隨從／技能／裝備／聖物皆計入）。",
	},
	{
		"id": "long_gacha_300",
		"name": "長線里程碑：裂隙大召喚師",
		"metric": "gacha_pulls",
		"target": 300,
		"shards": 5000,
		"tickets": 50,
		"cores": 30,
		"desc": "累積進行 300 次裂隙祈願，打造滿星神裝陣容。",
	},
	{
		"id": "long_tower_10",
		"name": "長線里程碑：高塔征服者 I",
		"metric": "spire_best_floor",
		"target": 10,
		"shards": 2500,
		"tickets": 25,
		"cores": 20,
		"desc": "在無盡裂隙高塔推進至第 10 層以上。",
	},
	{
		"id": "long_tower_30",
		"name": "長線里程碑：高塔之巔",
		"metric": "spire_best_floor",
		"target": 30,
		"shards": 8000,
		"tickets": 80,
		"cores": 50,
		"desc": "攻克無盡裂隙高塔全部 30 層，領取終局神話大獎！",
	},
	{
		"id": "long_breakthrough_5",
		"name": "長線里程碑：裂隙主宰",
		"metric": "breakthrough_rank",
		"target": 5,
		"shards": 4000,
		"tickets": 40,
		"cores": 30,
		"desc": "將英雄突破階級提升至最高 Lv.5「裂隙主宰」。",
	},
	{
		"id": "long_world_boss_5",
		"name": "長線里程碑：屠龍先鋒",
		"metric": "world_boss_clears",
		"target": 5,
		"shards": 3500,
		"tickets": 35,
		"cores": 25,
		"desc": "累積完成 5 場世界王討伐戰。",
	},
]

static func all_quests() -> Array[Dictionary]:
	var combined: Array[Dictionary] = []
	for q in TUTORIAL_QUESTS:
		var c := q.duplicate(true)
		c["kind"] = "tutorial"
		combined.append(c)
	for q in LONG_QUESTS:
		var c := q.duplicate(true)
		c["kind"] = "long"
		combined.append(c)
	return combined

static func quest_def(quest_id: String) -> Dictionary:
	for q in all_quests():
		if str(q.id) == quest_id:
			return q
	return {}
