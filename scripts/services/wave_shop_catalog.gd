extends RefCounted

# R77 (#4 Brotato): Wave Tactical Shop with stackable build relics, slot locking, and reroll.

const MAX_STACK := 5
const REROLL_SHARD_COST := 40

const ITEMS: Array[Dictionary] = [
	{"id": "shop_berserk_band", "name": "狂戰士護腕", "cost": 180, "damage": 0.08, "max_hp": -0.02, "desc": "傷害 +8%、生命 -2%（可疊 5 層）"},
	{"id": "shop_crit_coil", "name": "暴擊雷電核", "cost": 200, "crit": 0.04, "damage": 0.03, "desc": "爆擊 +4%、傷害 +3%（可疊 5 層）"},
	{"id": "shop_swift_boots", "name": "極速戰地靴", "cost": 160, "move_speed": 0.05, "pickup": 16.0, "desc": "移速 +5%、拾取 +16（可疊 5 層）"},
	{"id": "shop_greed_pouch", "name": "財富金袋", "cost": 170, "shard_bonus": 0.08, "desc": "殘響掉落 +8%（可疊 5 層）"},
	{"id": "shop_titan_plate", "name": "泰坦重甲片", "cost": 190, "max_hp": 0.10, "desc": "最大生命 +10%（可疊 5 層）"},
	{"id": "shop_seal_prism", "name": "封隙加速晶鏡", "cost": 180, "seal_speed": 0.09, "damage": 0.03, "desc": "封隙加速 +9%、傷害 +3%（可疊 5 層）"},
]

static func all_items() -> Array[Dictionary]:
	return ITEMS.duplicate(true)

static func item_by_id(iid: String) -> Dictionary:
	for it in ITEMS:
		if str(it.id) == iid:
			return it.duplicate(true)
	return {}

static func roll_shelf(rng: RandomNumberGenerator, locked_ids: Array) -> Array[String]:
	var shelf: Array[String] = []
	for lid in locked_ids:
		var s := str(lid)
		if not item_by_id(s).is_empty() and not shelf.has(s) and shelf.size() < 3:
			shelf.append(s)
	var pool := ITEMS.duplicate(true)
	while shelf.size() < 3 and not pool.is_empty():
		var idx := rng.randi_range(0, pool.size() - 1)
		var cid := str(pool[idx].id)
		pool.remove_at(idx)
		if not shelf.has(cid):
			shelf.append(cid)
	return shelf

static func aggregate_bonuses(owned: Dictionary) -> Dictionary:
	var out := {"damage": 0.0, "max_hp": 0.0, "crit": 0.0, "move_speed": 0.0, "seal_speed": 0.0, "shard_bonus": 0.0, "pickup": 0.0}
	for iid in owned.keys():
		var st := clampi(int(owned[iid]), 0, MAX_STACK)
		if st <= 0:
			continue
		var def := item_by_id(str(iid))
		for k in out.keys():
			if def.has(k):
				out[k] = float(out[k]) + float(def[k]) * float(st)
	return out
