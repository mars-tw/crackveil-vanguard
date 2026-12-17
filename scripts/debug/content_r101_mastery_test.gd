extends SceneTree

var failures := []
var checks := 0


func check(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failures.append(note)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("CV_QA_PROFILE") != "r100_paths":
		quit(2)
		return
	var meta = root.get_node("MetaProgress")
	var gm = root.get_node("GameManager")
	meta.debug_use_save_path("user://mastery.cfg", true)
	gm.campaign_save_path = "user://mastery_campaign.cfg"
	var book = load("res://scripts/services/path_mastery.gd")
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "landscape sensor")
	check(book.points(meta.mastery.pieces) == 2, "new player")
	check(not meta.change_mastery(0, 2), "no skip")
	check(not meta.change_mastery(-1, 1), "no negative branch")
	check(meta.award_legend("none").is_empty(), "unknown boss")
	check(not meta.equip_legend(2), "empty set")
	check(meta.change_mastery(0, 1) and meta.change_mastery(1, 1), "hybrid")
	check(not meta.change_mastery(0, 2), "cannot overspend")
	check(meta.change_mastery(0, 0, true), "free refund")
	var seen := {}
	for stage in book.STAGES.get_stages():
		var key: String = stage.id
		check(book.DROPS.has(key) and not seen.has(book.DROPS[key][1]), "distinct " + key)
		seen[book.DROPS[key][1]] = true
		check(meta.award_legend(key).contains(book.DROPS[key][1]), "award " + key)
		check(meta.mastery.pieces[key] == 1, "tier one " + key)
	check(seen.size() == 10, "ten unique rewards")
	for i in 3:
		check(meta.equip_legend(i), "set available")
		check(book.loadout(meta.mastery, "captain").pieces == 3, "three piece bonus")
	check(meta.equip_legend(0), "equip moon")
	for i in 4:
		meta.award_legend("moon")
	check(meta.mastery.pieces.moon == 3, "repeat cap")
	for role in book.ROLES:
		check(meta.select_captain_path(role), "switch " + role)
		for n in [1,2,3]:
			check(meta.change_mastery(0, n), "branch A")
		for n in [1,2]:
			check(meta.change_mastery(1, n), "branch B")
		check(not meta.change_mastery(1, 3), "five max")
	check(meta.select_captain_path("necromancer"), "return to summoner")
	meta.load_progress()
	check(meta.mastery.ranks.necromancer == [3, 2] and meta.mastery.ranks.storm == [3, 2], "independent persistence")
	check(meta.mastery.pieces.size() == 10 and meta.mastery.set_id == 0, "gear persists")
	check(gm._start_stage("moon", "campaign"), "start")
	for i in 400:
		await process_frame
		if current_scene and current_scene.has_node("CaptainPath"):
			break
	var path = current_scene.get_node("CaptainPath")
	var loot = current_scene.get_node("LootDirector")
	check(path.shades.size() == 3, "three initial spirits")
	loot.collect_item(loot.roll_drop(false, true, 3))
	check(path.shades.size() == 5, "five spirits")
	check(path._scale() > 1.15, "moon synergy")
	check(path.shades[2].get_child(0).index == 4, "general")
	for unit in path.shades:
		check(unit.sprite_frames.get_frame_count("attack") == 6, "six attack phases")
	gm.save_active_run_snapshot()
	check(not meta.change_mastery(0, 0, true) and not meta.equip_legend(1), "no mid-run changes")
	check(gm.resume_saved_run(), "resume")
	for n in 400:
		await process_frame
		if current_scene and current_scene.has_node("CaptainPath") and current_scene.get_node("CaptainPath") != path:
			break
	var resumed = current_scene.get_node("CaptainPath")
	check(resumed.shades.size() == 5 and resumed.ranks == [3, 2], "restore five")
	gm.selected_stage_id = "garden"
	gm.final_boss_killed = true
	gm.boss_killed = true
	gm.try_complete_campaign_victory()
	gm.try_complete_campaign_victory()
	check(meta.mastery.pieces.garden == 2, "one award per actual win")
	print("R101 MASTERY checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
