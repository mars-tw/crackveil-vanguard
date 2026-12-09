extends SceneTree

## R93.4 P2-3：手機暫停「村莊」頁每次第一眼排版跑掉：子分頁字約 10px、「主線(2」「抽卡(2」右括號被切，
## 上方資訊列字被放大成兩行；再點一次分頁才正常。原因是切進村莊頁後，暫停框重排時的通用觸控放大
## （字級、按鈕高度一起放大）也套到村莊看板上，看板自己的字級被蓋掉，自動縮字只好把分頁縮到最小還放不下；
## 再點一次分頁時看板重建，沒有再被放大，所以才正常。
## 這支量「第一次切進去當下」：從「設定」頁切到「村莊」頁之後的每一格都量（連切兩次），
## 1. 看得到的字都不小於 12px；
## 2. 四個站別分頁的字一行放得下（不換行、不被切）；
## 3. 第一眼和「再重建一次之後」（稽核看到的正常樣子）字級、高度完全一樣。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DEVICES := [
	{"size": Vector2i(375, 667), "tablet": false}, {"size": Vector2i(360, 800), "tablet": false},
	{"size": Vector2i(390, 844), "tablet": false}, {"size": Vector2i(844, 390), "tablet": false},
	{"size": Vector2i(667, 375), "tablet": false}, {"size": Vector2i(1024, 1366), "tablet": true},
]
const FRAMES := 6

var gm: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	var save_path := "user://r93_4_pause_village_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	for device in DEVICES:
		var size: Vector2i = device.size
		var name := "%s %dx%d" % ["tablet" if device.tablet else "phone", size.x, size.y]
		MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if device.tablet else PHONE)
		MOBILE_TUNING.set_safe_area_override_for_tests({"top": 59.0, "bottom": 34.0, "left": 0.0, "right": 0.0} if size.y > size.x else {"top": 0.0, "bottom": 21.0, "left": 59.0, "right": 59.0})
		await _check_device(name, size)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _check_device(name: String, size: Vector2i) -> void:
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93406
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(12)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	gm.set_manual_pause(true)
	await _frames(6)
	var board: Control = hud.pause_village_board
	for attempt in range(2):
		hud.pause_settings_tab_button.pressed.emit()
		await _frames(4)
		# 切進村莊頁：每一格都量
		hud.pause_village_tab_button.pressed.emit()
		var first: Array = []
		for frame in range(FRAMES):
			await process_frame
			first = _measure(board)
			_check_frame(board, "%s switch %d frame %d" % [name, attempt + 1, frame + 1])
		# 再重建一次（稽核看到的「再點一次就正常」），和第一眼比
		board.refresh()
		await _frames(FRAMES)
		var settled := _measure(board)
		_check(first.size() == settled.size(), "%s switch %d: the first view has the same controls as the rebuilt page (%d / %d)" % [name, attempt + 1, first.size(), settled.size()])
		for index in range(mini(first.size(), settled.size())):
			if first[index] != settled[index]:
				_check(false, "%s switch %d: the first view matches the rebuilt page: %s vs %s" % [name, attempt + 1, str(first[index]), str(settled[index])])
				break
	gm.set_manual_pause(false)
	paused = false
	gm.game_running = false
	view.queue_free()
	await _frames(2)


## 看板上看得到的字：種類、字、字級、高度（照樹的順序）。
func _measure(board: Control) -> Array:
	var out: Array = []
	var pending: Array[Node] = [board]
	while not pending.is_empty():
		var node: Node = pending.pop_front()
		if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
			continue
		if node is Button or node is Label:
			var control := node as Control
			out.append([control.get_class(), str(control.get("text")), control.get_theme_font_size("font_size"), roundi(control.size.y)])
		for child in node.get_children():
			pending.append(child)
	return out


func _check_frame(board: Control, label: String) -> void:
	var stations := board.get_node_or_null("VillageStations")
	_check(stations != null, "%s: the station tabs are on the page" % label)
	if stations == null:
		return
	for button in stations.get_children():
		if not (button is Button) or not (button as Button).is_visible_in_tree():
			continue
		var tab := button as Button
		var font_size := tab.get_theme_font_size("font_size")
		var scale := tab.get_global_transform_with_canvas().get_scale().y
		_check(float(font_size) * scale >= float(TEXT_FIT.MIN_FONT) - 0.01, "%s: station tab %s font %.1f px is at least 12 px" % [label, tab.text, float(font_size) * scale])
		var width := TEXT_FIT.text_width(tab, tab.text, font_size)
		_check(tab.autowrap_mode == TextServer.AUTOWRAP_OFF and width <= TEXT_FIT.room_for(tab) + 1.0, "%s: station tab %s fits on one line (%.0f / %.0f px)" % [label, tab.text, width, TEXT_FIT.room_for(tab)])
	var pending: Array[Node] = [board]
	while not pending.is_empty():
		var node: Node = pending.pop_front()
		if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
			continue
		if (node is Button or node is Label) and str(node.get("text")).strip_edges() != "":
			var control := node as Control
			var effective := float(control.get_theme_font_size("font_size")) * control.get_global_transform_with_canvas().get_scale().y
			_check(effective >= float(TEXT_FIT.MIN_FONT) - 0.01, "%s: %s「%s」font %.1f px is at least 12 px" % [label, control.get_class(), str(control.get("text")).left(10), effective])
		for child in node.get_children():
			pending.append(child)


func _finish() -> void:
	if failures.is_empty():
		print("R93_4_PAUSE_VILLAGE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_4_PAUSE_VILLAGE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
