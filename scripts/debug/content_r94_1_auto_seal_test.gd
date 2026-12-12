extends SceneTree

## R94.1 P0：自動戰鬥把隊長帶進陣形不對的封隙，一直被扣血甚至倒下（體驗試玩手 064、066、088、090、094～096）。
## 1. 自動戰鬥開著、封隙要的陣形和目前不同：先自動換成可用的陣形（快封那個優先），換好才走進去；
##    整段沒有反噬（wrong_penalties 0、隊長血量不降）。
## 2. 換不了（陣形鈕冷卻中）：隊長停在圈外（離封隙中心 AUTO_SEAL_WAIT 左右），不走進去；原本就在圈邊的會先退出來。
## 3. 第二局起自動戰鬥的預設：照玩家上次自己的選擇；玩家從沒自己開過時維持關閉（R94 是「沒選過就開」）。
## 舊寫法（679ee30）：自動戰鬥不看陣形，直接走進封隙中心，每 2.5 秒反噬扣 8 血；沒選過的第二局預設開。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}

var gm: Node
var meta: Node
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


func _b(value: Variant) -> bool:
	return value is bool and value


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	await _default_rules()
	await _wrong_formation_switches()
	await _cannot_switch_waits_outside(Vector2(-360, 140), "from far away")
	await _cannot_switch_waits_outside(Vector2(70, 0), "from the seal's edge")
	await _right_formation_walks_in()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_1_AUTO_SEAL_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _fresh_save() -> void:
	meta.debug_use_save_path("user://r94_1_auto_seal_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_1_auto_seal_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	meta.seal_lesson_seen = false
	FLAGS.reset()


func _open(hints: Dictionary, size: Vector2i, seed_value: int) -> Dictionary:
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
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	_clear_enemies()
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _clear_enemies() -> void:
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") != false:
			(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)


# 3. 預設值規則（手機）：第一局關；完成第一次封隙後照玩家上次自己的選擇，沒選過維持關；桌機一律關。
func _default_rules() -> void:
	_fresh_save()
	var ctx := await _open(PHONE, Vector2i(390, 844), 94111)
	check(not _b(gm.auto_battle_enabled), "first phone run: auto battle starts off")
	await _close(ctx)
	FLAGS.mark_done(FLAGS.SEAL_GUIDE)
	check(FLAGS.auto_battle_choice() < 0, "the save has never chosen auto battle")
	ctx = await _open(PHONE, Vector2i(390, 844), 94112)
	check(not _b(gm.auto_battle_enabled), "second phone run, never chose auto battle: it stays off (R94 turned it on)")
	var hud: Node = ctx.hud
	hud._toggle_auto_battle()
	check(_b(gm.auto_battle_enabled) and FLAGS.auto_battle_choice() == 1, "the player turns auto battle on and the choice is saved")
	await _close(ctx)
	ctx = await _open(PHONE, Vector2i(390, 844), 94113)
	check(_b(gm.auto_battle_enabled), "next phone run follows the player's ON choice")
	hud = ctx.hud
	hud._toggle_auto_battle()
	check(not _b(gm.auto_battle_enabled) and FLAGS.auto_battle_choice() == 0, "the player turns it off again")
	await _close(ctx)
	ctx = await _open(PHONE, Vector2i(390, 844), 94114)
	check(not _b(gm.auto_battle_enabled), "next phone run follows the player's OFF choice")
	await _close(ctx)
	FLAGS.remember_auto_battle(true)
	ctx = await _open(DESKTOP, Vector2i(1280, 720), 94115)
	check(not _b(gm.auto_battle_enabled), "desktop starts with auto battle off whatever the phone choice")
	await _close(ctx)


# 開好一道「兩翼包抄」封隙（要圓陣或散兵；開局楔形不對），自動戰鬥開著，隊長放在 offset。
func _wrong_seal_fixture(seed_value: int, offset: Vector2) -> Dictionary:
	_fresh_save()
	FLAGS.mark_done(FLAGS.SEAL_GUIDE)
	meta.seal_lesson_seen = true
	var ctx := await _open(PHONE, Vector2i(390, 844), seed_value)
	var relay: Node = ctx.relay
	gm.auto_upgrade_enabled = true
	gm.set_auto_battle(true, false)
	relay.step = 1
	relay.pressure.configure(relay.anchor, 1)
	# 只量反噬：這一波的攻擊本身（落點傷害）先關掉，隊長掉的血只可能來自反噬。
	relay.pressure.enabled = false
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) + 0.5
	gm.player.global_position = relay.anchor + offset
	for member in gm.squad_manager.get_members():
		if member != gm.player:
			member.global_position = gm.player.global_position + Vector2(24, 0)
	var camera := gm.player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
	ctx["accepted"] = Array(relay.accepted_formations())
	return ctx


# 跑 frames 格，記下最近距離、第一次站進圈時的陣形、反噬次數與最低血量。
func _drive(ctx: Dictionary, frames: int) -> Dictionary:
	var relay: Node = ctx.relay
	var out := {"nearest": INF, "entered_with": "", "hp_start": float(gm.player.current_hp), "hp_min": float(gm.player.current_hp), "last_distance": 0.0}
	for i in range(frames):
		_clear_enemies()
		if paused:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		await process_frame
		var distance: float = gm.player.global_position.distance_to(relay.anchor)
		out.nearest = minf(float(out.nearest), distance)
		out.last_distance = distance
		out.hp_min = minf(float(out.hp_min), float(gm.player.current_hp))
		if str(out.entered_with) == "" and distance <= float(relay.CAPTAIN_RADIUS):
			out.entered_with = str(gm.squad_manager.get_formation_id())
	out["wrong"] = int(relay.wrong_penalties)
	out["local"] = [snappedf(gm.player.global_position.x - relay.anchor.x, 0.1), snappedf(gm.player.global_position.y - relay.anchor.y, 0.1)]
	var spot: Vector2 = gm.auto_seal_wait_spot(relay, gm.player.global_position) - relay.anchor if gm.has_method("auto_seal_wait_spot") else Vector2.ZERO
	out["spot"] = [snappedf(spot.x, 0.1), snappedf(spot.y, 0.1)]
	out["formation"] = str(gm.squad_manager.get_formation_id())
	out["switches"] = int(gm.get("auto_seal_switches")) if gm.get("auto_seal_switches") != null else 0
	return out


# 1. 陣形不對、可以換：先換成快封的陣形，換好才走進去，沒有反噬。
func _wrong_formation_switches() -> void:
	var ctx := await _wrong_seal_fixture(94121, Vector2(-360, 140))
	var relay: Node = ctx.relay
	var accepted: Array = ctx.accepted
	check(str(relay.pressure.kind) == "pincer" and not accepted.has(str(gm.squad_manager.get_formation_id())), "fixture: the open seal needs %s, the squad holds %s" % [str(accepted), str(gm.squad_manager.get_formation_id())])
	gm.squad_manager.formation_cooldown = 0.0
	var run := await _drive(ctx, 300)
	evidence["switches"] = run
	var fast: String = str(accepted[0]) if not accepted.is_empty() else ""
	check(str(run.formation) == fast, "auto battle switched to the fast-seal formation %s (holds %s)" % [fast, str(run.formation)])
	check(float(run.nearest) <= float(relay.CAPTAIN_RADIUS), "after switching the captain walks onto the seal (nearest %.0f)" % float(run.nearest))
	check(str(run.entered_with) != "" and accepted.has(str(run.entered_with)), "the captain only steps in with an accepted formation (entered with %s)" % str(run.entered_with))
	check(int(run.wrong) == 0, "no backlash on the way in (%d)" % int(run.wrong))
	check(float(run.hp_min) >= float(run.hp_start), "the captain loses no HP to backlash (%.0f → %.0f)" % [float(run.hp_start), float(run.hp_min)])
	await _close(ctx)


# 2. 陣形不對、換不了（冷卻中）：停在圈外，不走進去。
func _cannot_switch_waits_outside(offset: Vector2, label: String) -> void:
	var ctx := await _wrong_seal_fixture(94122, offset)
	var relay: Node = ctx.relay
	var held := str(gm.squad_manager.get_formation_id())
	gm.squad_manager.formation_cooldown = 999.0
	var run := await _drive(ctx, 300)
	evidence["cooldown " + label] = run
	var wait: float = float(gm.get("AUTO_SEAL_WAIT")) if gm.get("AUTO_SEAL_WAIT") != null else 100.0
	check(str(run.formation) == held, "%s: on cooldown the formation stays %s" % [label, held])
	check(float(run.nearest) > float(relay.CAPTAIN_RADIUS), "%s: the captain never steps into the seal (nearest %.0f, seal radius %.0f)" % [label, float(run.nearest), float(relay.CAPTAIN_RADIUS)])
	check(absf(float(run.last_distance) - wait) <= 20.0, "%s: the captain waits just outside the seal (%.0f from the centre)" % [label, float(run.last_distance)])
	check(int(run.wrong) == 0 and float(run.hp_min) >= float(run.hp_start), "%s: no backlash, no HP lost (%d, %.0f → %.0f)" % [label, int(run.wrong), float(run.hp_start), float(run.hp_min)])
	check(not bool(relay.pressure.contains_danger(gm.player.global_position)), "%s: the waiting spot is outside this wave's danger area" % label)
	# 冷卻結束就換陣、走進去
	gm.squad_manager.formation_cooldown = 0.0
	var after := await _drive(ctx, 300)
	check(float(after.nearest) <= float(relay.CAPTAIN_RADIUS) and int(after.wrong) == 0, "%s: once the button is ready it switches and walks in without backlash (nearest %.0f, backlash %d)" % [label, float(after.nearest), int(after.wrong)])
	await _close(ctx)


# 陣形本來就對：照 R94 直接走進去（不多換一次陣形）。
func _right_formation_walks_in() -> void:
	var ctx := await _wrong_seal_fixture(94123, Vector2(-360, 140))
	var relay: Node = ctx.relay
	var accepted: Array = ctx.accepted
	gm.squad_manager.set_formation(str(accepted[0]), true)
	gm.squad_manager.formation_cooldown = 0.0
	var before := int(gm.get("auto_seal_switches")) if gm.get("auto_seal_switches") != null else 0
	var run := await _drive(ctx, 300)
	check(float(run.nearest) <= float(relay.CAPTAIN_RADIUS) and int(run.wrong) == 0, "right formation: the captain walks straight onto the seal (nearest %.0f)" % float(run.nearest))
	check(int(run.switches) == before, "right formation: no extra switch")
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_AUTO_SEAL_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_AUTO_SEAL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
