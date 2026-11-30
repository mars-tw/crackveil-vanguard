extends RefCounted

const MAX_RANK := 5

const TIERS: Array[Dictionary] = [
	{"rank": 1, "title": "初醒先鋒", "shard_cost": 120, "core_cost": 2, "damage": 0.06, "max_hp": 0.08, "crit": 0.02, "move_speed": 0.02},
	{"rank": 2, "title": "淬鋒守望", "shard_cost": 200, "core_cost": 4, "damage": 0.12, "max_hp": 0.16, "crit": 0.04, "move_speed": 0.04},
	{"rank": 3, "title": "破界戰將", "shard_cost": 320, "core_cost": 6, "damage": 0.18, "max_hp": 0.24, "crit": 0.06, "move_speed": 0.06},
	{"rank": 4, "title": "星輝統領", "shard_cost": 480, "core_cost": 9, "damage": 0.24, "max_hp": 0.32, "crit": 0.08, "move_speed": 0.08},
	{"rank": 5, "title": "裂隙主宰", "shard_cost": 700, "core_cost": 12, "damage": 0.30, "max_hp": 0.40, "crit": 0.10, "move_speed": 0.10},
]

static func current_title(rank: int) -> String:
	var r := clampi(rank, 0, MAX_RANK)
	if r <= 0:
		return "見習隊員"
	return str(TIERS[r - 1].title)

static func next_tier(rank: int) -> Dictionary:
	var r := clampi(rank, 0, MAX_RANK)
	if r >= MAX_RANK:
		return {}
	return TIERS[r].duplicate(true)

static func bonuses_for_rank(rank: int) -> Dictionary:
	var r := clampi(rank, 0, MAX_RANK)
	if r <= 0:
		return {"damage": 0.0, "max_hp": 0.0, "crit": 0.0, "move_speed": 0.0}
	var t := TIERS[r - 1]
	return {
		"damage": float(t.damage),
		"max_hp": float(t.max_hp),
		"crit": float(t.crit),
		"move_speed": float(t.move_speed),
	}
