extends SceneTree

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var meta := root.get_node("MetaProgress")
	var gm := root.get_node("GameManager")
	var save_path := "user://r90_level_persist_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	_check(int(meta.persistent_hero_level) == 1, "Fresh save starts at persistent_hero_level=1")
	meta.sync_hero_level(7, 35, 110)
	meta.load_progress()
	_check(int(meta.persistent_hero_level) == 7 and int(meta.persistent_hero_xp) == 35 and int(meta.persistent_hero_xp_required) == 110, "Persistent hero level & XP survive save/load")

	# Switching to next stage / starting new stage preserves Lv.7 instead of resetting to Lv.1
	gm.selected_stage_id = "bloom"
	gm.start_run(null, null, null, false)
	# R94.2：等級照舊帶過來；局內升級改照「本局第幾級」算，本局第一次升級要的經驗和新存檔一樣（120），
	# 上次經驗條的進度照比例帶過來（35／110 → 38／120），不會重設成 0。
	var step_required := int(gm.required_xp_for_level(1))
	_check(int(gm.level) == 7 and int(gm.xp_required) == step_required and int(gm.xp) == int(floor(35.0 / 110.0 * float(step_required))), "Stage transition preserves persistent Lv.7 and XP progress without resetting to 1 (Lv.%d %d/%d)" % [int(gm.level), int(gm.xp), int(gm.xp_required)])

	# Syncing a lower level never downgrades persistent_hero_level
	meta.sync_hero_level(2, 5, 30)
	_check(int(meta.persistent_hero_level) == 7, "sync_hero_level never downgrades hero level")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R90_LEVEL_PERSISTENCE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
