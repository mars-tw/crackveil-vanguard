extends SceneTree

## R93.4 P2-2：結算連按「免費整備」後，點擊穿到出擊整備頁，按到「選用編成」（存檔被改）；
## 換到「隊員」頁時同一個位置是「免費解鎖」（花掉免費次數）。R93.2 的防誤觸只保護「依此出擊」。
## 現在整備頁會改存檔或花資源的按鈕（依此出擊、選用編成／免費解鎖／裝備此節點、卸下節點／重試保存）
## 都照結算的規則：打開後 1.2 秒內、以及打開時還按著的手指放開前，都不接受點擊。
## 直向 390×844、橫向 844×390 手機版面各跑一次：
## 1. 「編成」頁剛打開就連按「選用編成」與「卸下節點」1.1 秒：編成、已裝備節點都沒變，也沒有存檔。
## 2. 「隊員」頁剛打開就連按「免費解鎖」：免費次數、殘響、已擁有的節點都沒變。
## 3. 打開時手指還按著，過了 1.2 秒才在「免費解鎖」上放開，也不算。
## 4. 防誤觸結束後，正常點一下「免費解鎖」「卸下節點」「選用編成」照常有效。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE_HINTS := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const VIEWS := [
	{"name": "portrait", "size": Vector2i(390, 844)},
	{"name": "landscape", "size": Vector2i(844, 390)},
]
const DIRECT_TAP_SECONDS := 1.1

var meta: Node
var checks := 0
var failures: Array[String] = []
var saves := [0]


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_4_preparation_guard_%d.cfg" % Time.get_ticks_usec()
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE_HINTS)
	meta.progress_changed.connect(func() -> void: saves[0] += 1)
	for view_def in VIEWS:
		meta.debug_use_save_path(save_path, true)
		await _check_preparation(view_def)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _snapshot() -> Dictionary:
	return {"team": meta.starting_team, "equipped": meta.starting_equipped, "owned": meta.starting_owned.duplicate(), "vouchers": meta.starting_vouchers, "shards": meta.shards}


func _check_preparation(view_def: Dictionary) -> void:
	var name: String = view_def["name"]
	var view := _make_view(view_def["size"])
	var preparation: Node = load("res://scripts/ui/build_preparation.gd").new()
	preparation.name = "BuildPreparation"
	view.add_child(preparation)
	await _frames(3)
	var launches := [0]
	preparation.launch_requested.connect(func() -> void: launches[0] += 1)
	var controls: Dictionary = preparation.controls

	# 1. 「編成」頁：連按「選用編成」與「卸下節點」
	# 先裝備一個節點（「卸下節點」才有東西可卸）
	if not meta.starting_owned.has("bond_harmony"):
		meta.starting_owned.append("bond_harmony")
	meta.starting_equipped = "bond_harmony"
	preparation.tab = 0
	preparation.index = 0
	var before := _snapshot()
	saves[0] = 0
	preparation.open()
	await _frames(2)
	_check(controls.action.text == "選用編成" and not controls.action.disabled, "%s: 編成 page shows an active 選用編成 (%s)" % [name, controls.action.text])
	# R94.3B：「卸下節點」改白話「卸下加成」。
	_check(controls.clear.text == "卸下加成", "%s: 編成 page shows 卸下加成 (%s)" % [name, controls.clear.text])
	await _mash(view, [_rect(controls.action).get_center(), _rect(controls.clear).get_center(), _rect(controls.launch).get_center()])
	_check(_snapshot() == before, "%s: mashing 選用編成／卸下節點 right after opening changes nothing (%s -> %s)" % [name, str(before), str(_snapshot())])
	_check(saves[0] == 0, "%s: mashing right after opening does not save (%d)" % [name, saves[0]])
	_check(launches[0] == 0, "%s: mashing right after opening never launches" % name)

	# 2. 「隊員」頁：連按「免費解鎖」
	preparation._close()
	preparation.tab = 1
	preparation.index = 1
	preparation._refresh()
	before = _snapshot()
	saves[0] = 0
	preparation.open()
	await _frames(2)
	_check(controls.action.text == "免費解鎖" and not controls.action.disabled, "%s: 隊員 page shows an active 免費解鎖 (%s)" % [name, controls.action.text])
	await _mash(view, [_rect(controls.action).get_center()])
	_check(_snapshot() == before, "%s: mashing 免費解鎖 right after opening spends nothing (%s -> %s)" % [name, str(before), str(_snapshot())])
	_check(saves[0] == 0, "%s: mashing 免費解鎖 does not save (%d)" % [name, saves[0]])

	# 3. 打開時手指還按著，1.2 秒後才在「免費解鎖」上放開
	preparation._close()
	await _frames(1)
	var unlock_spot: Vector2 = _rect(controls.action).get_center()
	_finger(view, 0, true, unlock_spot)
	preparation.open()
	await _frames(2)
	_check(preparation.tap_guard.blocked.has("m"), "%s: the finger down when the page opens is remembered" % name)
	await _wait_real(1400)
	_check(preparation.tap_guard.is_active(), "%s: 免費解鎖 still ignores that finger after 1.2 s" % name)
	_finger(view, 0, false, unlock_spot)
	await _frames(2)
	_check(_snapshot() == before, "%s: lifting that finger on 免費解鎖 spends nothing" % name)

	# 4. 防誤觸結束後，正常點一下照常有效
	await _wait_guard(preparation.tap_guard)
	_click(view, _rect(controls.action).get_center())
	await _frames(2)
	_check(meta.starting_vouchers == int(before.vouchers) - 1 and meta.starting_owned.size() == before.owned.size() + 1, "%s: a deliberate tap on 免費解鎖 unlocks the node (%s)" % [name, str(_snapshot())])
	preparation.tab = 0
	preparation.index = 0
	preparation._refresh()
	await _frames(1)
	_click(view, _rect(controls.clear).get_center())
	await _frames(2)
	_check(meta.starting_equipped == "", "%s: a deliberate tap on 卸下節點 unequips the node (%s)" % [name, meta.starting_equipped])
	_click(view, _rect(controls.action).get_center())
	await _frames(2)
	_check(meta.starting_team == "assault", "%s: a deliberate tap on 選用編成 picks the team (%s)" % [name, meta.starting_team])
	_check(launches[0] == 0, "%s: none of these taps launched a run" % name)
	view.queue_free()
	await _frames(2)


## 剛打開就連按 1.1 秒（點與點之間 45 毫秒），依序點 spots 裡的位置。
func _mash(view: SubViewport, spots: Array) -> void:
	var opened_at := Time.get_ticks_msec()
	var tap := 0
	while Time.get_ticks_msec() - opened_at < int(DIRECT_TAP_SECONDS * 1000.0):
		var spot: Vector2 = spots[tap % spots.size()]
		_finger(view, 0, true, spot)
		OS.delay_msec(20)
		await process_frame
		_finger(view, 0, false, spot)
		OS.delay_msec(25)
		await process_frame
		tap += 1
	_check(tap >= 10, "the test really tapped many times (%d)" % tap)


# ---------- 共用（同 content_r93_2_tap_guard_test.gd） ----------

func _make_view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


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


func _click(view: Viewport, spot: Vector2) -> void:
	_finger(view, 0, true, spot)
	_finger(view, 0, false, spot)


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
		print("R93_4_PREPARATION_GUARD_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_4_PREPARATION_GUARD_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
