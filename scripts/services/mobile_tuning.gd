class_name MobileTuning
extends RefCounted

const DESKTOP_CAMERA_ZOOM := Vector2(1.28, 1.28)
const DESKTOP_THREAT_CAMERA_ZOOM := Vector2(1.12, 1.12)
const MOBILE_CAMERA_ZOOM := Vector2(1.56, 1.56)
const MOBILE_THREAT_CAMERA_ZOOM := Vector2(1.36, 1.36)
const MOBILE_VIEWPORT_WIDTH_TRIGGER := 700.0
const TABLET_SHORT_SIDE_MAX := 1100.0
const DESKTOP_VIEWPORT_WIDTH_TRIGGER := 1100.0
const TABLET_UI_SCALE := 1.25
const TABLET_SPACING_SCALE := 1.12
const TABLET_TOUCH_TARGET := 44.0
const SEED_ROW_MAX_WIDTH := 400.0
const BASE_CONTAINER_SEPARATION := 12.0
const BASE_CHECKBOX_TEXT_SEPARATION := 10.0
const FORCE_MOBILE_LOD_SETTING := "crackveil/debug/force_mobile_lod"
const MOBILE_LOD_PARTICLE_MULTIPLIER := 0.6
const MOBILE_BACKGROUND_DYNAMIC_MULTIPLIER := 0.6
const MOBILE_BACKGROUND_DECOR_MULTIPLIER := 0.72
const MOBILE_DAMAGE_NUMBER_MERGE_RADIUS := 104.0
const MOBILE_DAMAGE_NUMBER_MERGE_AGE := 0.40
const MOBILE_DAMAGE_NUMBER_CAP := 30
# Readability budget: how many minor world numbers may be on screen together.
const READABLE_DAMAGE_NUMBERS := 8
const MOBILE_READABLE_DAMAGE_NUMBERS := 6
const MOBILE_HAZARD_VISUAL_REDRAW_MULTIPLIER := 1.55
const MOBILE_CORPSE_GHOST_CAP := 12
const MOBILE_DEATH_BURST_CAP := 8
const MOBILE_VFX_COMPOSITE_LAYERS := 2
const DESKTOP_VFX_COMPOSITE_LAYERS := 3
const DESKTOP_VFX_FEATURE_LAYERS := 4
const VFX_HIGH_CROWD_THRESHOLD := 120
const VFX_HIGH_BURST_THRESHOLD := 12
const MOBILE_JOYSTICK_HEAT_ZONE_MULTIPLIER := 1.24

const META_FONT_BASE_PREFIX := "r14_font_base_"
const META_FONT_HAD_PREFIX := "r14_font_had_"
const META_FONT_APPLIED_PREFIX := "r14_font_applied_"
const META_MIN_HEIGHT_BASE := "formfactor_min_height_base"
## R93.4：掛了這個標記的區塊（暫停村莊頁的看板）自己管字級與按鈕高度，不套通用的觸控放大。
const META_KEEP_OWN_SIZES := "r93_4_keep_own_sizes"
const META_MIN_HEIGHT_APPLIED := "formfactor_min_height_applied"

enum LayoutTier {
	PHONE,
	TABLET,
	DESKTOP
}

static var _device_hints_override: Dictionary = {}
static var _cached_web_size := Vector2.ZERO
static var _cached_web_raw_size := Vector2.ZERO
static var _cached_web_size_msec := -10000
static var _cached_web_hints: Dictionary = {}
static var _cached_web_hints_msec := -10000
# R93.2：系統安全區（瀏海、動態島、手勢條）。測試可注入假的安全區；網頁版讀 CSS env(safe-area-inset-*)。
static var _safe_area_override: Dictionary = {}
static var _cached_web_safe: Dictionary = {}
static var _cached_web_safe_msec := -10000
const TABLET_SAFE_BOTTOM := 20.0

static func invalidate_web_cache() -> void:
	_cached_web_size_msec = -10000
	_cached_web_hints_msec = -10000


static func set_device_hints_override_for_tests(device_hints: Dictionary = {}) -> void:
	_device_hints_override = device_hints.duplicate(true)
	invalidate_web_cache()


## 測試用：注入系統安全區（排版單位），例如 {"top": 59, "bottom": 34}。空字典＝不注入。
static func set_safe_area_override_for_tests(insets: Dictionary = {}) -> void:
	_safe_area_override = insets.duplicate(true)
	_cached_web_safe_msec = -10000


static func layout_tier(viewport_size: Vector2, force_phone: bool = false, device_hints: Dictionary = {}) -> int:
	if force_phone:
		return LayoutTier.PHONE
	var size := ui_layout_size(viewport_size)
	var short_side: float = min(size.x, size.y)
	var hints := device_hints if not device_hints.is_empty() else _runtime_device_hints()
	# Native exports have no browser UA. Their 1280px design viewport is not
	# evidence of a desktop: use the physical display's density-based form factor.
	if bool(hints.get("mobile_os", false)):
		var native_form_factor := str(hints.get("native_form_factor", ""))
		if native_form_factor == "phone":
			return LayoutTier.PHONE
		if native_form_factor == "tablet":
			return LayoutTier.TABLET
	var handset_ua := bool(hints.get("ua_phone", false)) or (bool(hints.get("ua_mobile", false)) and not bool(hints.get("ua_tablet", false)))
	var confirmed_touch := has_confirmed_touch(hints)
	if bool(hints.get("ua_tablet", false)) and confirmed_touch:
		return LayoutTier.TABLET
	# A short desktop browser window is still a desktop input surface.  Size may
	# compact the layout, but it must never manufacture phone controls.
	if handset_ua or (short_side < MOBILE_VIEWPORT_WIDTH_TRIGGER and confirmed_touch):
		return LayoutTier.PHONE
	if short_side >= TABLET_SHORT_SIDE_MAX or (size.x >= DESKTOP_VIEWPORT_WIDTH_TRIGGER and not bool(hints.get("ua_tablet", false))):
		return LayoutTier.DESKTOP
	return LayoutTier.TABLET if confirmed_touch else LayoutTier.DESKTOP


static func layout_tier_name(viewport_size: Vector2, force_phone: bool = false, device_hints: Dictionary = {}) -> String:
	match layout_tier(viewport_size, force_phone, device_hints):
		LayoutTier.PHONE:
			return "phone"
		LayoutTier.TABLET:
			return "tablet"
		_:
			return "desktop"


static func use_mobile_ui(viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> bool:
	return layout_tier(viewport_size, force_mobile, device_hints) == LayoutTier.PHONE


static func use_tablet_ui(viewport_size: Vector2, device_hints: Dictionary = {}) -> bool:
	return layout_tier(viewport_size, false, device_hints) == LayoutTier.TABLET


static func ui_layout_size(viewport_size: Vector2) -> Vector2:
	var size := _safe_viewport_size(viewport_size)
	var native_hints := _runtime_device_hints()
	if bool(native_hints.get("mobile_os", false)):
		var native_ui_size: Vector2 = native_hints.get("native_ui_size", Vector2.ZERO)
		if native_ui_size.x > 0 and native_ui_size.y > 0:
			return native_ui_size
	if OS.has_feature("web"):
		var now := Time.get_ticks_msec()
		if now - _cached_web_size_msec < 150 and _cached_web_raw_size == size:
			return _cached_web_size
		var css_width := int(JavaScriptBridge.eval("window.innerWidth || document.documentElement.clientWidth || 0", true))
		var css_height := int(JavaScriptBridge.eval("window.innerHeight || document.documentElement.clientHeight || 0", true))
		if css_width > 0 and css_height > 0:
			_cached_web_size = Vector2(float(css_width), float(css_height))
			_cached_web_raw_size = size
			_cached_web_size_msec = now
			return _cached_web_size
		var window_size := DisplayServer.window_get_size()
		if window_size.x > 0 and window_size.y > 0:
			return Vector2(window_size)
	return size


static func apply_web_canvas_scale(layer: CanvasLayer, viewport_size: Vector2, root: Control = null) -> Vector2:
	# Layout/orientation events force fresh CSS dimensions; the hot combat
	# path shares a short cache instead of thousands of JS bridge calls.
	_cached_web_size_msec = -10000
	var layout_size := ui_layout_size(viewport_size)
	if layer == null or (not OS.has_feature("web") and not bool(_runtime_device_hints().get("mobile_os", false))):
		return layout_size
	var safe_viewport := _safe_viewport_size(viewport_size)
	var scale_factor: float = safe_viewport.x / maxf(1.0, layout_size.x)
	layer.scale = Vector2.ONE * scale_factor
	layer.offset = Vector2.ZERO
	if root != null:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.size = layout_size
	return layout_size


## R94.3B：平板整頁放大。結算、出擊整備這類寫死尺寸的頁面，在平板上照字排出來只有 12～14px
## （面板最大 920 寬，iPad 上只佔中間一塊）。平板時把頁面當成小一號的畫面來排，再整頁放大這個倍數：
## 字、按鈕、面板一起變大（12px 變 16.5px，11px 變 15.1px），排版關係不變。手機與桌機是 1。
const TABLET_PAGE_ZOOM := 1.375


static func page_zoom(layout_size: Vector2, device_hints: Dictionary = {}) -> float:
	return TABLET_PAGE_ZOOM if layout_tier(layout_size, false, device_hints) == LayoutTier.TABLET else 1.0


## 頁面拿來排版的尺寸（排版單位 ÷ 整頁放大倍數）。
static func page_layout_size(viewport_size: Vector2) -> Vector2:
	var layout := ui_layout_size(viewport_size)
	return layout / page_zoom(layout)


## 套用整頁放大：root 放大成 page_zoom 倍，大小設成 layout_size ÷ 倍數，回傳頁面要用來排版的尺寸。
## 倍數是 1 時只把先前的放大還原，不動 root 的大小（桌機、手機照舊）。
static func apply_page_zoom(root: Control, layout_size: Vector2) -> Vector2:
	var zoom := page_zoom(layout_size)
	if root == null:
		return layout_size / zoom
	if is_equal_approx(zoom, 1.0):
		if root.scale != Vector2.ONE:
			root.scale = Vector2.ONE
			root.size = layout_size
		return layout_size
	var page := layout_size / zoom
	root.position = Vector2.ZERO
	root.scale = Vector2.ONE * zoom
	root.size = page
	return page


static func ui_scale(viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> float:
	var tier := layout_tier(viewport_size, force_mobile, device_hints)
	if tier == LayoutTier.DESKTOP:
		return 1.0
	if tier == LayoutTier.TABLET:
		return TABLET_UI_SCALE
	var size := _safe_viewport_size(viewport_size)
	var short_side: float = min(size.x, size.y)
	var portrait := size.y > size.x
	if short_side <= 430.0:
		return 1.96 if portrait else 1.86
	if not portrait and size.x >= 1000.0:
		return 1.25
	if size.x < MOBILE_VIEWPORT_WIDTH_TRIGGER:
		return 1.84
	if portrait:
		return 1.86
	return 1.8


static func spacing_scale(viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> float:
	match layout_tier(viewport_size, force_mobile, device_hints):
		LayoutTier.PHONE:
			return 1.32
		LayoutTier.TABLET:
			return TABLET_SPACING_SCALE
		_:
			return 1.0


static func font_size(base_size: int, viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> int:
	return maxi(base_size, int(round(float(base_size) * ui_scale(viewport_size, force_mobile, device_hints))))


static func touch_target(viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> float:
	var tier := layout_tier(viewport_size, force_mobile, device_hints)
	if tier == LayoutTier.DESKTOP:
		return 48.0
	if tier == LayoutTier.TABLET:
		return TABLET_TOUCH_TARGET
	var safe_size := _safe_viewport_size(viewport_size)
	var short_side: float = min(safe_size.x, safe_size.y)
	var portrait := safe_size.y > safe_size.x
	if short_side <= 430.0:
		return 76.0 if portrait else 56.0
	if not portrait and safe_size.x >= 1000.0:
		return 56.0
	return 72.0


static func safe_top_padding(viewport_size: Vector2, force_mobile: bool = false) -> float:
	return float(safe_insets(viewport_size, force_mobile).top)


static func safe_bottom_padding(viewport_size: Vector2, force_mobile: bool = false) -> float:
	return float(safe_insets(viewport_size, force_mobile).bottom)


## R93.2：介面要讓開的邊距（排版單位）。手機：原本寫死的上下留白和系統安全區取較大值，左右照系統安全區；
## 平板：照系統安全區，底部至少 20（有手勢條的 iPad）；桌機：0。原本只有手機讀系統安全區，
## 而且戰鬥介面多半只用寫死的上留白，直拿時動態島蓋到血量框、橫拿時瀏海那側的按鈕落在不安全帶。
static func safe_insets(viewport_size: Vector2, force_mobile: bool = false) -> Dictionary:
	var size := _safe_viewport_size(viewport_size)
	var out := {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var tier := layout_tier(size, force_mobile)
	if tier == LayoutTier.DESKTOP:
		return out
	var system := system_safe_insets(size)
	for key in out:
		out[key] = float(system[key])
	if tier == LayoutTier.TABLET:
		out["bottom"] = maxf(float(out["bottom"]), TABLET_SAFE_BOTTOM)
		return out
	var portrait := size.y > size.x
	out["top"] = maxf(float(out["top"]), 26.0 if portrait and size.x <= 430.0 else 16.0 if portrait else 10.0)
	out["bottom"] = maxf(float(out["bottom"]), 10.0 if portrait else 6.0)
	if OS.has_feature("ios"):
		# Conservative floor for notched / Dynamic Island iPhones if safe_rect reports 0 during rotation frame
		if portrait:
			out["top"] = maxf(float(out["top"]), 44.0)
			out["bottom"] = maxf(float(out["bottom"]), 24.0)
		else:
			out["left"] = maxf(float(out["left"]), 36.0)
			out["right"] = maxf(float(out["right"]), 36.0)
			out["bottom"] = maxf(float(out["bottom"]), 18.0)
	return out


## 系統回報的安全區，換成排版單位；沒有資料時全是 0。
## 原生 iOS／Android 讀 DisplayServer.get_display_safe_area()；網頁讀 CSS env(safe-area-inset-*)
## （匯出的 viewport 已設 viewport-fit=cover，iPhone 上瀏海與手勢條區域會算進去）。
static func system_safe_insets(viewport_size: Vector2) -> Dictionary:
	var out := {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	if OS.is_debug_build() and not _safe_area_override.is_empty():
		for key in out:
			out[key] = float(_safe_area_override.get(key, 0.0))
		return out
	if OS.has_feature("ios") or OS.has_feature("android"):
		var size := ui_layout_size(viewport_size)
		var screen_sz := Vector2(DisplayServer.screen_get_size())
		var safe_rect := DisplayServer.get_display_safe_area()
		if screen_sz.x > 0.0 and screen_sz.y > 0.0 and safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0:
			var sx := size.x / screen_sz.x
			var sy := size.y / screen_sz.y
			out["left"] = maxf(0.0, float(safe_rect.position.x) * sx)
			out["top"] = maxf(0.0, float(safe_rect.position.y) * sy)
			out["right"] = maxf(0.0, float(screen_sz.x - safe_rect.end.x) * sx)
			out["bottom"] = maxf(0.0, float(screen_sz.y - safe_rect.end.y) * sy)
		return out
	if OS.has_feature("web"):
		var now := Time.get_ticks_msec()
		if now - _cached_web_safe_msec < 250 and not _cached_web_safe.is_empty():
			return _cached_web_safe.duplicate()
		var raw: Variant = JavaScriptBridge.eval("(()=>{const d=document.createElement('div');d.style.cssText='position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;pointer-events:none;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';(document.body||document.documentElement).appendChild(d);const s=getComputedStyle(d);const r=[s.paddingTop,s.paddingRight,s.paddingBottom,s.paddingLeft].map(v=>parseFloat(v)||0);d.remove();return JSON.stringify(r)})()", true)
		var parsed: Variant = JSON.parse_string(str(raw))
		if parsed is Array and (parsed as Array).size() == 4:
			var values := parsed as Array
			out["top"] = maxf(0.0, float(values[0]))
			out["right"] = maxf(0.0, float(values[1]))
			out["bottom"] = maxf(0.0, float(values[2]))
			out["left"] = maxf(0.0, float(values[3]))
		_cached_web_safe = out.duplicate()
		_cached_web_safe_msec = now
	return out


## 讓開安全區之後可以放介面的範圍（排版單位）。
static func safe_rect(viewport_size: Vector2, force_mobile: bool = false) -> Rect2:
	var size := _safe_viewport_size(viewport_size)
	var insets := safe_insets(size, force_mobile)
	return Rect2(Vector2(float(insets.left), float(insets.top)), size - Vector2(float(insets.left) + float(insets.right), float(insets.top) + float(insets.bottom)))


static func layout_signature(viewport_size: Vector2) -> String:
	var size := _safe_viewport_size(viewport_size)
	var sig := "%dx%d" % [int(round(size.x)), int(round(size.y))]
	# R93.2：同比例縮放視窗（例如台前調度）時 Godot 的畫面尺寸不變，但 CSS 尺寸變了；安全區轉方向時也會變。
	# 兩者都算進簽章，排版監看器才會重排。
	var layout := ui_layout_size(viewport_size)
	var insets := system_safe_insets(viewport_size)
	sig += "|%dx%d|%d,%d,%d,%d" % [int(round(layout.x)), int(round(layout.y)), int(insets.left), int(insets.top), int(insets.right), int(insets.bottom)]
	if OS.has_feature("ios") or OS.has_feature("android"):
		var sr := DisplayServer.get_display_safe_area()
		sig += "|%d,%d,%d,%d" % [sr.position.x, sr.position.y, sr.size.x, sr.size.y]
	return sig


static func ability_button_size(viewport_size: Vector2, force_mobile: bool = false) -> float:
	if not use_mobile_ui(viewport_size, force_mobile):
		return 68.0 if _safe_viewport_size(viewport_size).y > _safe_viewport_size(viewport_size).x else 62.0
	var size := _safe_viewport_size(viewport_size)
	return 56.0 if size.y > size.x and size.x <= 360.0 else 64.0 if size.y > size.x else 60.0


static func ability_button_position(viewport_size: Vector2, force_mobile: bool = false) -> Vector2:
	var size := _safe_viewport_size(viewport_size)
	var button_size := ability_button_size(size, force_mobile)
	var insets := safe_insets(size, force_mobile)
	if not use_mobile_ui(size, force_mobile):
		# R93.2：平板讓開安全區，旋斬下方的「按住旋斬」說明字也要在手勢條之上。
		var desktop_bottom := maxf(34.0 if size.y > size.x else 28.0, float(insets.bottom) + 24.0)
		return Vector2(size.x - button_size - 24.0 - float(insets.right), size.y - button_size - desktop_bottom)
	var portrait := size.y > size.x
	var right_margin := 12.0 + float(insets.right)
	var bottom_margin := float(insets.bottom) + (24.0 if portrait else 18.0)
	return Vector2(size.x - button_size - right_margin, size.y - button_size - bottom_margin)


static func joystick_margin(viewport_size: Vector2, joystick_size: Vector2, force_mobile: bool = false) -> Vector2:
	var size := _safe_viewport_size(viewport_size)
	var insets := safe_insets(size, force_mobile)
	if not use_mobile_ui(size, force_mobile):
		var desktop_margin: float = max(14.0, joystick_size.x * 0.08)
		return Vector2(desktop_margin + float(insets.left), maxf(desktop_margin, float(insets.bottom) + 4.0))
	var portrait := size.y > size.x
	return Vector2(12.0 + float(insets.left), float(insets.bottom) + (24.0 if portrait else 18.0))


static func joystick_rect(viewport_size: Vector2, joystick_size: Vector2, force_mobile: bool = false) -> Rect2:
	var size := _safe_viewport_size(viewport_size)
	var margin := joystick_margin(size, joystick_size, force_mobile)
	return Rect2(Vector2(margin.x, size.y - joystick_size.y - margin.y), joystick_size)


static func ability_button_rect(viewport_size: Vector2, force_mobile: bool = false) -> Rect2:
	var size := _safe_viewport_size(viewport_size)
	var button_size := ability_button_size(size, force_mobile)
	return Rect2(ability_button_position(size, force_mobile), Vector2.ONE * button_size)


static func should_show_virtual_joystick(_viewport_size: Vector2, _force_visible: bool = false, device_hints: Dictionary = {}) -> bool:
	var hints := device_hints if not device_hints.is_empty() else _runtime_device_hints()
	# R19 fail-closed policy: even a persisted "force joystick" preference may
	# not create touch controls on a fine-pointer, non-touch desktop.  Web touch
	# is confirmed by the primary coarse pointer or a mobile UA; native touch-only
	# devices retain the touchscreen-without-mouse fallback.
	return has_confirmed_touch(hints)


static func has_confirmed_touch(device_hints: Dictionary = {}) -> bool:
	var hints := device_hints if not device_hints.is_empty() else _runtime_device_hints()
	if bool(hints.get("mobile_os", false)) or bool(hints.get("ua_mobile", false)) or bool(hints.get("primary_coarse", false)):
		return true
	return bool(hints.get("touch_available", false)) and not bool(hints.get("mouse_available", true))


static func mobile_lod_enabled(viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> bool:
	if OS.is_debug_build() and bool(ProjectSettings.get_setting(FORCE_MOBILE_LOD_SETTING, false)):
		return true
	if force_mobile:
		return true
	return mobile_device_detected(device_hints)


static func mobile_device_detected(device_hints: Dictionary = {}) -> bool:
	var hints := device_hints if not device_hints.is_empty() else _runtime_device_hints()
	if bool(hints.get("mobile_os", false)) or bool(hints.get("ua_mobile", false)):
		return true
	return bool(hints.get("touch_available", false)) and not bool(hints.get("mouse_available", true))


static func set_force_mobile_lod_for_tests(enabled: bool) -> void:
	ProjectSettings.set_setting(FORCE_MOBILE_LOD_SETTING, enabled)


static func lod_particle_multiplier(viewport_size: Vector2, force_mobile: bool = false) -> float:
	return MOBILE_LOD_PARTICLE_MULTIPLIER if mobile_lod_enabled(viewport_size, force_mobile) else 1.0


static func background_dynamic_multiplier(viewport_size: Vector2, force_mobile: bool = false) -> float:
	return MOBILE_BACKGROUND_DYNAMIC_MULTIPLIER if mobile_lod_enabled(viewport_size, force_mobile) else 1.0


static func background_decor_multiplier(viewport_size: Vector2, force_mobile: bool = false) -> float:
	return MOBILE_BACKGROUND_DECOR_MULTIPLIER if mobile_lod_enabled(viewport_size, force_mobile) else 1.0


static func battlefield_color_modulate(viewport_size: Vector2, force_mobile: bool = false) -> Color:
	return Color(0.82, 0.86, 0.98, 1.0) if use_mobile_ui(viewport_size, force_mobile) else Color.WHITE


static func damage_number_merge_radius(viewport_size: Vector2, base_radius: float, active_count: int, cap: int, force_mobile: bool = false) -> float:
	var radius := base_radius
	if active_count >= cap:
		radius *= 2.4
	if mobile_lod_enabled(viewport_size, force_mobile):
		radius = max(radius, MOBILE_DAMAGE_NUMBER_MERGE_RADIUS)
		if active_count >= MOBILE_DAMAGE_NUMBER_CAP:
			radius *= 1.45
	return radius


static func damage_number_merge_age(viewport_size: Vector2, base_age: float, force_mobile: bool = false) -> float:
	return max(base_age, MOBILE_DAMAGE_NUMBER_MERGE_AGE) if mobile_lod_enabled(viewport_size, force_mobile) else base_age


static func readable_damage_number_cap(viewport_size: Vector2, force_mobile: bool = false) -> int:
	return MOBILE_READABLE_DAMAGE_NUMBERS if mobile_lod_enabled(viewport_size, force_mobile) else READABLE_DAMAGE_NUMBERS


static func damage_number_cap(viewport_size: Vector2, base_cap: int, force_mobile: bool = false) -> int:
	return min(base_cap, MOBILE_DAMAGE_NUMBER_CAP) if mobile_lod_enabled(viewport_size, force_mobile) else base_cap


static func damage_number_font_size(viewport_size: Vector2, requested_size: int = 0, force_mobile: bool = false) -> int:
	if not mobile_lod_enabled(viewport_size, force_mobile):
		return requested_size
	if requested_size > 0:
		return min(requested_size, 20)
	return 14


static func hazard_tick_interval(viewport_size: Vector2, base_interval: float, force_mobile: bool = false) -> float:
	# Gameplay cadence must be platform invariant. LOD may only change presentation.
	return max(0.01, base_interval)


static func hazard_visual_redraw_interval(viewport_size: Vector2, base_interval: float, force_mobile: bool = false) -> float:
	var safe_interval: float = max(0.01, base_interval)
	return safe_interval * MOBILE_HAZARD_VISUAL_REDRAW_MULTIPLIER if mobile_lod_enabled(viewport_size, force_mobile) else safe_interval


static func corpse_ghost_cap(viewport_size: Vector2, base_cap: int, force_mobile: bool = false) -> int:
	return min(base_cap, MOBILE_CORPSE_GHOST_CAP) if mobile_lod_enabled(viewport_size, force_mobile) else base_cap


static func death_burst_cap(viewport_size: Vector2, base_cap: int, force_mobile: bool = false) -> int:
	return min(base_cap, MOBILE_DEATH_BURST_CAP) if mobile_lod_enabled(viewport_size, force_mobile) else base_cap


static func vfx_composite_layer_count(viewport_size: Vector2, force_mobile: bool = false, live_enemy_count: int = 0, live_burst_count: int = 0, preserve_feature_layers: bool = false) -> int:
	# Mobile keeps only silhouette + impact ring. Desktop feature deaths may retain
	# debris, while routine effects shed additive layers as the arena fills.
	if mobile_lod_enabled(viewport_size, force_mobile):
		return MOBILE_VFX_COMPOSITE_LAYERS
	if preserve_feature_layers:
		return DESKTOP_VFX_FEATURE_LAYERS
	if live_enemy_count >= VFX_HIGH_CROWD_THRESHOLD or live_burst_count >= VFX_HIGH_BURST_THRESHOLD:
		return MOBILE_VFX_COMPOSITE_LAYERS
	return DESKTOP_VFX_COMPOSITE_LAYERS


static func leader_camera_zoom(viewport_size: Vector2, force_mobile: bool = false) -> Vector2:
	return MOBILE_CAMERA_ZOOM if use_mobile_ui(viewport_size, force_mobile) else DESKTOP_CAMERA_ZOOM


static func leader_threat_camera_zoom(viewport_size: Vector2, force_mobile: bool = false) -> Vector2:
	return MOBILE_THREAT_CAMERA_ZOOM if use_mobile_ui(viewport_size, force_mobile) else DESKTOP_THREAT_CAMERA_ZOOM


static func apply_control_tree(root: Control, viewport_size: Vector2, force_mobile: bool = false, device_hints: Dictionary = {}) -> void:
	if root == null:
		return
	var tier := layout_tier(viewport_size, force_mobile, device_hints)
	var scaled_layout := tier != LayoutTier.DESKTOP
	var scale := ui_scale(viewport_size, force_mobile, device_hints)
	var min_touch := touch_target(viewport_size, force_mobile, device_hints)
	var layout_spacing := spacing_scale(viewport_size, force_mobile, device_hints)
	_apply_control(root, scale, min_touch, layout_spacing, scaled_layout)


static func _apply_control(control: Control, scale: float, min_touch: float, layout_spacing: float, scaled_layout: bool) -> void:
	if control == null or control.has_meta(META_KEEP_OWN_SIZES):
		return
	if control is RichTextLabel:
		_scale_font_key(control, "normal_font_size", 16, scale, scaled_layout)
	elif control is Label or control is BaseButton or control is LineEdit:
		_scale_font_key(control, "font_size", 16, scale, scaled_layout)

	if control is BoxContainer:
		var box_gap := maxi(control.get_theme_constant("separation"), int(ceil(BASE_CONTAINER_SEPARATION * layout_spacing)))
		control.add_theme_constant_override("separation", box_gap)
	elif control is GridContainer:
		var grid_gap := maxi(int(ceil(BASE_CONTAINER_SEPARATION * layout_spacing)), control.get_theme_constant("h_separation"))
		control.add_theme_constant_override("h_separation", grid_gap)
		control.add_theme_constant_override("v_separation", maxi(grid_gap, control.get_theme_constant("v_separation")))

	if control is CheckBox:
		var checkbox_gap := maxi(control.get_theme_constant("h_separation"), int(ceil(BASE_CHECKBOX_TEXT_SEPARATION * layout_spacing)))
		control.add_theme_constant_override("h_separation", checkbox_gap)

	if control is BaseButton or control is LineEdit:
		_apply_minimum_height(control, min_touch, scaled_layout)
	elif control is HSlider:
		_apply_minimum_height(control, min_touch * 0.72, scaled_layout)

	for child in control.get_children():
		if child is Control:
			_apply_control(child as Control, scale, min_touch, layout_spacing, scaled_layout)


static func _apply_minimum_height(control: Control, minimum_height: float, scaled_layout: bool) -> void:
	var current_height := control.custom_minimum_size.y
	if scaled_layout:
		var should_capture := not control.has_meta(META_MIN_HEIGHT_BASE)
		if control.has_meta(META_MIN_HEIGHT_APPLIED):
			should_capture = absf(float(control.get_meta(META_MIN_HEIGHT_APPLIED)) - current_height) > 0.01
		if should_capture:
			control.set_meta(META_MIN_HEIGHT_BASE, current_height)
		var applied_height := maxf(float(control.get_meta(META_MIN_HEIGHT_BASE)), minimum_height)
		control.custom_minimum_size.y = applied_height
		control.set_meta(META_MIN_HEIGHT_APPLIED, applied_height)
		return
	if control.has_meta(META_MIN_HEIGHT_BASE):
		var restored_height := float(control.get_meta(META_MIN_HEIGHT_BASE))
		if control.has_meta(META_MIN_HEIGHT_APPLIED) and absf(float(control.get_meta(META_MIN_HEIGHT_APPLIED)) - current_height) > 0.01:
			restored_height = current_height
		control.custom_minimum_size.y = restored_height
		control.remove_meta(META_MIN_HEIGHT_BASE)
	if control.has_meta(META_MIN_HEIGHT_APPLIED):
		control.remove_meta(META_MIN_HEIGHT_APPLIED)
	control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, minimum_height)


static func _scale_font_key(control: Control, key: String, fallback_size: int, scale: float, mobile: bool) -> void:
	var base_meta := META_FONT_BASE_PREFIX + key
	var had_meta := META_FONT_HAD_PREFIX + key
	var applied_meta := META_FONT_APPLIED_PREFIX + key
	var has_override := control.has_theme_font_size_override(key)
	var current_size := fallback_size
	if has_override:
		current_size = max(1, control.get_theme_font_size(key))

	if mobile:
		var should_capture := true
		if control.has_meta(applied_meta) and has_override:
			should_capture = int(control.get_meta(applied_meta)) != current_size
		if not control.has_meta(base_meta) or should_capture:
			control.set_meta(base_meta, current_size)
			control.set_meta(had_meta, has_override)
		var base_size := int(control.get_meta(base_meta))
		var scaled_size: int = max(base_size, int(round(float(base_size) * scale)))
		control.add_theme_font_size_override(key, scaled_size)
		control.set_meta(applied_meta, scaled_size)
		return

	if not control.has_meta(base_meta):
		return
	var restored_size := int(control.get_meta(base_meta))
	var responsive_override_supplied := control.has_meta(applied_meta) and has_override and int(control.get_meta(applied_meta)) != current_size
	if responsive_override_supplied:
		control.add_theme_font_size_override(key, current_size)
	elif bool(control.get_meta(had_meta)):
		control.add_theme_font_size_override(key, restored_size)
	else:
		control.remove_theme_font_size_override(key)
	control.remove_meta(base_meta)
	control.remove_meta(had_meta)
	if control.has_meta(applied_meta):
		control.remove_meta(applied_meta)


static func _safe_viewport_size(viewport_size: Vector2) -> Vector2:
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		return viewport_size
	var window_size := DisplayServer.window_get_size()
	if window_size.x > 0 and window_size.y > 0:
		return Vector2(window_size)
	return Vector2(1280.0, 720.0)


## R93.2：原生版的排版單位。設計稿用的是點（CSS px），所以：
## - iOS：Godot 4.7 的 screen_get_dpi() 是實體像素密度（查機型表：iPad 264、iPhone 460 等），
##   用「像素 × 160 ÷ dpi」換算，iPad Air／Pro 會多出約 21% 的排版單位，介面實際小約 17%。
##   iOS 改用「像素 ÷ screen_get_scale()」（UIScreen.scale：iPad 2、多數 iPhone 3），就是點。
## - Android：screen_get_dpi() 是 densityDpi，「像素 × 160 ÷ dpi」就是 dp，維持原算法。
static func native_ui_metrics(ios: bool, screen_px: Vector2, window_px: Vector2, dpi: float, scale: float) -> Dictionary:
	var factor := 160.0 / maxf(160.0, dpi)
	if ios and scale > 0.0:
		factor = 1.0 / scale
	var short_units := minf(screen_px.x, screen_px.y) * factor
	return {"form_factor": "phone" if short_units < 600.0 else "tablet", "ui_size": window_px * factor, "factor": factor}


static func _runtime_device_hints() -> Dictionary:
	# Test-only device hints never apply in a release build.
	if OS.is_debug_build() and not _device_hints_override.is_empty():
		return _device_hints_override
	if OS.has_feature("web") and Time.get_ticks_msec() - _cached_web_hints_msec < 250:
		return _cached_web_hints
	var mobile_os := OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	var native_form_factor := ""
	var native_ui_size := Vector2.ZERO
	if mobile_os:
		var metrics := native_ui_metrics(OS.has_feature("ios"), Vector2(DisplayServer.screen_get_size()), Vector2(DisplayServer.window_get_size()), float(DisplayServer.screen_get_dpi()), float(DisplayServer.screen_get_scale()))
		native_form_factor = str(metrics.form_factor)
		native_ui_size = metrics.ui_size
	var touch_available := false
	if DisplayServer.has_method("is_touchscreen_available"):
		touch_available = DisplayServer.call("is_touchscreen_available") == true
	var ua_mobile := false
	var ua_phone := false
	var ua_tablet := false
	var primary_coarse := false
	var mouse_available := not mobile_os
	if OS.has_feature("web"):
		# JSON crosses the Web bridge reliably in release builds; direct property
		# reads from JavaScriptObject have returned false negatives in Chromium.
		var web_hints_json: Variant = JavaScriptBridge.eval("(()=>{const ua=navigator.userAgent||'';const mm=window.matchMedia?window.matchMedia.bind(window):null;return JSON.stringify({ua_mobile:/Android|webOS|iPhone|iPad|iPod|IEMobile|Opera Mini|Mobile/i.test(ua),ua_phone:/iPhone|iPod|IEMobile|Opera Mini|Android.+Mobile|webOS.+Mobile/i.test(ua),ua_tablet:/iPad|Tablet|Android(?!.*Mobile)/i.test(ua),touch:(navigator.maxTouchPoints||0)>0,primary_coarse:!!(mm&&mm('(pointer: coarse)').matches),mouse:!!(mm&&mm('(any-pointer: fine)').matches)})})()", true)
		var parsed_hints: Variant = JSON.parse_string(str(web_hints_json))
		if parsed_hints is Dictionary:
			var web_hints := parsed_hints as Dictionary
			ua_mobile = bool(web_hints.get("ua_mobile", false))
			ua_phone = bool(web_hints.get("ua_phone", false))
			ua_tablet = bool(web_hints.get("ua_tablet", false))
			touch_available = touch_available or bool(web_hints.get("touch", false))
			primary_coarse = bool(web_hints.get("primary_coarse", false))
			mouse_available = bool(web_hints.get("mouse", mouse_available))
	var result := {
		"mobile_os": mobile_os,
		"native_form_factor": native_form_factor,
		"native_ui_size": native_ui_size,
		"ua_mobile": ua_mobile,
		"ua_phone": ua_phone,
		"ua_tablet": ua_tablet,
		"touch_available": touch_available,
		"primary_coarse": primary_coarse,
		"mouse_available": mouse_available
	}
	if OS.has_feature("web"):
		_cached_web_hints = result
		_cached_web_hints_msec = Time.get_ticks_msec()
	return result
