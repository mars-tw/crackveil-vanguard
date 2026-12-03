extends SceneTree

const VILLAGE_STORY := preload("res://scripts/services/village_story_link_catalog.gd")
const VILLAGE_OV := preload("res://scripts/ui/village_sidescroll_overlay.gd")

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
	var save_path := "user://r87_village_story_link_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Village Reconstruction evolves with Main Story chapters & grants permanent stat bonuses
	var t0: Dictionary = VILLAGE_STORY.current_reconstruction_tier(meta.story_chapters_cleared)
	_check(int(t0.level) == 1, "Fresh save starts at Village Reconstruction Lv.1")
	var dmg_before: float = float(meta.get_relic_bonuses().damage)
	meta.record_story_chapter_clear("ch1_moon_alert", 30)
	meta.record_story_chapter_clear("ch2_bloom_mist", 40)
	meta.record_story_chapter_clear("ch3_forge_oath", 50)
	var t3: Dictionary = VILLAGE_STORY.current_reconstruction_tier(meta.story_chapters_cleared)
	_check(int(t3.level) == 3 and str(t3.name) == "鍛爐要塞", "Clearing 3 story chapters upgrades Village to Lv.3 鍛爐要塞")
	_check(float(meta.get_relic_bonuses().damage) >= dmg_before + 0.079, "Lv.3 Village Reconstruction boosts permanent MetaProgress damage bonus")

	# 2. Campfire Pre-Battle Buffs unlock with story progress & feed into combat damage multiplier
	var lock_res: Dictionary = meta.select_campfire_buff("buff_dawn_blessing")
	_check(not bool(lock_res.ok), "Ch.5 Dawn Blessing campfire buff stays locked before Ch.5")
	var dmg_no_buff: float = gm.get_outgoing_damage_multiplier(null)
	var ok_res: Dictionary = meta.select_campfire_buff("buff_forge_whetstone")
	_check(bool(ok_res.ok) and meta.active_campfire_buff == "buff_forge_whetstone", "Ch.3 Lava Whetstone campfire buff activates after Ch.3 clear")
	var dmg_with_buff: float = gm.get_outgoing_damage_multiplier(null)
	_check(dmg_with_buff > dmg_no_buff * 1.11, "Active campfire buff boosts GameManager outgoing damage multiplier")

	# 3. Dynamic NPC Story Dialogue + Story-Linked Side-Quest inside VillageSideScrollOverlay
	var ov: CanvasLayer = VILLAGE_OV.present(self)
	await process_frame
	ov.open_npc_dialogue("npc_blacksmith")
	await process_frame
	_check(ov._dlg_body.text.find("熔岩鍛爐") >= 0, "Blacksmith NPC reacts dynamically to Ch.3 Story clear")
	var sq_btn := ov.find_child("NpcStorySideQuestBtn", true, false) as Button
	_check(sq_btn != null and sq_btn.visible and not sq_btn.disabled, "Ch.3 Story Side-Quest is claimable at Blacksmith NPC")
	var cores_before: int = int(meta.forge_cores)
	sq_btn.pressed.emit()
	await process_frame
	_check(int(meta.forge_cores) == cores_before + 5, "Claiming Blacksmith Story Side-Quest grants +5 forge cores")

	# 4. Campfire Buff Panel renders & persistence survives save/load
	var cf_btn := ov.find_child("VillageCampfireBtn", true, false) as Button
	cf_btn.pressed.emit()
	await process_frame
	_check(ov.find_child("CampfireBuff_buff_forge_whetstone", true, false) != null, "Campfire buff picker displays story-linked buffs")
	ov.queue_free()
	meta.load_progress()
	_check(meta.active_campfire_buff == "buff_forge_whetstone" and meta.story_side_quests_claimed.has("sq_ch3_ember_core"), "Campfire buff & story side-quest claims survive save/load")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R87_VILLAGE_STORY_LINK_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
