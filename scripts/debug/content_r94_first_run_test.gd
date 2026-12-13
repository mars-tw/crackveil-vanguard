extends SceneTree

## R94 A1：新手引導、第一次封隙帶領、自動戰鬥。
## 1. 第一次開遊戲：最多 3 張卡（這裡是 2 張情境提示卡），不擋操作、不暫停；完整教學減到 3 頁。
## 2. 第一局第一道封隙是帶領步驟：地面箭頭、發光圈、白話說明「走到發光的圈裡，隊友會跟上」，
##    只要隊長站上去 2 秒就完成（陣形不對也不扣血、不需隊友）；完成記在 first_run_flags.gd，下一局不再出現。
## 3. 原本的首次封隙教學（seal_lesson_seen，楔形封得快…）改在帶領之後的下一道封隙出現。
## 4. 自動戰鬥：第一局、完成第一次封隙前預設關；不替玩家選升級卡；封隙開啟時隊長自己走過去。
## 舊寫法（8caa085）沒有這些：第一次開遊戲沒有卡、手機預設開自動戰鬥並自動選卡、自動戰鬥不移動隊長。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS_PATH := "res://scripts/services/first_run_flags.gd"
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}

var gm: Node
var meta: Node
var flags: Script
var checks := 0
var failures: Array[String] = []
var level_up_events := 0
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


func _b(value: Variant) -> bool:
	return value is bool and value


func _guide_on(relay: Node) -> bool:
	return relay.has_method("guide_active") and _b(relay.call("guide_active"))


func _flag(key: String) -> bool:
	return flags != null and bool(flags.call("is_done", key))


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	gm.level_up_requested.connect(func(_options: Array) -> void: level_up_events += 1)
	gm.toast_requested.connect(func(message: String) -> void: toasts.append(message))
	flags = load(FLAGS_PATH) if ResourceLoader.exists(FLAGS_PATH) else null
	check(flags != null, "scripts/services/first_run_flags.gd exists (its own settings file, not meta_progress.gd)")
	var meta_src := FileAccess.get_file_as_string("res://scripts/autoload/meta_progress.gd")
	check(not meta_src.contains("first_run_flags"), "the new first-run flags are not written into meta_progress.gd")
	_fresh_save()
	await _coach_other_layouts()
	# R94.3：玩家的第一局提示卡會暫停戰鬥；自動測試環境預設不暫停，這段量玩家的第一局所以打開。
	var guide_script: GDScript = load("res://scripts/ui/first_run_guide.gd")
	guide_script.set("pause_in_tests", true)
	await _first_run_phone()
	guide_script.set("pause_in_tests", false)
	await _second_run_phone()
	await _lesson_after_guide()
	await _auto_battle_rules()
	await _auto_battle_moves()
	await _guide_pages()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	_finish()


func _fresh_save() -> void:
	meta.debug_use_save_path("user://r94_first_run_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_first_run_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	meta.seal_lesson_seen = false
	if flags != null:
		flags.call("reset")


func _open(size: Vector2i, hints: Dictionary, seed_value: int) -> Dictionary:
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
	gm.system_pause_owners.clear()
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
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "guide": arena.get("first_run_guide"), "size": size}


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


func _hud_rects(hud: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for control in hud.root.find_children("*", "Button", true, false):
		if (control as Control).is_visible_in_tree():
			rects.append((control as Control).get_global_rect())
	for control_name in ["VirtualJoystick", "TacticalHint", "HUDPanel", "ScorePanel", "TimeLabel"]:
		var control := hud.root.find_child(control_name, true, false) as Control
		if control != null and control.is_visible_in_tree():
			rects.append(control.get_global_rect())
	return rects


func _first_run_phone() -> void:
	var ctx := await _open(Vector2i(390, 844), PHONE, 94001)
	var hud: Node = ctx.hud
	var guide: Node = ctx.guide
	var relay: Node = ctx.relay
	gm.auto_upgrade_enabled = true
	# --- 兩張情境提示卡
	var coach: Dictionary = guide.call("coach_probe") if guide != null and guide.has_method("coach_probe") else {}
	check(bool(coach.get("visible", false)), "first run: a coach card shows at the start (was: nothing, the 6-page guide stayed hidden)")
	check(str(coach.get("title", "")).contains("1/2"), "first run: the first card is 1 of 2 (%s)" % str(coach.get("title", "")))
	check(not bool(guide.root.visible), "first run: the cards do not open the full-screen 6-page guide")
	# R94.3：開局先跑 0.35 秒才停住（戰場、按鈕先排好）。
	for i in range(60):
		if paused:
			break
		await process_frame
	var start_time: float = gm.elapsed_time
	await _frames(20)
	# R94.3（第三次體驗試玩 P2-2）：改規格，第一次的兩張提示卡讓戰鬥暫停，按「知道了」才繼續（R94 是不暫停）。
	# 這支量的是玩家的第一局，打開 pause_in_tests（自動測試環境預設照 R94 不暫停，見 first_run_guide.gd）。
	check(is_equal_approx(gm.elapsed_time, start_time) and paused, "first run: the cards pause the battle until 知道了 (R94.3)")
	if not coach.is_empty():
		var card: Rect2 = coach.rect
		var view := Rect2(Vector2.ZERO, Vector2(ctx.size))
		check(view.encloses(card), "coach card %s is on screen" % str(card))
		for rect in _hud_rects(hud):
			check(not card.intersects(rect.grow(-1.0)), "coach card %s keeps off the HUD control %s" % [str(card), str(rect)])
		check((coach.button as Rect2).size.y >= 44.0, "the 知道了 button is at least 44 px tall")
		check(int(guide.coach_body.get_theme_font_size("font_size")) >= 14 and int(guide.coach_title.get_theme_font_size("font_size")) >= 16, "coach text is readable (body ≥ 14, title ≥ 16)")
		guide.coach_button.pressed.emit()
		await _frames(2)
		coach = guide.coach_probe()
		check(str(coach.get("title", "")).contains("2/2") and str(coach.get("body", "")).contains("最終頭目"), "the second card names the goal: the final boss (%s)" % str(coach.get("body", "")))
		guide.coach_button.pressed.emit()
		await _frames(2)
		coach = guide.coach_probe()
		check(not bool(coach.get("visible", true)) and (coach.history as Array).size() <= 3, "at most 3 cards in all (%d)" % (coach.history as Array).size())
		check(_flag("coach_cards"), "the cards are saved as seen")
	# --- 自動戰鬥：第一局預設關
	check(not _b(gm.get("auto_battle_enabled")), "first phone run: auto battle starts OFF")
	check(not bool(gm.player.get_channel_debug_state().get("auto_channel_enabled", true)), "first phone run: the captain's auto 旋斬 starts OFF")
	# --- 帶領步驟
	gm.elapsed_time = 10.5
	await _frames(3)
	var guide_on: bool = relay.has_method("guide_active") and bool(relay.guide_active())
	check(guide_on, "first seal: the guided step is on at %.1f s" % gm.elapsed_time)
	var bar: String = hud.tactical_hint.text
	check(bar.get_slice("\n", 0) == "走到發光的圈裡，隊友會跟上", "first seal: the top bar says 走到發光的圈裡，隊友會跟上 (%s)" % bar.replace("\n", "/"))
	check(not bar.contains("楔形") and not bar.contains("攻勢"), "first seal: no jargon on the bar (%s)" % bar.replace("\n", "/"))
	check(str(relay.marker_text()).contains("站上去"), "first seal: the marker says 隊長站上去 (%s)" % str(relay.marker_text()))
	check(str(relay.seal_plate_text()).begins_with("站上去") and not str(relay.seal_plate_text()).contains("6 秒"), "first seal: the plate on the seal says 站上去 2 秒, not the 6 s rule (%s)" % str(relay.seal_plate_text()))
	# 帶領中敵人不會站進發光圈（站上去的 2 秒不被圍住）
	var near_enemy: Node2D = null
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") != false:
			near_enemy = enemy
			break
	if near_enemy != null:
		near_enemy.global_position = relay.anchor + Vector2(10, 0)
		await _frames(2)
		check(near_enemy.global_position.distance_to(relay.anchor) >= 84.0, "first seal: enemies are kept out of the glowing ring while led (%.0f)" % near_enemy.global_position.distance_to(relay.anchor))
	# 地面箭頭：隊長離封隙遠時畫箭頭（_draw_guide 每格畫）
	gm.player.global_position = relay.anchor + Vector2(-420, 180)
	await _frames(6)
	check(relay.has_method("_draw_guide") and float(relay.get("guide_time") if relay.get("guide_time") != null else 0.0) > 0.0, "first seal: the ground arrow and the glowing ring are drawn while led")
	# 站上去：陣形不對、隊友不在也算
	gm.squad_manager.set_formation("scatter")
	var wrong_before: int = int(relay.wrong_penalties)
	var gold_before: int = int(gm.gold)
	for i in range(170):
		gm.player.global_position = relay.anchor + Vector2(20, 10)
		_clear_enemies()
		if paused:
			gm.system_pause_owners.clear()
			paused = false
		await process_frame
		if int(relay.step) >= 1:
			break
	check(int(relay.step) == 1, "first seal: standing on it about 2 s closes it (step %d)" % int(relay.step))
	check(int(relay.wrong_penalties) == wrong_before, "first seal: no wrong-formation backlash while led")
	check(_flag("seal_guide"), "first seal: the guided step is saved as done")
	check(int(gm.gold) >= gold_before + 30, "first seal: the seal gives a gold bonus (+%d)" % (int(gm.gold) - gold_before))
	check(not _guide_on(relay), "after the first seal the guided step is off")
	# 第二道封隙：正式規則，陣形教學在這時出現
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) - 1.5
	await _frames(4)
	var lesson: String = relay.first_seal_lesson()
	# R94.1：陣形教學改成白話帶領（這裡前面換成了散兵，兩翼包抄用散兵也行：「陣形對了：走進發光的圈」；
	# 陣形不對時是「這道要換成圓陣：點右下「陣形」」，見 content_r94_1_formation_guide_test）。
	check((lesson.begins_with("陣形對了") or lesson.begins_with("這道要換成")) and bool(meta.seal_lesson_seen), "second seal: the formation lesson follows the guided step (%s)" % lesson)
	check(not _guide_on(relay), "second seal uses the normal rules")
	await _close(ctx)


# 橫拿手機、桌機也一樣：卡片在畫面內、不壓任何按鈕與資訊框。
func _coach_other_layouts() -> void:
	for row in [[Vector2i(844, 390), PHONE], [Vector2i(915, 412), PHONE], [Vector2i(667, 375), PHONE], [Vector2i(1280, 720), DESKTOP], [Vector2i(320, 568), PHONE]]:
		if flags != null:
			flags.call("reset")
		var ctx := await _open(row[0], row[1], 94010)
		var guide: Node = ctx.guide
		await _frames(4)
		var coach: Dictionary = guide.call("coach_probe") if guide != null and guide.has_method("coach_probe") else {}
		var label := "coach %dx%d" % [ctx.size.x, ctx.size.y]
		check(bool(coach.get("visible", false)), "%s: the first card shows" % label)
		for step in range(2):
			if coach.is_empty():
				break
			var card: Rect2 = coach.rect
			check(Rect2(Vector2.ZERO, Vector2(ctx.size)).encloses(card), "%s card %d %s is on screen" % [label, step + 1, str(card)])
			for rect in _hud_rects(ctx.hud):
				check(not card.intersects(rect.grow(-1.0)), "%s card %d %s keeps off the HUD control %s" % [label, step + 1, str(card), str(rect)])
			check((coach.button as Rect2).size.y >= 44.0, "%s: the 知道了 button is at least 44 px tall" % label)
			guide.coach_button.pressed.emit()
			await _frames(3)
			coach = guide.coach_probe()
			if not bool(coach.get("visible", false)):
				break
		await _close(ctx)
	_fresh_save()


func _second_run_phone() -> void:
	var ctx := await _open(Vector2i(390, 844), PHONE, 94002)
	var guide: Node = ctx.guide
	var relay: Node = ctx.relay
	gm.auto_upgrade_enabled = true
	var coach: Dictionary = guide.call("coach_probe") if guide.has_method("coach_probe") else {}
	check(not bool(coach.get("visible", false)), "second run: no coach cards again")
	gm.elapsed_time = 10.5
	await _frames(3)
	check(not _guide_on(relay), "second run: no guided seal again")
	# R94.1：玩家從沒自己打開過自動戰鬥，第二局也維持關（R94 是「沒選過就開」，體驗試玩手 094）。
	check(not _b(gm.get("auto_battle_enabled")) and not bool(gm.player.get_channel_debug_state().get("auto_channel_enabled", false)), "second phone run (first seal done, never chose): auto battle stays OFF")
	await _close(ctx)


# 舊玩家／帶領做完的存檔：第一道封隙照舊出陣形教學（R49～R53 的教學不受影響）。
func _lesson_after_guide() -> void:
	meta.seal_lesson_seen = false
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94003)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	gm.auto_upgrade_enabled = true
	gm.elapsed_time = float(relay.OPEN_TIMES[0]) - 1.5
	await _frames(4)
	check(str(hud.tactical_hint.text).contains("陣形對了：") or str(hud.tactical_hint.text).contains("這道要換成"), "a save that finished the guided step sees the formation lesson on its first seal (%s)" % str(hud.tactical_hint.text).replace("\n", "/"))
	await _close(ctx)


func _auto_battle_rules() -> void:
	# 第一局（還沒完成第一次封隙）一律關
	_fresh_save()
	var ctx := await _open(Vector2i(390, 844), PHONE, 94004)
	check(not _b(gm.get("auto_battle_enabled")) and not bool(gm.auto_upgrade_enabled), "fresh phone run: auto battle and auto upgrade both off")
	# 開自動戰鬥後升級：一定跳出選卡，不替玩家選
	gm.auto_upgrade_enabled = false
	var hud: Node = ctx.hud
	if hud.has_method("_toggle_auto_battle"):
		hud._toggle_auto_battle()
	check(_b(gm.get("auto_battle_enabled")), "the pause-menu toggle turns auto battle on")
	var events_before := level_up_events
	toasts.clear()
	gm.xp = int(gm.xp_required)
	gm.add_xp(0)
	await _frames(2)
	check(level_up_events == events_before + 1 and bool(gm.waiting_for_upgrade), "with auto battle on a level-up still opens the card choice for the player")
	var auto_pick := false
	for message in toasts:
		if message.begins_with("自動強化"):
			auto_pick = true
	check(not auto_pick, "auto battle never picks a card (no 自動強化 toast)")
	var screen: Node = ctx.arena.get_node("LevelUpScreen")
	if screen.has_method("hide_screen"):
		screen.hide_screen()
	gm.waiting_for_upgrade = false
	gm.system_pause_owners.clear()
	paused = false
	# 玩家的選擇記住：這裡關掉，下一局也關（即使已完成第一次封隙）
	if flags != null:
		flags.call("mark_done", "seal_guide")
	hud._toggle_auto_battle()
	check(not _b(gm.get("auto_battle_enabled")), "the toggle turns auto battle off again")
	await _close(ctx)
	ctx = await _open(Vector2i(390, 844), PHONE, 94005)
	check(not _b(gm.get("auto_battle_enabled")), "the player's OFF choice carries to the next run")
	await _close(ctx)
	ctx = await _open(Vector2i(1280, 720), DESKTOP, 94006)
	check(not _b(gm.get("auto_battle_enabled")), "desktop starts with auto battle off")
	await _close(ctx)


func _auto_battle_moves() -> void:
	for on in [true, false]:
		var ctx := await _open(Vector2i(390, 844), PHONE, 94007)
		var relay: Node = ctx.relay
		gm.auto_upgrade_enabled = true
		if gm.has_method("set_auto_battle"):
			gm.set_auto_battle(on, false)
		else:
			gm.auto_upgrade_enabled = on
			gm.player.set_auto_channel_enabled(on)
		gm.elapsed_time = float(relay.OPEN_TIMES[1]) + 0.5
		relay.step = 1
		var start: Vector2 = relay.anchor + Vector2(-360, 140)
		gm.player.global_position = start
		var first: float = start.distance_to(relay.anchor)
		var nearest := first
		for i in range(240):
			_clear_enemies()
			if paused:
				gm.system_pause_owners.clear()
				paused = false
			await process_frame
			nearest = minf(nearest, gm.player.global_position.distance_to(relay.anchor))
		if on:
			check(relay.is_open() and nearest <= float(relay.CAPTAIN_RADIUS), "auto battle walks the captain onto the open seal (from %.0f to %.0f)" % [first, nearest])
		else:
			check(nearest >= first - 12.0, "without auto battle the captain stays put (from %.0f to %.0f)" % [first, nearest])
		await _close(ctx)


func _guide_pages() -> void:
	var guide: CanvasLayer = load("res://scripts/ui/first_run_guide.gd").new()
	root.add_child(guide)
	await _frames(2)
	check(guide.DECISION_PAGES.size() + 1 <= 3, "the full guide has at most 3 pages (%d)" % (guide.DECISION_PAGES.size() + 1))
	var all_text: String = str(guide._controls_page_text())
	for page in guide.DECISION_PAGES:
		all_text += str(page.get("body", ""))
	for word in ["攻勢間隙", "封隙中心"]:
		check(not all_text.contains(word), "the guide uses plain words, not %s" % word)
	guide.queue_free()


func _finish() -> void:
	if failures.is_empty():
		print("R94_FIRST_RUN_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_FIRST_RUN_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
