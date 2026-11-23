extends RefCounted

# R51 A line: the result summaries the review pictures showed (12, 13, 14),
# rebuilt from the real rows and the real endless rotation functions so the
# layout test and the Web showcase measure the same words. Nothing here is
# written into a save or a running battle.
const ROTATION := preload("res://scripts/services/endless_rotation.gd")

static func _hero_name(id: String) -> String:
	return str(load("res://resources/heroes/%s.tres" % id).get("display_name"))

static func _row(id: String, role: String, damage: int, kills: int, taken: int, healing: int = 0, prevented: int = 0, seal: float = 0.0) -> Dictionary:
	return {"id": id, "name": _hero_name(id), "role": role, "damage": damage, "kills": kills, "taken": taken, "healing": healing, "prevented": prevented, "seal": seal}

# Eleven heroes, three of them key contributors with long names (圖 14).
static func long_roster() -> Array:
	return [
		_row("rift_captain", "captain", 500813, 8498, 436),
		_row("line_mender", "member", 269410, 5291, 723),
		_row("echo_singer", "member", 48211, 610, 212, 1288, 117),
		_row("pulse_artificer", "member", 61344, 801, 96, 0, 0, 18.0),
		_row("ember_grenadier", "member", 72050, 912, 48),
		_row("arc_scout", "member", 55120, 735, 310),
		_row("orbit_guard", "member", 31987, 402, 1290, 0, 320),
		_row("void_weaver", "member", 44511, 520, 75),
		_row("rift_sniper", "member", 80233, 999, 22),
		_row("rift_shepherd", "member", 25018, 344, 140),
		_row("solar_lancer", "member", 39874, 466, 201),
	]

static func _seal_state(fast: int, slow: int) -> Dictionary:
	return {"step": 3, "completed": true, "wrong": 0, "pressure_seconds": 48.0, "fast_seals": fast, "slow_seals": slow, "matched_seconds": 16.0, "synergy_damage": 3226.0, "required": "wedge", "accepted": ["wedge"], "formation": "wedge"}

# 圖 14: an endless run continued from 蒼月空庭 that fell on wave 17.
static func endless_defeat() -> Dictionary:
	var order: Array = ROTATION.order(49107, "moon", 9)
	var now := {}
	for rule in order.slice(0, 6):
		var fields: Array = ROTATION.COUNTERS[rule]
		now[fields[0]] = int(now.get(fields[0], 0)) + 3
	var counted := 0
	for key in now.keys():
		counted += int(now[key])
	if counted > 16:
		now[now.keys()[0]] = int(now[now.keys()[0]]) - (counted - 16)
	return {
		"stage_name": "蒼月空庭", "elapsed_time": 598.0, "kills": 18181, "squad_alive": 1, "squad_total": 11,
		"captain_dead": true, "boss_active": true, "starting_mode": "endless",
		"starting_build": {"team": "assault", "node": "spec_shield", "benefits": {"shield_damage": 64}},
		"bond_benefits": {"healing": 0, "prevented": 37},
		"echo_shards_earned": 8383, "echo_progress": {"shards": 9502, "next_goal": {"kind": "spendable", "name": "裂隙韌性", "remaining": 0}},
		"seal_state": _seal_state(3, 0),
		"endless_rotation": ROTATION.summary(order, 17, {}, now),
		"contribution_rows": long_roster(),
	}

# 圖 13: an escort victory read on a narrow portrait phone.
static func escort_victory() -> Dictionary:
	var rows := long_roster().slice(0, 9)
	return {
		"stage_name": "蒼月空庭", "boss_name": "蒼月石鬼", "elapsed_time": 104.0, "kills": 2405, "squad_alive": 9, "squad_total": 9,
		"starting_build": {"team": "escort", "node": "spec_escort", "benefits": {"alternative_hold": 7.1}},
		"bond_benefits": {"healing": 81, "prevented": 5},
		"echo_shards_earned": 1116, "echo_progress": {"shards": 1136, "next_goal": {"kind": "spendable", "name": "裂隙韌性", "remaining": 0}},
		"seal_state": _seal_state(2, 1),
		"next_stage_id": "garden",
		"contribution_rows": rows,
	}

# 圖 12: an assault victory whose support tab fits on a single page.
static func one_page_victory() -> Dictionary:
	var rows: Array = []
	for row in long_roster().slice(0, 9):
		var quiet: Dictionary = row.duplicate(true)
		if str(quiet.id) != "echo_singer":
			quiet.healing = 0
			quiet.prevented = 0
		rows.append(quiet)
	return {
		"stage_name": "蒼月空庭", "boss_name": "蒼月石鬼", "elapsed_time": 103.0, "kills": 2433, "squad_alive": 9, "squad_total": 9,
		"starting_build": {"team": "assault", "node": "spec_shield", "benefits": {"shield_damage": 64}},
		"bond_benefits": {"healing": 0, "prevented": 0},
		"echo_shards_earned": 1099, "echo_progress": {"shards": 1119, "next_goal": {"kind": "spendable", "name": "裂隙韌性", "remaining": 0}},
		"seal_state": _seal_state(3, 0),
		"next_stage_id": "garden",
		"contribution_rows": rows,
	}
