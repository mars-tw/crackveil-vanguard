extends RefCounted

const TRIALS: Array[Dictionary] = [
	{
		"id": "trial_dunes",
		"name": "曜砂王陵秘境",
		"stage_id": "dunes",
		"req_level": 1,
		"target_kills": 65,
		"enemy_hp_mult": 1.35,
		"enemy_dmg_mult": 1.15,
		"shards": 520,
		"tickets": 3,
		"cores": 2,
		"drop_id": "drop_trial_sand_seal",
		"desc": "突破曜砂王陵伏兵包圍，必掉專屬秘寶「曜砂古印」。",
	},
	{
		"id": "trial_tide",
		"name": "珊潮遺都秘境",
		"stage_id": "tide",
		"req_level": 2,
		"target_kills": 85,
		"enemy_hp_mult": 1.65,
		"enemy_dmg_mult": 1.25,
		"shards": 680,
		"tickets": 4,
		"cores": 2,
		"drop_id": "drop_trial_tide_pearl",
		"desc": "深入珊瑚遺都清場試煉，必掉專屬秘寶「深潮靈珠」。",
	},
	{
		"id": "trial_bloom",
		"name": "月華靈森秘境",
		"stage_id": "bloom",
		"req_level": 3,
		"target_kills": 105,
		"enemy_hp_mult": 2.05,
		"enemy_dmg_mult": 1.35,
		"shards": 860,
		"tickets": 5,
		"cores": 3,
		"drop_id": "drop_trial_bloom_core",
		"desc": "擊破月華靈火群怪防線，必掉專屬秘寶「萬花靈核」。",
	},
	{
		"id": "trial_forge",
		"name": "時輪工坊秘境",
		"stage_id": "forge",
		"req_level": 4,
		"target_kills": 130,
		"enemy_hp_mult": 2.50,
		"enemy_dmg_mult": 1.45,
		"shards": 1100,
		"tickets": 6,
		"cores": 4,
		"drop_id": "drop_trial_clock_gear",
		"desc": "終極時輪機械試煉關卡，必掉專屬秘寶「時輪聖齒」。",
	},
]

static func all_trials() -> Array[Dictionary]:
	return TRIALS.duplicate(true)

static func trial_by_id(trial_id: String) -> Dictionary:
	for t in TRIALS:
		if str(t.id) == trial_id:
			return t.duplicate(true)
	return TRIALS[0].duplicate(true)
