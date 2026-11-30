extends RefCounted

const ROUTES: Array[Dictionary] = [
	{
		"id": "exp_star_escort",
		"name": "星礦護送隊",
		"req_level": 1,
		"req_power": 80,
		"shards": 180,
		"reforge_cores": 1,
		"breakthrough_seals": 0,
		"tickets": 1,
		"desc": "派遣隨從護送星輝補給車，穩定產出殘響、鍛造核心與抽卡券。",
	},
	{
		"id": "exp_spire_scout",
		"name": "古塔偵查隊",
		"req_level": 2,
		"req_power": 180,
		"shards": 320,
		"reforge_cores": 1,
		"breakthrough_seals": 2,
		"tickets": 2,
		"desc": "探索高塔外圍殘留的能量節點，回收突破星印與抽卡資源。",
	},
	{
		"id": "exp_rift_sweep",
		"name": "裂隙清掃隊",
		"req_level": 3,
		"req_power": 320,
		"shards": 520,
		"reforge_cores": 2,
		"breakthrough_seals": 2,
		"tickets": 3,
		"desc": "清掃邊境裂隙群落，隨從星級越高越容易觸發大豐收倍率。",
	},
	{
		"id": "exp_abyss_raid",
		"name": "深淵討伐隊",
		"req_level": 5,
		"req_power": 520,
		"shards": 820,
		"reforge_cores": 3,
		"breakthrough_seals": 4,
		"tickets": 5,
		"desc": "直驅深淵核心的最高階遠征，回報大量星輝殘響與五連抽卡券。",
	},
]

static func all_routes() -> Array[Dictionary]:
	return ROUTES.duplicate(true)

static func route_by_id(route_id: String) -> Dictionary:
	for r in ROUTES:
		if str(r.id) == route_id:
			return r.duplicate(true)
	return {}

static func compute_squad_power(meta: Node) -> int:
	if meta == null:
		return 100
	var owned_cards := 0
	var total_stars := 0
	for k in meta.relic_levels:
		var lv := int(meta.relic_levels[k])
		if lv > 0:
			owned_cards += 1
			total_stars += lv
	var lv_bonus := int(meta.breakthrough_rank) * 45 + int(meta.spire_best_floor) * 8 + int(meta.dungeon_best_floor) * 20
	return 100 + owned_cards * 6 + total_stars * 5 + lv_bonus

static func bonus_multiplier(power: int, req_power: int) -> float:
	if req_power <= 0:
		return 1.0
	var ratio := float(power) / float(req_power)
	if ratio >= 2.5:
		return 2.0
	if ratio >= 1.8:
		return 1.6
	if ratio >= 1.25:
		return 1.3
	return 1.0
