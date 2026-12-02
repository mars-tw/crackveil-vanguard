extends RefCounted

# R76: Elemental Resonance Totems (Light, Dark, Fire, Frost — Lv.0 to Lv.10 each)
# Permanent Shard + Forge Core progression sink with Four-Element Synergy milestones.

const MAX_LEVEL := 10

const TOTEMS: Array[Dictionary] = [
	{
		"id": "totem_light",
		"name": "聖光共鳴圖騰",
		"element": "light",
		"color": "ffe38a",
		"damage_per_lv": 0.03,
		"crit_per_lv": 0.008,
		"desc": "每級：傷害 +3%、爆擊 +0.8%",
	},
	{
		"id": "totem_dark",
		"name": "暗影共鳴圖騰",
		"element": "dark",
		"color": "b580ff",
		"crit_per_lv": 0.012,
		"seal_per_lv": 0.025,
		"desc": "每級：爆擊 +1.2%、封隙 +2.5%",
	},
	{
		"id": "totem_fire",
		"name": "烈焰共鳴圖騰",
		"element": "fire",
		"color": "ff8a5c",
		"damage_per_lv": 0.035,
		"shard_per_lv": 0.02,
		"desc": "每級：傷害 +3.5%、殘響 +2%",
	},
	{
		"id": "totem_frost",
		"name": "極寒共鳴圖騰",
		"element": "frost",
		"color": "6fd4ff",
		"hp_per_lv": 0.045,
		"speed_per_lv": 0.01,
		"desc": "每級：生命 +4.5%、移速 +1%",
	},
]

static func all_totems() -> Array[Dictionary]:
	return TOTEMS.duplicate(true)

static func totem_by_id(tid: String) -> Dictionary:
	for t in TOTEMS:
		if str(t.id) == tid:
			return t.duplicate(true)
	return {}

static func upgrade_cost(current_level: int) -> Dictionary:
	var next_lv := current_level + 1
	return {
		"shards": 120 * next_lv,
		"cores": 1 if next_lv <= 3 else (2 if next_lv <= 7 else 3),
	}

static func synergy_tier(levels: Dictionary) -> int:
	var min_lv := MAX_LEVEL
	for t in TOTEMS:
		min_lv = mini(min_lv, int(levels.get(str(t.id), 0)))
	if min_lv >= 10:
		return 3
	if min_lv >= 6:
		return 2
	if min_lv >= 3:
		return 1
	return 0

static func aggregate_bonuses(levels: Dictionary) -> Dictionary:
	var out := {
		"damage": 0.0,
		"max_hp": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
		"synergy_tier": 0,
	}
	for t in TOTEMS:
		var lv := clampi(int(levels.get(str(t.id), 0)), 0, MAX_LEVEL)
		if lv <= 0:
			continue
		out["damage"] = float(out["damage"]) + float(t.get("damage_per_lv", 0.0)) * float(lv)
		out["max_hp"] = float(out["max_hp"]) + float(t.get("hp_per_lv", 0.0)) * float(lv)
		out["crit"] = float(out["crit"]) + float(t.get("crit_per_lv", 0.0)) * float(lv)
		out["move_speed"] = float(out["move_speed"]) + float(t.get("speed_per_lv", 0.0)) * float(lv)
		out["seal_speed"] = float(out["seal_speed"]) + float(t.get("seal_per_lv", 0.0)) * float(lv)
		out["shard_bonus"] = float(out["shard_bonus"]) + float(t.get("shard_per_lv", 0.0)) * float(lv)
	var syn := synergy_tier(levels)
	out["synergy_tier"] = syn
	if syn > 0:
		var syn_bonus := 0.10 if syn == 1 else (0.20 if syn == 2 else 0.35)
		out["damage"] = float(out["damage"]) + syn_bonus
		out["max_hp"] = float(out["max_hp"]) + syn_bonus
	return out
