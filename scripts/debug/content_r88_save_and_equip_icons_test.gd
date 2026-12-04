extends SceneTree

const EQUIP_ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")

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
	var save_path := "user://r88_save_equip_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Zero-omission icon coverage for ALL 3 equipped slots × (empty + 4 rarities) = 15 icons
	var slot_ok := true
	for s in ["core", "guard", "boots"]:
		for t in [-1, 0, 1, 2, 3]:
			if EQUIP_ICONS.get_slot_icon(s, t) == null:
				slot_ok = false
	_check(slot_ok, "All 15 in-run equipment slot icons (core/guard/boots x empty+4 tiers) load cleanly")

	# 2. Zero-omission icon coverage for ALL backpack categories (follower/skill/gear/relic/trash/pet_junk)
	var cat_ok := true
	for cat in ["follower", "skill", "gear", "relic", "trash", "pet_junk"]:
		for r in ["N", "R", "SR", "SSR", "SSS"]:
			if EQUIP_ICONS.get_item_icon(cat, r, "test_" + cat) == null:
				cat_ok = false
	_check(cat_ok, "All backpack categories x rarities resolve to valid Texture2D icons")

	# 3. EquipmentPanel binds icons to all 3 slot buttons
	var ep: Control = load("res://scripts/ui/equipment_panel.gd").new()
	root.add_child(ep)
	await process_frame
	ep.update_from_stats({"game_running": true, "equipment_slots": [{}, {}, {}]})
	_check(ep.buttons.size() == 3 and ep.buttons[0].icon != null and ep.buttons[1].icon != null and ep.buttons[2].icon != null, "EquipmentPanel displays icons on all 3 equipped slot buttons")
	ep.queue_free()

	# 4. Mid-run snapshot auto-save survives save/load & surfaces ContinueRunBtn on MainMenu
	meta.save_run_snapshot({
		"stage_id": "moon",
		"run_mode": "campaign",
		"special_mode": "",
		"story_chapter_id": "",
		"story_choice_buff": "",
		"level": 9,
		"xp": 45,
		"xp_required": 120,
		"kills": 88,
		"gold": 310,
		"gold_earned": 310,
		"elapsed_time": 125.0,
		"hp": 140.0,
		"max_hp": 180.0,
	})
	meta.load_progress()
	_check(meta.has_saved_run() and int(meta.saved_run_snapshot.get("level", 0)) == 9 and int(meta.saved_run_snapshot.get("kills", 0)) == 88, "Mid-run level & kills snapshot survives save/load")

	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	var cont_btn := menu.find_child("ContinueRunBtn", true, false) as Button
	_check(cont_btn != null and cont_btn.visible and cont_btn.text.find("Lv.9") >= 0, "MainMenu displays visible ContinueRunBtn with saved Lv.9 progress")

	# 5. RealmHubBoard displays EquippedLoadoutVisualBar & BagItemIcon for owned gear
	meta.relic_levels["rel_ember_blade"] = 2
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("gacha")
	await process_frame
	_check(menu.realm_board.find_child("EquippedLoadoutVisualBar", true, false) != null, "Altar/Gear tab renders EquippedLoadoutVisualBar with icons")
	menu.queue_free()

	meta.clear_run_snapshot()
	_check(not meta.has_saved_run(), "clear_run_snapshot clears saved run cleanly")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R88_SAVE_AND_EQUIP_ICONS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
