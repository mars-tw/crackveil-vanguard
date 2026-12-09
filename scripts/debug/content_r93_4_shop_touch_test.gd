extends SceneTree

## R93.4 P2-1：平板的商亭手指一滑就買下並關閉商亭，點一下就扣錢（只有手機有「再次點擊購買」與滑動保護）。
## 這支照真的觸控裝置送事件（Input.parse_input_event，引擎自動補出模擬滑鼠），手機與兩種平板各測：
## 1. 點一下只顯示「再次點擊購買」，不會送出購買；再點一次才買。
## 2. 手指在卡片上滑超過 12px 不會買，也不會進入「再次點擊購買」。
## 3. 已經顯示「再次點擊購買」的卡片，滑過去也不會買；之後再點一次才買。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DEVICES := [
	{"name": "phone 390x844", "size": Vector2i(390, 844), "hints": PHONE},
	{"name": "tablet 1366x1024", "size": Vector2i(1366, 1024), "hints": TABLET},
	{"name": "tablet 744x1133", "size": Vector2i(744, 1133), "hints": TABLET},
]
const CONFIRM := "再次點擊購買"

var checks := 0
var failures: Array[String] = []
var gm: Node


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
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	var save_path := "user://r93_4_shop_touch_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	_check(Input.is_emulating_mouse_from_touch(), "the project keeps Godot's default touch-to-mouse emulation")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var old_gold: int = gm.gold
	for device in DEVICES:
		MOBILE_TUNING.set_device_hints_override_for_tests(device.hints)
		root.size = device.size
		await _frames(3)
		_check(root.get_visible_rect().size.is_equal_approx(Vector2(device.size)), "%s: the test window has the device size (%s)" % [device.name, str(root.get_visible_rect().size)])
		var tier := MOBILE_TUNING.layout_tier_name(root.get_visible_rect().size)
		_check(tier == ("tablet" if device.hints == TABLET else "phone"), "%s: the layout is %s" % [device.name, tier])
		await _check_shop(device.name)
	gm.gold = old_gold
	MOBILE_TUNING.set_device_hints_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _window_point(control: Control) -> Vector2:
	var view_point: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	return root.get_final_transform() * view_point


func _touch(down: bool, window_point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = down
	touch.position = window_point
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _tap(control: Control) -> void:
	var spot := _window_point(control)
	_touch(true, spot)
	await _frames(2)
	_touch(false, spot)
	await _frames(3)


## 手指往上滑 40px，放開的位置還在卡片裡（引擎會當成一次點擊，要靠滑動保護擋下）。
func _swipe(control: Control) -> void:
	var spot := _window_point(control)
	var end := spot + Vector2(0.0, -40.0)
	_touch(true, spot)
	await process_frame
	for step in range(1, 6):
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = spot.lerp(end, step / 5.0)
		drag.relative = (end - spot) / 5.0
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		await process_frame
	_touch(false, end)
	await _frames(3)


func _check_shop(name: String) -> void:
	var shop: CanvasLayer = load("res://scripts/ui/rift_shop_screen.gd").new()
	root.add_child(shop)
	await _frames(2)
	var bought: Array = []
	shop.purchase_selected.connect(func(option: Dictionary) -> void: bought.append(str(option.get("id", ""))))
	gm.gold = 100
	var options := [
		{"id": "heal_30", "name": "裂隙急救", "description": "回復全隊 30 HP。", "cost": 8, "enabled": true},
		{"id": "random_qualitative", "name": "偏壓改裝", "description": "隨機取得一張可用質變升級。", "cost": 18, "enabled": true},
		{"id": "refresh_shop", "name": "重整庫存", "description": "刷新本店商品。", "cost": 4, "enabled": true},
	]
	# 1. 點一下只提示，再點一次才買
	shop.show_options(options)
	await _frames(6)
	var first: Button = shop.option_buttons[0]
	_check(Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(first.get_global_rect().get_center()), "%s: the first card is on screen" % name)
	await _tap(first)
	_check(bought.is_empty(), "%s: one finger tap does not buy (%s)" % [name, str(bought)])
	_check(first.text.contains(CONFIRM), "%s: one finger tap shows the confirm prompt" % name)
	await _tap(first)
	_check(bought == ["heal_30"], "%s: the second tap buys (%s)" % [name, str(bought)])
	# 2. 滑過卡片不買、也不進入確認
	bought.clear()
	shop.show_options(options)
	await _frames(6)
	var second: Button = shop.option_buttons[1]
	await _swipe(second)
	_check(bought.is_empty(), "%s: a finger swipe over a card does not buy (%s)" % [name, str(bought)])
	_check(shop.pending_mobile_purchase_button == null and not second.text.contains(CONFIRM), "%s: a finger swipe does not arm the confirm prompt" % name)
	_check(shop.root.visible, "%s: the shop stays open after a swipe" % name)
	# 3. 已在確認狀態的卡片，滑過去也不買
	await _tap(second)
	_check(bought.is_empty() and second.text.contains(CONFIRM), "%s: a tap after the swipe only shows the prompt (%s)" % [name, str(bought)])
	await _swipe(second)
	_check(bought.is_empty(), "%s: a swipe over the armed card does not buy (%s)" % [name, str(bought)])
	await _tap(second)
	_check(bought == ["random_qualitative"], "%s: a tap on the armed card buys (%s)" % [name, str(bought)])
	shop.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R93_4_SHOP_TOUCH_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_4_SHOP_TOUCH_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
