extends RefCounted

# R89: Elite Combat Challenge Bounties — 6 Skill-Based Milestones rewarding active play.

const BOUNTIES: Array[Dictionary] = [
	{
		"id": "eb_first_blood",
		"title": "精英懸賞：初露鋒芒",
		"desc": "累計擊殺至少 50 隻裂隙魔物",
		"metric": "kills",
		"target": 50,
		"shards": 300,
		"tickets": 2,
		"cores": 0,
	},
	{
		"id": "eb_combo_master",
		"title": "精英懸賞：連擊狂潮",
		"desc": "戰鬥中達成 30 連擊狂熱",
		"metric": "best_combo",
		"target": 30,
		"shards": 400,
		"tickets": 0,
		"cores": 3,
	},
	{
		"id": "eb_perfect_dodge",
		"title": "精英懸賞：極限身法",
		"desc": "累計觸發 3 次極限閃避護盾",
		"metric": "perfect_dodges",
		"target": 3,
		"shards": 500,
		"tickets": 3,
		"cores": 0,
	},
	{
		"id": "eb_story_pioneer",
		"title": "精英懸賞：破曉先鋒",
		"desc": "通關至少 2 章主線劇情戰役",
		"metric": "story_clears",
		"target": 2,
		"shards": 600,
		"tickets": 4,
		"cores": 3,
	},
	{
		"id": "eb_talent_adept",
		"title": "精英懸賞：天賦覺醒",
		"desc": "先鋒天賦樹總等級達 5 級",
		"metric": "talent_total",
		"target": 5,
		"shards": 500,
		"tickets": 0,
		"cores": 5,
	},
	{
		"id": "eb_village_hero",
		"title": "精英懸賞：村莊守護者",
		"desc": "完成至少 2 項橫向村莊 NPC 委託",
		"metric": "npc_quests",
		"target": 2,
		"shards": 450,
		"tickets": 3,
		"cores": 0,
	},
]

static func all_bounties() -> Array[Dictionary]:
	return BOUNTIES.duplicate(true)

static func bounty_by_id(bid: String) -> Dictionary:
	for b in BOUNTIES:
		if str(b.id) == bid:
			return b.duplicate(true)
	return {}
