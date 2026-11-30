extends RefCounted

const DURATION_SEC := 75.0

const RIFTS: Array[Dictionary] = [
	{
		"id": "rift_gale",
		"name": "狂暴疾風裂隙",
		"stage_id": "ruin_outskirts",
		"affix_desc": "我方移速 +25%・傷害 +15%｜敵人血量 ×1.20",
		"player_dmg_mult": 1.15,
		"enemy_hp_mult": 1.20,
		"enemy_dmg_mult": 1.05,
		"shards": 450,
		"tickets": 3,
		"reforge_cores": 1,
	},
	{
		"id": "rift_gold",
		"name": "星輝暴雨裂隙",
		"stage_id": "relay_yard",
		"affix_desc": "戰利品殘響加倍｜敵人血量 ×1.30・傷害 ×1.10",
		"player_dmg_mult": 1.10,
		"enemy_hp_mult": 1.30,
		"enemy_dmg_mult": 1.10,
		"shards": 600,
		"tickets": 4,
		"reforge_cores": 2,
	},
	{
		"id": "rift_crit",
		"name": "極限爆擊裂隙",
		"stage_id": "ash_reactor",
		"affix_desc": "全隊火力 +30%｜敵人血量 ×1.50・傷害 ×1.15",
		"player_dmg_mult": 1.30,
		"enemy_hp_mult": 1.50,
		"enemy_dmg_mult": 1.15,
		"shards": 720,
		"tickets": 5,
		"reforge_cores": 2,
	},
	{
		"id": "rift_overdrive",
		"name": "深淵過載裂隙",
		"stage_id": "star_observatory",
		"affix_desc": "全隊火力 +40%｜敵人血量 ×1.75・傷害 ×1.25",
		"player_dmg_mult": 1.40,
		"enemy_hp_mult": 1.75,
		"enemy_dmg_mult": 1.25,
		"shards": 900,
		"tickets": 6,
		"reforge_cores": 3,
	},
]

static func all_rifts() -> Array[Dictionary]:
	return RIFTS.duplicate(true)

static func rift_by_id(rift_id: String) -> Dictionary:
	for r in RIFTS:
		if str(r.id) == rift_id:
			return r.duplicate(true)
	return RIFTS[0].duplicate(true)

static func today_rift(day_index: int = -1) -> Dictionary:
	var idx := day_index
	if idx < 0:
		var dt := Time.get_date_dict_from_system()
		idx = int(dt.get("year", 2026)) * 372 + int(dt.get("month", 1)) * 31 + int(dt.get("day", 1))
	return RIFTS[posmod(idx, RIFTS.size())].duplicate(true)
