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
		"greeting": "歡迎回到前哨村莊！這裡隨時有新委託，完成後記得來找我領賞。",
		"action_label": "前往主線劇情 ▶",
		"action_target": "story",
		"quest": {
			"id": "vq_chief_patrol",
			"title": "委託：前哨巡邏報到",
			"desc": "在村莊與村長對話並確認防線狀態。",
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
		"greeting": "星輝祭壇已點亮！只要呼喚一次星辰，就能獲得強大的隨從與聖物。",
		"action_label": "打開抽卡召喚 ▶",
		"action_target": "gacha",
		"quest": {
			"id": "vq_oracle_pull",
			"title": "委託：星輝初喚",
			"desc": "於抽卡祭壇進行至少 1 次召喚祈願。",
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
		"greeting": "好刀要配好天賦！把殘響拿去強化先鋒天賦樹，戰力立刻翻倍。",
		"action_label": "前往天賦強化 ▶",
		"action_target": "talent",
		"quest": {
			"id": "vq_smith_talent",
			"title": "委託：先鋒天賦覺醒",
			"desc": "升級任意 1 項先鋒天賦至少 1 級。",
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
		"greeting": "每日簽到與百倍補給都在我這裡！別忘了收割離線巡邏戰利品。",
		"action_label": "領取補給獎勵 ▶",
		"action_target": "ads",
		"quest": {
			"id": "vq_merch_story1",
			"title": "委託：初捷戰利品",
			"desc": "通關主線第一章或完成任意 1 場戰鬥。",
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
		"greeting": "裂隙魔潮正在逼近！整備完畢的話，就從這道傳送門立刻出擊吧。",
		"action_label": "立即出擊戰鬥 ⚔",
		"action_target": "start_run",
		"quest": {
			"id": "vq_cmd_kills",
			"title": "委託：清除魔潮先鋒",
			"desc": "累計擊殺至少 20 隻裂隙魔物。",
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
