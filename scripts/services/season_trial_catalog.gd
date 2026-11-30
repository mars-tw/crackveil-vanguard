extends RefCounted

const TIERS: Array[Dictionary] = [
	{"tier": 1, "xp": 100, "name": "先鋒啟程", "shards": 80, "tickets": 1, "cores": 1},
	{"tier": 2, "xp": 250, "name": "裂隙征途", "shards": 110, "tickets": 1, "cores": 2},
	{"tier": 3, "xp": 450, "name": "深層突圍", "shards": 150, "tickets": 2, "cores": 2},
	{"tier": 4, "xp": 700, "name": "星輝榮耀", "shards": 200, "tickets": 2, "cores": 3},
	{"tier": 5, "xp": 1000, "name": "賽季傳奇", "shards": 320, "tickets": 3, "cores": 5},
]

static func all_tiers() -> Array[Dictionary]:
	return TIERS.duplicate(true)

static func tier_def(tier_num: int) -> Dictionary:
	for t in TIERS:
		if int(t.tier) == tier_num:
			return t.duplicate(true)
	return {}
