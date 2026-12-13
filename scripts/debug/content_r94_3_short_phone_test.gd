extends SceneTree

## R94.3 第 6 項：320×568 這類很矮的手機，上方提示超過畫面高度 30%（R94.2 回報：連斬框本身就在畫面 33% 的位置，
## 任務列四行時加一條提示是 30～32%）。量法和 R94.2 一樣（content_r94_2_top_hints_test）：直拿手機時量所有看得到的
## 上方提示（血量列、擊殺框、計時、任務列、連斬／精英框、提示框）的下緣。
## 量很矮的手機：320×568（iPhone SE 第一代）、360×640（矮的安卓）、375×667（iPhone SE 第二、三代），
## 任務列有預警（busy，三到四行）和沒有預警（calm）兩種。
## 1. 平常（連斬數在跑、沒有精英或頭目）：上方合計在畫面高度 30% 以內。
##    新寫法：矮手機的任務列用短的目標（一行），連斬數不另佔一格（只在精英、頭目出現時顯示那一格）。
##    舊寫法（66eea90）：連斬框固定在任務列下面，320×568 到 38%，375×667 也到 32.5%。
## 2. 精英或頭目在場：那一格照樣顯示（頭目血量、精英攻防不能看不到），任務列整個在 30% 線以上、
##    任務列的字完整；這時整體會超過 30%（原因寫在 docs/CODEX_RESPONSE_R94_3A.md）。
## 3. 大橫幅提示（同隊加成、封隙獎勵）：看得到、字不小於 12px、不蓋任務列；收起來後精英框回來。
##    這時整體也會超過 30%（568 高的 30% 是 170px，血量列到 86px，剩 84px 放不下兩行任務列加一條提示）。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const SHORT_PHONES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(360, 640), Vector2i(375, 667)]
const SEAL_REWARD := "封隙 1/3｜第 2 道已開啟・加成 5 秒・金幣 +30・最終頭目 -15%"
const SHARE := 0.30

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var keep_guards := true


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	for size in SHORT_PHONES:
		await _portrait(size)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_3_SHORT_PHONE_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _bond_text() -> String:
	return "同隊加成「燼脈聯爆」\n燼焰擲彈兵＋脈衝工匠同隊\n爆炸範圍 +20%"


func _open(size: Vector2i, seed_value: int) -> Dictionary:
	meta.debug_use_save_path("user://r94_3_short_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_short_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	var hints := PHONE.duplicate()
	hints["native_ui_size"] = Vector2(size)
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
	view.size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x)))
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "size": size}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


# 連斬數一直在跑；keep_guards 為 false 時精英也移開（平常的樣子）。
func _step(frames: int) -> void:
	for i in range(frames):
		gm.combo_count = 120
		gm.combo_last_kill_time = gm.elapsed_time
		if not keep_guards and is_instance_valid(gm.tactical_director):
			gm.tactical_director.guard_refs.clear()
		for enemy in get_nodes_in_group("enemies"):
			if enemy is Node2D and enemy.get("is_active") != false and (not keep_guards or int(enemy.get("tactical_min_cycles")) <= 0):
				(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)
		if paused:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		await process_frame


func _busy_top(ctx: Dictionary, warned: bool) -> void:
	var relay: Node = ctx.relay
	relay.step = 1
	relay.pressure.configure(relay.anchor, 1)
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) + (0.2 if warned else -20.0)
	gm.captain_damage_total = 20000.0
	gm.member_damage_total = 2000.0
	gm.player.global_position = relay.anchor + Vector2(0, 260)
	await _step(4)
	relay.pressure.started = warned
	if warned:
		relay.pressure._lock_warning(2.0)
	var hud: Node = ctx.hud
	hud.toast_queue.clear()
	hud.toast_showing = false
	hud.toast_current_text = ""
	await _step(30)


func _top_parts(hud: Node, view: Vector2) -> Dictionary:
	var parts := {}
	var bottom := 0.0
	for name in ["HUDPanel", "ScorePanel", "TimeLabel", "TacticalHint", "ToastPanel"]:
		var control := hud.root.find_child(name, true, false) as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().position.y < view.y * 0.6:
			bottom = maxf(bottom, control.get_global_rect().end.y)
			parts[name] = snappedf(control.get_global_rect().end.y, 0.1)
	var readout := hud.root.find_child("CombatReadout", true, false) as Control
	if readout != null and readout.is_visible_in_tree() and readout.get("panel") is Control:
		var box := (readout.get("panel") as Control).get_global_rect()
		bottom = maxf(bottom, box.end.y)
		parts["CombatReadout"] = snappedf(box.end.y, 0.1)
	return {"bottom": bottom, "share": snappedf(bottom / view.y, 0.001), "parts": parts, "bar": str(hud.tactical_hint.text).replace("\n", "/")}


# 任務列每一行都放得下（字不被裁掉）、不小於 12px。
func _bar_fits(hud: Node) -> bool:
	var bar: Label = hud.tactical_hint
	if bar == null or not bar.is_visible_in_tree():
		return true
	var font: Font = bar.get_theme_font("font")
	var font_size: int = bar.get_theme_font_size("font_size")
	if font_size < 12:
		return false
	for line in str(bar.text).split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > bar.size.x + 1.0:
			return false
	return true


func _show_notice(ctx: Dictionary, text: String, bond: bool) -> void:
	var hud: Node = ctx.hud
	hud.toast_queue.clear()
	hud.toast_showing = false
	if bond:
		gm.squad_manager.bond_reveal_text = text
		gm.squad_manager.bond_reveal_timer = 4.0
	hud._on_toast_requested(text)
	await _step(4)


func _portrait(size: Vector2i) -> void:
	var label := "%dx%d" % [size.x, size.y]
	var ctx := await _open(size, 94331)
	var hud: Node = ctx.hud
	var view := Vector2(size)
	var limit := view.y * SHARE
	var rows := {}
	for state in ["busy", "calm"]:
		# 2. 精英在場（有預警時精英跟著來）：精英框照樣顯示，任務列在 30% 線以上
		keep_guards = state == "busy"
		await _busy_top(ctx, state == "busy")
		var before := _top_parts(hud, view)
		rows[state + (" elite" if keep_guards else " start")] = before
		if keep_guards:
			check(before.parts.has("CombatReadout"), "%s %s: the elite box still shows when an elite is near (%s)" % [label, state, str(before.parts)])
			check(float(before.parts.get("TacticalHint", 0.0)) <= limit + 0.5, "%s %s: the top bar ends above the 30%% line (%.1f of %.1f; %s)" % [label, state, float(before.parts.get("TacticalHint", 0.0)), limit, before.bar])
			check(_bar_fits(hud), "%s %s: with the elite box, every top-bar line still fits (%s)" % [label, state, before.bar])
		# 3. 大橫幅提示
		for kind in ["bond", "seal"]:
			var text := _bond_text() if kind == "bond" else SEAL_REWARD
			await _show_notice(ctx, text, kind == "bond")
			var top := _top_parts(hud, view)
			var notice_rect: Rect2 = hud.toast_panel.get_global_rect()
			var bar_rect: Rect2 = hud.tactical_hint.get_global_rect()
			var font_size: int = hud.toast_label.get_theme_font_size("font_size")
			top["notice"] = [roundi(notice_rect.position.x), roundi(notice_rect.position.y), roundi(notice_rect.size.x), roundi(notice_rect.size.y)]
			top["font"] = font_size
			rows[state + " " + kind] = top
			check(hud.toast_panel.is_visible_in_tree() and top.parts.has("ToastPanel"), "%s %s %s: the notice shows at the top (%s)" % [label, state, kind, str(top.parts)])
			check(font_size >= 12, "%s %s %s: the notice text stays at 12px or more (%d)" % [label, state, kind, font_size])
			check(not notice_rect.intersects(bar_rect.grow(-1.0)), "%s %s %s: the notice does not cover the top bar (%s vs %s)" % [label, state, kind, str(notice_rect), str(bar_rect)])
			hud.toast_queue.clear()
			hud.toast_remaining = 0.0
			gm.squad_manager.bond_reveal_timer = 0.0
			await _step(8)
			var after := _top_parts(hud, view)
			check(not after.parts.has("ToastPanel") and after.parts.has("CombatReadout") == before.parts.has("CombatReadout"), "%s %s %s: when the notice goes, the top is as before (%s)" % [label, state, kind, str(after.parts)])
		# 1. 平常：連斬數在跑，沒有精英、頭目
		keep_guards = false
		await _busy_top(ctx, state == "busy")
		var normal := _top_parts(hud, view)
		rows[state + " normal"] = normal
		check(not normal.parts.has("CombatReadout"), "%s %s: the plain combo counter takes no row on a short phone (%s)" % [label, state, str(normal.parts)])
		check(float(normal.share) <= SHARE + 0.0005, "%s %s: with only the combo counter running, everything at the top ends at %.1f%% of the screen height (≤ 30%%; %s)" % [label, state, float(normal.share) * 100.0, str(normal.parts)])
		check(_bar_fits(hud), "%s %s: every top-bar line fits at 12px or more (%s)" % [label, state, normal.bar])
	evidence[label] = rows
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_SHORT_PHONE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_SHORT_PHONE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
