extends RefCounted

const SETS: Array[Dictionary] = [
	{
		"id": "set_astral",
		"name": "星輝套裝",
		"color": "ffcf5c",
		"members": ["moon_crown", "bloom_lantern", "focus_lens", "glint_shard"],
		"bonus2": {"damage": 0.08, "shard_bonus": 0.10},
		"bonus3": {"damage": 0.16, "crit": 0.06, "shard_bonus": 0.20},
		"desc2": "2件：傷害 +8%、殘響 +10%",
		"desc3": "3件：傷害 +16%、爆擊 +6%、殘響 +20%",
	},
	{
		"id": "set_crimson",
		"name": "熾焰套裝",
		"color": "ff8a65",
		"members": ["ember_band", "thunder_crest", "silver_charm", "iron_brooch"],
		"bonus2": {"damage": 0.10, "crit": 0.04},
		"bonus3": {"damage": 0.20, "crit": 0.10},
		"desc2": "2件：傷害 +10%、爆擊 +4%",
		"desc3": "3件：傷害 +20%、爆擊 +10%",
	},
	{
		"id": "set_void",
		"name": "虛空套裝",
		"color": "c98bff",
		"members": ["chrono_core", "rift_codex", "gale_feather", "strider_compass"],
		"bonus2": {"move_speed": 0.06, "seal_speed": 0.12},
		"bonus3": {"move_speed": 0.12, "seal_speed": 0.25, "crit": 0.06},
		"desc2": "2件：移速 +6%、封隙 +12%",
		"desc3": "3件：移速 +12%、封隙 +25%、爆擊 +6%",
	},
	{
		"id": "set_aegis",
		"name": "守護套裝",
		"color": "6fd4ff",
		"members": ["star_aegis", "tide_conch", "jade_flask", "rift_pendant"],
		"bonus2": {"max_hp": 0.12, "pickup": 20.0},
		"bonus3": {"max_hp": 0.25, "pickup": 45.0, "move_speed": 0.06},
		"desc2": "2件：生命 +12%、拾取 +20",
		"desc3": "3件：生命 +25%、拾取 +45、移速 +6%",
	},
]

static func set_name_for_relic(relic_id: String) -> String:
	for s in SETS:
		if (s.members as Array).has(relic_id):
			return str(s.name)
	return ""

static func evaluate(equipped: Array) -> Dictionary:
	var bonuses := {"damage": 0.0, "max_hp": 0.0, "pickup": 0.0, "crit": 0.0, "move_speed": 0.0, "seal_speed": 0.0, "shard_bonus": 0.0}
	var active: Array[Dictionary] = []
	for s in SETS:
		var count := 0
		for rid in equipped:
			if (s.members as Array).has(str(rid)):
				count += 1
		if count >= 2:
			var tier_bonus: Dictionary = s.bonus3 if count >= 3 else s.bonus2
			for k in tier_bonus.keys():
				if bonuses.has(k):
					bonuses[k] = float(bonuses[k]) + float(tier_bonus[k])
			active.append({
				"id": str(s.id),
				"name": str(s.name),
				"count": count,
				"color": str(s.color),
				"desc": str(s.desc3 if count >= 3 else s.desc2),
			})
	return {"bonuses": bonuses, "active": active}
