extends SceneTree

const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const TALENT := preload("res://scripts/services/talent_tree_catalog.gd")
const EXPEDITIONS := preload("res://scripts/services/expedition_catalog.gd")
const PET_CATALOG := preload("res://scripts/services/pet_catalog.gd")

var checks: int = 0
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
	var ach := root.get_node("AchievementProgress")
	var stamp := Time.get_ticks_usec()
	var save_path := "user://r96_deepening_%d.cfg" % stamp
	var ach_path := "user://r96_deepening_ach_%d.cfg" % stamp
	meta.debug_use_save_path(save_path, true)
	ach.debug_use_save_path(ach_path, true)

	# ------------------------------------------------------------------
	# 1. A1: Soft-decay damage multiplier curve (linear <= 4.5, monotonic < 9.5)
	# ------------------------------------------------------------------
	var d_low: float = float(meta._apply_damage_soft_decay(3.2))
	var d_45: float = float(meta._apply_damage_soft_decay(4.5))
	var d_60: float = float(meta._apply_damage_soft_decay(6.0))
	var d_10: float = float(meta._apply_damage_soft_decay(10.0))
	var d_25: float = float(meta._apply_damage_soft_decay(25.0))
	_check(absf(d_low - 3.2) < 0.001, "A1: linear below 4.5")
	_check(absf(d_45 - 4.5) < 0.001, "A1: continuous at 4.5")
	_check(d_60 > 5.5 and d_10 > d_60 and d_25 > d_10 and d_25 < 9.5, "A1: soft-decay monotonic above 5.5 and below 9.5")

	# ------------------------------------------------------------------
	# 2. A2: Talent tree tactical feel passives (Lv.0 vs Lv.5)
	# ------------------------------------------------------------------
	_check(TALENT.TALENTS.size() == 9, "A2: 9 talent nodes preserved")
	var b0: Dictionary = TALENT.aggregate_bonuses({})
	var b5: Dictionary = TALENT.aggregate_bonuses({
		"tal_blade_edge": 5,
		"tal_crit_mastery": 5,
		"tal_boss_hunter": 5,
		"tal_iron_will": 5,
		"tal_swift_dash": 5,
		"tal_vanguard_shield": 5,
		"tal_shard_magnet": 5,
		"tal_wide_pickup": 5,
		"tal_lucky_drop": 5,
	})
	_check(float(b0.get("cleave_cd", 0.0)) == 0.0 and float(b5.get("cleave_cd", 0.0)) > 0.20, "A2: cleave_cd scales")
	_check(float(b5.get("dodge_shield", 0.0)) >= 19.9 and float(b5.get("dodge_invuln", 0.0)) >= 0.14, "A2: dodge shield/invuln scale")
	_check(float(b5.get("formation_cd", 0.0)) >= 0.30, "A2: formation_cd scales")

	var hero_scene: PackedScene = load("res://scenes/heroes/Hero.tscn")
	var hero := hero_scene.instantiate()
	root.add_child(hero)
	await process_frame
	var cleave0: float = float(hero.get_auto_cleave_cooldown_duration())
	var active0: float = float(hero.get_active_ability_cooldown_duration())
	var invuln0: float = float(hero.get_dash_invulnerability_duration())
	var shield0: float = float(hero.get_dodge_shield_amount(true))
	meta.talent_levels = {
		"tal_blade_edge": 5,
		"tal_crit_mastery": 5,
		"tal_boss_hunter": 5,
		"tal_iron_will": 5,
		"tal_swift_dash": 5,
		"tal_vanguard_shield": 5,
		"tal_shard_magnet": 5,
		"tal_wide_pickup": 5,
		"tal_lucky_drop": 5,
	}
	_check(float(hero.get_auto_cleave_cooldown_duration()) < cleave0, "A2: Hero auto cleave cooldown shorter at Lv.5")
	_check(float(hero.get_active_ability_cooldown_duration()) < active0, "A2: Hero active cooldown shorter at Lv.5")
	_check(float(hero.get_dash_invulnerability_duration()) > invuln0, "A2: Hero dash invuln longer at Lv.5")
	_check(float(hero.get_dodge_shield_amount(true)) > shield0, "A2: Hero perfect dodge shield stronger at Lv.5")
	hero.queue_free()
	await process_frame

	# ------------------------------------------------------------------
	# 3. A3: Achievement currency rewards & 22 biome expeditions rebalance
	# ------------------------------------------------------------------
	var ach_defs: Array[Dictionary] = ach.get_achievement_definitions()
	_check(ach_defs.size() == 10, "A3: 10 achievement definitions")
	for d in ach_defs:
		var aid := str(d.get("id", ""))
		var rw: Dictionary = ach.get_reward(aid)
		_check(int(rw.get("shards", 0)) >= 150 and int(rw.get("tickets", 0)) >= 1, "A3: achievement %s has currency reward" % aid)
	var locked_claim: Dictionary = meta.claim_achievement_reward("first_boss_kill")
	_check(not bool(locked_claim.get("ok", false)), "A3: locked achievement cannot be claimed")
	ach.unlock("first_boss_kill")
	ach.unlock("first_elite_kill")
	var sh_before: int = int(meta.shards)
	var tk_before: int = int(meta.summon_tickets)
	var claim_one: Dictionary = meta.claim_achievement_reward("first_boss_kill")
	_check(bool(claim_one.get("ok", false)) and int(claim_one.get("shards", 0)) == 300 and int(claim_one.get("tickets", 0)) == 2, "A3: first_boss_kill grants 300 shards + 2 tickets")
	_check(int(meta.shards) == sh_before + 300 and int(meta.summon_tickets) == tk_before + 2, "A3: wallet updated by achievement claim")
	var claim_dup: Dictionary = meta.claim_achievement_reward("first_boss_kill")
	_check(not bool(claim_dup.get("ok", false)), "A3: achievement cannot be claimed twice")
	var unclaimed: Array[String] = meta.get_unclaimed_achievement_ids()
	_check(unclaimed.size() == 1 and unclaimed[0] == "first_elite_kill", "A3: unclaimed list shows remaining unlocked achievement")

	var exp_total_shards := 0
	var exp_total_cores := 0
	for m in EXPEDITIONS.MISSIONS:
		exp_total_shards += int(m.get("reward", 0))
		exp_total_cores += int(m.get("bonus_cores", 0))
	_check(EXPEDITIONS.MISSIONS.size() == 22 and exp_total_shards == 7720 and exp_total_cores == 11, "A3: 22 expeditions rebalanced to 7720 shards + 11 cores")

	# ------------------------------------------------------------------
	# 4. A4b: Abyss 1-10 difficulty tiers & MetaProgress persistence
	# ------------------------------------------------------------------
	_check(DUNGEON.MAX_TIER == 10, "A4b: dungeon has 10 tiers")
	var t1: Dictionary = DUNGEON.tier_def(1)
	var t2: Dictionary = DUNGEON.tier_def(2)
	var t10: Dictionary = DUNGEON.tier_def(10)
	_check(absf(float(t1.get("hp_mult", 0.0)) - 1.0) < 0.001 and int(t1.get("core_bonus", -1)) == 0, "A4b: tier 1 keeps exact baseline")
	_check(float(t2.get("hp_mult", 0.0)) > 1.0 and float(t10.get("hp_mult", 0.0)) > float(t2.get("hp_mult", 0.0)), "A4b: tier scaling rises 1->10")
	_check(int(meta.abyss_max_unlocked_tier) == 1 and int(meta.abyss_selected_tier) == 1, "A4b: fresh save starts at tier 1")
	_check(not bool(meta.select_abyss_tier(2)), "A4b: cannot select locked tier 2")
	_check(int(meta.unlock_next_abyss_tier(1)) == 2, "A4b: clearing tier 1 unlocks tier 2")
	_check(bool(meta.select_abyss_tier(2)) and int(meta.abyss_selected_tier) == 2, "A4b: tier 2 selectable after unlock")

	# Verify save/load round-trip of R96 persistence keys
	meta.load_progress()
	_check(bool(meta.is_achievement_reward_claimed("first_boss_kill")), "A3: achievement claim survives reload")
	_check(int(meta.abyss_max_unlocked_tier) == 2 and int(meta.abyss_selected_tier) == 2, "A4b: abyss tier state survives reload")

	# ------------------------------------------------------------------
	# 5. A4a: Boss Rush / World Boss half-HP biome terrain hazard in real Arena
	# ------------------------------------------------------------------
	gm.boss_phase_two_hazards_triggered = 0
	gm.last_boss_phase_two_hazard_stage = ""
	var arena_scene: PackedScene = load("res://scenes/arena/Arena.tscn")
	var arena := arena_scene.instantiate()
	root.add_child(arena)
	await process_frame
	var res_h: Dictionary = gm.trigger_boss_phase_two_hazard("緋焰刃魔", "ember", Vector2(120.0, 80.0))
	_check(int(res_h.get("count", 0)) == 1 and str(gm.last_boss_phase_two_hazard_stage) == "ember", "A4a: boss phase-two hazard tracked on GameManager")
	var active_hazards: Variant = arena.get("active_phase_two_hazards")
	_check(active_hazards is Array and (active_hazards as Array).size() >= 1, "A4a: Arena spawned visible phase-two biome hazard")
	arena.clear_phase_two_hazards()
	var cleared_hazards: Variant = arena.get("active_phase_two_hazards")
	_check(cleared_hazards is Array and (cleared_hazards as Array).is_empty(), "A4a: Arena clears phase-two hazards cleanly")
	arena.queue_free()
	await process_frame

	# ------------------------------------------------------------------
	# 6. A5a/A5b: Living Village patrolling combat pets + unified UI in RealmHubBoard
	# ------------------------------------------------------------------
	var village_overlay_script: GDScript = load("res://scripts/ui/village_sidescroll_overlay.gd")
	var overlay: Node = village_overlay_script.new()
	overlay.set("pet_save_path", "user://r96_nonexistent_pets_%d.cfg" % stamp)
	root.add_child(overlay)
	await process_frame
	var pets_lv1: Array[String] = overlay.get_patrolling_pet_ids()
	_check(pets_lv1.size() == 1 and pets_lv1[0] == "fire_fox", "A5a: Lv.1 village patrols 1 combat pet")
	meta.story_chapters_cleared.assign(["ch1_moon_alert", "ch2_bloom_mist", "ch3_forge_oath"])
	var pets_lv3: Array[String] = overlay.get_patrolling_pet_ids()
	_check(pets_lv3.size() == 3 and pets_lv3.has("fire_fox") and pets_lv3.has("thunder_bird") and pets_lv3.has("spirit_rabbit"), "A5a: Lv.3+ village patrols all 3 combat pets")
	for pid in pets_lv3:
		var frames: SpriteFrames = PET_CATALOG.get_frames(pid)
		_check(frames != null and frames.has_animation(&"walk") and frames.get_frame_texture(&"walk", 0) != null, "A5a: pet %s has real atlas walk texture" % pid)
	var bubble_txt: String = str(overlay.interact_with_pet("fire_fox"))
	_check(bubble_txt != "" and bubble_txt.contains("焰尾靈狐"), "A5a: tapping patrolling pet shows speech bubble")
	overlay.queue_free()
	await process_frame

	var hub_board_script: GDScript = load("res://scripts/ui/realm_hub_board.gd")
	var hub: Control = hub_board_script.new()
	hub.size = Vector2(420.0, 844.0)
	root.add_child(hub)
	hub.active_tab = "village"
	hub.village_sub = "quests"
	hub.refresh()
	await process_frame
	var guide_card := hub.find_child("VillageGuideCard", true, false)
	var guide_txt := _collect_label_text(guide_card)
	_check(guide_txt.contains("村莊復興") and guide_txt.contains("Lv.3／4"), "A5b: RealmHubBoard displays unified Village Reconstruction Lv.X/4")
	var ach_claim_btn := hub.find_child("AchievementClaimBtn", true, false) as Button
	_check(ach_claim_btn != null, "A3: MasteryArchiveCard shows AchievementClaimBtn when unclaimed")
	if ach_claim_btn != null:
		ach_claim_btn.pressed.emit()
		await process_frame
		_check(meta.get_unclaimed_achievement_ids().is_empty(), "A3: clicking AchievementClaimBtn claims remaining achievements")

	meta.dungeon_best_floor = 1
	hub.active_tab = "portal"
	hub.portal_sub = "dungeon"
	hub.refresh()
	await process_frame
	var tier_card := hub.find_child("AbyssTierCard", true, false)
	var prev_btn := hub.find_child("AbyssTierPrevBtn", true, false) as Button
	_check(tier_card != null and prev_btn != null and not prev_btn.disabled, "A4b: AbyssTierCard renders and enables Prev at Tier 2")
	if prev_btn != null:
		prev_btn.pressed.emit()
		await process_frame
		_check(int(meta.abyss_selected_tier) == 1, "A4b: clicking AbyssTierPrevBtn switches back to Tier 1")
	hub.queue_free()
	await process_frame

	# ------------------------------------------------------------------
	# 7. B1/B2: app-ads.txt & Native export_presets AdMob/ATT alignment
	# ------------------------------------------------------------------
	var app_ads_exists := FileAccess.file_exists("res://web/app-ads.txt")
	_check(app_ads_exists, "B1: web/app-ads.txt exists")
	if app_ads_exists:
		var ads_txt := FileAccess.get_file_as_string("res://web/app-ads.txt")
		_check(ads_txt.contains("pub-7093461193478903") and ads_txt.contains("f08c47fec0942fa0"), "B1: web/app-ads.txt matches AdMob publisher")
	var presets_txt := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(presets_txt.contains("privacy/tracking_enabled=true"), "B2: iOS export preset aligns PrivacyInfo tracking_enabled=true")
	_check(not presets_txt.contains("gradle_build/use_gradle_build=false"), "B2: Android APK preset enables Gradle build for Poing AdMob")

	if failures.is_empty():
		print("R96_DEEPENING_TEST checks=%d failures=[]" % checks)
		quit(0)
	else:
		printerr("R96_DEEPENING_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
		quit(1)


func _collect_label_text(node: Node) -> String:
	if node == null:
		return ""
	var out := ""
	if node is Label:
		out += (node as Label).text.replace("\u2060", "") + "\n"
	for c in node.get_children():
		out += _collect_label_text(c)
	return out
