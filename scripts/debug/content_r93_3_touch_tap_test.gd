extends SceneTree

## R93.3 P0：手指點升級三選一、星紋召喚的卡片選不到（R93.2 的滑動保護把觸控和模擬滑鼠的座標混在一起比）。
## 這支照真的觸控裝置送事件：走引擎的 Input.parse_input_event，由 emulate_mouse_from_touch（預設開）
## 自動補出模擬的滑鼠事件，所以卡片收到的順序是
## ScreenTouch(按下) → MouseButton(按下) → ScreenTouch(放開) → MouseButton(放開)，各自用引擎真實的座標系。
## 視窗設成手機直拿尺寸，事件座標用視窗座標（經畫面縮放換算）。
## 升級卡與星紋召喚卡各測三種：點一下要選到；滑超過 12px 不能選；捲動清單後再點要選到。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}

var checks := 0
var failures: Array[String] = []
var seen: Dictionary = {}


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(240.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	var meta: Node = root.get_node("MetaProgress")
	var save_path := "user://r93_3_touch_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	_check(Input.is_emulating_mouse_from_touch(), "the project keeps Godot's default touch-to-mouse emulation")
	# 關掉畫面縮放，排版單位就等於視窗像素（像手機上的 CSS 像素）；小視窗讓清單真的需要捲動。
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 520)
	await _frames(3)
	_check(root.get_visible_rect().size.is_equal_approx(Vector2(320, 520)), "the test window is a 320×520 phone (%s)" % str(root.get_visible_rect().size))
	await _check_level_up()
	await _check_summon()
	MOBILE_TUNING.set_device_hints_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## 控制項中心點換成視窗座標（Input 收的是視窗座標）。
func _window_point(control: Control, offset := Vector2.ZERO) -> Vector2:
	var view_point: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5) + offset
	return root.get_final_transform() * view_point


func _touch(index: int, down: bool, window_point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = window_point
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	for step in range(1, 6):
		var drag := InputEventScreenDrag.new()
		drag.index = index
		drag.position = from.lerp(to, step / 5.0)
		drag.relative = (to - from) / 5.0
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		await process_frame


## 記下卡片實際收到的事件種類（確認真的有觸控和模擬滑鼠兩種）。
func _watch_events(button: Control) -> void:
	button.gui_input.connect(func(event: InputEvent) -> void:
		seen[event.get_class()] = int(seen.get(event.get_class(), 0)) + 1)


func _tap(control: Control) -> void:
	var spot := _window_point(control)
	_touch(0, true, spot)
	await _frames(2)
	_touch(0, false, spot)
	await _frames(3)


func _swipe(control: Control) -> void:
	var spot := _window_point(control)
	_touch(0, true, spot)
	await process_frame
	var end := spot + root.get_final_transform().basis_xform(Vector2(0.0, -48.0))
	await _drag(0, spot, end)
	_touch(0, false, end)
	await _frames(3)


# ---------- 升級三選一 ----------

# R94.1：升級卡有防誤觸（出現後 0.5 秒內不接受點擊，見 level_up_screen.gd）；這支測的是點擊本身，等它結束。
func _wait_guard(screen: Node) -> void:
	var guard := 0
	while screen.has_method("is_tap_guard_active") and bool(screen.call("is_tap_guard_active")) and guard < 600:
		guard += 1
		await process_frame
		OS.delay_msec(5)

func _check_level_up() -> void:
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	root.add_child(screen)
	await _frames(2)
	var picked: Array = []
	screen.upgrade_selected.connect(func(upgrade: Dictionary) -> void: picked.append(str(upgrade.get("id", ""))))
	var options := [
		{"id": "r93_3_a", "name": "裂隙隊長：星環飛刀增幅", "description": "a"},
		{"id": "r93_3_b", "name": "裂隙隊長：磁暴回收", "description": "b"},
		{"id": "r93_3_c", "name": "裂弧斥候：獵隙導引", "description": "c"},
	]
	# 1. 點一下（R94.1：升級卡出現後 0.5 秒內不接受點擊，等防誤觸結束再點）
	screen.show_options(options)
	await _frames(6)
	await _wait_guard(screen)
	seen.clear()
	_watch_events(screen.option_buttons[0])
	await _tap(screen.option_buttons[0])
	_check(seen.has("InputEventScreenTouch") and seen.has("InputEventMouseButton"), "level-up: a tap reaches the card as both a touch and the emulated mouse (%s)" % str(seen))
	_check(picked == ["r93_3_a"], "level-up: a finger tap picks the card (%s)" % str(picked))
	# 2. 滑超過 12px
	picked.clear()
	screen.show_options(options)
	await _frames(6)
	await _wait_guard(screen)
	await _swipe(screen.option_buttons[1])
	_check(picked.is_empty() and screen.root.visible, "level-up: a swipe longer than 12 px does not pick the card (%s)" % str(picked))
	# 3. 捲動清單後再點
	var scroll: ScrollContainer = screen.card_scroll
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(3)
	_check(scroll.scroll_vertical > 0, "level-up: the card list really scrolled (%d of %.0f, page %.0f)" % [scroll.scroll_vertical, scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page])
	var last: Control = screen.option_buttons[2]
	_check(scroll.get_global_rect().intersects(last.get_global_rect()), "level-up: the last card is on screen after scrolling")
	await _wait_guard(screen)
	await _tap(last)
	_check(picked == ["r93_3_c"], "level-up: after scrolling the list a tap picks the card (%s, scrolled %d)" % [str(picked), scroll.scroll_vertical])
	screen.queue_free()
	await _frames(2)


# ---------- 星紋召喚 ----------

func _check_summon() -> void:
	var screen: CanvasLayer = load("res://scripts/ui/summon_shop_screen.gd").new()
	root.add_child(screen)
	await _frames(2)
	var picked: Array = []
	screen.choice_selected.connect(func(_draw_id: String, index: int) -> void: picked.append(index))
	var options := [
		{"id": "move_speed", "name": "移速強化", "description": "a"},
		{"id": "max_hp", "name": "生命強化", "description": "b"},
		{"id": "pickup_range", "name": "拾取範圍", "description": "c"},
	]
	screen.root.visible = true
	screen._show_choices(options)
	screen._layout()
	await _frames(8)
	_check(screen.choice_buttons.size() == 3, "summon: three choice cards")
	# 1. 點一下（小視窗時先把卡片捲進畫面）
	screen.scroll.ensure_control_visible(screen.choice_buttons[0])
	await _frames(3)
	seen.clear()
	_watch_events(screen.choice_buttons[0])
	await _tap(screen.choice_buttons[0])
	_check(seen.has("InputEventScreenTouch") and seen.has("InputEventMouseButton"), "summon: a tap reaches the card as both a touch and the emulated mouse (%s)" % str(seen))
	_check(picked == [0], "summon: a finger tap picks the card (%s)" % str(picked))
	# 2. 滑超過 12px
	picked.clear()
	screen.scroll.ensure_control_visible(screen.choice_buttons[1])
	await _frames(3)
	await _swipe(screen.choice_buttons[1])
	_check(picked.is_empty(), "summon: a swipe longer than 12 px does not pick the card (%s)" % str(picked))
	# 3. 捲動清單後再點
	var scroll: ScrollContainer = screen.scroll
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(3)
	_check(scroll.scroll_vertical > 0, "summon: the card list really scrolled (%d of %.0f, page %.0f)" % [scroll.scroll_vertical, scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page])
	var last: Control = screen.choice_buttons[2]
	_check(scroll.get_global_rect().intersects(last.get_global_rect()), "summon: the last card is on screen after scrolling")
	await _tap(last)
	_check(picked == [2], "summon: after scrolling the list a tap picks the card (%s, scrolled %d)" % [str(picked), scroll.scroll_vertical])
	screen.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R93_3_TOUCH_TAP_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_3_TOUCH_TAP_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
