extends RefCounted

const MAX_RANK := 10

const TITLES: Array[String] = [
	"見習先鋒",
	"裂隙獵手",
	"星輝戰士",
	"虛空騎士",
	"古塔征服者",
	"深淵破陣者",
	"星界指揮官",
	"蒼穹守護神",
	"裂界統帥",
	"星穹主宰",
	"永恆傳說",
]

static func title_for(rank: int) -> String:
	var idx := clampi(rank, 0, MAX_RANK)
	return TITLES[idx]

static func next_cost(rank: int) -> Dictionary:
	if rank >= MAX_RANK:
		return {}
	var nxt := rank + 1
	return {
		"rank": nxt,
		"title": title_for(nxt),
		"shards": 400 + rank * 250,
		"cores": 2 + rank,
		"reward_tickets": 5 + (2 if nxt >= 5 else 0),
		"dmg_bonus": 0.08 * float(nxt),
		"hp_bonus": 0.10 * float(nxt),
		"crit_bonus": 0.015 * float(nxt),
	}

static func bonuses_for(rank: int) -> Dictionary:
	var r := clampi(rank, 0, MAX_RANK)
	return {
		"damage": 0.08 * float(r),
		"max_hp": 0.10 * float(r),
		"crit": 0.015 * float(r),
	}
