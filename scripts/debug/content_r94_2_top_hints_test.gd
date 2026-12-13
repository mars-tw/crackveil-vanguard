extends SceneTree

## R94.2 P1-D：上方提示疊三層（第三次體驗試玩手 008、022、029、099；平 012）：
## 直拿手機時任務列、精英進度框（連斬框的位置）、連動大橫幅／封隙獎勵大橫幅同時出現，最多蓋住畫面上方 36～39%。
## 舊寫法（ded164b）：提示一律放在連斬框下面（390×844 到畫面 35%）。
## 新寫法：直拿手機時所有上方提示的下緣不超過畫面高度 30%：
##   放在連斬框下面會超過 30% 時，提示借用連斬框的位置，連斬框先讓開（輪流顯示），提示收起來就回來；
##   還放不下就縮字（最小 12px）；任務列四行以上（窄手機的預警）時縮到 12px 緊貼任務列下面、連斬框讓開（提示不能看不到）。
## 橫拿手機（橫 017；任務列在最上面一排的 915×412、844×390、932×430）：連動大橫幅不出現在戰場正中央（隊長正上方），
##   改放左上、借用連斬框的位置；字改白話三行「連動「…」／…同隊／效果」。
## 測試：同時有三行任務列、精英進度框（或連斬框），再跳出連動與封隙獎勵兩種大橫幅，量所有看得到的上方提示的下緣。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const PORTRAITS: Array[Vector2i] = [Vector2i(360, 780), Vector2i(390, 844), Vector2i(430, 932)]
# 667 寬的窄橫拿任務列在第二排，提示照 R93.2 原本的位置（任務列下面），這裡不量。
const LANDSCAPES: Array[Vector2i] = [Vector2i(915, 412), Vector2i(844, 390), Vector2i(932, 430)]
const SEAL_REWARD := "封隙 1/3｜第 2 道已開啟・加成 5 秒・金幣 +30・最終頭目 -15%"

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
	_bond_words()
	for size in PORTRAITS:
		await _portrait(size)
	for size in LANDSCAPES:
		await _landscape(size)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_2_TOP_HINTS_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _bond_text() -> String:
	var squad_script: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var effect := str((squad_script.get("BOND_BASE_EFFECT") as Dictionary).get("bond_ember_pulse", ""))
	# 和 squad_manager.gd 組字的方式一樣（舊版是「燼脈聯爆｜燼焰擲彈兵＋脈衝工匠\n爆裂範圍 +8%」）。
	var source: String = FileAccess.get_file_as_string("res://scripts/heroes/squad_manager.gd")
	if source.contains("bond_reveal_text = \"連動「%s」\\n%s同隊\\n%s\""):
		return "連動「燼脈聯爆」\n燼焰擲彈兵＋脈衝工匠同隊\n%s" % effect
	# R94.3：「連動」改「同隊加成」，和升級卡一樣。
	if source.contains("bond_reveal_text = \"同隊加成「%s」\\n%s同隊\\n%s\""):
		return "同隊加成「燼脈聯爆」\n燼焰擲彈兵＋脈衝工匠同隊\n%s" % effect
	# R94.3 整合：統一成「羈絆」，和升級卡、結算、主選單說明同一個詞。
	if source.contains("bond_reveal_text = \"羈絆「%s」\\n%s同隊\\n%s\""):
		return "羈絆「燼脈聯爆」\n燼焰擲彈兵＋脈衝工匠同隊\n%s" % effect
	return "燼脈聯爆｜燼焰擲彈兵＋脈衝工匠\n%s" % effect


# 白話：連動的大橫幅
func _bond_words() -> void:
	var squad_script: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var effects: Dictionary = squad_script.get("BOND_BASE_EFFECT")
	evidence["bond_effects"] = effects
	check(str(effects.get("bond_captain_shepherd", "")) != "裂傀強化", "the shepherd bond says what it does (%s)" % str(effects.get("bond_captain_shepherd", "")))
	check(not str(effects.get("bond_void_rail", "")).contains("貫槍"), "the rail bond says what it does (%s)" % str(effects.get("bond_void_rail", "")))
	var text := _bond_text()
	evidence["bond_text"] = text
	check((text.begins_with("連動「") or text.begins_with("同隊加成「") or text.begins_with("羈絆「")) and text.contains("同隊"), "the bond banner reads plainly (%s)" % text.replace("\n", "/"))


func _open(size: Vector2i, seed_value: int) -> Dictionary:
	meta.debug_use_save_path("user://r94_2_top_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_top_campaign_%d.cfg" % Time.get_ticks_usec()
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


func _step(frames: int) -> void:
	for i in range(frames):
		gm.combo_count = 120
		gm.combo_last_kill_time = gm.elapsed_time
		for enemy in get_nodes_in_group("enemies"):
			if enemy is Node2D and enemy.get("is_active") != false and int(enemy.get("tactical_min_cycles")) <= 0:
				(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)
		if paused:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		await process_frame


# 任務列三行左右（預警＋回答）＋連斬框
func _busy_top(ctx: Dictionary, warned: bool = true) -> void:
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
	# 連斬框每 0.1 秒排一次版，多等幾格讓它排好（剛開局時字級還在變，框會暫時比較高）。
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
	return {"bottom": bottom, "share": bottom / view.y, "parts": parts}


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
	var ctx := await _open(size, 94241)
	var hud: Node = ctx.hud
	var view := Vector2(size)
	var rows := {}
	# busy：任務列有預警和回答（360 寬時四行）；calm：預警還沒來（任務列兩、三行）。
	for state in ["busy", "calm"]:
		await _busy_top(ctx, state == "busy")
		var base := _top_parts(hud, view)
		check(base.parts.has("CombatReadout"), "%s %s: fixture shows the combo/elite box (%s)" % [label, state, str(base.parts)])
		rows[state + " base"] = base
		for kind in ["bond", "seal"]:
			var text := _bond_text() if kind == "bond" else SEAL_REWARD
			await _show_notice(ctx, text, kind == "bond")
			var top := _top_parts(hud, view)
			var notice_rect: Rect2 = hud.toast_panel.get_global_rect()
			var font_size: int = hud.toast_label.get_theme_font_size("font_size")
			top["notice"] = [roundi(notice_rect.position.x), roundi(notice_rect.position.y), roundi(notice_rect.size.x), roundi(notice_rect.size.y)]
			top["font"] = font_size
			rows[state + " " + kind] = top
			check(hud.toast_panel.is_visible_in_tree() and top.parts.has("ToastPanel"), "%s %s %s: the notice shows at the top (%s)" % [label, state, kind, str(top.parts)])
			check(font_size >= 12, "%s %s %s: the notice text stays at 12px or more (%d)" % [label, state, kind, font_size])
			var bar_bottom := float(top.parts.get("TacticalHint", 0.0))
			if bar_bottom <= view.y * 0.215:
				check(float(top.share) <= 0.30 + 0.0005, "%s %s %s: everything at the top ends at %.1f%% of the screen height (≤ 30%%; %s)" % [label, state, kind, float(top.share) * 100.0, str(top.parts)])
			else:
				# 任務列四行以上（窄手機的預警）：縮到 12px 緊貼任務列下面、連斬框讓開，盡量少超過。
				check(font_size == 12 and notice_rect.position.y <= bar_bottom + 7.0 and not top.parts.has("CombatReadout"), "%s %s %s: with a tall top bar the notice sits right under it at 12px and the combo box gives way (%s, font %d)" % [label, state, kind, str(top.parts), font_size])
			# 收起來之後連斬框回來
			hud.toast_queue.clear()
			hud.toast_remaining = 0.0
			gm.squad_manager.bond_reveal_timer = 0.0
			await _step(8)
			var after := _top_parts(hud, view)
			check(not after.parts.has("ToastPanel") and after.parts.has("CombatReadout"), "%s %s %s: when the notice goes, the combo/elite box is back (%s)" % [label, state, kind, str(after.parts)])
	evidence[label] = rows
	await _close(ctx)


func _landscape(size: Vector2i) -> void:
	var label := "%dx%d" % [size.x, size.y]
	var ctx := await _open(size, 94242)
	var hud: Node = ctx.hud
	var view := Vector2(size)
	await _busy_top(ctx)
	await _show_notice(ctx, _bond_text(), true)
	var panel: Control = hud.toast_panel
	var rect := panel.get_global_rect()
	var captain := Vector2.ZERO
	if is_instance_valid(gm.player):
		var to_layout: Transform2D = hud.root.get_global_transform_with_canvas().affine_inverse() * (gm.player as Node2D).get_viewport().get_canvas_transform()
		captain = to_layout * (gm.player as Node2D).global_position
	evidence[label] = {"notice": [roundi(rect.position.x), roundi(rect.position.y), roundi(rect.size.x), roundi(rect.size.y)], "captain": [roundi(captain.x), roundi(captain.y)], "text": hud.toast_label.text.replace("\n", "/")}
	check(panel.is_visible_in_tree(), "%s: the bond banner shows" % label)
	check(rect.get_center().x < view.x * 0.3 and rect.end.x <= view.x * 0.45 + 1.0, "%s: the bond banner sits on the left, not in the middle of the battlefield (%s; width %.0f)" % [label, str(rect), view.x])
	check(captain == Vector2.ZERO or not rect.grow(24.0).has_point(captain), "%s: the bond banner is not on the captain (%s, captain %s)" % [label, str(rect), str(captain)])
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_TOP_HINTS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_TOP_HINTS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
