extends SceneTree

## R93.2 原生版排版單位與安全區（設備稽核 D1 第 4、5 項）：
## - iOS：Godot 4.7.2 的 screen_get_dpi() 是實體像素密度（iPad 264、iPhone 460），screen_get_scale() 是 UIScreen.scale。
##   排版單位要是「點」＝像素 ÷ scale；原本用「像素 × 160 ÷ dpi」，iPad Pro 會多出 21% 的單位（介面小 17%）。
## - Android：dp ＝ 像素 × 160 ÷ densityDpi，維持原算法。
## - 平板也讀安全區，底部至少 20；桌機不留；手機保留原本寫死的留白。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DESKTOP := {"mobile_os": false, "ua_mobile": false, "ua_phone": false, "ua_tablet": false, "touch_available": false, "primary_coarse": false, "mouse_available": true}

var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	# 機型：iOS 照 Godot 4.7.2 的 dpi 機型表與 UIScreen.scale；Android 照 densityDpi。
	var cases := [
		{"name": "iPad Pro 12.9", "ios": true, "px": Vector2(2048, 2732), "dpi": 264.0, "scale": 2.0, "ui": Vector2(1024, 1366), "form": "tablet"},
		{"name": "iPad Air 11", "ios": true, "px": Vector2(1640, 2360), "dpi": 264.0, "scale": 2.0, "ui": Vector2(820, 1180), "form": "tablet"},
		{"name": "iPad mini", "ios": true, "px": Vector2(1488, 2266), "dpi": 326.0, "scale": 2.0, "ui": Vector2(744, 1133), "form": "tablet"},
		{"name": "iPhone 15 Pro", "ios": true, "px": Vector2(1179, 2556), "dpi": 460.0, "scale": 3.0, "ui": Vector2(393, 852), "form": "phone"},
		{"name": "iPhone SE", "ios": true, "px": Vector2(750, 1334), "dpi": 326.0, "scale": 2.0, "ui": Vector2(375, 667), "form": "phone"},
		{"name": "Android phone", "ios": false, "px": Vector2(1080, 2400), "dpi": 420.0, "scale": 1.0, "ui": Vector2(411.4, 914.3), "form": "phone"},
		{"name": "Android tablet", "ios": false, "px": Vector2(1600, 2560), "dpi": 320.0, "scale": 1.0, "ui": Vector2(800, 1280), "form": "tablet"},
	]
	for case in cases:
		var metrics: Dictionary = MOBILE_TUNING.native_ui_metrics(bool(case.ios), case.px, case.px, float(case.dpi), float(case.scale))
		var ui: Vector2 = metrics.ui_size
		_check(ui.distance_to(case.ui) < 1.0, "%s lays out in %s units (got %s)" % [case.name, str(case.ui), str(ui)])
		_check(str(metrics.form_factor) == str(case.form), "%s is a %s (got %s)" % [case.name, case.form, metrics.form_factor])
	# 舊算法在 iPad Pro 上的誤差（說明這次為什麼要改）
	var old_units := 2048.0 * 160.0 / 264.0
	_check(old_units / 1024.0 > 1.2, "the old dpi formula over-counted iPad Pro units by about 21%% (%.0f vs 1024)" % old_units)

	# 安全區：平板底部至少 20，手機保留寫死的上下留白，桌機 0；注入的系統安全區取較大值
	MOBILE_TUNING.set_safe_area_override_for_tests({})
	MOBILE_TUNING.set_device_hints_override_for_tests(TABLET)
	var tablet: Dictionary = MOBILE_TUNING.safe_insets(Vector2(1024, 1366))
	_check(is_equal_approx(float(tablet.bottom), 20.0) and is_equal_approx(float(tablet.top), 0.0), "a tablet keeps at least 20 at the bottom (%s)" % str(tablet))
	MOBILE_TUNING.set_safe_area_override_for_tests({"top": 24.0, "bottom": 20.0})
	tablet = MOBILE_TUNING.safe_insets(Vector2(1024, 1366))
	_check(is_equal_approx(float(tablet.top), 24.0) and is_equal_approx(float(tablet.bottom), 20.0), "a tablet reads the system safe area (%s)" % str(tablet))
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	MOBILE_TUNING.set_safe_area_override_for_tests({})
	var phone: Dictionary = MOBILE_TUNING.safe_insets(Vector2(390, 844))
	_check(is_equal_approx(float(phone.top), 26.0) and is_equal_approx(float(phone.bottom), 10.0), "a phone keeps its fixed padding without a system safe area (%s)" % str(phone))
	MOBILE_TUNING.set_safe_area_override_for_tests({"left": 59.0, "right": 59.0, "bottom": 21.0})
	phone = MOBILE_TUNING.safe_insets(Vector2(844, 390))
	_check(is_equal_approx(float(phone.left), 59.0) and is_equal_approx(float(phone.right), 59.0) and is_equal_approx(float(phone.bottom), 21.0) and is_equal_approx(float(phone.top), 10.0), "a landscape phone takes the notch side insets (%s)" % str(phone))
	var regions: Dictionary = BattleLayout.regions(Vector2(844, 390), true)
	_check((regions.stats as Rect2).position.x >= 59.0 and (regions.pause as Rect2).end.x <= 844.0 - 59.0, "the battle top row moves inside the notch insets")
	MOBILE_TUNING.set_safe_area_override_for_tests({"top": 59.0, "bottom": 34.0})
	regions = BattleLayout.regions(Vector2(390, 844), true)
	_check((regions.stats as Rect2).position.y >= 59.0 and (regions.score as Rect2).position.y >= 59.0, "the HP and kill boxes move below the Dynamic Island")
	_check(MOBILE_TUNING.ability_button_rect(Vector2(390, 844)).end.y <= 844.0 - 34.0, "the slash button stays above the home indicator")
	MOBILE_TUNING.set_device_hints_override_for_tests(DESKTOP)
	var desktop: Dictionary = MOBILE_TUNING.safe_insets(Vector2(1280, 720))
	_check(float(desktop.top) == 0.0 and float(desktop.bottom) == 0.0 and float(desktop.left) == 0.0, "a desktop keeps no insets")
	# 排版簽章含安全區：轉方向或安全區改變時 HUD 會重排
	var sig_a: String = MOBILE_TUNING.layout_signature(Vector2(1280, 720))
	MOBILE_TUNING.set_safe_area_override_for_tests({"top": 1.0})
	_check(MOBILE_TUNING.layout_signature(Vector2(1280, 720)) != sig_a, "the layout signature changes with the safe area")
	MOBILE_TUNING.set_safe_area_override_for_tests()
	MOBILE_TUNING.set_device_hints_override_for_tests()
	if failures.is_empty():
		print("R93_2_NATIVE_METRICS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_NATIVE_METRICS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
