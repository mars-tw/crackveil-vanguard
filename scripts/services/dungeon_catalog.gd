extends RefCounted

const MAX_FLOOR := 3

const FLOORS: Array[Dictionary] = [
	{
		"floor": 1,
		"name": "第一層・前廳試煉",
		"stage_id": "moon",
		"target_kills": 45,
		"time_limit": 45.0,
		"shard_reward": 45,
		"ticket_reward": 1,
		"desc": "擊破前廳魔潮並收集賜福，通過後可深入下一層或帶走戰利品。",
	},
	{
		"floor": 2,
		"name": "第二層・寶庫守衛",
		"stage_id": "frost",
		"target_kills": 75,
		"time_limit": 55.0,
		"shard_reward": 75,
		"ticket_reward": 1,
		"desc": "雙倍菁英壓力與高掉寶寶箱，善用上一層賜福突破防線。",
	},
	{
		"floor": 3,
		"name": "第三層・深層王座",
		"stage_id": "forge",
		"target_kills": 110,
		"time_limit": 65.0,
		"shard_reward": 140,
		"ticket_reward": 2,
		"desc": "地宮最終決戰，通關直接獲得大量殘響與 2 張裂隙契約券。",
	},
]

const BLESSINGS: Array[Dictionary] = [
	{"id": "blessing_fury", "name": "狂瀾鋒刃", "damage": 0.25, "desc": "本次地宮全隊傷害 +25%"},
	{"id": "blessing_stride", "name": "疾步裂紋", "move_speed": 0.15, "seal_speed": 0.25, "desc": "移速 +15%、封隙加速 +25%"},
	{"id": "blessing_crit", "name": "致命星芒", "crit": 0.15, "desc": "本次地宮全隊爆擊率 +15%"},
	{"id": "blessing_aegis", "name": "聖光護佑", "max_hp": 0.20, "heal_ratio": 0.45, "desc": "最大生命 +20%，並立刻回復 45% 血量"},
	{"id": "blessing_magnet", "name": "寶庫磁力", "pickup": 60.0, "shard_bonus": 0.30, "desc": "拾取範圍 +60、地宮殘響 +30%"},
	{"id": "blessing_ticket", "name": "契約共鳴", "damage": 0.15, "extra_ticket": 1, "desc": "全隊傷害 +15%，通關額外 +1 契約券"},
]

static func floor_def(floor_num: int) -> Dictionary:
	var clamped := clampi(floor_num, 1, MAX_FLOOR)
	return FLOORS[clamped - 1].duplicate(true)

static func blessing_def(blessing_id: String) -> Dictionary:
	for item in BLESSINGS:
		if str(item.get("id", "")) == blessing_id:
			return item.duplicate(true)
	return {}

static func pick_blessings(owned: Array, rng: RandomNumberGenerator, count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for item in BLESSINGS:
		if not owned.has(str(item.get("id", ""))):
			pool.append(item.duplicate(true))
	if pool.size() < count:
		pool = BLESSINGS.duplicate(true)
	var chosen: Array[Dictionary] = []
	while chosen.size() < count and not pool.is_empty():
		var idx := rng.randi_range(0, pool.size() - 1)
		chosen.append(pool[idx])
		pool.remove_at(idx)
	return chosen

static func aggregate_blessings(owned: Array) -> Dictionary:
	var totals := {
		"damage": 0.0,
		"max_hp": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"pickup": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
		"extra_ticket": 0,
	}
	for raw_id in owned:
		var def := blessing_def(str(raw_id))
		if def.is_empty():
			continue
		for key in totals.keys():
			if key == "extra_ticket":
				totals[key] = int(totals[key]) + int(def.get(key, 0))
			else:
				totals[key] = float(totals[key]) + float(def.get(key, 0.0))
	return totals
