extends SceneTree

## R94.1 P1：第二、三道封隙要換陣，說明全是術語（體驗試玩手 014、022、064；橫 020）。
## 1. 第一次遇到「陣形不對」：和第一道一樣帶領：右下陣形鈕有脈動框，上方白話寫
##    「這道要換成圓陣：點右下「陣形」」；帶領期站進封隙只提醒、不扣血，換對之前帶領不會在 6 秒就消失。
## 2. 換對了：上方改成「陣形對了：走進發光的圈」，帶領收起；之後照原規則（站錯會扣血）。一直不換，30 秒後也照原規則。
## 3. 術語白話：反噬寫「陣形不對，扣血了」，不再出現「錯陣反噬」「進度歸零」；預警寫「圓陣最快／散兵也行」，
##    不再出現「快封／慢封」。
## 4. 直拿手機：三行目標＋大橫幅不能同時蓋住上方將近一半（手 062、068、096）：封隙預警收進任務列、不另開橫幅，
##    「隊員傷害 ×2.4」不再把目標行折成第三行；上方資訊的最下緣就是連斬框（390×844 以上不超過畫面高度 31%）。
## 舊寫法（679ee30）：課程 6 秒就結束、之後站錯每 2.5 秒扣 8 血；上方是「圓陣封得快回8血，散兵封得慢回16血」；
## 直拿時預警另開一條橫幅在連斬框下面（390×844 下緣到畫面 35%）。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const JARGON := ["錯陣反噬", "進度歸零", "快封", "慢封", "封得快", "封得慢"]
const PORTRAITS: Array[Vector2i] = [Vector2i(320, 568), Vector2i(360, 780), Vector2i(390, 844), Vector2i(430, 932)]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var toasts: Array[String] = []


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
	gm.toast_requested.connect(func(message: String) -> void: toasts.append(message))
	await _guided_wrong_formation(true)
	await _guided_wrong_formation(false)
	_plain_words()
	for size in PORTRAITS:
		await _top_stack(size)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_1_FORMATION_GUIDE_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _open(size: Vector2i, seed_value: int) -> Dictionary:
	var hints := PHONE.duplicate()
	hints["mobile_os"] = true
	hints["native_form_factor"] = "phone"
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
	_clear_enemies()
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "size": size}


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


func _new_player_save() -> void:
	meta.debug_use_save_path("user://r94_1_guide_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_1_guide_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	FLAGS.reset()
	# 第一道封隙的帶領已做完（新玩家），陣形教學還沒看過：下一道封隙就是第一次「陣形不對」。
	FLAGS.mark_done(FLAGS.SEAL_GUIDE)
	meta.seal_lesson_seen = false


func _step(ctx: Dictionary, frames: int, on_seal: bool) -> void:
	var relay: Node = ctx.relay
	for i in range(frames):
		_clear_enemies()
		if on_seal:
			gm.player.global_position = relay.anchor
		if paused:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		await process_frame


func _bar(ctx: Dictionary) -> String:
	return str(ctx.hud.tactical_hint.text)


func _first_line(ctx: Dictionary) -> String:
	return _bar(ctx).get_slice("\n", 0)


# 1 + 2：第二道封隙（兩翼包抄，要圓陣或散兵），新玩家拿著開局的楔形。
func _guided_wrong_formation(switch_later: bool) -> void:
	_new_player_save()
	var ctx := await _open(Vector2i(390, 844), 94131 if switch_later else 94132)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	var label := "switches" if switch_later else "never switches"
	relay.step = 1
	relay.pressure.configure(relay.anchor, 1)
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) - 1.9
	gm.player.global_position = relay.anchor + Vector2(0, 220)
	await _step(ctx, 6, false)
	var first := _first_line(ctx)
	evidence[label + " first line"] = first
	check(str(relay.pressure.kind) == "pincer" and str(gm.squad_manager.get_formation_id()) == "wedge", "%s: fixture is a pincer seal with the opening wedge" % label)
	check(first.begins_with("這道要換成圓陣：") and first.contains("「陣形」"), "%s: the bar says in plain words which formation and where to switch (%s)" % [label, first])
	check(first.contains("右下"), "%s: the bar names where the formation button is (%s)" % [label, first])
	for word in JARGON:
		check(not _bar(ctx).contains(word), "%s: the guide bar has no jargon %s (%s)" % [label, word, _bar(ctx).replace("\n", "/")])
	var pointer: Dictionary = hud.lesson_pointer_probe()
	check(bool(pointer.get("visible", false)) and (pointer.get("rect", Rect2()) as Rect2).encloses(pointer.get("button", Rect2()) as Rect2), "%s: a frame pulses on the formation button" % label)
	# 站進封隙（陣形不對）：帶領期只提醒、不扣血；超過原本 6 秒仍然如此。
	var hp_start := float(gm.player.current_hp)
	await _step(ctx, 60 * 9, true)
	check(gm.elapsed_time > float(relay.lesson_until) + 1.0, "%s: the run went past the old 6 s lesson (%.1f > %.1f)" % [label, gm.elapsed_time, float(relay.lesson_until)])
	check(int(relay.wrong_penalties) == 0, "%s: standing on the seal with the wrong formation costs nothing while guided (%d backlash)" % [label, int(relay.wrong_penalties)])
	check(float(gm.player.current_hp) >= hp_start, "%s: no HP lost while guided (%.0f → %.0f)" % [label, hp_start, float(gm.player.current_hp)])
	check(int(relay.get("guide_reminders")) >= 1 if relay.get("guide_reminders") != null else false, "%s: stepping in with the wrong formation counts as a reminder" % label)
	check(bool(relay.lesson_active()) and _first_line(ctx).begins_with("這道要換成圓陣"), "%s: the guide stays up until the formation is right (%s)" % [label, _first_line(ctx)])
	check(bool(hud.lesson_pointer_probe().get("visible", false)), "%s: the formation button keeps its frame while guided" % label)
	if switch_later:
		gm.squad_manager.set_formation("ring", true)
		await _step(ctx, 3, true)
		var fixed := _first_line(ctx)
		evidence["after switch"] = fixed
		check(fixed.begins_with("陣形對了"), "after switching to the ring the bar says it is right (%s)" % fixed)
		await _step(ctx, 60 * 4, false)
		check(not bool(relay.lesson_active()), "the guide closes a few seconds after the switch")
	else:
		# 一直不換：30 秒後照原規則
		while gm.elapsed_time < float(relay.lesson_started_at) + float(relay.FORMATION_GUIDE_MAX) + 0.5:
			await _step(ctx, 30, true)
		check(not bool(relay.lesson_active()), "never switching: the guide ends after %.0f s" % float(relay.FORMATION_GUIDE_MAX))
	# 帶領之後：陣形不對站進去照原規則扣血，白話提示。
	gm.squad_manager.formation_cooldown = 0.0
	gm.squad_manager.set_formation("wedge", true)
	relay.wrong_timer = 0.0
	toasts.clear()
	await _step(ctx, 90, true)
	var wrong := int(relay.wrong_penalties)
	check(wrong >= 1, "%s: after the guide a wrong formation on the seal is a backlash again (%d)" % [label, wrong])
	var notice := ""
	for message in toasts:
		if message.contains("扣血"):
			notice = message
	evidence[label + " backlash notice"] = notice
	check(notice.begins_with("陣形不對，扣血了") and notice.contains("圓陣最快") and notice.contains("散兵也行"), "%s: the backlash says it in plain words (%s)" % [label, notice])
	var line := _bar(ctx)
	for word in JARGON:
		check(not notice.contains(word) and not line.contains(word), "%s: no jargon %s after a backlash (%s | %s)" % [label, word, notice, line.replace("\n", "/")])
	await _close(ctx)


func _plain_words() -> void:
	var pressure: GDScript = load("res://scripts/services/encounter_pressure.gd")
	var hud: GDScript = load("res://scripts/ui/hud.gd")
	for kind in ["front", "pincer", "artillery"]:
		var text: String = pressure.choice_text(kind, "")
		# R94.3：hud 照新的白話後半截「・較慢陣形・反擊 N 秒」切。
		var shown := text.get_slice("・較慢陣形", 0)
		check(shown.contains("最快") and shown.contains("也行") and not shown.contains("快封") and not shown.contains("慢封"), "%s warning reads plainly: %s" % [kind, shown])
		check(hud.is_seal_warning_text("兩翼包抄｜預警・" + shown), "the HUD still recognises the plain %s warning" % kind)


# 4. 直拿手機：預警、反噬、隊員傷害加成、連斬同時出現時，上方不超過畫面 30%，也沒有另一條預警橫幅。
func _top_stack(size: Vector2i) -> void:
	meta.debug_use_save_path("user://r94_1_guide_stack_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_1_guide_stack_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	var ctx := await _open(size, 94133)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	var label := "%dx%d" % [size.x, size.y]
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	relay.step = 1
	relay.pressure.configure(relay.anchor, 1)
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) + 0.2
	gm.captain_damage_total = 20000.0
	gm.member_damage_total = 2000.0
	gm.combo_count = 120
	gm.player.global_position = relay.anchor + Vector2(0, 260)
	await _step(ctx, 3, false)
	# 先清掉開局的換陣小提示，讓封隙預警成為目前的提示（和截圖手 096 同一個情況）。
	hud.toast_queue.clear()
	hud.toast_showing = false
	hud.toast_current_text = ""
	relay.wrong_timer = 2.0
	relay.pressure.started = true
	gm.combo_last_kill_time = gm.elapsed_time
	relay.pressure._lock_warning(2.0)
	for i in range(5):
		gm.combo_count = 120
		gm.combo_last_kill_time = gm.elapsed_time
		await _step(ctx, 1, false)
	gm.emit_stats()
	await _step(ctx, 2, false)
	var view := Vector2(size)
	var bottom := 0.0
	var parts := {}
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
	var banner_visible: bool = hud.toast_panel.is_visible_in_tree()
	var share := bottom / view.y
	evidence["stack " + label] = {"bottom": snappedf(bottom, 0.1), "share": snappedf(share, 0.001), "parts": parts, "banner": banner_visible, "toast": hud.toast_current_text, "bar": _bar(ctx).replace("\n", "/")}
	check(str(hud.toast_current_text).contains("｜預警・"), "%s: fixture has the seal warning as the current notice (%s)" % [label, hud.toast_current_text])
	# R94.3（很矮的直拿手機，排版高度 <700）：單純的連斬數不另佔一格（content_r94_3_short_phone_test），
	# 這時上方的最下緣是任務列，要在畫面高度 30% 以內；其他尺寸照原本量連斬框。
	var short_phone := size.y < 700
	check(parts.has("CombatReadout") != short_phone, "%s: fixture shows the combo box (on a short phone the plain combo counter takes no row)" % label)
	check(not banner_visible, "%s: the seal warning folds into the top bar instead of opening a banner" % label)
	check(_bar(ctx).contains("圓陣最快"), "%s: the top bar carries the warning's answer (%s)" % [label, _bar(ctx).replace("\n", "/")])
	check(not _bar(ctx).contains("隊員傷害"), "%s: the catch-up tag no longer folds the goal into a third line (%s)" % [label, _bar(ctx).replace("\n", "/")])
	# 上方資訊的最下緣就是連斬框（固定位置）：預警、反噬、加成都不再往下多加一塊。舊寫法 390×844 多一條橫幅到 35%。
	if short_phone:
		check(bottom <= float(parts.get("TacticalHint", 0.0)) + 0.5 and share <= 0.30 + 0.0005, "%s: nothing extends below the top bar, which ends within 30%% (top HUD ends at %.0f, %.1f%%)" % [label, bottom, share * 100.0])
	else:
		check(bottom <= float(parts.get("CombatReadout", 0.0)) + 0.5, "%s: nothing extends below the combo box (top HUD ends at %.0f, combo box at %.0f)" % [label, bottom, float(parts.get("CombatReadout", 0.0))])
	if size.y >= 844:
		check(share <= 0.31, "%s: the top HUD ends at %.1f%% of the screen height (≤ 31%%; was 35%% with the banner)" % [label, share * 100.0])
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_FORMATION_GUIDE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_FORMATION_GUIDE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
