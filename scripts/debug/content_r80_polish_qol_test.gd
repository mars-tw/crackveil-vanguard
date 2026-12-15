extends SceneTree

const STORY := preload("res://scripts/services/story_campaign_catalog.gd")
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
	var meta := root.get_node("MetaProgress")
	var gm := root.get_node("GameManager")
	var save_path := "user://r80_polish_qol_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Story next_chapter_id helper & banner text
	_check(STORY.next_chapter_id("ch1_moon_alert") == "ch2_bloom_mist", "Chapter 1 next_chapter_id resolves to ch2_bloom_mist")
	_check(STORY.next_chapter_id("ch6_final_dawn") == "ch7_dunes_tomb", "Chapter 6 chains into Act 2 Chapter 7 (ch7_dunes_tomb)")
	_check(STORY.next_chapter_id("ch10_forge_heart") == "", "Final Chapter 10 has empty next_chapter_id")

	# 2. Story Dialogue Skip button jumps straight to choices
	var ov: CanvasLayer = STORY_OVERLAY.present(self, STORY.chapter_by_id("ch1_moon_alert"), Callable())
	await process_frame
	var skip_btn := ov.find_child("StorySkipBtn", true, false) as Button
	_check(skip_btn != null and skip_btn.visible, "StoryDialogueOverlay renders StorySkipBtn")
	_check(ov._speaker_lbl.text.find("對話 1/") >= 0, "StoryDialogueOverlay displays dialogue progress counter")
	skip_btn.pressed.emit()
	await process_frame
	_check(ov._choice_box.visible and not skip_btn.visible, "StorySkipBtn jumps directly to tactical choices")
	ov.queue_free()

	# 3. Story Mode auto-victory when target_kills reached + banner text
	var vic := {"called": false, "summary": {}}
	var cb := func(s: Dictionary):
		vic.called = true
		vic.summary = s
	gm.stage_victory_requested.connect(cb)
	gm.game_running = true
	gm.is_game_over = false
	gm.stage_victory_pending = false
	gm.special_stage_settled = false
	gm.special_mode = "story"
	gm.story_chapter_id = "ch1_moon_alert"
	gm.kills = 10
	var banner: String = gm.get_special_mode_banner_text()
	_check(banner.find("第一章") >= 0 and banner.find("10/25") >= 0, "Story mode HUD banner shows chapter name & kill progress")
	gm.add_kill(15)
	_check(bool(vic.called) and gm.stage_victory_pending, "Reaching story target_kills immediately triggers victory")
	_check(str(vic.summary.get("next_story_chapter_id", "")) == "ch2_bloom_mist", "Story victory summary exposes next_story_chapter_id")
	gm.stage_victory_requested.disconnect(cb)
	gm.game_running = false
	gm.stage_victory_pending = false
	gm.special_mode = ""
	paused = false

	# 4. Perfect Dodge Shield when dashing near an enemy
	var hero := CharacterBody2D.new()
	hero.set_script(load("res://scripts/heroes/hero.gd"))
	root.add_child(hero)
	hero.global_position = Vector2(100.0, 100.0)
	hero.max_hp = 200.0
	hero.current_hp = 200.0
	hero.is_alive = true
	hero.dash_cooldown_timer = 0.0
	hero.dash_active_timer = 0.0
	var dummy_enemy := Node2D.new()
	dummy_enemy.add_to_group("enemies")
	root.add_child(dummy_enemy)
	dummy_enemy.global_position = Vector2(140.0, 100.0)
	var dashed: bool = hero.try_dash_dodge()
	_check(dashed and hero.temporary_shield_hp >= 29.0 and hero.temporary_shield_timer >= 1.9, "Perfect dodge near enemy grants temporary shield")
	dummy_enemy.queue_free()
	hero.queue_free()

	# 5. Smart Village Badges & One-Tap Claim All include AFK Patrol & Story portal indicator
	meta.afk_last_claim_unix = int(Time.get_unix_time_from_system()) - 7200
	var badges: Dictionary = meta.get_village_badges()
	_check(int(badges.get("portal", 0)) >= 2, "Portal badge counts unlocked uncleared story chapter")
	var claim_res: Dictionary = meta.claim_all_ready_rewards()
	_check(bool(claim_res.get("ok", false)) and int(claim_res.get("shards", 0)) > 0, "claim_all_ready_rewards includes ready AFK patrol shards")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R80_POLISH_QOL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
