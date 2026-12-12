extends SceneTree

## R94 A2：保留等級，血量跟著長（使用者 12/10 決定）。體驗試玩：第二局 Lv.24 開局，HP 仍是 114（手 087）。
## 公式：等級加成 = min(45%, 1.5% × (等級 − 1))，以角色原始 HP 計，再乘局外倍率（全新存檔約 1.03）。隊長與隊員同一條。
## 所以同一個角色：某等級開局的最大 HP ＝ Lv.1 開局的最大 HP ×（1 ＋ 等級加成）。
## 這支用實際戰鬥檢查：
## 1. 公式表：Lv.1 0%、Lv.10 13.5%、Lv.24 34.5%、Lv.31 45%、Lv.99 45%（封頂）。
## 2. 實際開局（全新存檔、只改跨局等級）Lv.1／10／24／31／99：隊長與每位隊員的最大 HP、目前 HP（滿血）照公式。
## 3. 局內升級一致：Lv.5 開局、實際拿經驗升到 Lv.10，最大 HP 等於 Lv.10 開局；目前 HP 同步多出同樣的量。
## 4. 封頂後再升級不再增加（Lv.31 → 32）。高等級不會變成完全無敵：最大 HP 不超過原始 ×1.45（局外倍率另計）。

const LEVELS := [1, 10, 24, 31, 99]
const EXPECTED_RATIO := {1: 0.0, 10: 0.135, 24: 0.345, 31: 0.45, 99: 0.45}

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
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _ratio(level: int) -> float:
	var hero_script: Script = load("res://scripts/heroes/hero.gd")
	for method in hero_script.get_script_method_list():
		if str(method.name) == "level_hp_ratio":
			return float(hero_script.call("level_hp_ratio", level))
	return -1.0


## 全新存檔、跨局等級設成 level，開一局，回傳 {arena, view, leader, members:{id:{max,current,raw}}}。
func _start_run(level: int) -> Dictionary:
	meta.debug_use_save_path("user://r94a2_level_hp_%d_%d.cfg" % [level, Time.get_ticks_usec()], true)
	meta.set("persistent_hero_level", level)
	meta.set("persistent_hero_xp", 0)
	meta.set("persistent_hero_xp_required", 24)
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94203
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(844, 390)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	arena.get_node("EnemySpawner").set_process(false)
	await physics_frame
	await physics_frame
	return {"view": view, "arena": arena, "leader": gm.player, "members": _snapshot()}


func _snapshot() -> Dictionary:
	var out := {}
	for member in gm.squad_manager.get_members():
		if not is_instance_valid(member) or not bool(member.get("is_alive")):
			continue
		var data: Resource = member.get("hero_data")
		out[str(member.get("hero_id"))] = {"max": float(member.get("max_hp")), "current": float(member.get("current_hp")), "raw": float(data.get("max_hp")) if data != null else 0.0, "leader": member == gm.player}
	return out


func _end_run(run: Dictionary) -> void:
	gm.game_running = false
	(run.view as Node).queue_free()
	await _frames(3)


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")

	# 1. 公式表
	for level in LEVELS:
		var ratio := _ratio(level)
		_check(absf(ratio - float(EXPECTED_RATIO[level])) < 0.0005, "Lv.%d HP bonus is %.1f%% (got %.1f%%)" % [level, float(EXPECTED_RATIO[level]) * 100.0, ratio * 100.0])

	# 2. 實際開局：每個等級的隊長與隊員
	var base := {}
	var runs := {}
	for level in LEVELS:
		var run := await _start_run(level)
		_check(int(gm.level) == level, "Lv.%d save starts the run at Lv.%d (got %d)" % [level, level, int(gm.level)])
		runs[level] = run.members
		await _end_run(run)
	base = runs[1]
	_check(not base.is_empty(), "the Lv.1 run has a squad to measure")
	for level in LEVELS:
		var ratio := float(EXPECTED_RATIO[level])
		var members: Dictionary = runs[level]
		for id in base.keys():
			if not members.has(id):
				failures.append("Lv.%d run is missing squad member %s" % [level, id])
				continue
			var expected: float = float(base[id].max) * (1.0 + ratio)
			var got: Dictionary = members[id]
			var who := "captain" if bool(got.leader) else "member " + str(id)
			_check(absf(float(got.max) - expected) < 0.01, "Lv.%d %s max HP %.2f, expected %.2f (Lv.1 %.2f × %.3f; raw %.0f)" % [level, who, float(got.max), expected, float(base[id].max), 1.0 + ratio, float(base[id].raw)])
			_check(absf(float(got.current) - float(got.max)) < 0.01, "Lv.%d %s starts at full HP (%.2f / %.2f)" % [level, who, float(got.current), float(got.max)])
			_check(float(got.max) <= float(base[id].max) * 1.45 + 0.01, "Lv.%d %s stays within the +45%% cap" % [level, who])
	var captain_24 := 0.0
	var captain_1 := 0.0
	for id in base.keys():
		if bool(base[id].leader):
			captain_1 = float(base[id].max)
			captain_24 = float((runs[24] as Dictionary).get(id, {}).get("max", 0.0))
	print("R94A2_LEVEL_HP captain Lv.1=%.1f Lv.24=%.1f" % [captain_1, captain_24])
	_check(captain_24 > captain_1 + 1.0, "a Lv.24 captain starts with more HP than a Lv.1 captain (%.1f vs %.1f)" % [captain_24, captain_1])

	# 3. 局內升級：Lv.5 開局，實際拿經驗升到 Lv.10（R94A1 開局 120 秒內有節奏減速，切到 125 秒測全額升級）
	var run5 := await _start_run(5)
	gm.elapsed_time = 125.0
	var before: Dictionary = _snapshot()
	for step in range(5):
		# R94 合併：A1 加了開局經驗打折（opening_xp_rate），一次補足差額不一定升級；補到真的升一級為止。
		_level_up_once()
		# 升級畫面只是停住等玩家選卡；這裡不選卡（選卡可能是「裂隙護甲」+20 HP），直接收掉。
		gm.waiting_for_upgrade = false
		if gm.has_method("_release_system_pause"):
			gm.call("_release_system_pause", "upgrade")
		await physics_frame
	_check(int(gm.level) == 10, "five real level-ups take the Lv.5 run to Lv.10 (got %d)" % int(gm.level))
	var after: Dictionary = _snapshot()
	for id in before.keys():
		if not after.has(id) or not (runs[10] as Dictionary).has(id):
			continue
		var who := "captain" if bool(after[id].leader) else "member " + str(id)
		var grown: float = float(after[id].max) - float(before[id].max)
		var expected_growth: float = float(base[id].max) * (float(EXPECTED_RATIO[10]) - 0.06) if base.has(id) else -1.0
		_check(absf(float(after[id].max) - float((runs[10] as Dictionary)[id].max)) < 0.01, "%s: Lv.5 → Lv.10 in the run gives the same max HP as starting at Lv.10 (%.2f vs %.2f)" % [who, float(after[id].max), float((runs[10] as Dictionary)[id].max)])
		_check(absf(grown - expected_growth) < 0.01, "%s: in-run level-ups add %.2f max HP (got %.2f)" % [who, expected_growth, grown])
		_check(absf((float(after[id].current) - float(before[id].current)) - grown) < 0.01, "%s: current HP grows by the same amount" % who)
	await _end_run(run5)

	# 4. 封頂後再升級不再增加
	var run31 := await _start_run(31)
	gm.elapsed_time = 125.0
	var capped: Dictionary = _snapshot()
	_level_up_once()
	gm.waiting_for_upgrade = false
	if gm.has_method("_release_system_pause"):
		gm.call("_release_system_pause", "upgrade")
	await physics_frame
	_check(int(gm.level) == 32, "the capped run levels to 32 (got %d)" % int(gm.level))
	var capped_after: Dictionary = _snapshot()
	for id in capped.keys():
		if capped_after.has(id):
			_check(absf(float(capped_after[id].max) - float(capped[id].max)) < 0.01, "member %s: no more level HP after the Lv.31 cap" % str(id))
	await _end_run(run31)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_LEVEL_HP_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_LEVEL_HP_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

## 給經驗直到等級真的 +1（開局經驗打折時要補不只一次）。
func _level_up_once() -> void:
	var target := int(gm.level) + 1
	var guard := 0
	while int(gm.level) < target and guard < 64:
		gm.add_xp(maxi(1, int(gm.xp_required) - int(gm.xp)))
		guard += 1
