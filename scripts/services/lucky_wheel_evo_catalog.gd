extends RefCounted

# R77 (#2 Vampire Survivors / Survivor.io): Boss Lucky Slot Wheel + 4 Awakened Super-Weapon Evolutions

const EVOLUTIONS: Array[Dictionary] = [
	{
		"id": "evo_aurora_blade",
		"name": "極光斷界聖劍",
		"cost_shards": 600,
		"cost_cores": 3,
		"damage": 0.22,
		"crit": 0.10,
		"desc": "超武覺醒｜月牙劍氣進化：全隊傷害 +22%、爆擊 +10%",
	},
	{
		"id": "evo_void_storm",
		"name": "虛空雷暴矩陣",
		"cost_shards": 700,
		"cost_cores": 4,
		"damage": 0.18,
		"seal_speed": 0.20,
		"desc": "超武覺醒｜連鎖雷場進化：傷害 +18%、封隙加速 +20%",
	},
	{
		"id": "evo_solar_aegis",
		"name": "耀陽不滅聖盾",
		"cost_shards": 650,
		"cost_cores": 3,
		"max_hp": 0.30,
		"move_speed": 0.10,
		"desc": "超武覺醒｜星環聖盾進化：最大生命 +30%、移速 +10%",
	},
	{
		"id": "evo_crimson_reaper",
		"name": "血月噬魂刃陣",
		"cost_shards": 900,
		"cost_cores": 5,
		"damage": 0.28,
		"crit": 0.12,
		"shard_bonus": 0.15,
		"desc": "超武覺醒｜終極收割陣：傷害 +28%、爆擊 +12%、殘響 +15%",
	},
]

static func all_evolutions() -> Array[Dictionary]:
	return EVOLUTIONS.duplicate(true)

static func evo_by_id(eid: String) -> Dictionary:
	for e in EVOLUTIONS:
		if str(e.id) == eid:
			return e.duplicate(true)
	return {}

static func roll_wheel(rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randi_range(1, 100)
	if r <= 12:
		return {"tier": 5, "label": "★ 五連超級大獎！", "shards": 1200, "tickets": 5, "cores": 4, "ad_tokens": 1}
	if r <= 42:
		return {"tier": 3, "label": "✦ 三連幸運大獎！", "shards": 550, "tickets": 2, "cores": 2, "ad_tokens": 0}
	return {"tier": 1, "label": "✧ 單連寶箱獎勵", "shards": 220, "tickets": 1, "cores": 1, "ad_tokens": 0}

static func aggregate_bonuses(unlocked_ids: Array) -> Dictionary:
	var out := {"damage": 0.0, "max_hp": 0.0, "crit": 0.0, "move_speed": 0.0, "seal_speed": 0.0, "shard_bonus": 0.0}
	for eid in unlocked_ids:
		var def := evo_by_id(str(eid))
		for k in out.keys():
			if def.has(k):
				out[k] = float(out[k]) + float(def[k])
	return out
