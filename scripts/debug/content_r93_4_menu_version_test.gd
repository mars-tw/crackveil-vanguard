extends SceneTree

## R93.4 P2-4：主選單版本字在所有手機尺寸都被隱藏（R93.3「離按鈕不到 8px 就隱藏」拿整條、幾乎全寬的
## 版本字框去比，又只試右下角）。現在找得到不擋按鈕的位置就顯示（縮到 12px、換到別的角落），真的放不下才隱藏。
## 每個尺寸都量（有、沒有安全範圍各一次）：
## 1. 375×667、390×844、844×390 一定看得到；
## 2. 看得到時：字不小於 12px、字不被切、整段字在安全範圍內、離每顆按鈕至少 8px、不壓標題；
## 3. 有「繼續進度」、打開又關上頁面、打開又關上出擊整備、轉方向之後，照樣遵守第 2 點，必看尺寸仍看得到。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const MUST_SHOW := [Vector2i(375, 667), Vector2i(390, 844), Vector2i(844, 390)]
const DEVICES := [
	{"size": Vector2i(375, 667), "tablet": false}, {"size": Vector2i(390, 844), "tablet": false},
	{"size": Vector2i(844, 390), "tablet": false}, {"size": Vector2i(360, 800), "tablet": false},
	{"size": Vector2i(667, 375), "tablet": false}, {"size": Vector2i(800, 360), "tablet": false},
	{"size": Vector2i(320, 568), "tablet": false}, {"size": Vector2i(932, 430), "tablet": false},
	{"size": Vector2i(1024, 1366), "tablet": true}, {"size": Vector2i(1366, 1024), "tablet": true},
]
const MIN_FONT := 12
const GAP := 8.0

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var shown: Array[String] = []
var hidden: Array[String] = []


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
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_4_menu_version_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	for with_insets in [true, false]:
		for device in DEVICES:
			var size: Vector2i = device.size
			var name := "%s %dx%d %s" % ["tablet" if device.tablet else "phone", size.x, size.y, "notch" if with_insets else "browser"]
			MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if device.tablet else PHONE)
			MOBILE_TUNING.set_safe_area_override_for_tests(_insets(size, device.tablet) if with_insets else {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0})
			await _check_menu(name, size, false)
			await _check_menu(name + " saved run", size, true)
	# 轉方向：直 → 橫 → 直
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	MOBILE_TUNING.set_safe_area_override_for_tests({"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0})
	await _check_rotation()
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R93_4_MENU_VERSION shown=%s" % JSON.stringify(shown))
	print("R93_4_MENU_VERSION hidden=%s" % JSON.stringify(hidden))
	_finish()


func _insets(size: Vector2i, tablet: bool) -> Dictionary:
	if tablet:
		return {"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0}
	return {"top": 59.0, "bottom": 34.0, "left": 0.0, "right": 0.0} if size.y > size.x else {"top": 0.0, "bottom": 21.0, "left": 59.0, "right": 59.0}


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


func _rect(control: Control) -> Rect2:
	var xf := control.get_global_transform_with_canvas()
	return Rect2(xf.origin, control.size * xf.get_scale())


func _check_menu(name: String, size: Vector2i, saved_run: bool) -> void:
	meta.saved_run_snapshot = {"level": 3, "stage_id": "moon", "kills": 120} if saved_run else {}
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	var must := not saved_run and Vector2i(size) in MUST_SHOW
	_check_version(menu, size, name, must)
	(shown if menu.version_label.is_visible_in_tree() else hidden).append(name)
	# 打開又關上頁面
	menu._show_panel("settings")
	await _frames(4)
	menu._close_side_panel()
	await _frames(4)
	_check_version(menu, size, name + " after closing a page", must)
	# 打開又關上出擊整備
	menu._open_build_preparation()
	await _frames(3)
	var preparation: Node = menu.get_node_or_null("BuildPreparation")
	if preparation != null:
		_check(not menu.version_label.is_visible_in_tree(), "%s: the version text hides under the preparation page" % name)
		preparation._close()
		await _frames(4)
		_check_version(menu, size, name + " after closing the preparation", must)
	view.queue_free()
	meta.saved_run_snapshot = {}
	await _frames(2)


func _check_rotation() -> void:
	var view := _view(Vector2i(375, 667))
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	for size in [Vector2i(667, 375), Vector2i(375, 667), Vector2i(844, 390), Vector2i(390, 844)]:
		view.size = size
		await _frames(8)
		_check_version(menu, size, "phone rotated to %dx%d" % [size.x, size.y], Vector2i(size) in MUST_SHOW)
	view.queue_free()
	await _frames(2)


func _check_version(menu: Node, size: Vector2i, name: String, must_show: bool) -> void:
	var version: Label = menu.version_label
	var dock_active: bool = menu.get("mobile_home") != null and menu.mobile_home.visible
	if dock_active:
		_check(not version.is_visible_in_tree(), "%s: the version text hides under the R100 mobile dock" % name)
		return
	if must_show:
		_check(version.is_visible_in_tree(), "%s: the version text is shown" % name)
	if not version.is_visible_in_tree():
		return
	var font := version.get_theme_font("font")
	var font_size := version.get_theme_font_size("font_size")
	var box := _rect(version)
	var scale := box.size.y / maxf(1.0, version.size.y)
	_check(float(font_size) * scale >= float(MIN_FONT) - 0.01, "%s: the version text is at least 12 px (%.1f)" % [name, float(font_size) * scale])
	var text_w := font.get_string_size(version.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * scale
	_check(text_w <= box.size.x + 1.0 and version.get_minimum_size().y <= version.size.y + 1.0, "%s: the version text is not cut (%.0f in %.0f)" % [name, text_w, box.size.x])
	var x := box.end.x - text_w if version.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else box.position.x
	var text := Rect2(x, box.position.y, text_w, box.size.y)
	var insets := MOBILE_TUNING.safe_insets(Vector2(size))
	var safe := Rect2(Vector2(insets.left, insets.top), Vector2(size) - Vector2(insets.left + insets.right, insets.top + insets.bottom))
	_check(safe.grow(0.5).encloses(text), "%s: the version text %s is inside the safe area %s" % [name, str(text), str(safe)])
	for button in menu.find_children("*", "BaseButton", true, false):
		if (button as Control).is_visible_in_tree():
			_check(not _rect(button).grow(GAP).intersects(text), "%s: the version text stays 8 px away from %s「%s」" % [name, (button as Control).name, str(button.get("text")).left(8)])
	var logo: Label = menu.logo_label
	if logo != null and logo.is_visible_in_tree():
		_check(not _rect(logo).intersects(text), "%s: the version text does not cover the title" % name)


func _finish() -> void:
	if failures.is_empty():
		print("R93_4_MENU_VERSION_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_4_MENU_VERSION_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
