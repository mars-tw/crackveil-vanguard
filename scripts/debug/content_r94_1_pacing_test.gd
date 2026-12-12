extends SceneTree

## R94.1 P1：節奏。
## 1. 一分鐘後升級太密（體驗試玩手 034：2:36 已選 14 次卡，1 分鐘後約每 10 秒一次）：
##    經驗折扣延長：0～60 秒 0.35（照 R94），60～180 秒 0.35→0.45，180～360 秒 0.45→全額。
##    新存檔照實機比例打到 180 秒：60～180 秒升級 4～7 次、平均間隔 18～32 秒（目標約 20～25 秒；試玩機器人比真人
##    慢一些：舊寫法同一局機器人 60～180 秒升 8 次、平均 15.5 秒，真人約 9.6 秒）。前 60 秒仍不超過 4 次。
## 2. 升級卡跳出時不要剛好點成選卡（手 029→030）：卡片出現後 0.5 秒內的點擊不算；卡片出現時還按著的手指放開也不算；
##    之後照常點選。
## 3. 最終頭目太弱、8～17 秒就倒（手 089→090；平 024→025）：血量照隊伍實際強度＝出現前 60 秒隊伍每秒傷害 × 60 秒，
##    最少 1.5 倍關卡頭目血量，封隙削弱照舊。用不同等級與隊伍（模擬量到的每秒傷害）算出血量範圍，
##    再用同一局 185 秒的隊伍真的打一次，45～90 秒打倒。
## 舊寫法（679ee30）：60～120 秒就回到全額經驗；升級卡一出現就能點；最終頭目固定 3 倍血（5400）。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const FINALE_PATH := "res://scripts/services/stage_finale.gd"
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
# 模擬量到的隊伍（docs/OPTIM_PLAN_R94_1.md）：等級、隊員數、出現前 60 秒每秒傷害。
const TEAMS := [
	{"name": "3 分鐘・Lv.8・8 人（新存檔）", "dps": 602.0},
	{"name": "8 分鐘・Lv.26・4 人（等級帶進來、隊員少）", "dps": 434.0},
	{"name": "8 分鐘・Lv.22・8 人（帶 Lv.17 進來）", "dps": 745.0},
	{"name": "8 分鐘・Lv.19・9 人（新存檔）", "dps": 845.0},
	{"name": "8 分鐘・Lv.20・8 人（新存檔）", "dps": 899.0},
	{"name": "8 分鐘・Lv.22・9 人（新存檔）", "dps": 1076.0},
]

var gm: Node
var meta: Node
var finale: GDScript
var checks := 0
var failures: Array[String] = []
var evidence := {}
var level_times: Array[float] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1500.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	finale = load(FINALE_PATH)
	gm.level_flash_requested.connect(func() -> void: level_times.append(float(gm.elapsed_time)))
	_xp_schedule()
	_boss_table()
	await _tap_guard()
	await _boss_spawn_uses_team()
	await _played_run()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_1_PACING_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


# 1. 經驗折扣表
func _xp_schedule() -> void:
	var rates := {}
	for t in [30.0, 59.0, 90.0, 120.0, 150.0, 180.0, 240.0, 300.0, 360.0, 420.0]:
		rates[str(t)] = snappedf(float(gm.opening_xp_rate(t)), 0.001)
	evidence["xp_rate"] = rates
	check(is_equal_approx(float(gm.opening_xp_rate(30.0)), 0.35), "the first minute keeps the R94 0.35 rate")
	for t in [90.0, 120.0, 150.0, 179.0]:
		var rate := float(gm.opening_xp_rate(t))
		check(rate >= 0.35 and rate <= 0.46, "minutes 1-3 gain XP at 0.35-0.45 (%.0f s: %.2f)" % [t, rate])
	check(float(gm.opening_xp_rate(240.0)) < 1.0 and float(gm.opening_xp_rate(240.0)) > float(gm.opening_xp_rate(180.0)), "after 3 min the rate climbs back gradually, no sudden jump (%.2f at 240 s)" % float(gm.opening_xp_rate(240.0)))
	check(is_equal_approx(float(gm.opening_xp_rate(360.0)), 1.0) and is_equal_approx(float(gm.opening_xp_rate(500.0)), 1.0), "full XP from 6 min on")
	var previous := float(gm.opening_xp_rate(0.0))
	var smooth := true
	var t2 := 0.0
	while t2 <= 400.0:
		var rate2 := float(gm.opening_xp_rate(t2))
		if rate2 + 0.0001 < previous or rate2 - previous > 0.02:
			smooth = false
		previous = rate2
		t2 += 1.0
	check(smooth, "the XP rate never drops and never jumps more than 0.02 per second")


# 3a. 不同隊伍的最終頭目血量範圍
func _boss_table() -> void:
	check(finale != null and finale.has_method("final_boss_hp"), "stage_finale.gd sizes the final boss by team strength (final_boss_hp)")
	if finale == null or not finale.has_method("final_boss_hp"):
		return
	var base := 1800.0
	var rows := []
	for team in TEAMS:
		var hp := float(finale.final_boss_hp("moon", 0, float(team.dps)))
		var seconds := hp / float(team.dps)
		rows.append({"team": team.name, "dps": team.dps, "hp": roundi(hp), "seconds": snappedf(seconds, 0.1)})
		check(seconds >= 45.0 and seconds <= 90.0, "%s: %.0f HP takes %.0f s at the team's %.0f DPS (45-90)" % [team.name, hp, seconds, float(team.dps)])
	evidence["boss_table"] = rows
	var strong := float(finale.final_boss_hp("moon", 0, 1076.0))
	var weak := float(finale.final_boss_hp("moon", 0, 434.0))
	check(strong > weak * 2.0, "a stronger team meets a tougher final boss (%.0f vs %.0f)" % [strong, weak])
	check(is_equal_approx(float(finale.final_boss_hp("moon", 2, 745.0)), float(finale.final_boss_hp("moon", 0, 745.0)) * 0.7), "two seals still weaken it by 30%")
	check(is_equal_approx(float(finale.final_boss_hp("moon", 0, -1.0)), base * 3.0), "without a damage record it keeps R94's 3× stage boss HP")
	check(float(finale.final_boss_hp("moon", 0, 5.0)) >= base * 1.5 - 0.5, "a near-idle team still meets at least 1.5× the stage boss")
	check(float(finale.final_boss_hp("forge", 0, 900.0)) >= 6800.0 * 1.5, "later stages keep their own floor")
	# 開打後校正：照真的打在頭目身上的速度，把剩下的血量調成在 55 秒（× 封隙保留比例）左右打完，倍率 0.5～1.6。
	check(finale.has_method("final_boss_recal_factor"), "the final boss re-sizes itself from the damage it really takes")
	if finale.has_method("final_boss_recal_factor"):
		var slow := float(finale.final_boss_recal_factor(3000.0, 12.0, 12.0, 30000.0, 0))
		var fast := float(finale.final_boss_recal_factor(12000.0, 12.0, 12.0, 20000.0, 0))
		var gated := float(finale.final_boss_recal_factor(3000.0, 12.0, 12.0, 30000.0, 0, true))
		evidence["recal"] = {"slow": snappedf(slow, 0.001), "fast": snappedf(fast, 0.001), "gated": gated}
		# 每秒 250：剩 30000 要 120 秒 → 縮到剩 43 秒的量（0.5 倍封頂）；每秒 1000：剩 20000 只要 20 秒 → 放大（1.6 倍封頂）
		check(slow >= 0.5 and slow < 1.0 and is_equal_approx(slow, maxf(0.5, 250.0 * 43.0 / 30000.0)), "a slower fight than planned shrinks the remaining HP (%.3f)" % slow)
		check(fast > 1.0 and fast <= 1.6, "a faster fight than planned grows the remaining HP (%.3f)" % fast)
		check(is_equal_approx(gated, 1.0), "while a half-HP or last-12% gate holds the HP, it never shrinks")
		check(is_equal_approx(float(finale.final_boss_recal_factor(0.0, 12.0, 12.0, 30000.0, 0)), 1.0), "no damage yet (the boss is still walking in): no change")
		var three := float(finale.final_boss_recal_factor(6000.0, 12.0, 12.0, 20000.0, 3))
		var none := float(finale.final_boss_recal_factor(6000.0, 12.0, 12.0, 20000.0, 0))
		check(three < none, "with three seals the target time is shorter, so the seals still weaken it (%.3f < %.3f)" % [three, none])


# 2. 升級卡防誤觸（真的觸控事件，視窗座標）
func _tap_guard() -> void:
	TUNING.set_device_hints_override_for_tests(PHONE)
	var old_mode := root.content_scale_mode
	var old_size := root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(390, 844)
	await _frames(3)
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	root.add_child(screen)
	await _frames(2)
	var picked: Array = []
	screen.upgrade_selected.connect(func(upgrade: Dictionary) -> void: picked.append(str(upgrade.get("id", ""))))
	var options := [{"id": "a", "name": "測試甲", "description": "x"}, {"id": "b", "name": "測試乙", "description": "y"}, {"id": "c", "name": "測試丙", "description": "z"}]
	# 卡片一出現就點（玩家本來要點陣形鈕）
	screen.show_options(options)
	await _frames(2)
	await _tap(screen.option_buttons[2])
	check(picked.is_empty() and screen.root.visible, "a tap right as the cards appear does not pick a card (%s)" % str(picked))
	# 卡片出現前就按著的手指，過了時間才放開也不算
	_touch(0, true, _window_point(screen.option_buttons[1]))
	await _frames(1)
	screen.show_options(options)
	await _wait_real(0.7)
	_touch(0, false, _window_point(screen.option_buttons[1]))
	await _frames(3)
	check(picked.is_empty(), "a finger already down when the cards appear does not pick on release (%s)" % str(picked))
	# 等一下再點：照常選到
	await _wait_real(0.7)
	await _tap(screen.option_buttons[0])
	check(picked == ["a"], "after the short guard a tap picks the card as usual (%s)" % str(picked))
	screen.queue_free()
	await _frames(2)
	root.content_scale_mode = old_mode
	root.size = old_size
	await _frames(2)


func _wait_real(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		OS.delay_msec(10)


func _window_point(control: Control) -> Vector2:
	return root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))


func _touch(index: int, down: bool, point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = point
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _tap(control: Control) -> void:
	var spot := _window_point(control)
	_touch(0, true, spot)
	await _frames(2)
	_touch(0, false, spot)
	await _frames(3)


func _open(seed_value: int) -> Dictionary:
	var hints := PHONE.duplicate()
	hints["mobile_os"] = true
	hints["native_form_factor"] = "phone"
	hints["native_ui_size"] = Vector2(390, 844)
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = Vector2i(1280, 2770)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	gm.auto_upgrade_enabled = true
	return {"view": view, "arena": arena, "spawner": arena.get_node("EnemySpawner")}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _new_save() -> void:
	meta.debug_use_save_path("user://r94_1_pacing_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_1_pacing_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true


# 3b. 出現時用的是隊伍最近 60 秒的每秒傷害
func _boss_spawn_uses_team() -> void:
	_new_save()
	var ctx := await _open(94161)
	var spawner: Node = ctx.spawner
	spawner.set_process(false)
	# 模擬：隊伍 60 秒打了 36000（每秒 600）
	gm.elapsed_time = 400.0
	gm.captain_damage_total = 10000.0
	gm.member_damage_total = 10000.0
	if gm.has_method("_sample_squad_damage"):
		gm.squad_damage_samples.clear()
		gm.set("_squad_sample_at", -INF)
		gm._sample_squad_damage()
	gm.elapsed_time = 460.0
	gm.captain_damage_total = 20000.0
	gm.member_damage_total = 36000.0
	gm.boss_spawned = true
	gm.boss_killed = true
	spawner.set("boss_spawned", true)
	var dps: float = float(gm.recent_squad_dps()) if gm.has_method("recent_squad_dps") else -1.0
	check(absf(dps - 600.0) < 1.0, "the squad's recent damage rate is measured (%.1f per second)" % dps)
	var boss: Node = spawner.call("_spawn_final_boss")
	check(boss != null, "the final boss spawns")
	if boss != null:
		var expected: float = float(finale.final_boss_hp("moon", 0, 600.0)) if finale.has_method("final_boss_hp") else 33000.0
		evidence["spawn_600dps_hp"] = float(boss.get("max_hp"))
		check(absf(float(boss.get("max_hp")) - expected) < 1.0 and float(boss.get("max_hp")) > 5400.0 * 3.0, "a 600-DPS team meets a %.0f HP final boss (got %.0f; R94 was 5400)" % [expected, float(boss.get("max_hp"))])
	await _close(ctx)


# 1 + 3c. 新存檔照實機比例打到 180 秒（數升級），再叫出最終頭目真的打一次
func _played_run() -> void:
	_new_save()
	var ctx := await _open(94303)
	var arena: Node = ctx.arena
	var spawner: Node = ctx.spawner
	gm.set_auto_battle(true, false)
	level_times.clear()
	var guard := 0
	while gm.elapsed_time < 185.0 and guard < 40000 and gm.game_running:
		guard += 1
		gm.set_touch_move_vector(Vector2.RIGHT.rotated(float(gm.elapsed_time) * 0.35) * 0.8)
		await process_frame
		if gm.waiting_for_shop:
			arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		if paused and not gm.waiting_for_shop:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
	var first := level_times.filter(func(t: float) -> bool: return t <= 60.0)
	var window := level_times.filter(func(t: float) -> bool: return t > 60.0 and t <= 180.0)
	var gaps := PackedFloat64Array()
	var previous: float = first[first.size() - 1] if not first.is_empty() else 60.0
	for t in window:
		gaps.append(float(t) - previous)
		previous = float(t)
	var mean := 0.0
	for gap in gaps:
		mean += gap
	mean = mean / float(gaps.size()) if not gaps.is_empty() else 999.0
	evidence["level_times"] = level_times.map(func(t: float) -> float: return snappedf(t, 0.1))
	evidence["levels_60_180"] = window.size()
	evidence["mean_gap_60_180"] = snappedf(mean, 0.1)
	check(gm.elapsed_time >= 180.0, "the run reached 3 minutes (%.0f s)" % gm.elapsed_time)
	check(first.size() <= 4, "at most 4 level-ups in the first minute (%d)" % first.size())
	check(window.size() >= 4 and window.size() <= 7, "minutes 1-3: 4-7 level-ups (%d at %s)" % [window.size(), str(window)])
	check(mean >= 18.0 and mean <= 32.0, "minutes 1-3: a level-up about every 20-25 s (mean %.1f s)" % mean)
	# 3c. 叫出最終頭目，機器人靠近打，量擊倒秒數
	var dps: float = float(gm.recent_squad_dps()) if gm.has_method("recent_squad_dps") else -1.0
	gm.boss_spawned = true
	gm.boss_killed = true
	gm.boss_active = false
	spawner.set("boss_spawned", true)
	var boss: Node = spawner.call("_spawn_final_boss")
	check(boss != null, "the final boss can be called at 3 minutes")
	if boss == null:
		await _close(ctx)
		return
	var start := float(gm.elapsed_time)
	evidence["fight"] = {"dps_before": snappedf(dps, 0.1), "hp": float(boss.get("max_hp")), "level": int(gm.level), "members": gm.squad_manager.get_members().size()}
	guard = 0
	while guard < 40000 and gm.game_running and is_instance_valid(boss) and boss.get("is_active") == true and float(boss.get("hp")) > 0.0 and gm.elapsed_time < start + 150.0:
		guard += 1
		var offset: Vector2 = (boss as Node2D).global_position - gm.player.global_position
		gm.set_touch_move_vector(offset.normalized() * 0.8 if offset.length() > 170.0 else offset.normalized().orthogonal() * 0.6)
		await process_frame
		if gm.waiting_for_shop:
			arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		if paused and not gm.waiting_for_shop:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
	var seconds := float(gm.elapsed_time) - start
	var killed: bool = bool(gm.get("final_boss_killed")) or gm.stage_victory_pending or not is_instance_valid(boss) or float(boss.get("hp")) <= 0.0
	evidence["fight"]["seconds"] = snappedf(seconds, 0.1)
	evidence["fight"]["killed"] = killed
	check(killed and seconds >= 45.0 and seconds <= 90.0, "the 3-minute team beats its final boss in 45-90 s (%.1f s, killed %s, %.0f HP)" % [seconds, str(killed), float(boss.get("max_hp")) if is_instance_valid(boss) else -1.0])
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_PACING_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_PACING_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
