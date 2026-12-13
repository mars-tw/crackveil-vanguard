extends SceneTree

## R94.3 第 5 項：升級間隔再微調（第三次體驗試玩：1～3 分鐘約每 17 秒升一級，目標 20 秒左右）。
## 收入模型：照 R94.2 測試的試玩機器人每秒經驗表，乘上 HUMAN_SPEED 換成真人速度。R94.2 用 1.2；這裡照第三次試玩的
## 實測校正成 2.0：用 R94.2 的曲線算出的升級時間是 64、80、98、116、133、150、168 秒，試玩記錄是 66、80、101、118、
## 135、150、168 秒（差 0～3 秒）。
## 1. 新存檔（Lv.1）：1～3 分鐘平均每 19～22 秒升一級（舊寫法 17.2 秒）；前 60 秒照舊（第一次升級 30 秒內、不超過 4 次）。
## 2. 帶等級開局（Lv.16／25／31，R94.2 剛修好）不能變差：第一次升級 30 秒內，1～3 分鐘平均也在 19～22 秒，
##    次數和 Lv.1 差不到 1 次，每一次和 Lv.1 差不到 5 秒。
## 3. 用 R94.2 原本的收入模型（×1.2）也還在 R94.2 的範圍（17～25 秒），帶等級的局也是。
## 4. 後面不被拖慢：3～6 分鐘平均 17～23 秒；8 分鐘時的升級次數不比舊寫法少超過 1 次（舊寫法 22 次）。
## 5. 本局前 4 級的經驗需求不變（120、180、240、300）。
## 舊寫法（66eea90）：1～3 分鐘平均 17.2 秒。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone", "native_ui_size": Vector2(390, 844)}
const START_LEVELS: Array[int] = [1, 16, 25, 31]
const BOT_XP_PER_SECOND: Array[float] = [6.0, 3.0, 22.0, 27.0, 26.0, 26.0, 28.0, 30.0, 32.0, 34.0, 34.0, 36.0, 38.0, 40.0, 42.0, 44.0, 46.0, 48.0, 50.0]
const HUMAN_SPEED := 2.0
const R94_2_SPEED := 1.2
const OLD_LEVELS_8_MIN := 22

var gm: Node
var meta: Node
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
	gm.level_flash_requested.connect(func() -> void: level_times.append(float(gm.elapsed_time)))
	_requirements()
	var human := await _same_income(HUMAN_SPEED, 180.0)
	evidence["human_2_0"] = human
	var base: Dictionary = human[1]
	for level in START_LEVELS:
		var row: Dictionary = human[level]
		check(float(row.first) <= 30.0, "Lv.%d start: first level-up card within 30 s (%.1f s)" % [level, float(row.first)])
		check(int(row.first_minute) <= 4, "Lv.%d start: at most 4 level-ups in the first minute (%d)" % [level, int(row.first_minute)])
		check(float(row.mean_60_180) >= 19.0 and float(row.mean_60_180) <= 22.0, "Lv.%d start: minutes 1-3 level up about every 20 s (19-22; mean %.1f s, %s)" % [level, float(row.mean_60_180), str(row.gaps)])
		check(absi(int(row.count) - int(base.count)) <= 1, "Lv.%d start: %d level-ups in 3 min, like a new save's %d" % [level, int(row.count), int(base.count)])
		var matched := true
		for i in range(mini((row.times as Array).size(), (base.times as Array).size())):
			if absf(float(row.times[i]) - float(base.times[i])) > 5.0:
				matched = false
		check(matched, "Lv.%d start: each level-up comes within 5 s of the new save's (%s vs %s)" % [level, str(row.times), str(base.times)])
	var r94_2 := await _same_income(R94_2_SPEED, 180.0)
	evidence["r94_2_model_1_2"] = r94_2
	for level in START_LEVELS:
		var row: Dictionary = r94_2[level]
		check(float(row.first) <= 30.0 and float(row.mean_60_180) >= 17.0 and float(row.mean_60_180) <= 25.0, "R94.2 model, Lv.%d start: still inside R94.2's range (first %.1f s, mean %.1f s)" % [level, float(row.first), float(row.mean_60_180)])
	var long := await _same_income(HUMAN_SPEED, 480.0, [1])
	evidence["eight_minutes"] = long
	var row8: Dictionary = long[1]
	check(float(row8.mean_180_360) >= 17.0 and float(row8.mean_180_360) <= 23.0, "minutes 3-6 stay about 20 s too (mean %.1f s)" % float(row8.mean_180_360))
	check(int(row8.count) >= OLD_LEVELS_8_MIN - 1, "by 8 min the run is not held back (%d level-ups; R94.2 curve %d)" % [int(row8.count), OLD_LEVELS_8_MIN])
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_3_LEVEL_INTERVAL_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _requirements() -> void:
	var table := []
	for step in range(1, 21):
		table.append(int(gm.required_xp_for_level(step)))
	evidence["requirements"] = table
	check(table.slice(0, 4) == [120, 180, 240, 300], "the first four in-run levels need the same XP as before (%s)" % str(table.slice(0, 4)))
	var rising := true
	for i in range(1, table.size()):
		if int(table[i]) <= int(table[i - 1]):
			rising = false
	check(rising, "each level needs more XP than the one before (%s)" % str(table))


func _new_save(level: int) -> void:
	meta.debug_use_save_path("user://r94_3_interval_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_interval_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	meta.set("persistent_hero_level", level)
	meta.set("persistent_hero_xp", 0)
	meta.set("persistent_hero_xp_required", int(gm.required_xp_for_level(level)))


func _open(seed_value: int) -> Dictionary:
	TUNING.set_device_hints_override_for_tests(PHONE)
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
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	gm.next_shop_time = 1.0e9
	return {"view": view, "arena": arena}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.auto_upgrade_enabled = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(3)


func _mean_gap(times: Array[float], lo: float, hi: float) -> Dictionary:
	var before := times.filter(func(t: float) -> bool: return t <= lo)
	var window := times.filter(func(t: float) -> bool: return t > lo and t <= hi)
	var previous: float = before[before.size() - 1] if not before.is_empty() else lo
	var gaps: Array[float] = []
	for t in window:
		gaps.append(float(t) - previous)
		previous = float(t)
	var mean := 999.0
	if not gaps.is_empty():
		mean = 0.0
		for gap in gaps:
			mean += gap
		mean /= float(gaps.size())
	return {"mean": snappedf(mean, 0.1), "gaps": gaps.map(func(g: float) -> float: return snappedf(g, 0.1))}


# 同樣的經驗收入（每 0.5 秒照表加經驗），回傳每個開局等級的升級時間。
func _same_income(speed: float, seconds: float, levels: Array[int] = START_LEVELS) -> Dictionary:
	var rows := {}
	for level in levels:
		_new_save(level)
		var ctx := await _open(94351)
		level_times.clear()
		var t := 0.0
		var owed := 0.0
		while t < seconds:
			gm.elapsed_time = t
			owed += BOT_XP_PER_SECOND[mini(int(t / 10.0), BOT_XP_PER_SECOND.size() - 1)] * speed * 0.5
			var whole := int(floor(owed))
			owed -= float(whole)
			if whole > 0:
				gm.add_xp(whole)
			if gm.waiting_for_upgrade:
				gm.waiting_for_upgrade = false
				gm.system_pause_owners.clear()
				paused = false
			t += 0.5
		var one := _mean_gap(level_times, 60.0, 180.0)
		var later := _mean_gap(level_times, 180.0, 360.0)
		rows[level] = {
			"times": level_times.map(func(v: float) -> float: return snappedf(v, 0.1)),
			"count": level_times.filter(func(v: float) -> bool: return v <= 180.0).size() if seconds <= 180.0 else level_times.size(),
			"first": level_times[0] if not level_times.is_empty() else 999.0,
			"first_minute": level_times.filter(func(v: float) -> bool: return v <= 60.0).size(),
			"mean_60_180": one.mean, "gaps": one.gaps, "mean_180_360": later.mean,
		}
		await _close(ctx)
	return rows


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_LEVEL_INTERVAL_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_LEVEL_INTERVAL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
