extends SceneTree

const STORY := preload("res://scripts/services/story_campaign_catalog.gd")
const TALENT := preload("res://scripts/services/talent_tree_catalog.gd")
const STORY_OVERLAY := preload("res://scripts/ui/story_dialogue_overlay.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(STORY.all_chapters().size() == 10, "10 unified Main Story chapters configured (Ch.1-Ch.10)")
	_check(TALENT.all_talents().size() == 9, "9 Vanguard Talent Tree nodes configured across 3 branches")

	var meta := root.get_node("MetaProgress")
	var save_path := "user://r79_story_talent_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Story Chapter sequential unlock + clear rewards
	_check(STORY.is_chapter_unlocked("ch1_moon_alert", meta.story_chapters_cleared), "Chapter 1 unlocked on fresh save")
	_check(not STORY.is_chapter_unlocked("ch2_bloom_mist", meta.story_chapters_cleared), "Chapter 2 locked before clearing Chapter 1")
	var c1: Dictionary = meta.record_story_chapter_clear("ch1_moon_alert", 30)
	_check(bool(c1.ok) and bool(c1.first_clear) and int(c1.tickets) == 3, "Chapter 1 first clear grants full story rewards")
	_check(STORY.is_chapter_unlocked("ch2_bloom_mist", meta.story_chapters_cleared), "Clearing Chapter 1 unlocks Chapter 2")

	# 2. Story Dialogue Overlay advances lines & emits tactical choice confirmation
	var confirmed := {"ch": "", "buff": ""}
	var ov: CanvasLayer = STORY_OVERLAY.present(self, STORY.chapter_by_id("ch1_moon_alert"), func(cid: String, buff: String):
		confirmed.ch = cid
		confirmed.buff = buff)
	await process_frame
	_check(is_instance_valid(ov) and ov.find_child("StoryNextBtn", true, false) != null, "StoryDialogueOverlay opens cleanly")
	ov._on_next_pressed()
	ov._on_next_pressed()
	await process_frame
	var choice_a := ov.find_child("StoryChoice_choice_a", true, false) as Button
	_check(choice_a != null and ov._choice_box.visible, "Final dialogue line reveals interactive tactical choices")
	choice_a.pressed.emit()
	await process_frame
	_check(str(confirmed.ch) == "ch1_moon_alert" and str(confirmed.buff) == "dmg", "Selecting story choice emits chapter_battle_confirmed with buff")

	# 3. Vanguard Talent Tree upgrades + stat bonuses + persistence
	meta.shards = 5000
	var dmg_before: float = float(meta.get_relic_bonuses().damage)
	var up1: Dictionary = meta.upgrade_talent("tal_blade_edge")
	_check(bool(up1.ok) and int(up1.level) == 1, "Upgrading tal_blade_edge succeeds")
	var dmg_after: float = float(meta.get_relic_bonuses().damage)
	_check(dmg_after >= dmg_before + 0.049, "Talent upgrade boosts MetaProgress damage bonus")
	meta.load_progress()
	_check(meta.story_chapters_cleared.has("ch1_moon_alert") and int(meta.talent_levels.get("tal_blade_edge", 0)) == 1, "Story progress & Talent levels survive save/load")

	# 4. UI check: StoryCampaignSection in Dungeon tab & TalentTreeCard in Village totem sub-tab
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("StoryCampaignSection", true, false) != null, "StoryCampaignSection renders in Adventure/Dungeon tab")
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "totem"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("TalentTreeCard", true, false) != null, "TalentTreeCard renders in Village totem sub-tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R79_STORY_CAMPAIGN_TALENT_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
