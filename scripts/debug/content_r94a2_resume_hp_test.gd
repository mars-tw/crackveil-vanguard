extends SceneTree

## R94 A2（C 線轉來）：「繼續上次戰鬥」血量被重設。C 線網頁版實測：Lv.16 撤退前 HP 168/175，
## 按「繼續上次戰鬥」後變成 115/115。原因：存檔有記上限，但繼續時只還原目前 HP，
## 而且被重設後的上限（只剩原始 HP）夾掉。這支照實際流程走：
## 1. 跨局等級 Lv.16 開局（走正式的 _start_stage 換場景），開局上限含等級血量。
## 2. 模擬本局建構（上限 +40）並受傷，按暫停（正式存檔時機），存檔記下目前 HP 與上限。
## 3. 用主選單同一個入口 resume_saved_run() 繼續：等級、目前 HP、上限都和撤退前一樣；之後幾個物理格也不變
##    （等級血量不會重複加）。
## 4. 舊存檔沒有記上限：上限照等級與局外加成重新算（含等級血量），目前 HP 不超過上限。

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(180.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## 等新的一局開好（換場景後的新隊長），回傳隊長或 null。
func _wait_for_run(previous: Node) -> Node:
	for i in range(600):
		await process_frame
		var leader: Node = gm.get("player")
		if gm.game_running and leader != null and is_instance_valid(leader) and leader != previous and leader.is_inside_tree():
			var scene := current_scene
			if scene != null and scene.get_node_or_null("EnemySpawner") != null:
				scene.get_node("EnemySpawner").set_process(false)
			await physics_frame
			await physics_frame
			return leader
	return null


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94a2_resume_hp_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94a2_resume_hp_campaign_%d.cfg" % Time.get_ticks_usec()
	meta.set("persistent_hero_level", 16)
	meta.set("persistent_hero_xp", 0)
	meta.set("persistent_hero_xp_required", 1240)

	# 1. Lv.16 開局
	_check(bool(gm.call("_start_stage", "moon", "campaign")), "the moon stage opens")
	var leader: Node = await _wait_for_run(null)
	_check(leader != null, "the first run starts with a captain")
	if leader == null:
		_finish()
		return
	_check(int(gm.level) == 16, "the run starts at the carried-over Lv.16 (got %d)" % int(gm.level))
	var data: Resource = leader.get("hero_data")
	var raw := float(data.get("max_hp")) if data != null else 0.0
	var opening_max := float(leader.max_hp)
	var bonus_raw: Variant = leader.get("level_hp_bonus_raw")
	_check(bonus_raw != null and float(bonus_raw) > 0.0, "the Lv.16 opening carries level HP (%s raw)" % str(bonus_raw))

	# 2. 本局建構＋受傷，暫停時存檔
	leader.max_hp = float(leader.max_hp) + 40.0
	leader.current_hp = float(leader.max_hp) - 7.0
	var saved_hp := float(leader.current_hp)
	var saved_max := float(leader.max_hp)
	gm.set_manual_pause(true)
	await process_frame
	var snap: Dictionary = meta.get("saved_run_snapshot")
	_check(bool(meta.has_saved_run()), "pausing saves the run for 繼續上次戰鬥")
	_check(absf(float(snap.get("hp", 0.0)) - saved_hp) < 0.01 and absf(float(snap.get("max_hp", 0.0)) - saved_max) < 0.01, "the save holds HP %.1f / %.1f (%s)" % [saved_hp, saved_max, str(snap)])
	print("R94A2_RESUME before raw=%.0f opening=%.2f saved=%.2f/%.2f" % [raw, opening_max, saved_hp, saved_max])

	# 3. 繼續上次戰鬥
	_check(bool(gm.resume_saved_run()), "繼續上次戰鬥 starts")
	var resumed: Node = await _wait_for_run(leader)
	_check(resumed != null, "the resumed run has a captain")
	if resumed == null:
		_finish()
		return
	print("R94A2_RESUME after level=%d hp=%.2f/%.2f" % [int(gm.level), float(resumed.current_hp), float(resumed.max_hp)])
	_check(int(gm.level) == 16, "the resumed run is still Lv.16 (got %d)" % int(gm.level))
	_check(absf(float(resumed.max_hp) - saved_max) < 0.01, "the resumed max HP is the saved %.2f (got %.2f)" % [saved_max, float(resumed.max_hp)])
	_check(absf(float(resumed.current_hp) - saved_hp) < 0.01, "the resumed HP is the saved %.2f (got %.2f)" % [saved_hp, float(resumed.current_hp)])
	for i in range(10):
		await physics_frame
	_check(absf(float(resumed.max_hp) - saved_max) < 0.01 and absf(float(resumed.current_hp) - saved_hp) < 0.5, "ten physics frames later level HP has not been added twice (%.2f / %.2f)" % [float(resumed.current_hp), float(resumed.max_hp)])
	var stats: Dictionary = gm.get_stats()
	_check(absf(float(stats.get("max_hp", 0.0)) - saved_max) < 0.01, "the HUD reads the restored maximum (%s)" % str(stats.get("max_hp")))

	# 4. 舊存檔沒有記上限：上限照等級重新算
	gm.set_manual_pause(true)
	await process_frame
	var old_snap: Dictionary = (meta.get("saved_run_snapshot") as Dictionary).duplicate(true)
	old_snap.erase("max_hp")
	old_snap["hp"] = 9999.0
	meta.set("saved_run_snapshot", old_snap)
	_check(bool(gm.resume_saved_run()), "繼續上次戰鬥 starts from an old save without max_hp")
	var old_resumed: Node = await _wait_for_run(resumed)
	_check(old_resumed != null, "the old-save resume has a captain")
	if old_resumed != null:
		print("R94A2_RESUME old_save hp=%.2f/%.2f opening=%.2f" % [float(old_resumed.current_hp), float(old_resumed.max_hp), opening_max])
		_check(absf(float(old_resumed.max_hp) - opening_max) < 0.01, "an old save gets the Lv.16 level-grown maximum %.2f (got %.2f)" % [opening_max, float(old_resumed.max_hp)])
		_check(absf(float(old_resumed.current_hp) - float(old_resumed.max_hp)) < 0.01, "an old save's HP never exceeds the maximum")
	gm.set("game_running", false)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_RESUME_HP_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_RESUME_HP_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
