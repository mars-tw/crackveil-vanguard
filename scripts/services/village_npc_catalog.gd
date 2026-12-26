extends RefCounted

# R83: Side-Scrolling Outpost Village — 5 Interactive NPCs with Quests & Direct Feature Portals.

const WORLD_WIDTH := 2040.0
const GROUND_Y_RATIO := 0.74

const NPCS: Array[Dictionary] = [
	{
		"id": "npc_chief",
		"name": "村長・艾倫",
		"role": "前哨主線委託",
		"x": 320.0,
		"color": "ffcf5c",
		"greeting": "隊長回來啦！來來來，湯先喝。外面要處理的我都寫在單子上，做完來找我領賞，我不賴帳的。",
		"action_label": "前往主線劇情 ▶",
		"action_target": "story",
		"quest": {
			"id": "vq_chief_patrol",
			"title": "委託：先來報到",
			"desc": "跟村長講到話就算完成。",
			"condition": "talk_chief",
			"shards": 250,
			"tickets": 2,
			"cores": 0,
		},
	},
	{
		"id": "npc_oracle",
		"name": "祭司・露娜",
		"role": "星輝抽卡祭壇",
		"x": 680.0,
		"color": "c98bff",
		"greeting": "今天星星很亮，想抽就抽一張。抽到什麼我不敢保證，燈我會一直顧著。",
		"action_label": "打開抽卡召喚 ▶",
		"action_target": "gacha",
		"quest": {
			"id": "vq_oracle_pull",
			"title": "委託：抽第一張",
			"desc": "到抽卡祭壇召喚 1 次。",
			"condition": "pulls_1",
			"shards": 300,
			"tickets": 2,
			"cores": 0,
		},
	},
	{
		"id": "npc_blacksmith",
		"name": "鐵匠・剛鐵",
		"role": "天賦鍛造工坊",
		"x": 1040.0,
		"color": "6fd4ff",
		"greeting": "緊啦，刀拿來。你這把再砍兩隻就變牙籤了。殘響帶過來，我幫你把先鋒天賦敲上去。",
		"action_label": "前往天賦強化 ▶",
		"action_target": "talent",
		"quest": {
			"id": "vq_smith_talent",
			"title": "委託：刀先磨利",
			"desc": "任選 1 項先鋒天賦，升到 1 級。",
			"condition": "talent_1",
			"shards": 350,
			"tickets": 0,
			"cores": 3,
		},
	},
	{
		"id": "npc_merchant",
		"name": "補給商・莉雅",
		"role": "百倍補給商鋪",
		"x": 1400.0,
		"color": "8ae0b2",
		"greeting": "老闆來啦！每日簽到、補給箱、離線巡邏的貨，都在我這。快簽收，我帳本就差你這一格。",
		"action_label": "領取補給獎勵 ▶",
		"action_target": "ads",
		"quest": {
			"id": "vq_merch_story1",
			"title": "委託：第一批戰利品",
			"desc": "通關主線第一章就好，隨便打完 1 場也算。",
			"condition": "runs_or_story_1",
			"shards": 300,
			"tickets": 2,
			"cores": 1,
		},
	},
	{
		"id": "npc_commander",
		"name": "傳送官・凱恩",
		"role": "裂隙出擊傳送門",
		"x": 1740.0,
		"color": "ff8a6b",
		"greeting": "往裂隙的旅客請注意，門一開就是戰場，沒有月台給你後悔。裝備帶齊了，再按下面的出擊。",
		"action_label": "立即出擊戰鬥 ▶",
		"action_target": "start_run",
		"quest": {
			"id": "vq_cmd_kills",
			"title": "委託：清空月台",
			"desc": "累計打倒 20 隻裂隙魔物。",
			"condition": "kills_20",
			"shards": 400,
			"tickets": 3,
			"cores": 2,
		},
	},
]

static func all_npcs() -> Array[Dictionary]:
	return NPCS.duplicate(true)

static func npc_by_id(nid: String) -> Dictionary:
	for n in NPCS:
		if str(n.id) == nid:
			return n.duplicate(true)
	return NPCS[0].duplicate(true)

static func quest_by_id(qid: String) -> Dictionary:
	for n in NPCS:
		var q: Dictionary = n.get("quest", {})
		if str(q.get("id", "")) == qid:
			return q.duplicate(true)
	return {}
