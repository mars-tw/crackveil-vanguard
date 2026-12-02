extends RefCounted

# R76: Boss Rush Gauntlet — 3 escalating multi-boss survival challenges with huge core/ticket/title rewards.

const TIERS: Array[Dictionary] = [
	{
		"id": "rush_tier1",
		"tier": 1,
		"name": "首領車輪戰・初級（三王連斬）",
		"stage_id": "forge",
		"target_kills": 45,
		"enemy_hp_mult": 1.85,
		"enemy_dmg_mult": 1.25,
		"shards": 450,
		"tickets": 3,
		"cores": 4,
		"season_xp": 260,
		"unlock_title": "title_boss_slayer",
		"desc": "連續迎戰三波強化首領潮｜通關獲殘響 +450、契約券 ×3、核心 ×4，並解鎖稱號【斬王先鋒】！",
	},
	{
		"id": "rush_tier2",
		"tier": 2,
		"name": "首領車輪戰・高階（五王連斬）",
		"stage_id": "storm",
		"target_kills": 60,
		"enemy_hp_mult": 2.35,
		"enemy_dmg_mult": 1.45,
		"shards": 700,
		"tickets": 5,
		"cores": 6,
		"season_xp": 360,
		"unlock_title": "title_rift_godslayer",
		"desc": "高壓五王連戰試煉｜通關獲殘響 +700、契約券 ×5、核心 ×6，並解鎖稱號【裂隙屠神】！",
	},
	{
		"id": "rush_tier3",
		"tier": 3,
		"name": "首領車輪戰・煉獄（七王滅世）",
		"stage_id": "moon",
		"target_kills": 75,
		"enemy_hp_mult": 2.95,
		"enemy_dmg_mult": 1.65,
		"shards": 1000,
		"tickets": 8,
		"cores": 10,
		"season_xp": 500,
		"unlock_title": "title_endless_sovereign",
		"desc": "終極七王滅世連斬｜通關獲殘響 +1000、契約券 ×8、核心 ×10，並解鎖稱號【無盡主宰】！",
	},
]

static func all_tiers() -> Array[Dictionary]:
	return TIERS.duplicate(true)

static func tier_by_id(tid: String) -> Dictionary:
	for t in TIERS:
		if str(t.id) == tid:
			return t.duplicate(true)
	return TIERS[0].duplicate(true)
