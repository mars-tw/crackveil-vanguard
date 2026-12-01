extends RefCounted

const STAGES: Array[Dictionary] = [
	{
		"id": "guild_stage_1",
		"name": "第一階段・裂隙外城防衛",
		"target_damage": 3000,
		"shards": 600,
		"tickets": 5,
		"cores": 2,
	},
	{
		"id": "guild_stage_2",
		"name": "第二階段・深淵核心突入",
		"target_damage": 9000,
		"shards": 1200,
		"tickets": 10,
		"cores": 4,
	},
	{
		"id": "guild_stage_3",
		"name": "第三階段・星界霸主決戰",
		"target_damage": 20000,
		"shards": 2400,
		"tickets": 15,
		"cores": 6,
	},
]

static func all_stages() -> Array[Dictionary]:
	return STAGES.duplicate(true)

static func stage_by_id(stage_id: String) -> Dictionary:
	for s in STAGES:
		if str(s.id) == stage_id:
			return s.duplicate(true)
	return {}

static func strike_damage(meta: Node) -> int:
	if meta == null:
		return 600
	var pwr: int = meta.get_squad_combat_power() if meta.has_method("get_squad_combat_power") else 1000
	return maxi(600, int(round(float(pwr) * 0.65)))
