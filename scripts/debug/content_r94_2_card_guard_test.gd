extends SceneTree

## R94.2 P1-C：陣形鈕和第三張升級卡重疊，常點成選卡（第三次體驗試玩手 022、023；橫 011、013、015a、015）。
## 舊寫法（ded164b）：升級卡出現後 0.5 秒內的點擊不算（R94.1），之後點在陣形鈕位置就選到底下那張卡。
## 橫 015a→015：試玩的畫面慢，拍完 015a 到點下去之間卡片已經出現超過 0.5 秒，0.5 秒保護已經結束。
## 新寫法：升級卡出現後 2 秒內，點在陣形鈕（和旁邊的衝刺、技能鈕）位置的那一下不算；其他位置照 0.5 秒規則。
## 直拿 390×844、橫拿 915×412（手機），真的觸控事件、真的戰鬥畫面：
## 1. 陣形鈕真的被升級卡蓋住（不然這個測試沒有意義）。
## 2. 卡片出現後 0.1／0.6／1.2／1.8 秒點陣形鈕的位置：都不選卡。
## 3. 卡片出現前就按在陣形鈕上、卡片出現後才放開：不選卡。
## 4. 同一時間點卡片的其他地方（0.6 秒）：照常選到；2 秒後點陣形鈕的位置：照常選到底下那張卡。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const OPTIONS := [{"id": "a", "name": "測試甲", "description": "x"}, {"id": "b", "name": "測試乙", "description": "y"}, {"id": "c", "name": "測試丙", "description": "z"}]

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


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	var old_mode := root.content_scale_mode
	var old_size := root.size
	for size in [Vector2i(390, 844), Vector2i(915, 412)]:
		await _case(size)
	root.content_scale_mode = old_mode
	root.size = old_size
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_2_CARD_GUARD_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _wait_real(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		OS.delay_msec(5)


func _window_point(control: Control) -> Vector2:
	return root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))


func _window_rect(control: Control) -> Rect2:
	var xf := root.get_final_transform() * control.get_global_transform_with_canvas()
	return xf * Rect2(Vector2.ZERO, control.size)


func _touch(down: bool, point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = down
	touch.position = point
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


# 瀏覽器的一下：觸控按下、放開，接著瀏覽器自己補一組滑鼠按下、放開（裝置 0，不是引擎模擬的 -1）。
# 戰鬥畫面只把引擎模擬的那組（-1）留給陣形鈕；瀏覽器補的這組會落到蓋在上面的升級卡。
func _mouse(down: bool, point: Vector2) -> void:
	var mb := InputEventMouseButton.new()
	mb.device = 0
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.position = point
	mb.global_position = point
	Input.parse_input_event(mb)
	Input.flush_buffered_events()


func _tap(point: Vector2) -> void:
	_touch(true, point)
	await _frames(2)
	_touch(false, point)
	await _frames(1)
	_mouse(true, point)
	await _frames(1)
	_mouse(false, point)
	await _frames(3)


func _case(size: Vector2i) -> void:
	var label := "%dx%d" % [size.x, size.y]
	meta.debug_use_save_path("user://r94_2_card_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_card_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	var hints := PHONE.duplicate()
	hints["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(hints)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = size
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94231
	gm.system_pause_owners.clear()
	paused = false
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	root.add_child(arena)
	await _frames(8)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	var screen: CanvasLayer = arena.get_node("LevelUpScreen")
	var formation: Control = hud.get("formation_button")
	check(formation != null and formation.is_visible_in_tree(), "%s: the formation button is on screen" % label)
	if formation == null:
		arena.queue_free()
		await _frames(3)
		return
	# 升級卡出現時遊戲是暫停的（和真的升級一樣）
	gm.waiting_for_upgrade = true
	gm._request_system_pause("upgrade")
	var picked: Array = []
	screen.upgrade_selected.connect(func(upgrade: Dictionary) -> void: picked.append(str(upgrade.get("id", ""))))
	var spot := _window_point(formation)
	# 1. 陣形鈕真的在某一張卡底下
	screen.show_options(OPTIONS)
	await _frames(4)
	var under := -1
	for i in range(screen.option_buttons.size()):
		if _window_rect(screen.option_buttons[i]).has_point(spot):
			under = i
	var under_id: String = str(OPTIONS[under].id) if under >= 0 else ""
	evidence[label] = {"formation": [roundi(spot.x), roundi(spot.y)], "card_under_button": under}
	check(under >= 0, "%s: the formation button sits under upgrade card %d (the reported overlap)" % [label, under + 1])
	# 2. 卡片出現後 0.1／0.6／1.2／1.8 秒點陣形鈕的位置
	var results := {}
	for delay in [0.1, 0.6, 1.2, 1.8]:
		picked.clear()
		screen.show_options(OPTIONS)
		await _wait_real(delay)
		await _tap(spot)
		results[str(delay)] = picked.duplicate()
		check(picked.is_empty() and screen.root.visible, "%s: a tap on the formation button %.1f s after the cards appear picks nothing (%s)" % [label, delay, str(picked)])
	evidence[label]["formation_taps"] = results
	# 3. 卡片出現前就按在陣形鈕上，卡片出現後才放開
	picked.clear()
	screen.root.visible = false
	_touch(true, spot)
	await _frames(1)
	screen.show_options(OPTIONS)
	await _wait_real(0.8)
	_touch(false, spot)
	await _frames(3)
	check(picked.is_empty(), "%s: a finger already on the formation button when the cards appear picks nothing on release (%s)" % [label, str(picked)])
	# 4a. 同一時間點卡片的其他地方：照常選到（只擋按鈕的位置）
	if under >= 0:
		picked.clear()
		screen.show_options(OPTIONS)
		await _wait_real(0.7)
		var card_rect := _window_rect(screen.option_buttons[under])
		var away := Vector2(card_rect.position.x + card_rect.size.x * 0.25, card_rect.position.y + card_rect.size.y * 0.3)
		if card_rect.size.y > 0.0 and absf(away.y - spot.y) < 60.0:
			away.y = card_rect.position.y + 24.0
		await _tap(away)
		check(picked == [under_id], "%s: 0.7 s in, a tap elsewhere on the same card still picks it (%s)" % [label, str(picked)])
		# 4b. 2 秒後點陣形鈕的位置：照常選到底下那張卡
		picked.clear()
		screen.show_options(OPTIONS)
		await _wait_real(2.3)
		await _tap(spot)
		check(picked == [under_id], "%s: after 2 s the formation spot picks the card under it again (%s)" % [label, str(picked)])
	screen.hide_screen()
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	arena.queue_free()
	await _frames(4)


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_CARD_GUARD_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_CARD_GUARD_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
