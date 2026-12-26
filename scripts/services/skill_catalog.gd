extends RefCounted

const IDS: Array[String] = ["meteor_rain", "star_orbs", "frost_lances", "shadow_blades"]
const MAX_LEVEL := 5
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const SKILLS := {
	"meteor_rain":{"name":"流星雨", "description":"隊長打中敵人時，天上砸下 8 顆流星，落地小範圍爆開，每顆 28 傷害。", "cooldown":4.0, "damage":28.0, "count":8, "fx":"monster_fire", "color":Color("ffb17b")},
	"star_orbs":{"name":"星雷珠", "description":"隊長打中敵人時，放出 8 顆會自己追人的雷珠，每顆 18 傷害。", "cooldown":2.8, "damage":18.0, "count":8, "fx":"critical_impact", "color":Color("8deaff")},
	"frost_lances":{"name":"霜晶槍", "description":"隊長打中敵人時，射出 12 支霜槍，每支 20 傷害，一支能貫穿 3 個敵人。", "cooldown":3.4, "damage":20.0, "count":12, "fx":"monster_frost", "color":Color("abedff")},
	"shadow_blades":{"name":"追影刃", "description":"隊長打中敵人時，甩出 10 把會飛回來的影刃，每把 22 傷害，能貫穿 2 個敵人。", "cooldown":3.2, "damage":22.0, "count":10, "fx":"monster_shadow", "color":Color("c69aff")}
}


static func get_skill(id: String) -> Dictionary:
	var data: Dictionary = SKILLS.get(id, {}).duplicate(true)
	if not data.is_empty():
		data["id"] = id
	return data


static func level_damage_multiplier(level: int) -> float:
	return 1.0 + 0.30 * float(clampi(level, 1, MAX_LEVEL) - 1)


static func level_cooldown_multiplier(level: int) -> float:
	return 1.0 / (1.0 + 0.06 * float(clampi(level, 1, MAX_LEVEL) - 1))


static func make_option(id: String, current_level: int) -> Dictionary:
	var data := get_skill(id)
	var next_damage := float(data.damage) * level_damage_multiplier(current_level + 1)
	var next_interval := float(data.cooldown) * level_cooldown_multiplier(current_level + 1)
	var benefit := "取得新法術：%.1f 傷害／%.2f 秒。" % [next_damage,next_interval]
	if current_level > 0:
		benefit = "傷害 %.1f → %.1f；間隔 %.2f → %.2f 秒。" % [float(data.damage)*level_damage_multiplier(current_level),next_damage,float(data.cooldown)*level_cooldown_multiplier(current_level),next_interval]
	return {"id":"summon_skill", "skill_id":id, "name":str(data.name), "description":str(data.description) + "\n" + benefit + "\n法術等級 %d → %d／5。" % [current_level, current_level + 1], "upgrade_category":"summon", "summon_level":current_level + 1, "weight":1.0}


static func get_icon(id: String) -> Texture2D:
	return ICONS.painted(id) if SKILLS.has(id) else null


static func get_live_legal_pool() -> Array[Dictionary]:
	var base: Array = GameManager.PLAYER_UPGRADE_POOL.duplicate(true)
	if is_instance_valid(GameManager.squad_manager):
		base = GameManager.squad_manager.build_upgrade_pool(base)
	var result: Array[Dictionary] = []
	var keys := {}
	for value in base:
		var option: Dictionary = value
		if not GameManager._is_upgrade_available(option):
			continue
		var key: String = GameManager._upgrade_level_key(option)
		if not keys.has(key):
			keys[key] = true
			result.append(option.duplicate(true))
	return result
