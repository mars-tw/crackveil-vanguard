extends RefCounted

const REWARDS: Array[Dictionary] = [
	{"day": 1, "name": "啟程補給", "shards": 60, "tickets": 1, "cores": 1},
	{"day": 2, "name": "前哨物資", "shards": 80, "tickets": 1, "cores": 1},
	{"day": 3, "name": "精煉支援", "shards": 100, "tickets": 2, "cores": 2},
	{"day": 4, "name": "裂隙探勘", "shards": 120, "tickets": 1, "cores": 2},
	{"day": 5, "name": "戰備擴充", "shards": 150, "tickets": 2, "cores": 3},
	{"day": 6, "name": "深層預備", "shards": 180, "tickets": 2, "cores": 3},
	{"day": 7, "name": "七日大賞", "shards": 260, "tickets": 3, "cores": 5},
]

static func day_reward(day_index: int) -> Dictionary:
	var idx := clampi(day_index, 1, REWARDS.size()) - 1
	return REWARDS[idx].duplicate(true)

static func all_days() -> Array[Dictionary]:
	return REWARDS.duplicate(true)

static func next_day_index(streak: int) -> int:
	return (maxi(0, streak) % REWARDS.size()) + 1
