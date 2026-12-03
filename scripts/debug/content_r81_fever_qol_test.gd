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
	var save_path := "user://r81_fever_qol_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Kill-Streak Fever Damage Multiplier tiers
	gm.combo_count = 0
	_check(gm.get_combo_fever_tier() == 0 and absf(gm.get_combo_fever_damage_mult() - 1.0) < 0.001, "Fever tier 0 at 0 combo")
	gm.combo_count = 15
	_check(gm.get_combo_fever_tier() == 1 and absf(gm.get_combo_fever_damage_mult() - 1.08) < 0.001, "Fever tier 1 (+8%) at 15 combo")
	gm.combo_count = 30
	_check(gm.get_combo_fever_tier() == 2 and absf(gm.get_combo_fever_damage_mult() - 1.15) < 0.001, "Fever tier 2 (+15%) at 30 combo")
	gm.combo_count = 60
	_check(gm.get_combo_fever_tier() == 3 and absf(gm.get_combo_fever_damage_mult() - 1.25) < 0.001, "Fever tier 3 (+25%) at 60 combo")
	var dmg60: float = gm.get_outgoing_damage_multiplier(null)
	gm.combo_count = 0
	var dmg0: float = gm.get_outgoing_damage_multiplier(null)
	_check(dmg60 > dmg0 * 1.24, "Fever multiplier feeds directly into get_outgoing_damage_multiplier")

	# 2. One-Tap Upgrade All Affordable Talents
	meta.shards = 2000
	var up_res: Dictionary = meta.upgrade_all_affordable_talents()
	_check(bool(up_res.get("ok", false)) and int(up_res.get("upgraded", 0)) >= 3 and int(up_res.get("shards_spent", 0)) > 0, "upgrade_all_affordable_talents upgrades multiple talent levels in one tap")

	# 3. get_next_story_chapter helper
	var next_ch: Dictionary = meta.get_next_story_chapter()
	_check(str(next_ch.get("id", "")) == "ch1_moon_alert", "Fresh save next story chapter is ch1_moon_alert")
	meta.record_story_chapter_clear("ch1_moon_alert", 30)
	var next_ch2: Dictionary = meta.get_next_story_chapter()
	_check(str(next_ch2.get("id", "")) == "ch2_bloom_mist", "After clearing ch1, next story chapter advances to ch2_bloom_mist")

	# 4. Hub UI renders StoryContinueBtn, StoryProgressBar & UpgradeAllTalentsBtn
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("StoryProgressBar", true, false) != null, "StoryProgressBar renders in StoryCampaignSection")
	_check(menu.realm_board.find_child("StoryContinueBtn", true, false) != null, "StoryContinueBtn renders in StoryCampaignSection")
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "totem"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("UpgradeAllTalentsBtn", true, false) != null, "UpgradeAllTalentsBtn renders in TalentTreeCard")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R81_FEVER_QOL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
