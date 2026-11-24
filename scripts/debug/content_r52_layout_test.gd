extends SceneTree

# R52 C line: portrait pages and the result read well.
#   1. Mission page (遠征任務): at every size, for the first and the last stage,
#      the map button is pinned under the list, whole, inside the panel and
#      the viewport, and a click on its centre reaches it; 上一關／下一關 are
#      whole and reachable. A fade marks the list's lower edge only while the
#      list continues. World map: 「已通關 x／y」 sits whole on its own plate
#      (contrast >= 4.5 over any map art) and crosses nothing.
#   2. Portrait result and preparation (320x568, 390x844, 430x932) at the
#      normal and the largest UI size: no word smaller than the landscape
#      result's body text (R51_LANDSCAPE_BODY, measured on the R51 build; the
#      live landscape summary is checked to stay at least that size);
#      every word 18 px clear of the panel edge (frame band 14 px + 4); every
#      button keeps 6 px between its words and its rim, and the preparation's
#      two-line choices 7 px above and below; the pager and the footer sit in
#      the phone's safe area, inside the frame, and take a click at their
#      centre; page 1 shows 上一頁 off and the last page 下一頁 off.
#   3. Endless result: an endless run ends as 「<關卡>・無盡結束」 (a campaign
#      defeat stays 任務失敗), with 回世界地圖 wired to the world map; the
#      result's 處理成功 x/y and the map's record use the same count and words,
#      and records saved before R52 still read.
#   4. Preparation: when 現役 and 選後 are the same three heroes the roster is
#      shown once; otherwise both columns stay.
# Every new player string is in the CJK subset. Saves are isolated.
# Run:
#   CV_QA_PROFILE=content_r52_layout <godot> --headless --fixed-fps 60 --path . --script res://scripts/debug/content_r52_layout_test.gd
# CV_R52_REPORT=<path.json> also writes the measured numbers.
const SIZES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(430, 932), Vector2i(844, 390), Vector2i(1366, 600)]
const PORTRAITS: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(430, 932)]
const LANDSCAPE_PHONE := Vector2i(844, 390)
# 「目前橫式結算內文字」: the R51 build's landscape phone result (844x390) set
# its summary at 12 px for all three fixtures at both UI sizes (gold lines 11).
# Portrait words may not go below it, and the landscape summary keeps it.
const R51_LANDSCAPE_BODY := 12
const FRAME_BAND := 14.0
const TEXT_AIR := 4.0
const BUTTON_AIR := 6.0
const CHIP_AIR_Y := 7.0
var AUDIT: GDScript
var FIXTURES: GDScript
var TUNING: GDScript
var ROTATION: GDScript
var RESULT: GDScript
var FONT: Font
var gm: Node
var checks := 0
var failures: Array[String] = []
var report := {"missions": [], "world_map": [], "result": [], "preparation": [], "endless": {}}
var save_file := ""

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	if not "qa_" in str(meta.get("save_path")) or not "qa_" in str(root.get_node("PlayerSettings").get("save_path")):
		printerr("R52_LAYOUT requires an isolated CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	AUDIT = load("res://scripts/debug/content_r51_text_audit.gd")
	FIXTURES = load("res://scripts/debug/content_r51_fixtures.gd")
	TUNING = load("res://scripts/services/mobile_tuning.gd")
	ROTATION = load("res://scripts/services/endless_rotation.gd")
	RESULT = load("res://scripts/ui/r4_result_screen.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	save_file = "user://qa_r52_layout_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_save_path = save_file
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.endless_best = {"moon": {"wave": 9, "kills": 7384, "seconds": 270.0}}
	gm.endless_last_practice = {"moon": {"total": 22, "handled": 2, "rule": "ember_ring", "cast": 3, "ok": 2}}
	_strings()
	for size in SIZES:
		_hints(size)
		await _missions(size)
		await _world_map(size)
	var ps: Node = root.get_node("PlayerSettings")
	var keep_scale: int = int(ps.get("ui_scale_index"))
	for scale_index in [1, 2]:
		ps.set("ui_scale_index", scale_index)
		_hints(LANDSCAPE_PHONE)
		var live := {}
		for case in _cases():
			live[case[0]] = await _landscape_body(case)
			check(int(live[case[0]]) >= R51_LANDSCAPE_BODY, "ui%d landscape %s result body stays at least %d px (%d)" % [scale_index, case[0], R51_LANDSCAPE_BODY, live[case[0]]])
		report["landscape_body_live_ui%d" % scale_index] = live
		for size in PORTRAITS:
			_hints(size)
			for case in _cases():
				await _portrait_result(size, case, R51_LANDSCAPE_BODY, scale_index)
			await _portrait_preparation(size, R51_LANDSCAPE_BODY, scale_index)
	ps.set("ui_scale_index", keep_scale)
	TUNING.set_device_hints_override_for_tests({})
	await _endless_titles()
	await _endless_live()
	_old_records()
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	var out_path := OS.get_environment("CV_R52_REPORT").strip_edges()
	if not out_path.is_empty():
		var out := FileAccess.open(out_path, FileAccess.WRITE)
		if out != null:
			out.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "checks": checks, "failures": failures, "report": report}, "\t") + "\n")
			out.close()
	print("R52_LAYOUT checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures.slice(0, 80):
		printerr("R52_LAYOUT_FAIL " + failure)
	quit(0 if failures.is_empty() else 1)

func _hints(size: Vector2i) -> void:
	var phone := size.x < 900
	TUNING.set_device_hints_override_for_tests({"ua_phone": phone, "ua_mobile": phone, "touch_available": phone, "primary_coarse": phone, "mouse_available": not phone})

func _cases() -> Array:
	return [["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()], ["escort", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory()], ["single", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.one_page_victory()]]

func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view

func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame

func _hover(view: SubViewport, spot: Vector2) -> Control:
	var motion := InputEventMouseMotion.new()
	motion.position = spot
	motion.global_position = spot
	view.push_input(motion, true)
	return view.gui_get_hovered_control()

func _click(view: SubViewport, spot: Vector2) -> void:
	_hover(view, spot)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = spot
		click.global_position = spot
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		view.push_input(click, true)

func _reaches(view: SubViewport, button: Button) -> bool:
	var hit := _hover(view, button.get_global_rect().get_center())
	return hit == button or (is_instance_valid(hit) and button.is_ancestor_of(hit))

static func _box(rect: Rect2) -> Array:
	return [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)]

static func _text_of(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is Button:
		return (control as Button).text
	return ""

func _texts(root_node: Node) -> Array[Control]:
	var out: Array[Control] = []
	for node in root_node.find_children("*", "Control", true, false):
		var control := node as Control
		if (control is Label or control is Button) and control.is_visible_in_tree() and _text_of(control).strip_edges() != "" and control.modulate.a >= 0.05:
			out.append(control)
	return out

# ------------------------------------------------------------------ strings

func _strings() -> void:
	var words: Array[String] = ["蒼月空庭・無盡結束", "無盡結束", "回世界地圖", "在地圖查看此戰場", "選後名單不變・先鋒標準", "已通關 10／10", "上一頁", "下一頁"]
	words.append(ROTATION.practice_text({"total": 22, "handled": 2, "rule": "ember_ring", "cast": 3, "ok": 2}))
	words.append(ROTATION.practice_text({"total": 5, "handled": 5, "rule": "veil_lance", "cast": 5, "ok": 5}))
	words.append(ROTATION.result_clause({"rules": [{"rule": "ember_ring", "cast": 3, "ok": 2}], "cast": 3, "handled": 2, "last_rule": "ember_ring", "tip": ""}))
	words.append(ROTATION.result_clause({"rules": [{"rule": "veil_lance", "cast": 5, "ok": 5}], "cast": 5, "handled": 5, "last_rule": "veil_lance", "tip": "下次打完第 9 波會換成「霜牆穿縫」"}))
	var missing := ""
	for text in words:
		for character in text:
			if character.unicode_at(0) > 127 and not FONT.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
	check(missing == "", "new strings are covered by the CJK subset (missing: %s)" % missing)

# ------------------------------------------------------------------ 1. missions, world map

func _missions(size: Vector2i) -> void:
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _settle(4)
	menu.journal_section = "expeditions"
	menu._show_panel("achievements")
	await _settle(4)
	var board: Node = menu.expedition_board
	check(board != null, "%s the mission page opens its board" % size)
	if board == null:
		view.queue_free()
		await _settle(1)
		return
	# The menu's own map jump changes scene; record the request instead.
	for connection in board.stage_requested.get_connections():
		board.stage_requested.disconnect(connection.callable)
	var requested: Array[String] = []
	board.stage_requested.connect(func(id: String): requested.append(id))
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var stages: Array = load("res://scripts/services/stage_catalog.gd").get_stages()
	for index in [0, stages.size() - 1]:
		board.stage_index = index
		board.refresh()
		menu.side_scroll.scroll_vertical = 0
		await _settle(4)
		var footer: Button = menu.side_footer_button
		var panel_rect: Rect2 = menu.side_panel.get_global_rect()
		var rect := footer.get_global_rect()
		var inner := panel_rect.grow(-1.0)
		var row := {"size": [size.x, size.y], "stage": str(stages[index].id), "footer": _box(rect), "panel": _box(panel_rect), "scroll": _box(menu.side_scroll.get_global_rect())}
		check(footer.is_visible_in_tree() and footer.text == "在地圖查看此戰場" and not menu.side_scroll.is_ancestor_of(footer), "%s/%s the map button is pinned under the list" % [size, stages[index].id])
		check(screen.encloses(rect) and inner.encloses(rect), "%s/%s the map button is whole inside the panel and the screen %s" % [size, stages[index].id, rect])
		check(not rect.intersects(menu.side_scroll.get_global_rect()), "%s/%s the map button does not sit on the list" % [size, stages[index].id])
		check(rect.size.y >= 44.0, "%s/%s the map button is a full touch target" % [size, stages[index].id])
		var font_size: int = footer.get_theme_font_size("font_size")
		var words := FONT.get_string_size(footer.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		check(words + 2.0 * BUTTON_AIR <= rect.size.x + 0.5, "%s/%s the map button's words fit with air (%.0f in %.0f)" % [size, stages[index].id, words, rect.size.x])
		check(_reaches(view, footer), "%s/%s a click on the map button's centre reaches it" % [size, stages[index].id])
		requested.clear()
		_click(view, rect.get_center())
		await _settle(2)
		check(requested == [str(stages[index].id)], "%s/%s the pinned map button opens the shown stage (%s)" % [size, stages[index].id, requested])
		var scroll_rect: Rect2 = menu.side_scroll.get_global_rect()
		for text in ["上一關", "下一關"]:
			var nav: Button = null
			for candidate: Button in board.find_children("*", "Button", true, false):
				if candidate.text == text:
					nav = candidate
			check(nav != null, "%s/%s has %s" % [size, stages[index].id, text])
			if nav != null:
				check(scroll_rect.grow(0.5).encloses(nav.get_global_rect()) and _reaches(view, nav), "%s/%s %s is whole at the top of the list and reachable" % [size, stages[index].id, text])
		var bar: ScrollBar = menu.side_scroll.get_v_scroll_bar()
		var continues: bool = bar.max_value - bar.page > 1.0
		check(menu.side_fade.visible == continues, "%s/%s the list's fade shows exactly while the list continues below (%s)" % [size, stages[index].id, continues])
		if continues:
			# The page may still settle its fonts for a frame or two; scroll to
			# the end again once it has.
			for attempt in range(2):
				menu.side_scroll.scroll_vertical = int(bar.max_value)
				await _settle(3)
			check(not menu.side_fade.visible, "%s/%s the fade is gone at the list's end" % [size, stages[index].id])
		row["list_continues"] = continues
		report.missions.append(row)
	view.queue_free()
	await _settle(1)

static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4)

static func _relative(color: Color) -> float:
	return 0.2126 * _linear(color.r) + 0.7152 * _linear(color.g) + 0.0722 * _linear(color.b)

static func contrast(a: Color, b: Color) -> float:
	var la := _relative(a)
	var lb := _relative(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func _world_map(size: Vector2i) -> void:
	var view := _view(size)
	gm.selected_stage_id = "moon"
	var world: Node = load("res://scripts/ui/world_map.gd").new()
	view.add_child(world)
	await _settle(3)
	var progress: Label = world.progress
	var rect := progress.get_global_rect()
	var words: Rect2 = AUDIT.text_rect(progress)
	var plate := progress.get_theme_stylebox("normal") as StyleBoxFlat
	var gold: Color = progress.get_theme_color("font_color")
	var worst := 99.0
	if plate != null:
		for under in [Color.WHITE, Color.BLACK, Color("e8d4a0")]:
			var shown: Color = under.lerp(Color(plate.bg_color, 1.0), plate.bg_color.a)
			worst = minf(worst, contrast(gold, shown))
	check(progress.text.begins_with("已通關 "), "%s the map states the clear count" % size)
	check(plate != null and plate.draw_center and plate.bg_color.a >= 0.85, "%s 已通關 has its own dark plate" % size)
	check(worst >= 4.5, "%s 已通關 reads at contrast %.1f (>= 4.5 over any map art)" % [size, worst])
	check(rect.grow(0.5).encloses(words) and Rect2(Vector2.ZERO, Vector2(size)).encloses(rect), "%s 已通關 is whole on its plate and on screen %s/%s" % [size, words, rect])
	for other in [world.title, world.chapter_row, world.subtitle]:
		if (other as Control).is_visible_in_tree():
			var other_rect: Rect2 = AUDIT.text_rect(other) if other is Label else (other as Control).get_global_rect()
			check(not rect.intersects(other_rect), "%s 已通關 does not cross %s" % [size, (other as Control).name])
	report.world_map.append({"size": [size.x, size.y], "plate": _box(rect), "words": _box(words), "contrast": snappedf(worst, 0.01)})
	view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ 2. portrait result

func _open_result(size: Vector2i, case: Array) -> Array:
	var view := _view(size)
	var screen: Node = load(case[1]).new()
	view.add_child(screen)
	await _settle(2)
	screen.show_summary(case[2])
	await _settle(3)
	return [view, screen]

# The landscape result's body text: its summary on the phone held sideways.
func _landscape_body(case: Array) -> int:
	var opened: Array = await _open_result(LANDSCAPE_PHONE, case)
	var screen: Node = opened[1]
	var body: int = screen.summary_label.get_theme_font_size("font_size")
	(opened[0] as Node).queue_free()
	await _settle(1)
	return body

func _portrait_result(size: Vector2i, case: Array, body: int, scale_index: int) -> void:
	var opened: Array = await _open_result(size, case)
	var view: SubViewport = opened[0]
	var screen: Node = opened[1]
	var tag := "%s/%s/ui%d" % [size, case[0], scale_index]
	var audit: RefCounted = AUDIT.new()
	check(body >= 12, "%s landscape body text is at least 12 px (%d)" % [tag, body])
	check(int(RESULT.CARD_MIN_FONT) >= body, "%s card bar legends are drawn at no less than the body text" % tag)
	var smallest := 99
	var pages_seen := 0
	for tab in range(3):
		screen.tab = tab
		screen.page = 0
		screen._refresh()
		await _settle(2)
		var pages: int = screen._page_count()
		for page in range(pages):
			screen.page = page
			screen._refresh()
			await _settle(2)
			pages_seen += 1
			var where := "%s tab%d page%d" % [tag, tab, page + 1]
			var panel_rect: Rect2 = screen.panel.get_global_rect()
			for control in _texts(screen.root):
				var font_size: int = control.get_theme_font_size("font_size")
				smallest = mini(smallest, font_size)
				check(font_size >= body, "%s %s 「%s」 is %d px, under the landscape body %d px" % [where, control.name, _text_of(control).substr(0, 12), font_size, body])
				var words: Rect2 = AUDIT.text_rect(control)
				check(words.position.x >= panel_rect.position.x + FRAME_BAND + TEXT_AIR - 0.5 and words.end.x <= panel_rect.end.x - FRAME_BAND - TEXT_AIR + 0.5, "%s %s 「%s」 keeps 18 px from the frame edge %s in %s" % [where, control.name, _text_of(control).substr(0, 12), words, panel_rect])
				if control is Button:
					_button_air(control as Button, where)
			check(screen.controls.previous.disabled == (page == 0), "%s 上一頁 is off exactly on page 1" % where)
			check(screen.controls.next.disabled == (page == pages - 1), "%s 下一頁 is off exactly on the last page" % where)
			if page == 0:
				var on := screen.controls.next.get_theme_stylebox("normal") as StyleBoxFlat
				var off := screen.controls.previous.get_theme_stylebox("disabled") as StyleBoxFlat
				check(on != null and off != null and off.border_color.get_luminance() < on.border_color.get_luminance() - 0.1, "%s a dimmed 上一頁 looks different from an active button" % where)
			_safe_buttons(view, screen, size, where)
			audit.audit([screen], Vector2(size), where)
			audit.exposure([screen], Vector2(size), where)
	for issue in audit.issues:
		check(false, issue)
	report.result.append({"size": [size.x, size.y], "case": case[0], "ui_scale": scale_index, "landscape_body_px": body, "smallest_px": smallest, "pages": pages_seen, "title": screen.title_label.text})
	view.queue_free()
	await _settle(1)

func _button_air(button: Button, where: String) -> void:
	var font_size: int = button.get_theme_font_size("font_size")
	var lines := button.text.split("\n")
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var rect := button.get_global_rect()
	check((rect.size.x - widest) * 0.5 >= BUTTON_AIR - 0.5, "%s %s 「%s」 keeps %d px from its rim (%.1f)" % [where, button.name, button.text.replace("\n", "/"), int(BUTTON_AIR), (rect.size.x - widest) * 0.5])
	if lines.size() >= 2:
		var tall := lines.size() * FONT.get_height(font_size)
		check((rect.size.y - tall) * 0.5 >= CHIP_AIR_Y - 0.5, "%s %s 「%s」 two lines keep %d px above and below (%.1f)" % [where, button.name, button.text.replace("\n", "/"), int(CHIP_AIR_Y), (rect.size.y - tall) * 0.5])

# Pager and footer: in the phone's safe area, inside the frame, reachable.
func _safe_buttons(view: SubViewport, screen: Node, size: Vector2i, where: String) -> void:
	var top: float = TUNING.safe_top_padding(Vector2(size))
	var bottom: float = TUNING.safe_bottom_padding(Vector2(size))
	var safe := Rect2(0, top, size.x, size.y - top - bottom)
	var inner: Rect2 = screen.panel.get_global_rect().grow(-FRAME_BAND)
	for id in ["previous", "next", "copy", "menu", "primary"]:
		var button: Button = screen.controls[id]
		var rect := button.get_global_rect()
		check(button.is_visible_in_tree() and safe.encloses(rect), "%s %s 「%s」 is in the safe area %s" % [where, id, button.text, rect])
		check(inner.grow(0.5).encloses(rect), "%s %s 「%s」 is inside the frame %s in %s" % [where, id, button.text, rect, inner])
		if not button.disabled:
			check(_reaches(view, button), "%s %s 「%s」 takes a click at its centre" % [where, id, button.text])

# ------------------------------------------------------------------ 2b/4. portrait preparation

func _portrait_preparation(size: Vector2i, body: int, scale_index: int) -> void:
	var view := _view(size)
	var prep: Node = load("res://scripts/ui/build_preparation.gd").new()
	view.add_child(prep)
	await _settle(2)
	prep.open()
	var audit: RefCounted = AUDIT.new()
	var same_seen := 0
	var changed_seen := 0
	var smallest := 99
	var chip_rows := {}
	for tab in range(4):
		for index in range(3 if tab == 0 else 5):
			prep.tab = tab
			prep.index = index
			prep.notice = ""
			prep._refresh()
			await _settle(2)
			var where := "%s/ui%d preparation tab%d item%d" % [size, scale_index, tab, index]
			var panel_rect: Rect2 = prep.panel.get_global_rect()
			for control in _texts(prep.root):
				var font_size: int = control.get_theme_font_size("font_size")
				smallest = mini(smallest, font_size)
				check(font_size >= body, "%s %s 「%s」 is %d px, under the landscape body %d px" % [where, control.name, _text_of(control).substr(0, 12).replace("\n", "/"), font_size, body])
				var words: Rect2 = AUDIT.text_rect(control)
				check(words.position.x >= panel_rect.position.x + FRAME_BAND + TEXT_AIR - 0.5 and words.end.x <= panel_rect.end.x - FRAME_BAND - TEXT_AIR + 0.5, "%s %s 「%s」 keeps 18 px from the frame edge %s" % [where, control.name, _text_of(control).substr(0, 12).replace("\n", "/"), words])
				if control is Button:
					_button_air(control as Button, where)
			var rows := {}
			for button: Button in prep.overview_buttons:
				if button.visible:
					rows[snappedf(button.get_global_rect().position.y, 1.0)] = true
			chip_rows[rows.size()] = true
			var same: bool = prep.same_roster()
			var shown_names := 0
			var shown_text := ""
			for label: Label in prep.portrait_names + prep.preview_names:
				if label.is_visible_in_tree():
					shown_names += 1
					shown_text += label.text + "\n"
			if same:
				same_seen += 1
				var once := true
				for hero_name in prep.hero_names(prep.current_ids):
					once = once and shown_text.count(hero_name) == 1
				check(once and not prep.preview_label.is_visible_in_tree() and prep.final_label.text.begins_with("選後名單不變"), "%s an unchanged roster is listed once (%s / %s)" % [where, shown_text.replace("\n", "|"), prep.final_label.text])
			else:
				changed_seen += 1
				check(shown_names == 6 and prep.preview_label.is_visible_in_tree() and prep.final_label.text.begins_with("現役"), "%s a changed roster keeps 現役 and 選後 side by side (%d names)" % [where, shown_names])
			audit.audit([prep], Vector2(size), where)
			audit.exposure([prep], Vector2(size), where)
	check(same_seen > 0 and changed_seen > 0, "%s/ui%d the preparation shows both an unchanged and a changed roster (%d/%d)" % [size, scale_index, same_seen, changed_seen])
	for issue in audit.issues:
		check(false, issue)
	report.preparation.append({"size": [size.x, size.y], "ui_scale": scale_index, "landscape_body_px": body, "smallest_px": smallest, "choice_rows": chip_rows.keys(), "unchanged_rosters": same_seen, "changed_rosters": changed_seen})
	prep._close()
	view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ 3. endless result

func _endless_titles() -> void:
	var opened: Array = await _open_result(Vector2i(390, 844), ["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()])
	var screen: Node = opened[1]
	check(screen.title_label.text == "蒼月空庭・無盡結束", "an endless end is titled 無盡結束, not 任務失敗 (%s)" % screen.title_label.text)
	check(screen.copy_seed_button.text == "回世界地圖" and screen.copy_seed_button.is_visible_in_tree(), "the endless result offers 回世界地圖 (%s)" % screen.copy_seed_button.text)
	var rim: Color = (screen.panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color
	check(rim.is_equal_approx(RESULT.ENDLESS_RIM), "the endless result drops the defeat red frame")
	var asked := [0]
	screen.world_map_requested.connect(func(): asked[0] += 1)
	screen.copy_seed_button.pressed.emit()
	check(asked[0] == 1 and not screen.root.visible, "回世界地圖 asks for the world map once and closes the result")
	var campaign: Dictionary = FIXTURES.endless_defeat()
	campaign.erase("endless_rotation")
	campaign.erase("starting_mode")
	screen.show_summary(campaign)
	await _settle(2)
	check(screen.title_label.text == "任務失敗" and screen.copy_seed_button.text == "複製種子", "a campaign defeat keeps 任務失敗 and 複製種子 (%s/%s)" % [screen.title_label.text, screen.copy_seed_button.text])
	var rim_again: Color = (screen.panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color
	check(rim_again.is_equal_approx(Color("f8a3a1")), "a campaign defeat keeps its red frame")
	(opened[0] as Node).queue_free()
	await _settle(1)

func _endless_live() -> void:
	var row := {}
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.endless_last_practice.clear()
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.forced_run_seed = 52031
	gm.tactical_launch = false
	gm.system_pause_owners.clear()
	paused = false
	var view := _view(Vector2i(390, 844))
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _settle(4)
	var screen: Node = arena.get_node("GameOverScreen")
	var wired := false
	for connection in screen.world_map_requested.get_connections():
		var callable: Callable = connection.callable
		wired = wired or (callable.get_object() == gm and callable.get_method() == &"return_to_world_map")
	check(wired, "the arena sends 回世界地圖 to GameManager.return_to_world_map")
	gm.kills = 2433
	gm.elapsed_time = 120.0
	gm.stage_victory_pending = true
	gm.continue_after_stage_victory()
	var first: String = gm.endless_rule()
	var fields: Array = ROTATION.COUNTERS[first]
	gm.set(fields[0], int(gm.get(fields[0])) + 3)
	gm.set(fields[1], int(gm.get(fields[1])) + 2)
	gm.elapsed_time = 120.0 + 4 * 30.0 + 5.0
	var second: String = gm.endless_rule()
	var other: Array = ROTATION.COUNTERS[second]
	gm.set(other[0], int(gm.get(other[0])) + 4)
	gm.set(other[1], int(gm.get(other[1])) + 4)
	gm.kills += 7384
	gm.player_died()
	await _settle(2)
	screen.tab = 0
	screen._refresh()
	var summary := str(screen.summary_label.text)
	row["title"] = screen.title_label.text
	row["summary"] = summary
	check(str(screen.title_label.text).ends_with("無盡結束") and not str(screen.title_label.text).contains("任務失敗"), "a live endless defeat is titled 無盡結束 (%s)" % screen.title_label.text)
	var record: Dictionary = gm.endless_last_practice.get("moon", {})
	row["record"] = record
	var total := int(record.get("total", -1))
	var handled := int(record.get("handled", -1))
	check(total == 7 and handled == 6, "the saved record keeps the run's handled total (%s)" % record)
	var focus := "%d/%d 次%s" % [int(record.get("ok", 0)), int(record.get("cast", 0)), ROTATION.rule_name(str(record.get("rule", "")))]
	check(summary.contains("處理成功 %d/%d 次" % [handled, total]), "the result counts 處理成功 %d/%d" % [handled, total])
	check(summary.contains("其中處理了 " + focus), "the result names the map's rule with the same count (%s)" % focus)
	gm.game_running = false
	arena.queue_free()
	view.queue_free()
	await _settle(2)
	gm.system_pause_owners.clear()
	paused = false
	var note := await _map_note("moon")
	row["map_note"] = note
	check(note.begins_with("上次無盡處理成功 %d/%d 次，其中處理了 %s" % [handled, total, focus]), "the map's record uses the result's count and words: " + note.get_slice("\n", 0))
	var reader: Node = gm.get_script().new()
	reader.campaign_save_path = gm.campaign_save_path
	reader._load_campaign()
	check(reader.endless_last_practice.get("moon", {}) == record, "the new record is saved and loads back")
	reader.free()
	report.endless = row

func _map_note(stage_id: String) -> String:
	var view := _view(Vector2i(1280, 720))
	var world: Node = load("res://scripts/ui/world_map.gd").new()
	view.add_child(world)
	await _settle(2)
	for button: Button in world.node_buttons:
		if button.get_meta("stage_id") == stage_id:
			button.pressed.emit()
	await _settle(2)
	var note := str(world.detail_description.text)
	view.queue_free()
	await _settle(1)
	return note

# Records saved before R52 have no handled total and keep their sentence; a
# total that disagrees with the rule's own count is not shown.
func _old_records() -> void:
	var old := {"total": 7, "rule": "veil_lance", "cast": 3, "ok": 1}
	check(ROTATION.practice_text(old) == "上次無盡處理了 1/3 次影槍鎖定。下次影槍鎖定誰，隊長就走到他身邊。", "a pre-R52 record reads as before: " + ROTATION.practice_text(old))
	var broken := {"total": 7, "handled": 9, "rule": "veil_lance", "cast": 3, "ok": 1}
	check(ROTATION.practice_text(broken) == ROTATION.practice_text(old), "a handled total larger than the casts falls back to the old sentence")
	var short := {"total": 7, "handled": 6, "rule": "veil_lance", "cast": 3, "ok": 1}
	check(ROTATION.practice_text(short) == ROTATION.practice_text(old), "a handled total that cannot hold the rule's misses falls back to the old sentence")
	var file := ConfigFile.new()
	file.set_value("campaign", "clears", ["moon"])
	file.set_value("campaign", "endless_last_practice", {"moon": old})
	check(file.save(save_file) == OK, "pre-R52 save fixture written")
	var reader: Node = gm.get_script().new()
	reader.campaign_save_path = save_file
	reader._load_campaign()
	check(reader.endless_last_practice.get("moon", {}) == old, "a pre-R52 record still loads")
	reader.free()
	check(ROTATION.summary_lines({"rules": [{}], "handled": 0, "cast": 16, "tip": ""}).begins_with("無盡段：遇到 1 種規則・處理成功 0/16 次"), "a summary without rule rows keeps its first line")
