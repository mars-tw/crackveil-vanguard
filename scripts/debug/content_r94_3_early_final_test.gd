extends SceneTree

## R94.3 第 1 項：提早過關太快（第三次體驗試玩：三道封隙＋打倒頭目 1 分 54 秒到 3 分 36 秒就過關，
## 8 分鐘的最終頭目幾乎沒機會出現）。
## 新規格：
## 1. 三道封隙完成時立刻叫出最終頭目（中頭目還在場就等它倒下），不再直接過關；頭目照封隙削弱（三道 -45%）。
## 2. 最終頭目還沒打倒不會過關（打倒中頭目也不算）；打倒它才過關，結算寫「三道封隙・提早叫出最終頭目」，
##    結算畫面那一行是「封隙提早叫出・擊破最終頭目・蒼月石鬼」。
## 3. 沒封完照原本 8 分鐘出現，過關方式是「打倒最終頭目過關」。
## 4. 上方目標文字：封隙還沒滿寫「封滿提早叫出」；封滿但中頭目還在寫「打倒蒼月石鬼後，最終頭目提早出現」；
##    頭目出現寫「打倒最終頭目就過關・封隙已削弱 45%」。提示寫「三道封隙完成，最終頭目提早出現」。
## 5. 地宮、劇情這類沒有時間上限的特殊模式照原本的封隙路線。
## 舊寫法（66eea90）：三道封隙＋打倒中頭目就提早過關，最終頭目不出現。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const FINALE := preload("res://scripts/services/stage_finale.gd")
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var victories: Array[Dictionary] = []
var toasts: Array[String] = []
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
	gm.stage_victory_requested.connect(func(summary: Dictionary) -> void: victories.append(summary))
	gm.toast_requested.connect(func(message: String) -> void: toasts.append(message))
	meta.debug_use_save_path("user://r94_3_early_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_early_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	await _seals_call_final_boss()
	await _stage_boss_still_up()
	await _no_seals_at_limit()
	await _special_mode_keeps_seal_route()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_3_EARLY_FINAL_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _open(seed_value: int) -> Dictionary:
	TUNING.set_device_hints_override_for_tests(DESKTOP)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	gm.auto_upgrade_enabled = true
	# 量的是過關規則：商亭不要在中間打開（金幣多時商亭會暫停遊戲）。
	gm.next_shop_time = 1.0e9
	var spawner: Node = arena.get_node("EnemySpawner")
	spawner.set_process(false)
	_clear_enemies()
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "spawner": spawner}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _clear_enemies() -> void:
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") != false and enemy.get("is_boss") != true:
			(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)


func _bosses() -> Array:
	var out: Array = []
	for enemy in get_nodes_in_group("enemies"):
		if enemy.get("is_active") == true and enemy.get("is_boss") == true and enemy.get("is_dying") != true:
			out.append(enemy)
	return out


func _kill(enemy: Node) -> void:
	enemy.set("tactical_recoveries", 2)
	enemy.set("boss_phase_two_triggered", true)
	enemy.set("hp", 0.0)
	enemy.call("_die", enemy.global_position)
	for i in range(240):
		if paused and not gm.stage_victory_pending:
			# 商亭或升級卡讓遊戲暫停時死亡動畫不會播完；這裡量的是過關規則，先收掉。
			gm.waiting_for_shop = false
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		await process_frame
		if gm.stage_victory_pending or not is_instance_valid(enemy) or enemy.get("death_finalized") == true:
			break
	await _frames(2)


func _line(hud: Node) -> String:
	gm.emit_stats()
	return str(hud.tactical_hint.text).get_slice("\n", 0)


# 真的封三道（照正式流程 _complete_seal），封隙路線的最終頭目。
func _close_three_seals(relay: Node) -> void:
	for i in range(3):
		gm.elapsed_time = maxf(float(gm.elapsed_time), float(relay.OPEN_TIMES[mini(i, relay.OPEN_TIMES.size() - 1)]) + 6.0)
		relay.call("_complete_seal", gm.squad_manager)
		await _frames(2)


func _seals_call_final_boss() -> void:
	var ctx := await _open(94301)
	var relay: Node = ctx.relay
	var spawner: Node = ctx.spawner
	var hud: Node = ctx.hud
	# 中頭目已經打倒
	gm.boss_spawned = true
	gm.boss_killed = true
	gm.boss_active = false
	spawner.set("boss_spawned", true)
	gm.elapsed_time = 100.0
	await _frames(2)
	var before_line := _line(hud)
	evidence["line_before"] = before_line
	check(before_line.contains("封滿提早叫出") and before_line.contains("封隙 0/3"), "before the seals the top line says filling them calls the boss early (%s)" % before_line)
	victories.clear()
	toasts.clear()
	await _close_three_seals(relay)
	check(bool(relay.completed), "three seals closed (step %d)" % int(relay.step))
	check(victories.is_empty() and not bool(gm.stage_victory_pending), "three seals plus a beaten stage boss no longer clear the stage")
	var squad_dps: float = float(gm.recent_squad_dps()) if gm.has_method("recent_squad_dps") else -1.0
	spawner.call("_process", 0.0)
	await _frames(3)
	var bosses := _bosses()
	evidence["spawn_time"] = float(gm.elapsed_time)
	check(bosses.size() == 1 and bool(gm.final_boss_spawned), "three seals call the final boss at once (%d bosses, %.0f s)" % [bosses.size(), float(gm.elapsed_time)])
	check(bool(gm.get("final_boss_early")), "the final boss is marked as called early by the seals")
	var called := false
	for message in toasts:
		if message.contains("提早出現"):
			called = true
	check(called, "a notice says the final boss comes early (%s)" % " / ".join(toasts))
	if bosses.is_empty():
		await _close(ctx)
		return
	var boss: Node = bosses[0]
	var expected := float(FINALE.final_boss_hp("moon", 3, squad_dps))
	evidence["early_hp"] = {"max_hp": float(boss.get("max_hp")), "expected": expected, "unweakened": float(FINALE.final_boss_hp("moon", 0, squad_dps))}
	check(absf(float(boss.get("max_hp")) - expected) < 1.0, "the early final boss is weakened by the three seals (-45%%: %.0f, expected %.0f)" % [float(boss.get("max_hp")), expected])
	check(absf(float(boss.get("max_hp")) - float(FINALE.final_boss_hp("moon", 0, squad_dps)) * 0.55) < 1.0, "45%% weaker than without seals")
	check(str(boss.get("special_elite_name")).begins_with("最終頭目"), "it is the final boss (%s)" % str(boss.get("special_elite_name")))
	var up_line := _line(hud)
	evidence["line_up"] = up_line
	# 獎章都拿到時（中頭目倒下也算「守關突破」），第二行不說「本關目標完成」：最終頭目還沒倒。
	var director: Node = gm.tactical_director
	var saved_claims: Dictionary = (director.get("claimed") as Dictionary).duplicate()
	director.set("claimed", {"maneuver": true, "hunt": true, "clear": true})
	var hint := str(director.call("current_hint"))
	evidence["hint_up"] = hint
	check(not hint.contains("本關目標完成") and hint.contains("最終頭目"), "while the early final boss is up the bar does not say the stage is done (%s)" % hint)
	director.set("claimed", saved_claims)
	check(up_line.begins_with("打倒最終頭目就過關") and up_line.contains("45%"), "the top line says beat it to clear, weakened 45%% (%s)" % up_line)
	# 還沒打倒：時間過去也不過關
	gm.elapsed_time = 200.0
	gm.boss_killed = true
	gm.try_complete_campaign_victory()
	await _frames(2)
	check(victories.is_empty() and not bool(gm.stage_victory_pending), "the stage does not clear while the final boss is still up")
	gm.boss_killed = false
	victories.clear()
	await _kill(boss)
	check(bool(gm.stage_victory_pending) and victories.size() == 1, "beating the early final boss clears the stage (%d)" % victories.size())
	if victories.size() == 1:
		var summary: Dictionary = victories[0]
		evidence["summary"] = {"route": summary.get("clear_route"), "text": summary.get("clear_route_text"), "weaken": summary.get("final_boss_weaken_pct")}
		check(str(summary.get("clear_route", "")) == FINALE.ROUTE_SEALS, "the route is the seal route (%s)" % str(summary.get("clear_route", "")))
		check(str(summary.get("clear_route_text", "")) == "三道封隙・提早叫出最終頭目", "the result names the route plainly (%s)" % str(summary.get("clear_route_text", "")))
		check(int(summary.get("final_boss_weaken_pct", -1)) == 45 and int(summary.get("seals_completed", -1)) == 3, "the result keeps the seals and the 45%% weakening")
		var result_script: GDScript = load("res://scripts/ui/r4_result_screen.gd")
		var outcome: String = result_script.victory_outcome(summary, "蒼月石鬼")
		evidence["outcome"] = outcome
		check(outcome == "封隙提早叫出・擊破最終頭目・蒼月石鬼", "the result screen line says the seals called the final boss early (%s)" % outcome)
	await _close(ctx)


# 封滿時中頭目還在：等它倒下才出最終頭目，目標文字寫打倒它
func _stage_boss_still_up() -> void:
	var ctx := await _open(94302)
	var relay: Node = ctx.relay
	var spawner: Node = ctx.spawner
	var hud: Node = ctx.hud
	gm.elapsed_time = 95.0
	spawner.call("_spawn_boss")
	await _frames(3)
	var mids := _bosses()
	check(mids.size() == 1 and bool(gm.boss_active), "fixture: the stage boss is up")
	await _close_three_seals(relay)
	spawner.call("_process", 0.0)
	await _frames(2)
	check(not bool(gm.final_boss_spawned), "the final boss waits while the stage boss is still up")
	var line := _line(hud)
	evidence["line_gate"] = line
	check(line.contains("蒼月石鬼") and line.contains("提早出現"), "the top line says beat the stage boss and the final boss comes early (%s)" % line)
	victories.clear()
	if not mids.is_empty():
		await _kill(mids[0])
	check(victories.is_empty() and not bool(gm.stage_victory_pending), "beating the stage boss after three seals no longer clears the stage")
	spawner.call("_process", 0.0)
	await _frames(3)
	check(bool(gm.final_boss_spawned) and bool(gm.get("final_boss_early")) and _bosses().size() == 1, "then the final boss comes early")
	await _close(ctx)


# 沒封完：照原本 8 分鐘出現，過關方式是「打倒最終頭目過關」
func _no_seals_at_limit() -> void:
	var ctx := await _open(94303)
	var relay: Node = ctx.relay
	var spawner: Node = ctx.spawner
	gm.boss_spawned = true
	gm.boss_killed = true
	gm.boss_active = false
	spawner.set("boss_spawned", true)
	relay.step = 2
	gm.elapsed_time = 300.0
	spawner.call("_process", 0.0)
	await _frames(2)
	check(not bool(gm.final_boss_spawned), "two seals: no final boss before the time limit")
	gm.elapsed_time = 480.2
	spawner.call("_process", 0.0)
	await _frames(3)
	var bosses := _bosses()
	check(bosses.size() == 1 and bool(gm.final_boss_spawned) and not bool(gm.get("final_boss_early")), "two seals: the final boss comes at 8:00, not marked early")
	victories.clear()
	if not bosses.is_empty():
		await _kill(bosses[0])
	var route := str(victories[0].get("clear_route", "")) if victories.size() == 1 else "none (%d victories, killed %s, pending %s)" % [victories.size(), str(gm.final_boss_killed), str(gm.stage_victory_pending)]
	check(route == FINALE.ROUTE_FINAL, "two seals: beating it clears by the final-boss route (%s)" % route)
	await _close(ctx)


# 特殊模式沒有時間上限：照原本的封隙路線（不會卡住過不了關）
func _special_mode_keeps_seal_route() -> void:
	var ctx := await _open(94304)
	var relay: Node = ctx.relay
	gm.special_mode = "story"
	check(float(gm.stage_time_limit()) < 0.0, "fixture: special modes have no time limit")
	relay.step = 3
	relay.completed = true
	gm.boss_spawned = true
	gm.boss_killed = true
	victories.clear()
	gm.try_complete_campaign_victory()
	check(victories.size() == 1, "special modes keep the seal route (three seals and the stage boss)")
	gm.special_mode = ""
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_EARLY_FINAL_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_EARLY_FINAL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
