extends RefCounted

const BOUNTIES: Array[Dictionary] = [
	{
		"id": "bounty_slay_120",
		"name": "戰場掃蕩",
		"event": "kills",
		"target": 120,
		"shard_reward": 50,
		"ticket_reward": 1,
		"desc": "累積擊敗 120 隻裂隙敵人。",
	},
	{
		"id": "bounty_elite_3",
		"name": "精英獵手",
		"event": "elites",
		"target": 3,
		"shard_reward": 70,
		"ticket_reward": 1,
		"desc": "累積擊敗 3 隻菁英怪或首領。",
	},
	{
		"id": "bounty_dungeon_1",
		"name": "地宮探險",
		"event": "dungeon_floors",
		"target": 1,
		"shard_reward": 80,
		"ticket_reward": 2,
		"desc": "突破任一層裂隙地宮。",
	},
	{
		"id": "bounty_bonus_1",
		"name": "金庫狂刷",
		"event": "bonus_clears",
		"target": 1,
		"shard_reward": 65,
		"ticket_reward": 1,
		"desc": "完成 1 次星輝金庫獎勵關卡。",
	},
	{
		"id": "bounty_seal_2",
		"name": "陣形封隙",
		"event": "seals",
		"target": 2,
		"shard_reward": 60,
		"ticket_reward": 1,
		"desc": "累積關閉 2 道裂隙。",
	},
	{
		"id": "bounty_gacha_3",
		"name": "裂隙祈願",
		"event": "gacha_pulls",
		"target": 3,
		"shard_reward": 45,
		"ticket_reward": 1,
		"desc": "在裂隙祈願進行 3 次抽卡。",
	},
	{
		"id": "bounty_world_boss_1",
		"name": "世界王討伐",
		"event": "world_boss_clears",
		"target": 1,
		"shard_reward": 90,
		"ticket_reward": 1,
		"desc": "完成 1 場世界王討伐戰。",
	},
	{
		"id": "bounty_reforge_2",
		"name": "聖物精煉師",
		"event": "relic_reforges",
		"target": 2,
		"shard_reward": 65,
		"ticket_reward": 1,
		"desc": "精煉聖物詞條 2 次。",
	},
]

static func all_bounties() -> Array[Dictionary]:
	return BOUNTIES.duplicate(true)

static func bounty(bounty_id: String) -> Dictionary:
	for item in BOUNTIES:
		if str(item.get("id", "")) == bounty_id:
			return item.duplicate(true)
	return {}
