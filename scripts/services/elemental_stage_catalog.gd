extends RefCounted

# R74: 4 Elemental Stages (Light, Dark, Fire, Frost) with elemental affixes and high ticket/core rewards.

const STAGES: Array[Dictionary] = [
	{
		"id": "elem_light",
		"element": "light",
		"element_label": "光系",
		"name": "聖光元素域・破曉聖殿",
		"stage_id": "bloom",
		"target_kills": 50,
		"enemy_hp_mult": 1.45,
		"player_dmg_mult": 1.20,
		"shards": 320,
		"tickets": 3,
		"cores": 3,
		"season_xp": 220,
		"color": "ffe38a",
		"desc": "光系元素關卡｜全隊傷害 +20%・通關獲得契約券 ×3、鍛造核心 ×3！",
	},
	{
		"id": "elem_dark",
		"element": "dark",
		"element_label": "暗系",
		"name": "暗影元素域・永夜深淵",
		"stage_id": "moon",
		"target_kills": 55,
		"enemy_hp_mult": 1.55,
		"player_dmg_mult": 1.25,
		"shards": 360,
		"tickets": 3,
		"cores": 3,
		"season_xp": 240,
		"color": "b580ff",
		"desc": "暗系元素關卡｜暗蝕重力場・全隊傷害 +25%・通關贈契約券 ×3、鍛造核心 ×3！",
	},
	{
		"id": "elem_fire",
		"element": "fire",
		"element_label": "火系",
		"name": "烈焰元素域・熔岩煉獄",
		"stage_id": "forge",
		"target_kills": 60,
		"enemy_hp_mult": 1.65,
		"player_dmg_mult": 1.30,
		"shards": 400,
		"tickets": 4,
		"cores": 4,
		"season_xp": 260,
		"color": "ff8a5c",
		"desc": "火系元素關卡｜灼熱狂潮・全隊傷害 +30%・通關贈契約券 ×4、鍛造核心 ×4！",
	},
	{
		"id": "elem_frost",
		"element": "frost",
		"element_label": "冰系",
		"name": "極寒元素域・永凍冰宮",
		"stage_id": "frost",
		"target_kills": 60,
		"enemy_hp_mult": 1.70,
		"player_dmg_mult": 1.25,
		"shards": 420,
		"tickets": 4,
		"cores": 4,
		"season_xp": 280,
		"color": "6fd4ff",
		"desc": "冰系元素關卡｜極寒護盾潮・敵方高韌性・通關贈契約券 ×4、鍛造核心 ×4！",
	},
]

static func all_stages() -> Array[Dictionary]:
	return STAGES.duplicate(true)

static func stage_by_id(eid: String) -> Dictionary:
	for s in STAGES:
		if str(s.id) == eid:
			return s.duplicate(true)
	return STAGES[0].duplicate(true)
