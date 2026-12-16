extends RefCounted

# R79: Vanguard Talent Tree — 3 Archetype Branches (Blade Offense / Aegis Survival / Loot Fortune), Lv.0-5 each.

const MAX_LEVEL := 5

const TALENTS: Array[Dictionary] = [
	# Blade Offense
	{"id": "tal_blade_edge", "branch": "offense", "name": "劍氣鋒芒", "damage": 0.05, "cleave_cd": 0.03, "cost": 150, "desc": "猛攻系｜每級傷害 +5%、旋斬冷卻 -3%"},
	{"id": "tal_crit_mastery", "branch": "offense", "name": "致命洞察", "crit": 0.02, "skill_cd": 0.02, "cost": 180, "desc": "猛攻系｜每級爆擊 +2%、技能冷卻 -2%"},
	{"id": "tal_boss_hunter", "branch": "offense", "name": "破界獵手", "damage": 0.06, "crit": 0.015, "cleave_cd": 0.02, "cost": 220, "desc": "猛攻系｜每級傷害 +6%、爆擊 +1.5%、旋斬冷卻 -2%"},
	# Aegis Survival
	{"id": "tal_iron_will", "branch": "survival", "name": "鋼鐵意志", "max_hp": 0.08, "dodge_shield": 4.0, "cost": 150, "desc": "生存系｜每級最大生命 +8%、閃避護盾 +4"},
	{"id": "tal_swift_dash", "branch": "survival", "name": "疾風步法", "move_speed": 0.03, "dodge_invuln": 0.03, "cost": 160, "desc": "生存系｜每級移速 +3%、閃避無敵 +0.03秒"},
	{"id": "tal_vanguard_shield", "branch": "survival", "name": "封隙結界", "seal_speed": 0.05, "max_hp": 0.04, "formation_cd": 0.03, "cost": 200, "desc": "生存系｜每級封隙 +5%、生命 +4%、換陣冷卻 -3%"},
	# Loot Fortune
	{"id": "tal_shard_magnet", "branch": "fortune", "name": "殘響增幅", "shard_bonus": 0.06, "formation_cd": 0.02, "cost": 150, "desc": "財富系｜每級殘響掉落 +6%、換陣冷卻 -2%"},
	{"id": "tal_wide_pickup", "branch": "fortune", "name": "星輝磁場", "pickup": 14.0, "formation_cd": 0.02, "cost": 140, "desc": "財富系｜每級拾取範圍 +14、換陣冷卻 -2%"},
	{"id": "tal_lucky_drop", "branch": "fortune", "name": "秘寶尋蹤", "damage": 0.03, "shard_bonus": 0.04, "skill_cd": 0.02, "cost": 200, "desc": "財富系｜每級傷害 +3%、殘響 +4%、技能冷卻 -2%"},
]

static func all_talents() -> Array[Dictionary]:
	return TALENTS.duplicate(true)

static func talent_by_id(tid: String) -> Dictionary:
	for t in TALENTS:
		if str(t.id) == tid:
			return t.duplicate(true)
	return {}

static func upgrade_cost(tid: String, current_lv: int) -> int:
	var t := talent_by_id(tid)
	return int(t.get("cost", 150)) * (current_lv + 1)

static func aggregate_bonuses(levels: Dictionary) -> Dictionary:
	var out := {
		"damage": 0.0,
		"max_hp": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
		"pickup": 0.0,
		"cleave_cd": 0.0,
		"skill_cd": 0.0,
		"dodge_shield": 0.0,
		"dodge_invuln": 0.0,
		"formation_cd": 0.0,
	}
	for t in TALENTS:
		var lv := clampi(int(levels.get(str(t.id), 0)), 0, MAX_LEVEL)
		if lv <= 0:
			continue
		for k in out.keys():
			if t.has(k):
				out[k] = float(out[k]) + float(t[k]) * float(lv)
	return out
