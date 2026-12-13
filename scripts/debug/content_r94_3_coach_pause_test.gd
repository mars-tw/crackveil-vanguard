extends SceneTree

## R94.3 第 4 項：第一次提示卡出現時遊戲不會暫停（第三次體驗試玩 P2-2：00:02 到 00:08 計時照跑、怪物照打）。
## 新規格：第一次開遊戲那兩張提示卡出現時暫停戰鬥，按「知道了」才繼續（第二張也按完才恢復）。之後的提示照舊不暫停。
## 1. 手機直拿 390×844、橫拿 844×390、桌機 1280×720：全新存檔開局，第一張卡出現、遊戲暫停（計時不動、怪物不動），
##    戰場稍微變暗；開場的淡入照樣播完。等幾秒也不會自己換卡。
## 2. 按「知道了」→ 第二張卡，仍然暫停；再按「知道了」→ 恢復，計時繼續走，存檔記下看過。
## 3. 暫停中打開別的畫面（暫停選單）：提示卡先收起來；關掉後提示卡回來、仍然暫停。
## 4. 之後的提示照舊不暫停：第一道封隙的帶領步驟出現時遊戲照跑；第二局沒有提示卡、開局不暫停。
## 5. 自動測試環境（CV_QA_PROFILE）沒有人按「知道了」：沒打開 pause_in_tests 時照 R94 不暫停（幾十支開戰場的舊測試不會停住）；
##    這支測試把它打開，量的是玩家的遊戲（網頁、手機、桌機一律暫停）。
## 舊寫法（66eea90）：提示卡出現時遊戲照跑（R94 規格「不擋操作、不暫停」）。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}

var gm: Node
var meta: Node
var flags: GDScript
var checks := 0
var failures: Array[String] = []
var evidence := {}


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	flags = load("res://scripts/services/first_run_flags.gd")
	var guide_script: GDScript = load("res://scripts/ui/first_run_guide.gd")
	await _automation_does_not_stall(guide_script)
	guide_script.set("pause_in_tests", true)
	for row in [[Vector2i(390, 844), PHONE], [Vector2i(844, 390), PHONE], [Vector2i(1280, 720), DESKTOP]]:
		await _first_run(row[0], row[1])
	await _second_run()
	guide_script.set("pause_in_tests", false)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_3_COACH_PAUSE_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _fresh_save() -> void:
	meta.debug_use_save_path("user://r94_3_coach_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_coach_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	meta.seal_lesson_seen = false
	flags.call("reset")


func _open(size: Vector2i, hints: Dictionary) -> Dictionary:
	var device := hints.duplicate()
	if device.has("ua_phone") and bool(device.ua_phone):
		device["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(device)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94341
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	return {"view": view, "arena": arena, "guide": arena.get("first_run_guide"), "relay": gm.tactical_director.relay, "size": size}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	gm.manual_paused = false
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _enemy_positions() -> Array:
	var out := []
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") == true:
			out.append((enemy as Node2D).global_position)
	return out


func _moved(before: Array, after: Array) -> float:
	var most := 0.0
	for i in range(mini(before.size(), after.size())):
		most = maxf(most, (before[i] as Vector2).distance_to(after[i] as Vector2))
	return most


func _first_run(size: Vector2i, hints: Dictionary) -> void:
	_fresh_save()
	var ctx := await _open(size, hints)
	var label := "%dx%d" % [size.x, size.y]
	var guide: Node = ctx.guide
	var coach: Dictionary = guide.coach_probe() if guide != null and guide.has_method("coach_probe") else {}
	check(bool(coach.get("visible", false)) and str(coach.get("title", "")).contains("1/2"), "%s: the first card shows on a new save (%s)" % [label, str(coach.get("title", ""))])
	# 開局先跑 0.35 秒（戰場、按鈕、任務列排好、怪物出來）才停住。
	var waited := 0
	while not paused and waited < 120:
		await process_frame
		waited += 1
	check(paused and float(gm.elapsed_time) <= 0.5, "%s: the pause starts right after the opening (%.2f s in)" % [label, float(gm.elapsed_time)])
	await _frames(2)
	var hud_bar: Control = (ctx.arena as Node).get_node("HUD").get("tactical_hint")
	check(hud_bar != null and hud_bar.is_visible_in_tree() and str(hud_bar.get("text")).strip_edges() != "", "%s: the top bar is already drawn when the battle stops" % label)
	var start_time := float(gm.elapsed_time)
	var enemies_before := _enemy_positions()
	await _frames(150)
	var enemies_after := _enemy_positions()
	coach = guide.coach_probe()
	var row := {"elapsed_after_150_frames": snappedf(float(gm.elapsed_time) - start_time, 0.01), "paused": paused, "enemy_moved": snappedf(_moved(enemies_before, enemies_after), 0.1), "owners": gm.system_pause_owners.keys()}
	check(paused and is_equal_approx(float(gm.elapsed_time), start_time), "%s: the first card pauses the battle (clock %.2f → %.2f s)" % [label, start_time, float(gm.elapsed_time)])
	check(_moved(enemies_before, enemies_after) < 0.5, "%s: enemies stand still while the card is up (moved %.1f)" % [label, _moved(enemies_before, enemies_after)])
	check(bool(coach.get("visible", false)) and str(coach.get("title", "")).contains("1/2"), "%s: the card waits for 知道了 instead of moving on by itself (%s)" % [label, str(coach.get("title", ""))])
	var dim: Control = guide.get("coach_dim")
	check(dim != null and dim.is_visible_in_tree(), "%s: the battlefield dims a little while paused" % label)
	var fade: Node = (ctx.arena as Node).get_node_or_null("EntryFadeLayer")
	check(fade == null, "%s: the entry fade still plays out while the card pauses the game" % label)
	check((coach.button as Rect2).size.y >= 44.0, "%s: the 知道了 button is at least 44 px tall" % label)
	check(not bool(guide.root.visible), "%s: the full-screen guide stays closed" % label)
	# 暫停中打開暫停選單：提示卡收起來，關掉後回來
	gm.set_manual_pause(true)
	await _frames(3)
	var hidden: bool = not bool(guide.coach_probe().get("visible", true))
	gm.set_manual_pause(false)
	await _frames(3)
	check(hidden and bool(guide.coach_probe().get("visible", false)), "%s: the pause menu hides the card and it comes back after" % label)
	check(paused, "%s: closing the pause menu leaves the card's pause on" % label)
	# 知道了 → 第二張，仍暫停
	guide.coach_button.pressed.emit()
	await _frames(30)
	coach = guide.coach_probe()
	check(str(coach.get("title", "")).contains("2/2") and bool(coach.get("visible", false)), "%s: 知道了 shows the second card (%s)" % [label, str(coach.get("title", ""))])
	check(paused and is_equal_approx(float(gm.elapsed_time), start_time), "%s: the second card keeps the battle paused" % label)
	# 知道了 → 恢復
	guide.coach_button.pressed.emit()
	await _frames(30)
	coach = guide.coach_probe()
	row["elapsed_after_resume"] = snappedf(float(gm.elapsed_time) - start_time, 0.01)
	check(not bool(coach.get("visible", true)) and not paused, "%s: the second 知道了 resumes the battle" % label)
	check(float(gm.elapsed_time) > start_time + 0.2, "%s: the clock runs again (%.2f s)" % [label, float(gm.elapsed_time) - start_time])
	check(bool(flags.call("stored", "coach_cards")), "%s: the cards are saved as seen" % label)
	check(dim == null or not dim.is_visible_in_tree(), "%s: the dim goes away" % label)
	# 之後的提示照舊不暫停：第一道封隙的帶領
	gm.elapsed_time = 10.5
	await _frames(6)
	var relay: Node = ctx.relay
	var guided: bool = relay.has_method("guide_active") and bool(relay.guide_active())
	var t_guide := float(gm.elapsed_time)
	await _frames(20)
	row["guide_step_runs"] = snappedf(float(gm.elapsed_time) - t_guide, 0.01)
	check(guided and not paused and float(gm.elapsed_time) > t_guide + 0.2, "%s: the first-seal guide does not pause (guided %s, +%.2f s)" % [label, str(guided), float(gm.elapsed_time) - t_guide])
	evidence[label] = row
	await _close(ctx)


# 5. 自動測試環境預設不暫停（舊測試不會停住）
func _automation_does_not_stall(guide_script: GDScript) -> void:
	check(guide_script.has_method("coach_pauses_game"), "first_run_guide.gd says whether the cards pause (coach_pauses_game)")
	if not guide_script.has_method("coach_pauses_game"):
		return
	guide_script.set("pause_in_tests", false)
	check(not bool(guide_script.call("coach_pauses_game")), "automated tests (CV_QA_PROFILE) keep R94's non-pausing cards unless they opt in")
	guide_script.set("pause_in_tests", true)
	check(bool(guide_script.call("coach_pauses_game")), "a test can opt in to the players' pausing cards")
	guide_script.set("pause_in_tests", false)
	_fresh_save()
	var ctx := await _open(Vector2i(390, 844), PHONE)
	var start_time := float(gm.elapsed_time)
	await _frames(20)
	check(bool(ctx.guide.coach_probe().get("visible", false)) and not paused and float(gm.elapsed_time) > start_time + 0.2, "automated run: the card shows and the battle runs (+%.2f s)" % (float(gm.elapsed_time) - start_time))
	await _close(ctx)


func _second_run() -> void:
	# 上一局已看過：同一份存檔再開一局
	var ctx := await _open(Vector2i(390, 844), PHONE)
	var guide: Node = ctx.guide
	var start_time := float(gm.elapsed_time)
	await _frames(20)
	check(not bool(guide.coach_probe().get("visible", false)), "second run: no coach cards again")
	check(not paused and float(gm.elapsed_time) > start_time + 0.2, "second run: the battle starts right away (+%.2f s)" % (float(gm.elapsed_time) - start_time))
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_COACH_PAUSE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_COACH_PAUSE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
