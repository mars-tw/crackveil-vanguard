extends SceneTree

# R51 A line: no text is cut and no hint is left behind.
# Five sizes (three phones, a phone on its side and a short desktop) and five
# screens: result (endless defeat, escort victory, a one-page victory, every
# tab and page), crew preparation (every tab and item), world map (both
# chapters, after a touch), expedition missions and the battle HUD (campaign
# and endless wave 10 at 12:34). Every visible Label and Button text is
# measured by content_r51_text_audit.gd; the run fails on any overflow, cut,
# covered or crossing text. Saves are isolated by CV_QA_PROFILE.
# R52 C line: every button on the result, preparation, world map and mission
# pages is also checked whole (audit.exposure), the result pager no longer
# wraps, and the mission page's map button is pinned under its list.
const SIZES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(430, 932), Vector2i(844, 390), Vector2i(1366, 600)]
const AUDIT := preload("res://scripts/debug/content_r51_text_audit.gd")
const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")
const TUNING := preload("res://scripts/services/mobile_tuning.gd")
var audit: RefCounted = AUDIT.new()
var gm: Node
var checks := 0
var failures: Array[String] = []
var screens := {}
var save_file := ""

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	if not "qa_" in str(meta.get("save_path")) or not "qa_" in str(root.get_node("PlayerSettings").get("save_path")):
		printerr("R51_TEXT requires an isolated CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	save_file = "user://qa_r51_text_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_save_path = save_file
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.endless_best = {"moon": {"wave": 17, "kills": 15748, "seconds": 598.0}}
	gm.endless_last_practice = {"moon": {"total": 2, "rule": "tide_sigil", "cast": 2, "ok": 0}}
	for size in SIZES:
		var phone := size.x < 900
		TUNING.set_device_hints_override_for_tests({"ua_phone": phone, "ua_mobile": phone, "touch_available": phone, "primary_coarse": phone, "mouse_available": not phone})
		await _results(size)
		await _preparation(size)
		await _world_map(size)
		await _missions(size)
		await _battle_hud(size)
	TUNING.set_device_hints_override_for_tests({})
	for issue in audit.issues:
		check(false, issue)
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	var report := OS.get_environment("CV_R51_REPORT").strip_edges()
	if not report.is_empty():
		var out := FileAccess.open(report, FileAccess.WRITE)
		if out != null:
			out.store_string(JSON.stringify({"sizes": SIZES.map(func(s): return [s.x, s.y]), "text_boxes": audit.boxes, "scroll_boxes": audit.scrolled, "button_boxes": audit.buttons, "screens": screens, "checks": checks, "failures": failures, "b_line_pending": pending_b}, "\t") + "\n")
			out.close()
	print("R51_TEXT boxes=%d scroll=%d buttons=%d checks=%d failures=%d b_line_pending=%d" % [audit.boxes, audit.scrolled, audit.buttons, checks, failures.size(), pending_b.size()])
	for item in pending_b:
		print("R51_TEXT_PENDING_B " + item)
	for failure in failures.slice(0, 80):
		printerr("R51_TEXT_FAIL " + failure)
	quit(0 if failures.is_empty() else 1)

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

func _measure(roots: Array, size: Vector2i, context: String, occluders: Array = []) -> void:
	var before: int = audit.boxes
	audit.audit(roots, Vector2(size), context, occluders)
	var key := context.get_slice(" ", 0)
	screens[key] = int(screens.get(key, 0)) + audit.boxes - before

# Selected tab bright, the others dimmer; none of them disabled.
func _check_tabs(buttons: Array, selected: int, context: String) -> void:
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		check(not button.disabled, "%s tab %d stays pressable" % [context, index])
	var lit: float = _brightness(buttons[selected])
	for index in range(buttons.size()):
		if index != selected:
			check(lit > _brightness(buttons[index]) + 0.15, "%s selected tab %d is brighter than tab %d (%.2f/%.2f)" % [context, selected, index, lit, _brightness(buttons[index])])

static func _brightness(button: Button) -> float:
	var state := "disabled" if button.disabled else "normal"
	var style := button.get_theme_stylebox(state) as StyleBoxFlat
	var tint := button.modulate * button.self_modulate
	var text: Color = button.get_theme_color("font_disabled_color" if button.disabled else "font_color") * tint
	var border: Color = (style.border_color if style != null else Color.BLACK) * tint
	var fill: Color = (style.bg_color if style != null else Color.BLACK) * tint
	return text.get_luminance() * text.a + border.get_luminance() * border.a + fill.get_luminance() * fill.a

func _results(size: Vector2i) -> void:
	var cases := [["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()], ["escort", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory()], ["single", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.one_page_victory()]]
	for case in cases:
		var view := _view(size)
		var screen: Node = load(case[1]).new()
		view.add_child(screen)
		await _settle(2)
		screen.show_summary(case[2])
		await _settle(3)
		var parts: PackedStringArray = screen.key_parts
		check(parts.size() == 3, "%s/%s fixture has three key contributions" % [size, case[0]])
		var shown := str(screen.gain_label.text) if screen.gain_label.is_visible_in_tree() else ""
		for part in parts:
			var seen := shown.replace("\n", "").contains(part)
			if not seen:
				for record in screen._records():
					seen = seen or str(record).replace("\n", "").contains(part)
			check(seen, "%s/%s key contribution 「%s」 is shown in full" % [size, case[0], part])
		check(int(screen.gain_label.get_theme_font_size("font_size")) >= 11, "%s/%s gold detail lines stay at 11 px or larger (%d)" % [size, case[0], screen.gain_label.get_theme_font_size("font_size")])
		for tab in range(3):
			screen.tab = tab
			screen.page = 0
			screen._refresh()
			await _settle(2)
			_check_tabs(screen.tabs, tab, "%s result/%s" % [size, case[0]])
			var pages: int = screen._page_count()
			# R52: the pager stopped wrapping. On page 1 上一頁 is off; 下一頁 is
			# off exactly when there is one page (it was: both off only then).
			check(screen.controls.previous.disabled and screen.controls.next.disabled == (pages <= 1), "%s/%s tab %d pager on page 1: 上一頁 off, 下一頁 off exactly when there is one page (%d)" % [size, case[0], tab, pages])
			for page in range(pages):
				screen.page = page
				screen._refresh()
				await _settle(2)
				_measure([screen], size, "result %s/%s tab%d page%d" % [size, case[0], tab, page])
				# R52: every button of the page is whole (pager, tabs, footer).
				audit.exposure([screen], Vector2(size), "result %s/%s tab%d page%d" % [size, case[0], tab, page])
				check(screen.controls.previous.disabled == (page == 0) and screen.controls.next.disabled == (page == pages - 1), "%s/%s tab %d page %d: only the pager's ends are off" % [size, case[0], tab, page + 1])
				# Gold lines moved to 紀錄 keep the same 11 px floor there.
				for card: Label in screen.cards:
					if card.visible and card.text.begins_with("本局細項"):
						check(int(card.get_theme_font_size("font_size")) >= 11, "%s/%s moved gold lines stay at 11 px or larger in 紀錄 (%d)" % [size, case[0], card.get_theme_font_size("font_size")])
		if case[0] == "single":
			# Landscape and tall phones show the whole support tab on one page
			# (圖 12); the narrow 320 phone shows one card per page.
			screen.tab = 1
			screen.page = 0
			screen._refresh()
			var single_page: bool = screen._page_count() == 1
			check(single_page == (screen._per_page() == 2), "%s the support tab fits one page whenever two cards fit (%d pages)" % [size, screen._page_count()])
			check(not single_page or (screen.controls.previous.disabled and screen.controls.next.disabled), "%s a one-page support tab shows disabled pager buttons" % size)
			var normal := screen.controls.next.get_theme_stylebox("normal") as StyleBoxFlat
			var off := screen.controls.next.get_theme_stylebox("disabled") as StyleBoxFlat
			check(normal != null and off != null and off.border_color.get_luminance() < normal.border_color.get_luminance() - 0.1, "%s disabled pager looks different from an active one" % size)
		view.queue_free()
		await _settle(1)

func _preparation(size: Vector2i) -> void:
	var view := _view(size)
	var prep: Node = load("res://scripts/ui/build_preparation.gd").new()
	view.add_child(prep)
	await _settle(2)
	prep.open()
	for tab in range(4):
		for index in range(3 if tab == 0 else 5):
			prep.tab = tab
			prep.index = index
			prep.notice = ""
			prep._refresh()
			await _settle(2)
			_measure([prep], size, "preparation %s tab%d item%d" % [size, tab, index])
			audit.exposure([prep], Vector2(size), "preparation %s tab%d item%d" % [size, tab, index])
		_check_tabs(prep.tabs, tab, "%s preparation" % size)
	prep._close()
	view.queue_free()
	await _settle(1)

func _world_map(size: Vector2i) -> void:
	var view := _view(size)
	gm.selected_stage_id = "moon"
	view.gui_embed_subwindows = true
	var world: Node = load("res://scripts/ui/world_map.gd").new()
	view.add_child(world)
	await _settle(3)
	_measure([world], size, "worldmap %s chapter0" % size)
	audit.exposure([world], Vector2(size), "worldmap %s chapter0" % size)
	_check_tabs(world.chapter_buttons, 0, "%s world map" % size)
	check(world.detail_description.text.begins_with("上次無盡"), "%s map shows the practice advice" % size)
	# A touch is a press and release at one spot; the browser then leaves its
	# emulated pointer resting there. Nothing may pop up over the details.
	var button: Button = null
	for candidate: Button in world.node_buttons:
		if candidate.get_meta("stage_id") == "moon":
			button = candidate
	if world.portrait:
		world.portrait_scroll.ensure_control_visible(button)
		await _settle(1)
	var spot := button.get_global_rect().get_center()
	_touch(view, spot)
	await create_timer(1.2, true, false, true).timeout
	await _settle(2)
	check(world.selected_id == "moon", "%s touch selects the stage" % size)
	var popup := _tooltip(view)
	check(popup == null, "%s no hint box remains after a touch (%s)" % [size, popup.name if popup != null else ""])
	for control in world.find_children("*", "Control", true, false):
		check(str((control as Control).tooltip_text).is_empty(), "%s %s has no hover hint to leave behind" % [size, control.name])
	_measure([world], size, "worldmap %s after-touch" % size)
	world._on_chapter_pressed(1)
	await _settle(3)
	_check_tabs(world.chapter_buttons, 1, "%s world map" % size)
	_measure([world], size, "worldmap %s chapter1" % size)
	view.queue_free()
	await _settle(1)

func _touch(view: SubViewport, spot: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = spot
	motion.global_position = spot
	view.push_input(motion, true)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = spot
		click.global_position = spot
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		view.push_input(click, true)

func _tooltip(node: Node) -> Node:
	for child in node.get_children(true):
		if child is Window and (child as Window).visible and child != root:
			return child
		var found := _tooltip(child)
		if found != null:
			return found
	return null

func _missions(size: Vector2i) -> void:
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _settle(4)
	_measure([menu.version_label], size, "menu %s version" % size, [menu])
	for section in ["expeditions", "achievements"]:
		menu.journal_section = section
		menu._show_panel("achievements")
		await _settle(4)
		var tabs: Array = []
		for button: Button in menu.side_content.find_children("*", "Button", true, false):
			if button.text in ["遠征任務", "成就收藏"]:
				tabs.append(button)
		check(tabs.size() == 2, "%s journal has two section tabs" % size)
		if tabs.size() == 2:
			_check_tabs(tabs, 0 if section == "expeditions" else 1, "%s journal/%s" % [size, section])
		_measure([menu.side_panel, menu.version_label], size, "missions %s %s" % [size, section], [menu])
		# R52: the page's buttons are whole; the pinned map button is under the
		# list, not at its end.
		audit.exposure([menu.side_panel], Vector2(size), "missions %s %s" % [size, section], [menu])
		if section == "expeditions":
			check(menu.side_footer_button.is_visible_in_tree() and menu.side_footer_button.text == "在地圖查看此戰場" and not menu.side_scroll.is_ancestor_of(menu.side_footer_button), "%s the map button is pinned under the mission list" % size)
	view.queue_free()
	await _settle(1)

# R51 B line owns the notice banner (預警橫幅, ToastPanel/ToastLabel) and the
# top bar's warning line (TacticalHint); its rework lands in the same round.
# Their findings are listed as B_PENDING instead of failing this A-line run.
# Set B_LINE_MERGED to true once B is merged so they count as failures again.
const B_LINE_MERGED := true
const B_OWNED := ["ToastLabel", "ToastPanel", "TacticalHint"]
var pending_b: Array[String] = []

func _set_aside_b_line(size: Vector2i) -> void:
	if B_LINE_MERGED:
		return
	var keep: Array[String] = []
	for issue: String in audit.issues:
		var owned := false
		if issue.begins_with("hud %s " % size):
			var words := issue.split(" ")
			var subject := words[4] if words.size() > 4 else ""
			owned = subject in B_OWNED or issue.contains("crosses ToastLabel") or issue.contains("crosses TacticalHint") or issue.contains("is under ToastPanel")
		if owned:
			pending_b.append(issue)
		else:
			keep.append(issue)
	audit.issues = keep

func _battle_hud(size: Vector2i) -> void:
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 51007
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := _view(size)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _settle(4)
	arena.get_node("EnemySpawner").set_process(false)
	for member in gm.squad_manager.get_members():
		member.set_process(false)
		member.set_physics_process(false)
	var hud: Node = arena.get_node("HUD")
	gm.elapsed_time = 474.0
	gm.emit_stats()
	await _settle(3)
	_measure([hud], size, "hud %s campaign" % size)
	gm.stage_victory_pending = true
	gm.continue_after_stage_victory()
	gm.elapsed_time = 754.0
	check(gm.get_endless_wave() == 10, "%s fixture reaches endless wave 10" % size)
	gm.emit_stats()
	hud._update_tactical_hint()
	await _settle(3)
	var timer: Label = hud.time_label
	var portrait := size.y > size.x
	var newline := String.chr(10)
	check(timer.text == ("波10" + newline + "12:34" if portrait else "波10 12:34"), "%s timer reads 波10 12:34 (%s)" % [size, timer.text.replace(newline, "/")])
	check(int(timer.get_theme_font_size("font_size")) >= 20, "%s timer keeps its 20 px size" % size)
	var box := timer.get_global_rect()
	var font := timer.get_theme_font("font")
	var font_size := timer.get_theme_font_size("font_size")
	for line in timer.text.split(newline):
		var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var side := (box.size.x - wide) * 0.5
		check(side >= 8.0, "%s timer keeps 8 px each side of 「%s」 (%.1f)" % [size, line, side])
	var words: Rect2 = AUDIT.text_rect(timer)
	check(box.grow(1.0).encloses(words), "%s timer words stay on the plate %s in %s" % [size, words, box])
	check(not box.intersects(hud.tactical_hint.get_global_rect()), "%s timer plate and top bar do not overlap" % size)
	_measure([hud], size, "hud %s endless" % size)
	_set_aside_b_line(size)
	gm.game_running = false
	gm.run_mode = "campaign"
	view.queue_free()
	await _settle(2)
