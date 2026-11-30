extends RefCounted

const TIME_LIMIT := 90.0

const BOSSES: Array[Dictionary] = [
	{
		"id": "wb_abyss_wyrm",
		"name": "深淵蝕龍・卡爾薩斯",
		"stage_id": "void",
		"tier": 1,
		"desc": "限時 90 秒討伐戰：高壓裂隙龍群圍攻，依擊殺評級（C/B/A/S）發放殘響、契約券與鍛造核心。",
		"base_shards": 95,
		"base_cores": 2,
	},
	{
		"id": "wb_magma_colossus",
		"name": "熔核巨像・布蘭德",
		"stage_id": "ember",
		"tier": 2,
		"desc": "限時 90 秒討伐戰：灼熱餘燼戰場，敵人更密集，S 級評分必得 2 張契約券與 5 顆鍛造核心。",
		"base_shards": 125,
		"base_cores": 3,
	},
	{
		"id": "wb_astral_sovereign",
		"name": "虛空星王・奧瑞恩",
		"stage_id": "moon",
		"tier": 3,
		"desc": "限時 90 秒高難討伐戰：終局極限刷寶王，S 級評分發放高額殘響、2 張契約券與 6 顆鍛造核心。",
		"base_shards": 160,
		"base_cores": 4,
	},
]

static func all_bosses() -> Array[Dictionary]:
	return BOSSES.duplicate(true)

static func boss_def(boss_id: String) -> Dictionary:
	for b in BOSSES:
		if str(b.id) == boss_id:
			return b.duplicate(true)
	return BOSSES[0].duplicate(true)

static func evaluate_raid(boss_id: String, kills: int, elites: int, shard_bonus_mult: float = 1.0) -> Dictionary:
	var b := boss_def(boss_id)
	var score := maxi(0, kills) * 10 + maxi(0, elites) * 45
	var rank := "C"
	var mult := 1.0
	var tickets := 1
	var extra_cores := 0
	if score >= 900:
		rank = "S"
		mult = 1.65
		tickets = 2
		extra_cores = 2
	elif score >= 550:
		rank = "A"
		mult = 1.35
		tickets = 1
		extra_cores = 1
	elif score >= 280:
		rank = "B"
		mult = 1.15
		tickets = 1
		extra_cores = 0
	var shards := int(round(float(b.base_shards) * mult * maxf(1.0, shard_bonus_mult)))
	var cores := int(b.base_cores) + extra_cores
	return {
		"boss_id": str(b.id),
		"boss_name": str(b.name),
		"score": score,
		"rank": rank,
		"shards": shards,
		"tickets": tickets,
		"cores": cores,
	}
