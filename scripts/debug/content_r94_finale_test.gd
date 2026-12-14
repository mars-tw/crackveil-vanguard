extends SceneTree

## R94 A1（使用者 12/10 決定）：關卡加時間上限加頭目。
## 1. 每關有時間上限（第 1 關 8 分鐘，後面稍長，最多 10 分鐘），時間到就出「最終頭目」（沿用該關頭目的素材與招式），
##    打倒就過關，不用封隙。
## 2. 封隙變成加分：每道回血（原本就有）、金幣 +30、讓最終頭目血量 -15%。
## 3. 原本「三道封隙＋打倒頭目」的提早過關路線保留。
##    R94.3 改規格：三道封隙改成提早叫出最終頭目，打倒它才過關（_seal_route 照新規格，詳見 content_r94_3_early_final_test）。
## 4. 戰鬥上方一行白話目標：「最終頭目 7:48 後出現・封隙 0/3（加獎勵）」。
## 5. 結算資料帶過關方式（clear_route / clear_route_text），給 C 線的結算畫面顯示。
## 舊寫法（8caa085）：主線沒有時間上限，不封隙就永遠打不完。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FINALE_PATH := "res://scripts/services/stage_finale.gd"
const HAPTICS_PATH := "res://scripts/services/haptics.gd"
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}

var gm: Node
var meta: Node
var finale: Script
var checks := 0
var failures: Array[String] = []
var victories: Array[Dictionary] = []
var toasts: Array[String] = []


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


func _b(value: Variant) -> bool:
	return value is bool and value


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	gm.stage_victory_requested.connect(func(summary: Dictionary) -> void: victories.append(summary))
	gm.toast_requested.connect(func(message: String) -> void: toasts.append(message))
	meta.debug_use_save_path("user://r94_finale_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_finale_campaign_%d.cfg" % Time.get_ticks_usec()
	# 量的是關卡規則：用看過帶領的存檔（第一道封隙走正式規則）。
	meta.seal_lesson_seen = true
	finale = load(FINALE_PATH) if ResourceLoader.exists(FINALE_PATH) else null
	check(finale != null, "scripts/services/stage_finale.gd holds the time limits and the final boss rules")
	_limits()
	await _final_boss_route(0)
	await _final_boss_route(2)
	await _boss_alive_at_limit()
	await _seal_route()
	await _seal_bonus()
	await _objective_line_phone()
	await _endless_has_no_limit()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	_finish()


func _limits() -> void:
	if finale == null:
		return
	var previous := 0.0
	for stage in STAGES.get_stages():
		var limit: float = finale.time_limit(str(stage.id))
		check(limit >= 480.0 and limit <= 600.0, "%s: the time limit %.0f s is 8 to 10 minutes" % [stage.id, limit])
		check(limit >= previous, "%s: later stages are not shorter (%.0f after %.0f)" % [stage.id, limit, previous])
		previous = limit
	check(is_equal_approx(finale.time_limit("moon"), 480.0), "stage 1 lasts 8 minutes")


func _open(size: Vector2i, hints: Dictionary, seed_value: int) -> Dictionary:
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.wallet_gold = 0
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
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
	gm.auto_upgrade_enabled = true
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
		await process_frame
		if gm.stage_victory_pending or not is_instance_valid(enemy) or enemy.get("death_finalized") == true:
			break
	await _frames(2)


# 時間到出最終頭目；打倒就過關（seals = 先完成幾道封隙，最終頭目跟著變弱）。
func _final_boss_route(seals: int) -> void:
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94200 + seals)
	var relay: Node = ctx.relay
	var spawner: Node = ctx.spawner
	var hud: Node = ctx.hud
	var label := "final boss after %d seals" % seals
	# 中頭目已經打倒（不然會等它倒下）
	gm.boss_spawned = true
	gm.boss_killed = true
	gm.boss_active = false
	spawner.set("boss_spawned", true)
	relay.step = seals
	gm.elapsed_time = 120.0
	gm.emit_stats()
	await _frames(3)
	var line: String = str(hud.tactical_hint.text).get_slice("\n", 0)
	# R94.3：「（加獎勵）」改成「封滿提早叫出」（三道封隙改成提早叫出最終頭目）。
	check(line.contains("最終頭目") and line.contains("6:00") and line.contains("封隙 %d/3" % seals) and line.contains("封滿提早叫出"), "%s: the top line reads the goal in plain words (%s)" % [label, line])
	gm.elapsed_time = 479.0
	spawner.call("_process", 0.0)
	await _frames(2)
	check(_bosses().is_empty(), "%s: no final boss before the time limit" % label)
	gm.elapsed_time = 480.2
	# R94.1：最終頭目血量改成照隊伍實際強度（出現前 60 秒每秒打出的傷害 × 60 秒，最少 1.5 倍頭目血量）。
	var squad_dps: float = float(gm.recent_squad_dps()) if gm.has_method("recent_squad_dps") else -1.0
	spawner.call("_process", 0.0)
	await _frames(3)
	var bosses := _bosses()
	check(bosses.size() == 1 and _b(gm.get("final_boss_spawned")), "%s: the final boss appears at 8:00 (%d bosses)" % [label, bosses.size()])
	if bosses.is_empty():
		await _close(ctx)
		return
	var boss: Node = bosses[0]
	var stage := STAGES.get_stage("moon")
	var expected_hp: float = float(stage.boss_hp) * 3.0 * (1.0 - 0.15 * float(seals))
	if finale.has_method("final_boss_hp"):
		expected_hp = float(finale.final_boss_hp("moon", seals, squad_dps))
		check(expected_hp >= float(stage.boss_hp) * 1.5 * (1.0 - 0.15 * float(seals)) - 1.0, "%s: the final boss is never weaker than 1.5× the stage boss before seals (%.0f)" % [label, expected_hp])
	check(absf(float(boss.get("max_hp")) - expected_hp) < 1.0, "%s: the final boss has %.0f HP (team strength, -15%% per seal; got %.0f)" % [label, expected_hp, float(boss.get("max_hp"))])
	check(str(boss.get("type_id")).begins_with("stage_final_boss") or str(boss.get("special_elite_name")).begins_with("最終頭目"), "%s: it is named the final boss (%s)" % [label, str(boss.get("special_elite_name"))])
	var config := STAGES.get_boss_config("moon")
	check(int(boss.get("tactical_min_cycles")) == 2 and str(boss.get("boss_pattern")) == str(config.boss_pattern), "%s: it uses the stage boss's own pattern and attack cycles (%s)" % [label, str(boss.get("boss_pattern"))])
	check(ResourceLoader.exists(str(config.sprite_path)), "%s: its art is the existing stage boss art (%s)" % [label, str(config.sprite_path)])
	check(bool(gm.boss_active), "%s: the boss bar is up" % label)
	gm.emit_stats()
	await _frames(2)
	line = str(hud.tactical_hint.text).get_slice("\n", 0)
	check(line.begins_with("打倒最終頭目就過關"), "%s: the top line says beating it clears the stage (%s)" % [label, line])
	if seals > 0:
		check(line.contains("%d%%" % (15 * seals)), "%s: the top line says how much the seals weakened it (%s)" % [label, line])
	victories.clear()
	await _kill(boss)
	check(bool(gm.stage_victory_pending) and victories.size() == 1, "%s: beating the final boss clears the stage without the three seals" % label)
	if victories.size() == 1:
		var summary: Dictionary = victories[0]
		check(str(summary.get("clear_route", "")) == "final_boss" and str(summary.get("clear_route_text", "")).contains("最終頭目"), "%s: the result says how the stage was cleared (%s)" % [label, str(summary.get("clear_route_text", ""))])
		check(int(summary.get("seals_completed", -1)) == seals, "%s: the result counts the seals (%s)" % [label, str(summary.get("seals_completed", ""))])
		check(int(summary.get("final_boss_weaken_pct", -1)) == 15 * seals, "%s: the result keeps how much the seals weakened the boss" % label)
	await _close(ctx)


func _boss_alive_at_limit() -> void:
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94210)
	var spawner: Node = ctx.spawner
	gm.boss_spawned = true
	gm.boss_killed = false
	gm.boss_active = true
	spawner.set("boss_spawned", true)
	gm.elapsed_time = 481.0
	spawner.call("_process", 0.0)
	await _frames(2)
	check(not _b(gm.get("final_boss_spawned")), "the final boss waits while the stage boss is still up")
	gm.boss_active = false
	spawner.call("_process", 0.0)
	await _frames(2)
	check(_b(gm.get("final_boss_spawned")) and _bosses().size() == 1, "the final boss comes once the stage boss is down")
	await _close(ctx)


# 提早路線（R94.3 改規格）：三道封隙＋中頭目倒下不再直接過關，而是提早叫出最終頭目；打倒它才過關。
func _seal_route() -> void:
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94220)
	var relay: Node = ctx.relay
	var spawner: Node = ctx.spawner
	gm.elapsed_time = 200.0
	gm.boss_spawned = true
	gm.boss_killed = false
	spawner.set("boss_spawned", true)
	victories.clear()
	gm.try_complete_campaign_victory()
	check(victories.is_empty(), "no seals and no boss: no clear")
	relay.step = 3
	relay.completed = true
	gm.boss_killed = true
	gm.try_complete_campaign_victory()
	check(victories.is_empty(), "three seals and the stage boss no longer clear the stage by themselves (R94.3)")
	spawner.call("_process", 0.0)
	await _frames(3)
	var bosses := _bosses()
	check(bosses.size() == 1 and _b(gm.get("final_boss_spawned")), "three seals call the final boss early, before %s (%d bosses)" % ["8:00", bosses.size()])
	if not bosses.is_empty():
		await _kill(bosses[0])
	check(victories.size() == 1, "beating the early final boss clears the stage")
	if victories.size() == 1:
		check(str(victories[0].get("clear_route", "")) == "seals" and str(victories[0].get("clear_route_text", "")).contains("提早"), "the early clear names its route (%s)" % str(victories[0].get("clear_route_text", "")))
	await _close(ctx)


# 每道封隙：回血（原本就有）＋金幣 +30，提示寫出獎勵。
func _seal_bonus() -> void:
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94230)
	var relay: Node = ctx.relay
	gm.elapsed_time = float(relay.OPEN_TIMES[0]) + 6.0
	await _frames(2)
	var gold_before: int = int(gm.gold)
	toasts.clear()
	# 封隙完成的震動：A2 線的 haptics.gd（合併後才有這支檔；沒有時呼叫端不報錯）。
	var haptics: Script = load(HAPTICS_PATH) if ResourceLoader.exists(HAPTICS_PATH) else null
	var pulses: Array[String] = []
	if haptics != null:
		haptics.call("set_test_hooks", 1, func(kind: String, _ms: int, _amp: float) -> void: pulses.append(kind))
	if relay.has_method("_complete_seal"):
		relay.call("_complete_seal", gm.squad_manager)
	if haptics != null:
		check(pulses.has("seal"), "closing a seal sends Haptics.pulse(\"seal\") (%s)" % str(pulses))
		haptics.call("clear_test_hooks")
	else:
		check(relay.has_method("pulse_seal_haptic") and not bool(relay.call("pulse_seal_haptic")), "without haptics.gd the seal closes without calling it (no error)")
	check(int(relay.step) == 1, "the seal closes")
	check(int(gm.gold) == gold_before + 30, "a seal gives 30 gold (+%d)" % (int(gm.gold) - gold_before))
	var named := false
	for message in toasts:
		if message.contains("金幣 +30") and message.contains("最終頭目 -15%"):
			named = true
	check(named, "the seal toast names the bonus (%s)" % " / ".join(toasts))
	await _close(ctx)


func _objective_line_phone() -> void:
	for size in [Vector2i(390, 844), Vector2i(320, 568), Vector2i(844, 390)]:
		var ctx := await _open(size, PHONE, 94240)
		var hud: Node = ctx.hud
		var relay: Node = ctx.relay
		relay.step = 1
		gm.elapsed_time = 40.0
		# 橫拿時緊急提示會暫時佔用第一行（R43 的設計）；這裡量的是平常的目標行。
		hud.set("formation_hint_shown", true)
		await _frames(2)
		hud.toast_queue.clear()
		hud.toast_showing = false
		hud.toast_current_text = ""
		gm.emit_stats()
		await _frames(3)
		var text: String = str(hud.tactical_hint.text)
		check(text.contains("最終頭目") and text.contains("7:20") and text.contains("封隙 1/3"), "%s: the bar names the final boss countdown and the seals (%s)" % [str(size), text.replace("\n", "/")])
		check(int(hud.tactical_hint.get_theme_font_size("font_size")) >= 12, "%s: the bar stays at least 12 px" % str(size))
		await _close(ctx)


func _endless_has_no_limit() -> void:
	gm.run_mode = "endless"
	check(not gm.has_method("stage_time_limit") or float(gm.stage_time_limit()) < 0.0, "endless runs have no time limit")
	gm.run_mode = "campaign"


func _finish() -> void:
	if failures.is_empty():
		print("R94_FINALE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_FINALE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
