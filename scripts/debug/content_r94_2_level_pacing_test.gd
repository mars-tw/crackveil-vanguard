extends SceneTree

## R94.2 P1-A：帶等級進下一局後幾乎不升級，隊伍長不大（第三次體驗試玩手 169、173：Lv.25 打第 2 關，
## 2 分 49 秒一張升級卡都沒有，只有 3 人；第三局 Lv.16 也是 3 人撐到約 4 分半）。
## 原因：升級要的經驗照「等級」算（Lv.16 一級 1240、Lv.25 一級九千多），又疊上 R94／R94.1 開局經驗打折
## （0～60 秒 ×0.35、60～180 秒 ×0.35～0.45），新存檔一級只要 120～480。
## 修法：照「本局已升了幾級」算（GameManager.run_level_step()），跨局等級只留血量成長（A2）。
## 帶等級開局時第一次升級至少先有 1/4 條經驗（CARRY_HEAD_START），不會比新存檔第一局慢。
## 1. 同樣的經驗收入（照試玩機器人量到的每秒經驗，再乘 1.2 換成真人速度），開局 Lv.1／16／25／31：
##    升級次數、時間點和 Lv.1 相近；第一次升級 30 秒內；1～3 分鐘平均每 17～25 秒一次。
## 2. 真的打（第 1 關、同一個種子、機器人繞圈、自動挑卡）：Lv.25 開局 30 秒內第一次升級，
##    1～3 分鐘平均間隔和新存檔相近，3 分鐘時隊伍人數和新存檔相近；血量仍照等級成長。
## 3. 上次經驗條的進度照比例帶過來；繼續上次戰鬥的存檔記得本局開局等級。
## 舊寫法（ded164b）：Lv.16 開局 180 秒只升 0～1 級，Lv.25 一次都沒有，3 分鐘 3 人。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone", "native_ui_size": Vector2(390, 844)}
const START_LEVELS: Array[int] = [1, 16, 25, 31]
# 每 10 秒一格的原始經驗／秒：新存檔試玩機器人第 1 關量到的（docs/OPTIM_PLAN_R94_2.md），× 1.2 換成真人。
const BOT_XP_PER_SECOND: Array[float] = [6.0, 3.0, 22.0, 27.0, 26.0, 26.0, 28.0, 30.0, 32.0, 34.0, 34.0, 36.0, 38.0, 40.0, 42.0, 44.0, 46.0, 48.0, 50.0]
const HUMAN_SPEED := 1.2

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
	await _same_income()
	await _carry_and_resume()
	await _played_runs()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_2_LEVEL_PACING_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _new_save(level: int, carried_xp: int = 0, carried_required: int = -1) -> void:
	meta.debug_use_save_path("user://r94_2_level_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_level_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	meta.set("persistent_hero_level", level)
	meta.set("persistent_hero_xp", carried_xp)
	# 舊版存下來的是「照等級算」的需求（Lv.16 是 1240）。
	meta.set("persistent_hero_xp_required", carried_required if carried_required > 0 else int(gm.required_xp_for_level(level)))


func _open(seed_value: int, spawner_on: bool) -> Dictionary:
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
	if not spawner_on:
		arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	return {"view": view, "arena": arena}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.auto_upgrade_enabled = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(3)


func _gaps(times: Array[float]) -> Dictionary:
	var first := times.filter(func(t: float) -> bool: return t <= 60.0)
	var window := times.filter(func(t: float) -> bool: return t > 60.0 and t <= 180.0)
	var previous: float = first[first.size() - 1] if not first.is_empty() else 60.0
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
	return {"window": window.size(), "mean": mean, "gaps": gaps.map(func(g: float) -> float: return snappedf(g, 0.1))}


# 1. 同樣的經驗收入
func _same_income() -> void:
	var rows := {}
	for level in START_LEVELS:
		_new_save(level)
		var ctx := await _open(94211, false)
		level_times.clear()
		var t := 0.0
		var owed := 0.0
		while t < 180.0:
			gm.elapsed_time = t
			owed += BOT_XP_PER_SECOND[mini(int(t / 10.0), BOT_XP_PER_SECOND.size() - 1)] * HUMAN_SPEED * 0.5
			var whole := int(floor(owed))
			owed -= float(whole)
			if whole > 0:
				gm.add_xp(whole)
			if gm.waiting_for_upgrade:
				gm.waiting_for_upgrade = false
				gm.system_pause_owners.clear()
				paused = false
			t += 0.5
		var stats := _gaps(level_times)
		rows[level] = {"times": level_times.map(func(v: float) -> float: return snappedf(v, 0.1)), "count": level_times.size(), "first": level_times[0] if not level_times.is_empty() else 999.0, "mean_60_180": snappedf(float(stats.mean), 0.1), "gaps": stats.gaps, "end_level": int(gm.level)}
		await _close(ctx)
	evidence["same_income"] = rows
	var base: Dictionary = rows[1]
	for level in START_LEVELS:
		var row: Dictionary = rows[level]
		check(float(row.first) <= 30.0, "Lv.%d start: first level-up card within 30 s (%.1f s)" % [level, float(row.first)])
		check(float(row.mean_60_180) >= 17.0 and float(row.mean_60_180) <= 25.0, "Lv.%d start: minutes 1-3 level up about every 17-25 s (mean %.1f s, %s)" % [level, float(row.mean_60_180), str(row.gaps)])
		check(absi(int(row.count) - int(base.count)) <= 1, "Lv.%d start: %d level-ups in 3 min, like a new save's %d" % [level, int(row.count), int(base.count)])
		var matched := true
		for i in range(mini((row.times as Array).size(), (base.times as Array).size())):
			if absf(float(row.times[i]) - float(base.times[i])) > 5.0:
				matched = false
		check(matched, "Lv.%d start: each level-up comes within 5 s of the new save's (%s vs %s)" % [level, str(row.times), str(base.times)])


# 3. 經驗條進度照比例帶過來；繼續上次戰鬥記得本局開局等級
func _carry_and_resume() -> void:
	# 舊存檔：Lv.16、經驗 600／1240（照等級算的舊需求）
	_new_save(16, 600, 1240)
	var ctx := await _open(94212, false)
	var step_required := int(gm.required_xp_for_level(1))
	evidence["carry"] = {"level": int(gm.level), "xp": int(gm.xp), "xp_required": int(gm.xp_required)}
	check(int(gm.level) == 16, "the carried Lv.16 stays Lv.16 (%d)" % int(gm.level))
	check(int(gm.xp_required) == step_required, "the run's first level-up needs what a new save's does (%d, new save %d)" % [int(gm.xp_required), step_required])
	check(int(gm.xp) == int(floor(600.0 / 1240.0 * float(step_required))), "the saved bar progress carries over as a share (%d of %d)" % [int(gm.xp), int(gm.xp_required)])
	var leader_max := float(gm.player.max_hp) if is_instance_valid(gm.player) else 0.0
	await _close(ctx)
	# 空的經驗條也先有 1/4
	_new_save(25, 0)
	ctx = await _open(94213, false)
	check(int(gm.xp) >= int(ceil(float(gm.xp_required) * 0.25)), "a carried level starts with at least a quarter bar (%d of %d)" % [int(gm.xp), int(gm.xp_required)])
	# 升一級後：本局第 2 級的需求，和新存檔第 2 級一樣；存檔裡寫著本局開局等級
	gm.elapsed_time = 400.0
	gm.add_xp(int(gm.xp_required) - int(gm.xp))
	gm.waiting_for_upgrade = false
	gm.system_pause_owners.clear()
	paused = false
	check(int(gm.level) == 26 and int(gm.xp_required) == int(gm.required_xp_for_level(2)), "after one in-run level-up the next one needs a new save's second step (Lv.%d, %d)" % [int(gm.level), int(gm.xp_required)])
	var step: int = int(gm.run_level_step()) if gm.has_method("run_level_step") else -1
	check(step == 2, "the run counts its own level-ups (step %d)" % step)
	gm.save_active_run_snapshot()
	var snap: Dictionary = meta.saved_run_snapshot
	check(int(snap.get("run_start_level", -1)) == 25, "the resume save remembers the run started at Lv.25 (%s)" % str(snap.get("run_start_level", "missing")))
	meta.clear_run_snapshot()
	await _close(ctx)
	# Lv.16 的隊長血量仍比 Lv.1 多（A2 保留）
	_new_save(1)
	ctx = await _open(94212, false)
	var fresh_max := float(gm.player.max_hp) if is_instance_valid(gm.player) else 0.0
	await _close(ctx)
	evidence["leader_max_hp"] = {"lv1": fresh_max, "lv16": leader_max}
	check(leader_max > fresh_max + 1.0, "the carried level still grows the captain's HP (Lv.16 %.1f vs Lv.1 %.1f)" % [leader_max, fresh_max])


# 2. 真的打：新存檔與 Lv.25 開局，同一個種子
func _played_runs() -> void:
	var rows := {}
	for level in [1, 25]:
		_new_save(level)
		var ctx := await _open(94303, true)
		var arena: Node = ctx.arena
		gm.set_auto_battle(true, false)
		level_times.clear()
		var members_180 := 0
		var guard := 0
		while gm.elapsed_time < 182.0 and guard < 40000 and gm.game_running:
			guard += 1
			gm.set_touch_move_vector(Vector2.RIGHT.rotated(float(gm.elapsed_time) * 0.35) * 0.8)
			await process_frame
			if gm.waiting_for_shop:
				arena.get_node("RiftShopScreen").skip_button.pressed.emit()
			if paused and not gm.waiting_for_shop:
				gm.waiting_for_upgrade = false
				gm.system_pause_owners.clear()
				paused = false
			if members_180 == 0 and gm.elapsed_time >= 180.0:
				members_180 = gm.squad_manager.get_members().size()
		var stats := _gaps(level_times)
		rows[level] = {"times": level_times.map(func(v: float) -> float: return snappedf(v, 0.1)), "first": level_times[0] if not level_times.is_empty() else 999.0, "count_180": level_times.filter(func(v: float) -> bool: return v <= 180.0).size(), "mean_60_180": snappedf(float(stats.mean), 0.1), "gaps": stats.gaps, "members_180": members_180, "end_level": int(gm.level)}
		await _close(ctx)
	evidence["played"] = rows
	var fresh: Dictionary = rows[1]
	var carried: Dictionary = rows[25]
	check(float(carried.first) <= 30.0, "played Lv.25 start: first level-up card within 30 s (%.1f s; new save %.1f s)" % [float(carried.first), float(fresh.first)])
	check(int(carried.count_180) >= int(fresh.count_180) - 1, "played Lv.25 start: %d level-ups in 3 min (new save %d)" % [int(carried.count_180), int(fresh.count_180)])
	# 機器人比真人慢約兩成（R94.1 量過），這裡的範圍照機器人放寬到 17～28 秒。
	check(float(carried.mean_60_180) >= 17.0 and float(carried.mean_60_180) <= 28.0, "played Lv.25 start: minutes 1-3 level up every %.1f s (bot; new save %.1f s)" % [float(carried.mean_60_180), float(fresh.mean_60_180)])
	check(int(carried.members_180) >= int(fresh.members_180) - 2 and int(carried.members_180) >= 6, "played Lv.25 start: %d in the squad at 3 min (new save %d; old build 3)" % [int(carried.members_180), int(fresh.members_180)])


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_LEVEL_PACING_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_LEVEL_PACING_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
