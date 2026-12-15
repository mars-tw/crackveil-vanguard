extends SceneTree

## R93.2：結算與出擊整備的防誤觸。稽核員連按技能鍵時，0.8 秒後的點擊按到「免費整備」，再按到「依此出擊」，
## 結算和復活機會一下就被跳過。這支在直向 390×844、橫向 844×390 手機版面各跑一次：
## 1. 戰鬥中手指按著旋斬鍵倒下：結算出現時還按著的那根手指，過了 1.2 秒才放開（而且滑到「免費整備」上放開）也不算。
## 2. 戰鬥中連按技能鍵倒下，結算出現後再連按 2 秒（衝刺、旋斬、陣形鍵的位置；前 1.1 秒也直接點頁尾按鈕）：
##    不會按到「免費整備／再來一局」與「下局整備／回主選單」，也不會誤開復活廣告，結算還在；停手後正常點一下按得到。
## 3. 「免費整備」不再疊在戰鬥中的衝刺、旋斬、陣形鍵上，也不貼著復活鈕。
## 4. 出擊整備頁：剛打開時連按「依此出擊」不出擊；打開時還按著的手指放開也不算；
##    打開後在技能鍵位置連按 2 秒也不會出擊；防誤觸結束後點一下照常出擊。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE_HINTS := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const VIEWS := [
	{"name": "portrait", "size": Vector2i(390, 844)},
	{"name": "landscape", "size": Vector2i(844, 390)},
]
const MASH_SECONDS := 2.0
const DIRECT_TAP_SECONDS := 1.1

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var presses := {}


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_2_tap_guard_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE_HINTS)
	for view_def in VIEWS:
		var skill_rects: Dictionary = await _check_held_finger(view_def)
		await _check_mashing(view_def)
		await _check_preparation(view_def, skill_rects)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


# ---------- 結算：手指按著倒下 ----------

func _check_held_finger(view_def: Dictionary) -> Dictionary:
	var name: String = view_def["name"]
	var view := _make_view(view_def["size"])
	var arena: Node = await _start_arena(view, 93201)
	var skills := _skill_rects(arena)
	_check(skills.size() == 3, "%s: the battle shows dash, slash and formation buttons (%s)" % [name, str(skills.keys())])
	if not skills.has("slash"):
		_free_view(view)
		return skills
	# 手指按在旋斬鍵上不放，隊長倒下
	_finger(view, 0, true, skills["slash"].get_center())
	var screen: Node = await _defeat(arena)
	_check(screen != null and screen.root.visible, "%s: the defeat result appears" % name)
	if screen == null:
		_free_view(view)
		return skills
	_watch_footer(screen)
	_check(screen.tap_guard.blocked.has("m") and screen.tap_guard.blocked.has("t0"), "%s: the finger still down when the result appears is remembered" % name)
	_check(is_equal_approx(float(screen.TAP_GUARD_SECONDS), 1.2), "%s: the result guard lasts 1.2 s" % name)
	var shown_at := Time.get_ticks_msec()
	await _wait_real(1400)
	_check(Time.get_ticks_msec() - shown_at >= 1200 and screen.tap_guard.until_msec <= Time.get_ticks_msec(), "%s: 1.4 s have passed (the timed guard is over)" % name)
	_check(screen.is_tap_guard_active(), "%s: the result still ignores the held finger after 1.2 s" % name)
	# 手指滑到「免費整備」上才放開
	var primary_spot: Vector2 = _rect(screen.controls.primary).get_center()
	_drag(view, 0, skills["slash"].get_center(), primary_spot)
	_finger(view, 0, false, primary_spot)
	await _frames(2)
	_check(int(presses.get("primary", 0)) == 0 and int(presses.get("menu", 0)) == 0, "%s: releasing the held finger on 免費整備 does not press it (%s)" % [name, str(presses)])
	_check(gm.is_game_over and screen.root.visible, "%s: the result stays after the held finger lifts" % name)
	_check(not screen.is_tap_guard_active(), "%s: the result accepts taps once the held finger has lifted" % name)

	# 版面：「免費整備」不疊在衝刺、旋斬、陣形鍵上，也不貼著復活鈕
	var primary_rect := _rect(screen.controls.primary)
	for id in skills:
		_check(not primary_rect.intersects(skills[id].grow(4.0)), "%s: 免費整備 %s stays clear of the battle %s button %s" % [name, str(primary_rect), id, str(skills[id])])
	var ad_button: Button = screen.ad_promo_button
	_check(ad_button != null and ad_button.is_visible_in_tree(), "%s: the revive offer is on the result" % name)
	if ad_button != null and ad_button.is_visible_in_tree():
		_check(not primary_rect.intersects(_rect(ad_button).grow(6.0)), "%s: 免費整備 is not right next to the revive button" % name)
	_free_view(view)
	return skills


# ---------- 結算：連按 2 秒 ----------

func _check_mashing(view_def: Dictionary) -> void:
	var name: String = view_def["name"]
	var view := _make_view(view_def["size"])
	var arena: Node = await _start_arena(view, 93202)
	var skills := _skill_rects(arena)
	if skills.size() < 3:
		_check(false, "%s: battle buttons for mashing" % name)
		_free_view(view)
		return
	var spots: Array[Vector2] = [skills["slash"].get_center(), skills["dash"].get_center(), skills["formation"].get_center()]
	var screen: Node = arena.get_node("GameOverScreen")
	_watch_footer(screen)
	var leader: Node = gm.player
	var tap := 0
	var shown_at := -1
	var killed := false
	var started := Time.get_ticks_msec()
	# 連按技能鍵；按了幾下後隊長倒下，結算出現後再連按 2 秒
	var ad_opened := false
	while Time.get_ticks_msec() - started < 15000:
		if shown_at < 0 and screen.root.visible:
			shown_at = Time.get_ticks_msec()
		if root.get_node_or_null("AdWatchOverlay") != null:
			ad_opened = true
		if shown_at >= 0 and Time.get_ticks_msec() - shown_at >= int(MASH_SECONDS * 1000.0):
			break
		var spot: Vector2 = spots[tap % spots.size()]
		# 結算出現後的前 1.1 秒，也直接點頁尾的按鈕
		if shown_at >= 0 and Time.get_ticks_msec() - shown_at < int(DIRECT_TAP_SECONDS * 1000.0) and tap % 2 == 1:
			spot = _rect(screen.controls.primary if tap % 4 == 1 else screen.main_menu_button).get_center()
		_finger(view, 0, true, spot)
		if not killed and tap == 6:
			killed = true
			leader.current_hp = 0.0
			leader._die()
		OS.delay_msec(20)
		await process_frame
		_finger(view, 0, false, spot)
		OS.delay_msec(25)
		await process_frame
		tap += 1
	_check(shown_at >= 0, "%s: the defeat result appears while mashing" % name)
	_check(int(presses.get("primary", 0)) == 0, "%s: 2 s of mashing never presses 免費整備／再來一局 (%s)" % [name, str(presses)])
	_check(int(presses.get("menu", 0)) == 0, "%s: 2 s of mashing never presses 下局整備／回主選單 (%s)" % [name, str(presses)])
	_check(gm.is_game_over and screen.root.visible and arena.is_inside_tree(), "%s: the result is still there after 2 s of mashing" % name)
	_check(not gm.run_revive_used, "%s: the revive is still unused after mashing" % name)
	_check(not ad_opened, "%s: mashing never opens the revive ad by accident (rewarded ads must be opted into)" % name)
	_check(tap >= 30, "%s: the test really tapped many times (%d)" % [name, tap])
	# 停手後防誤觸結束，正常點一下「複製種子」，確認結算按得到
	await _wait_guard(screen.tap_guard)
	_check(not screen.is_tap_guard_active(), "%s: the guard ends once the mashing stops" % name)
	presses["copy"] = 0
	_click(view, _rect(screen.copy_seed_button).get_center())
	await _frames(2)
	_check(int(presses.get("copy", 0)) == 1, "%s: after the guard a single tap presses the result button (%s)" % [name, str(presses)])
	_free_view(view)


# ---------- 出擊整備 ----------

func _check_preparation(view_def: Dictionary, skills: Dictionary) -> void:
	var name: String = view_def["name"]
	var view := _make_view(view_def["size"])
	var preparation: Node = load("res://scripts/ui/build_preparation.gd").new()
	preparation.name = "BuildPreparation"
	view.add_child(preparation)
	await _frames(3)
	var launches := [0]
	preparation.launch_requested.connect(func() -> void: launches[0] += 1)
	_check(is_equal_approx(float(preparation.TAP_GUARD_SECONDS), 1.2), "%s: the preparation guard lasts 1.2 s" % name)

	# 剛打開：連按「依此出擊」1.1 秒，同時在技能鍵位置連按，一共 2 秒
	preparation.open()
	await _frames(2)
	var launch_spot: Vector2 = _rect(preparation.controls.launch).get_center()
	var spots: Array[Vector2] = []
	for id in skills:
		spots.append(skills[id].get_center())
	var opened_at := Time.get_ticks_msec()
	var tap := 0
	while Time.get_ticks_msec() - opened_at < int(MASH_SECONDS * 1000.0):
		var spot := launch_spot if Time.get_ticks_msec() - opened_at < int(DIRECT_TAP_SECONDS * 1000.0) and tap % 2 == 0 else spots[tap % maxi(1, spots.size())] if not spots.is_empty() else Vector2(-50, -50)
		_finger(view, 0, true, spot)
		OS.delay_msec(20)
		await process_frame
		_finger(view, 0, false, spot)
		OS.delay_msec(25)
		await process_frame
		tap += 1
	_check(launches[0] == 0, "%s: 2 s of tapping right after the page opens never launches (%d)" % [name, launches[0]])
	_check(preparation.root.visible, "%s: the preparation page is still open" % name)

	# 打開時手指還按著：過了 1.2 秒才在「依此出擊」上放開，也不算
	preparation._close()
	await _frames(1)
	_finger(view, 0, true, launch_spot)
	preparation.open()
	await _frames(2)
	_check(preparation.tap_guard.blocked.has("m"), "%s: the finger down when the page opens is remembered" % name)
	await _wait_real(1400)
	_check(preparation.tap_guard.is_active(), "%s: 依此出擊 still ignores that finger after 1.2 s" % name)
	_finger(view, 0, false, launch_spot)
	await _frames(2)
	_check(launches[0] == 0, "%s: lifting that finger on 依此出擊 does not launch" % name)

	# 防誤觸結束後，正常點一下照常出擊
	await _wait_guard(preparation.tap_guard)
	_click(view, launch_spot)
	await _frames(2)
	_check(launches[0] == 1, "%s: a deliberate tap on 依此出擊 launches (%d)" % [name, launches[0]])
	_free_view(view)


# ---------- 共用 ----------

func _make_view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


func _free_view(view: SubViewport) -> void:
	_close_ad_overlays()
	paused = false
	gm.game_running = false
	gm.open_menu_route_on_return.clear()
	if current_scene != null and is_instance_valid(current_scene):
		var cs := current_scene
		current_scene = null
		cs.queue_free()
	view.queue_free()


func _start_arena(view: SubViewport, run_seed: int) -> Node:
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = run_seed
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(8)
	arena.get_node("EnemySpawner").set_process(false)
	_check(not gm.run_revive_used, "a fresh run starts with its revive unused")
	return arena


func _defeat(arena: Node) -> Node:
	var leader: Node = gm.player
	if leader == null:
		return null
	leader.current_hp = 0.0
	leader._die()
	var waited := 0
	while not gm.is_game_over and waited < 400:
		await process_frame
		waited += 1
	await _frames(3)
	return arena.get_node("GameOverScreen")


func _skill_rects(arena: Node) -> Dictionary:
	var hud: Node = arena.get_node("HUD")
	var found := {}
	for pair in [["dash", hud.dash_button], ["slash", hud.active_ability_button], ["formation", hud.formation_button]]:
		var control: Control = pair[1]
		if control != null and control.is_visible_in_tree():
			found[pair[0]] = _rect(control)
	return found


func _watch_footer(screen: Node) -> void:
	presses = {"primary": 0, "menu": 0, "copy": 0}
	for pair in [["primary", screen.controls.primary], ["menu", screen.main_menu_button], ["copy", screen.copy_seed_button]]:
		var id: String = pair[0]
		(pair[1] as Button).pressed.connect(func() -> void: presses[id] = int(presses.get(id, 0)) + 1)


func _rect(control: Control) -> Rect2:
	var xf := control.get_global_transform_with_canvas()
	return Rect2(xf.origin, control.size * xf.get_scale())


## 手機觸控：引擎送出觸控事件，第 0 根手指另外模擬成滑鼠左鍵（按鈕吃的是這個）。
func _finger(view: SubViewport, index: int, down: bool, spot: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = spot
	view.push_input(touch, true)
	if index == 0:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.position = spot
		mouse.global_position = spot
		view.push_input(mouse, true)


func _drag(view: SubViewport, index: int, from: Vector2, to: Vector2) -> void:
	for step in range(1, 5):
		var spot := from.lerp(to, step / 4.0)
		var drag := InputEventScreenDrag.new()
		drag.index = index
		drag.position = spot
		drag.relative = (to - from) / 4.0
		view.push_input(drag, true)
		if index == 0:
			var motion := InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			motion.position = spot
			motion.global_position = spot
			motion.relative = (to - from) / 4.0
			view.push_input(motion, true)


func _click(view: Viewport, spot: Vector2) -> void:
	_finger(view, 0, true, spot)
	_finger(view, 0, false, spot)


func _close_ad_overlays() -> void:
	for child in root.get_children():
		if str(child.name).begins_with("AdWatchOverlay"):
			child.queue_free()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## 防誤觸用真實時間；無頭測試一格可能不到 1 毫秒，所以照時鐘等（每格停 10 毫秒）。
func _wait_real(msec: int) -> void:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		OS.delay_msec(10)
		await process_frame


func _wait_guard(guard: Node) -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while guard.is_active() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
		await process_frame


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_TAP_GUARD_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_TAP_GUARD_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
