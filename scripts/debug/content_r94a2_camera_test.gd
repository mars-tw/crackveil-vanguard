extends SceneTree

## R94 A2 P1：iPad 鏡頭拉近。體驗試玩：iPad 上主角很小、大螢幕空著一大片地板（平 002）。
## 戰鬥實際用 hero.gd `_fit_stage_camera` 的倍率，平板原本固定 1.12：iPad 直拿每個世界單位只有 0.896 CSS px，
## 橫拿卻是 1.195。這支用實際戰鬥的隊長檢查：
## 1. 平板短邊固定看到 800 個世界單位（iPad 直拿、橫拿、iPad mini、安卓平板），不低於 1.12。
## 2. 隊長畫面高度：iPad 直拿、橫拿的實際身高都 ≥120 CSS px，兩個方向差 <3%。
## 3. 手機直拿 2.2、橫拿 1.22、桌機 1.0、1280×720 的平板 1.12 都不變。
## 「實際身高」＝隊長待機第一幀在圖集裡的不透明高度 × 圖縮放 × 鏡頭倍率 × 每個畫面單位的 CSS px。

const ATLAS_PATH := "res://assets/sprites/r35_character_atlas.png"

var gm: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(120.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## 隊長待機第一幀（圖集第 0 格）的不透明高度（texel）。
func _captain_body_texels() -> float:
	var image := Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	if image == null or image.is_empty():
		return 0.0
	var cell := image.get_region(Rect2i(0, 0, 128, 128))
	return float(cell.get_used_rect().size.y)


func _run() -> void:
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94a2_camera_%d.cfg" % Time.get_ticks_usec(), true)
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94202
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	arena.get_node("EnemySpawner").set_process(false)
	var leader: Node = gm.player
	var visual: Node = leader.get("visual")
	var art: AnimatedSprite2D = visual.get("animated_sprite") if visual != null else null
	var sprite_scale: float = art.scale.y if art != null else 0.0
	var body_texels := _captain_body_texels()
	_check(sprite_scale > 0.0 and body_texels > 60.0, "the captain's frame and scale are readable (scale %.3f, body %.0f texels)" % [sprite_scale, body_texels])
	var tablet := {"ua_mobile": true, "ua_tablet": true, "touch_available": true, "mouse_available": false}
	var phone := {"ua_mobile": true, "ua_phone": true, "touch_available": true, "mouse_available": false}
	var desktop := {"ua_mobile": false, "touch_available": false, "mouse_available": true}
	# units：畫面單位（1280×720 設計稿、canvas_items＋expand）；css_per_unit：每個畫面單位的 CSS px。
	var cases := [
		{"name": "iPad portrait 1024x1366", "units": Vector2(1280, 1708), "css_per_unit": 1024.0 / 1280.0, "hints": tablet, "tablet": true},
		{"name": "iPad landscape 1366x1024", "units": Vector2(1280, 960), "css_per_unit": 1366.0 / 1280.0, "hints": tablet, "tablet": true},
		{"name": "iPad mini portrait 744x1133", "units": Vector2(1280, 1949), "css_per_unit": 744.0 / 1280.0, "hints": tablet, "tablet": true},
		{"name": "Android tablet 800x1280", "units": Vector2(1280, 2048), "css_per_unit": 800.0 / 1280.0, "hints": tablet, "tablet": true},
		{"name": "phone portrait 390x844", "units": Vector2(1280, 2770), "css_per_unit": 390.0 / 1280.0, "hints": phone, "expect": 2.2},
		{"name": "phone landscape 844x390", "units": Vector2(1558, 720), "css_per_unit": 390.0 / 720.0, "hints": phone, "expect": 1.22},
		{"name": "tablet 1280x720 window", "units": Vector2(1280, 720), "css_per_unit": 1.0, "hints": tablet, "expect": 1.12},
		{"name": "desktop 1280x720", "units": Vector2(1280, 720), "css_per_unit": 1.0, "hints": desktop, "expect": 1.0},
	]
	var ipad_heights: Array[float] = []
	for case in cases:
		view.size = Vector2i(case.units)
		MobileTuning.set_device_hints_override_for_tests(case.hints)
		await _frames(1)
		var zoom: float = leader.call("_leader_camera_zoom").x
		MobileTuning.set_device_hints_override_for_tests()
		var units: Vector2 = case.units
		var short_world := minf(units.x, units.y) / zoom
		var body_css := body_texels * sprite_scale * zoom * float(case.css_per_unit)
		print("R94A2_CAMERA %s zoom=%.3f short_side_world=%.0f captain_body_css=%.1f" % [case.name, zoom, short_world, body_css])
		if bool(case.get("tablet", false)):
			_check(zoom >= 1.12 - 0.001, "%s: zoom never drops below the old 1.12 (%.3f)" % [case.name, zoom])
			_check(absf(short_world - 800.0) <= 2.0, "%s: the short side shows 800 world units (%.0f)" % [case.name, short_world])
			if str(case.name).begins_with("iPad portrait") or str(case.name).begins_with("iPad landscape"):
				ipad_heights.append(body_css)
				_check(body_css >= 120.0, "%s: the captain is at least 120 CSS px tall (%.1f)" % [case.name, body_css])
		else:
			_check(is_equal_approx(snappedf(zoom, 0.001), float(case.expect)), "%s: zoom stays %.2f (%.3f)" % [case.name, float(case.expect), zoom])
	if ipad_heights.size() == 2:
		var spread := absf(ipad_heights[0] - ipad_heights[1]) / maxf(ipad_heights[0], ipad_heights[1])
		_check(spread < 0.03, "iPad portrait and landscape show the captain at the same size (%.1f vs %.1f)" % [ipad_heights[0], ipad_heights[1]])
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_CAMERA_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_CAMERA_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
