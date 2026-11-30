extends RefCounted

const SKINS: Array[Dictionary] = [
	{
		"id": "skin_default",
		"name": "原初藍焰",
		"cost_shards": 0,
		"tint": "ffffff",
		"aura": "4fd8ff",
		"desc": "預設先鋒光環塗裝，俐落冰藍戰術光輝。",
	},
	{
		"id": "skin_aurora",
		"name": "極光聖銀",
		"cost_shards": 150,
		"tint": "e6fbff",
		"aura": "8fffe0",
		"desc": "極光冰銀塗裝，戰鬥中隊長散發清澈翡翠極光。",
	},
	{
		"id": "skin_crimson",
		"name": "熔核赤金",
		"cost_shards": 220,
		"tint": "ffe8c8",
		"aura": "ff8a47",
		"desc": "熔岩赤金塗裝，燃燒餘燼光環隨移動閃耀。",
	},
	{
		"id": "skin_astral",
		"name": "星海紫宸",
		"cost_shards": 300,
		"tint": "f0dcff",
		"aura": "c98bff",
		"desc": "深空星海塗裝，尊貴紫金星塵環繞先鋒小隊。",
	},
]

static func all_skins() -> Array[Dictionary]:
	return SKINS.duplicate(true)

static func skin_def(skin_id: String) -> Dictionary:
	for s in SKINS:
		if str(s.id) == skin_id:
			return s.duplicate(true)
	return SKINS[0].duplicate(true)
