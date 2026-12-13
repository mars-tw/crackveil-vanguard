extends SceneTree

## R94.3B iPad 字級（第三次試玩 P2-8，平 004、043：結算、出擊整備的字約 11～13px）與金幣強化頁排版（第二次試玩平 027：
## 下方約七成空白，中間那張的「強化」鈕比兩旁高）。
## 量（字級 × 畫面縮放＝畫面上實際的字高）：
## 1. 平板 1024×1366、1366×1024、744×1133：結算（勝利、戰敗、單頁勝利）、出擊整備四個分頁，畫面上看得到的字都 ≥ 15px；
##    面板在安全區內；按鈕 ≥ 44px、互不重疊。
## 2. 手機 390×844、844×390、360×800：結算與整備不放大（root 縮放 1），面板大小照舊。
## 3. 金幣強化：平板直拿一張一列、三顆強化鈕左右對齊、內容佔可用高度 ≥ 55%、字 ≥ 15px；
##    三張並排的版面（手機橫拿）三顆強化鈕上緣同高；每顆都在第一屏、≥ 44px。
## 4. 戰鬥 HUD 與升級卡（A 線）只印出量到的最小字級，不在這裡判定。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLETS := [Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(744, 1133)]
const PHONES := [Vector2i(390, 844), Vector2i(844, 390), Vector2i(360, 800)]
const MIN_TABLET_PX := 15.0

var meta: Node
var gm: Node
var checks := 0
var failures: Array[String] = []
var _save_path := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1200.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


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


func _hints(size: Vector2i, tablet: bool) -> void:
	MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if tablet else PHONE)
	if tablet:
		MOBILE_TUNING.set_safe_area_override_for_tests({"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0})
	elif size.y > size.x:
		MOBILE_TUNING.set_safe_area_override_for_tests({"top": 47.0, "bottom": 34.0, "left": 0.0, "right": 0.0})
	else:
		MOBILE_TUNING.set_safe_area_override_for_tests({"top": 0.0, "bottom": 21.0, "left": 47.0, "right": 47.0})


static func _rect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf.origin, c.size * xf.get_scale())


static func _px(c: Control) -> float:
	var key := "normal_font_size" if c is RichTextLabel else "font_size"
	return float(c.get_theme_font_size(key)) * c.get_global_transform_with_canvas().get_scale().y


static func _text(c: Control) -> String:
	if c is Label:
		return (c as Label).text
	if c is Button:
		return (c as Button).text
	if c is RichTextLabel:
		return (c as RichTextLabel).get_parsed_text()
	return ""


## 畫面上看得到的字：最小字級與小於門檻的字。
func _small_texts(node: Node, screen: Rect2, limit: float) -> Dictionary:
	var smallest := 999.0
	var small := {}
	for c in node.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not (ctl is Label or ctl is Button or ctl is RichTextLabel):
			continue
		if not ctl.is_visible_in_tree() or _text(ctl).strip_edges() == "" or ctl.modulate.a < 0.05:
			continue
		if not screen.intersects(_rect(ctl)):
			continue
		var p := _px(ctl)
		smallest = minf(smallest, p)
		if p < limit - 0.01:
			small[_text(ctl).replace("\n", "/").left(16)] = snappedf(p, 0.1)
	return {"min": smallest, "small": small}


func _check_buttons(node: Node, name: String, screen: Rect2) -> void:
	var rects: Array = []
	for c in node.find_children("*", "Button", true, false):
		var b := c as Button
		if not b.is_visible_in_tree() or b.text.strip_edges() == "":
			continue
		var r := _rect(b)
		_check(r.size.y >= 44.0 - 0.5, "%s: 「%s」 is at least 44 px tall (%.1f)" % [name, b.text.replace("\n", " ").left(10), r.size.y])
		_check(screen.grow(0.5).encloses(r), "%s: 「%s」 is on screen %s" % [name, b.text.replace("\n", " ").left(10), str(r)])
		rects.append([b.text.replace("\n", " ").left(10), r])
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			var a: Rect2 = (rects[i][1] as Rect2).grow(-1.0)
			var b2: Rect2 = (rects[j][1] as Rect2).grow(-1.0)
			_check(not a.intersects(b2), "%s: 「%s」 and 「%s」 do not overlap" % [name, rects[i][0], rects[j][0]])


func _run() -> void:
	meta = root.get_node("MetaProgress")
	gm = root.get_node("GameManager")
	_save_path = "user://r94_3b_tablet_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_save_path, true)
	var tuning_methods: Array = []
	for m in (load("res://scripts/services/mobile_tuning.gd") as Script).get_script_method_list():
		tuning_methods.append(str(m.name))
	_check(tuning_methods.has("page_zoom") and tuning_methods.has("apply_page_zoom"), "mobile_tuning has the tablet page zoom")
	for size in TABLETS:
		await _check_result(size, true)
		await _check_prep(size, true)
	for size in PHONES:
		await _check_result(size, false)
		await _check_prep(size, false)
	for size in TABLETS:
		await _check_gold(size, true)
	for size in [Vector2i(844, 390), Vector2i(915, 412)]:
		await _check_gold(size, false)
	for size in TABLETS:
		await _report_a_line(size)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	meta.debug_use_save_path("", false)
	for suffix in ["", ".r3-backup", ".r3-journal"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	_finish()


func _no_node_victory() -> Dictionary:
	var s: Dictionary = FIXTURES.one_page_victory()
	s["starting_build"] = {"team": "assault", "node": "", "benefits": {}}
	return s


func _check_result(size: Vector2i, tablet: bool) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	for case in [["victory", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory()], ["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()], ["one page", "res://scripts/ui/stage_victory_screen.gd", _no_node_victory()]]:
		_hints(size, tablet)
		var name := "%s %dx%d result %s" % ["tablet" if tablet else "phone", size.x, size.y, case[0]]
		var view := _view(size)
		var screen_node: Node = load(case[1]).new()
		view.add_child(screen_node)
		await _frames(2)
		screen_node.show_summary(case[2])
		await _frames(4)
		var panel: Control = screen_node.panel
		var root_ctrl: Control = screen_node.root
		if tablet:
			var m := _small_texts(screen_node, screen, MIN_TABLET_PX)
			_check((m.small as Dictionary).is_empty(), "%s: every word on screen is at least %.0f px (min %.1f, small %s)" % [name, MIN_TABLET_PX, float(m.min), JSON.stringify(m.small).left(300)])
			_check(MOBILE_TUNING.safe_rect(Vector2(size)).grow(0.5).encloses(_rect(panel)), "%s: the page %s stays in the safe area" % [name, str(_rect(panel))])
			_check(_rect(panel).size.x >= float(size.x) * 0.9, "%s: the page uses the tablet width (%.0f of %d)" % [name, _rect(panel).size.x, size.x])
			_check_buttons(panel, name, screen)
		else:
			_check(root_ctrl.scale.is_equal_approx(Vector2.ONE), "%s: phones are not zoomed (%s)" % [name, str(root_ctrl.scale)])
			var insets := MOBILE_TUNING.safe_insets(Vector2(size))
			var safe_w := float(size.x) - float(insets.left) - float(insets.right)
			_check(absf(panel.size.x - minf(920.0, safe_w - 16.0)) <= 0.5, "%s: the phone page keeps its width (%.0f)" % [name, panel.size.x])
		view.queue_free()
		await _frames(2)


func _check_prep(size: Vector2i, tablet: bool) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	_hints(size, tablet)
	var view := _view(size)
	var prep: Node = load("res://scripts/ui/r4_build_preparation.gd").new()
	view.add_child(prep)
	await _frames(2)
	prep.open()
	await _frames(3)
	for tab in range(4):
		var name := "%s %dx%d preparation tab %d" % ["tablet" if tablet else "phone", size.x, size.y, tab]
		prep.tab = tab
		prep.index = 0
		prep._refresh()
		await _frames(2)
		var panel: Control = prep.panel
		if tablet:
			var m := _small_texts(prep, screen, MIN_TABLET_PX)
			_check((m.small as Dictionary).is_empty(), "%s: every word on screen is at least %.0f px (min %.1f, small %s)" % [name, MIN_TABLET_PX, float(m.min), JSON.stringify(m.small).left(300)])
			_check(MOBILE_TUNING.safe_rect(Vector2(size)).grow(0.5).encloses(_rect(panel)), "%s: the page %s stays in the safe area" % [name, str(_rect(panel))])
			_check(_rect(panel).size.x >= float(size.x) * 0.9, "%s: the page uses the tablet width (%.0f of %d)" % [name, _rect(panel).size.x, size.x])
			_check_buttons(panel, name, screen)
		else:
			_check((prep.root as Control).scale.is_equal_approx(Vector2.ONE), "%s: phones are not zoomed" % name)
			_check(absf(panel.size.x - minf(float(size.x) - 16.0, 920.0)) <= 0.5, "%s: the phone page keeps its width (%.0f)" % [name, panel.size.x])
	view.queue_free()
	await _frames(2)


func _check_gold(size: Vector2i, tablet: bool) -> void:
	_hints(size, tablet)
	gm.wallet_gold = 29131
	var name := "%s %dx%d gold upgrades" % ["tablet" if tablet else "phone", size.x, size.y]
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	menu._show_panel("gold")
	await _frames(6)
	var board := menu.find_child("GoldUpgradeBoard", true, false) as Control
	var scroll := menu.get("side_scroll") as Control
	_check(board != null and board.is_visible_in_tree(), "%s: the page opens" % name)
	if board != null:
		var buys: Array[Rect2] = []
		for tid in ["gold_hp", "gold_attack", "gold_pickup"]:
			var b := board.find_child("GoldUpgradeBuy_" + tid, true, false) as Button
			_check(b != null and b.is_visible_in_tree(), "%s: %s has a buy button" % [name, tid])
			if b == null:
				continue
			var r := b.get_global_rect()
			buys.append(r)
			_check(scroll.get_global_rect().grow(0.5).encloses(r), "%s: %s buy button is on the first screen" % [name, tid])
			_check(r.size.y >= 44.0 - 0.5, "%s: %s buy button is at least 44 px tall" % [name, tid])
		var columns := int((board.find_child("GoldTrackGrid", true, false) as GridContainer).columns)
		var tall := tablet and size.y > size.x and size.y >= 1000
		if buys.size() == 3:
			if columns == 3:
				_check(absf(buys[0].position.y - buys[1].position.y) <= 1.0 and absf(buys[1].position.y - buys[2].position.y) <= 1.0, "%s: the three buttons side by side line up (tops %s)" % [name, str([buys[0].position.y, buys[1].position.y, buys[2].position.y])])
			else:
				_check(absf(buys[0].position.x - buys[1].position.x) <= 1.0 and absf(buys[1].position.x - buys[2].position.x) <= 1.0 and absf(buys[0].size.x - buys[2].size.x) <= 1.0, "%s: the stacked buttons line up (x %s)" % [name, str([buys[0].position.x, buys[1].position.x, buys[2].position.x])])
		if tall:
			_check(columns == 1, "%s: a tall tablet shows one big card per row (columns %d)" % [name, columns])
			var fill := board.size.y / maxf(1.0, scroll.size.y)
			_check(fill >= 0.55, "%s: the page fills at least 55%% of its height (%.2f)" % [name, fill])
		if tablet:
			var m := _small_texts(board, screen, MIN_TABLET_PX)
			_check((m.small as Dictionary).is_empty(), "%s: every word is at least %.0f px (min %.1f, small %s)" % [name, MIN_TABLET_PX, float(m.min), JSON.stringify(m.small).left(200)])
		else:
			_check(columns == 3, "%s: a landscape phone keeps three cards side by side (columns %d)" % [name, columns])
	menu.queue_free()
	view.queue_free()
	await _frames(2)


## A 線的戰鬥 HUD 與升級卡：只印出量到的最小字級（B 線沒改這兩個畫面）。
func _report_a_line(size: Vector2i) -> void:
	_hints(size, true)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var view := _view(size)
	var s: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(s)
	await _frames(2)
	s.show_options([{"id": "a", "name": "裂隙隊長：星環飛刀增幅", "description": "基礎傷害：8 → 10.5"}, {"id": "b", "name": "裂隙隊長：磁暴回收", "description": "基礎傷害：8 → 10.5"}, {"id": "c", "name": "裂弧斥候：獵隙導引", "description": "基礎傷害：8 → 10.5"}])
	await _frames(4)
	var m := _small_texts(s, screen, MIN_TABLET_PX)
	print("R94_3B_TABLET_A_LINE %dx%d level_up min=%.1f small=%d" % [size.x, size.y, float(m.min), (m.small as Dictionary).size()])
	view.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3B_TABLET_TEXT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3B_TABLET_TEXT_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
