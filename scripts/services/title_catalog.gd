extends RefCounted

# R76: Vanguard Titles — 6 unlockable & equippable titles with permanent passive stat buffs.

const TITLES: Array[Dictionary] = [
	{
		"id": "title_vanguard_rookie",
		"name": "裂隙先鋒",
		"damage": 0.03,
		"max_hp": 0.03,
		"desc": "初始稱號｜傷害 +3%、生命 +3%",
	},
	{
		"id": "title_elemental_walker",
		"name": "元素行者",
		"damage": 0.08,
		"crit": 0.04,
		"desc": "通關任一元素關卡解鎖｜傷害 +8%、爆擊 +4%",
	},
	{
		"id": "title_boss_slayer",
		"name": "斬王先鋒",
		"damage": 0.12,
		"max_hp": 0.10,
		"desc": "通關首領車輪戰・初級解鎖｜傷害 +12%、生命 +10%",
	},
	{
		"id": "title_rift_godslayer",
		"name": "裂隙屠神",
		"damage": 0.18,
		"crit": 0.08,
		"desc": "通關首領車輪戰・高階解鎖｜傷害 +18%、爆擊 +8%",
	},
	{
		"id": "title_endless_sovereign",
		"name": "無盡主宰",
		"damage": 0.25,
		"max_hp": 0.20,
		"crit": 0.10,
		"desc": "通關首領車輪戰・煉獄解鎖｜傷害 +25%、生命 +20%、爆擊 +10%",
	},
	{
		"id": "title_mythic_collector",
		"name": "神話收藏家",
		"damage": 0.15,
		"shard_bonus": 0.20,
		"desc": "擁有任一張 SSS 神話卡解鎖｜傷害 +15%、殘響 +20%",
	},
]

static func all_titles() -> Array[Dictionary]:
	return TITLES.duplicate(true)

static func title_by_id(tid: String) -> Dictionary:
	for t in TITLES:
		if str(t.id) == tid:
			return t.duplicate(true)
	return TITLES[0].duplicate(true)
