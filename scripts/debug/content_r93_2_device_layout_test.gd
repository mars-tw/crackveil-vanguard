extends SceneTree

## R93.2 各種設備的版面（平板與折疊機稽核 D1）：
## 1. 衝刺鍵：每種版面都看得到、至少 44×44、在畫面內、不壓到其他按鈕（平板原本被陣形鍵整顆蓋住）。
## 2. 局內暫停：大→小→大換三次尺寸（轉方向、分割畫面、折疊機開合），暫停框不溢出、「繼續／撤退」不重疊；
##    暫停中換尺寸再按「繼續」，右上捷徑鍵要回來。
## 3. 升級三選一：直向三張卡一次看得到（不必捲動）、卡內文字不互壓不被切、標題不壓到進度字；
##    每次打開都從頂端開始。
## 尺寸：手機 390×844／844×390／360×780／932×430，平板 1024×1366／1366×1024／744×1133／1133×744，
## 折疊機 673×841／841×673。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DEVICES := [
	{"name": "phone 390x844", "size": Vector2i(390, 844), "small": Vector2i(844, 390), "tablet": false},
	{"name": "phone 844x390", "size": Vector2i(844, 390), "small": Vector2i(390, 844), "tablet": false},
	{"name": "phone 360x780", "size": Vector2i(360, 780), "small": Vector2i(780, 360), "tablet": false},
	{"name": "phone 932x430", "size": Vector2i(932, 430), "small": Vector2i(430, 932), "tablet": false},
	{"name": "ipad 1024x1366", "size": Vector2i(1024, 1366), "small": Vector2i(507, 1366), "tablet": true},
	{"name": "ipad 1366x1024", "size": Vector2i(1366, 1024), "small": Vector2i(678, 1024), "tablet": true},
	{"name": "ipad mini 744x1133", "size": Vector2i(744, 1133), "small": Vector2i(320, 1133), "tablet": true},
	{"name": "ipad mini 1133x744", "size": Vector2i(1133, 744), "small": Vector2i(744, 1133), "tablet": true},
	{"name": "fold 673x841", "size": Vector2i(673, 841), "small": Vector2i(841, 673), "tablet": true},
	{"name": "fold 841x673", "size": Vector2i(841, 673), "small": Vector2i(673, 841), "tablet": true},
]
const LONG_DESCRIPTION := "基礎傷害：8 → 10.5（+31.2%）\n適用：裂隙隊長"
const LONG_SECONDARY := "飛彈轉向更快；第 2 級提高重取目標頻率與鎖定距離\n質變階段：1→2／2\n連動：「牧長契約」已成立・圓陣時傷害 +8%"

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1500.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_2_devices_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	# 只跑名稱含這段字的設備（除錯用，CI 不設）
	var only := OS.get_environment("R93_2_DEVICE_FILTER")
	for device in DEVICES:
		if only != "" and not str(device.name).contains(only):
			continue
		MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if bool(device.tablet) else PHONE)
		var tier := MOBILE_TUNING.layout_tier_name(Vector2(device.size))
		_check(tier == ("tablet" if bool(device.tablet) else "phone"), "%s: lays out as a %s (%s)" % [device.name, "tablet" if bool(device.tablet) else "phone", tier])
		await _check_battle(device)
		await _check_level_up(device)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _rect(control: Control) -> Rect2:
	var xf := control.get_global_transform_with_canvas()
	return Rect2(xf.origin, control.size * xf.get_scale())


# ---------- 衝刺鍵與暫停 ----------

func _check_battle(device: Dictionary) -> void:
	var name: String = device.name
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93205
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := _view(device.size)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(10)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	await _check_dash(hud, view, name)

	# 觸控裝置的陣形鍵不顯示鍵盤快捷鍵「（Q）」
	if hud.formation_button != null and hud.formation_button.is_visible_in_tree():
		_check(not hud.formation_button.text.contains("Q"), "%s: the formation button shows no keyboard hint on touch (%s)" % [name, hud.formation_button.text])
	# 暫停頁的介面大小、高對比跟著設定同步（在主選單改過後打開暫停）
	var settings: Node = root.get_node("PlayerSettings")
	var old_scale: int = int(settings.ui_scale_index)
	var old_contrast: bool = bool(settings.high_contrast_enabled)
	settings.ui_scale_index = 2 if old_scale != 2 else 0
	settings.high_contrast_enabled = not old_contrast

	# 暫停中大→小→大（三次換尺寸）
	gm.set_manual_pause(true)
	await _frames(4)
	_check(int(hud.pause_ui_scale_slider.value) == int(settings.ui_scale_index), "%s: the pause UI-size slider shows the current setting" % name)
	_check(hud.pause_high_contrast_check.button_pressed == bool(settings.high_contrast_enabled), "%s: the pause high-contrast box shows the current setting" % name)
	settings.ui_scale_index = old_scale
	settings.high_contrast_enabled = old_contrast
	hud._sync_settings_controls()
	_check(hud.pause_overlay.visible, "%s: the pause menu opens" % name)
	for step in [["start", device.size], ["small", device.small], ["big", device.size], ["small again", device.small], ["big again", device.size]]:
		view.size = step[1]
		await _frames(4)
		_check_pause_fits(hud, Vector2(step[1]), "%s pause %s %s" % [name, step[0], str(step[1])])
	# 暫停中轉方向，再按「繼續」：捷徑鍵要回來
	view.size = Vector2i(device.size.y, device.size.x)
	await _frames(4)
	_check_pause_fits(hud, Vector2(view.size), "%s pause rotated %s" % [name, str(view.size)])
	hud.pause_resume_button.pressed.emit()
	await _frames(4)
	_check(not hud.pause_overlay.visible and not paused, "%s: 繼續 resumes the battle" % name)
	var rotated := Vector2(view.size)
	var collapsed := not bool(device.tablet) and rotated.x > rotated.y
	if collapsed:
		# v2.0 Decision A1: purified battle HUD hides mid-combat lobby buttons; phone landscape keeps 選單 + 暫停 + 戰報.
		_check(hud.shortcut_menu_button.is_visible_in_tree(), "%s: after rotating while paused, the 選單 button is back" % name)
		hud.shortcut_menu_button.pressed.emit()
		await _frames(3)
	_check(hud.pause_button != null and hud.pause_button.is_visible_in_tree(), "%s: after rotating while paused, the pause shortcut is back" % name)
	_check(not hud.hud_village_button.is_visible_in_tree() and not hud.hud_gacha_button.is_visible_in_tree() and not hud.hud_ad_button.is_visible_in_tree(), "%s: purified battle HUD keeps lobby buttons hidden in combat (Decision A1)" % name)
	if collapsed:
		hud.shortcut_menu_button.pressed.emit()
		await _frames(3)
	await _check_dash(hud, view, "%s rotated" % name)
	gm.game_running = false
	view.queue_free()
	await _frames(2)


func _check_dash(hud: Node, view: SubViewport, name: String) -> void:
	await _frames(4)
	var dash: Button = hud.dash_button
	_check(dash != null and dash.is_visible_in_tree(), "%s: the dash button shows" % name)
	if dash == null or not dash.is_visible_in_tree():
		return
	var rect := _rect(dash)
	_check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "%s: the dash button is at least 44x44 (%s)" % [name, str(rect.size)])
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(rect), "%s: the dash button %s is on screen" % [name, str(rect)])
	var hits: Array[String] = []
	for other in hud.dash_blocker_rects():
		if rect.intersects(other):
			hits.append(str(other))
	_check(hits.is_empty(), "%s: the dash button %s overlaps nothing (%s)" % [name, str(rect), ", ".join(hits)])


func _check_pause_fits(hud: Node, size: Vector2, label: String) -> void:
	var overlay: Control = hud.pause_overlay
	var box := _rect(overlay)
	_check(Rect2(Vector2.ZERO, size).grow(0.5).encloses(box), "%s: the pause frame %s is on screen" % [label, str(box)])
	var resume := _rect(hud.pause_resume_button)
	var retreat := _rect(hud.pause_menu_button)
	_check(box.grow(0.5).encloses(resume) and box.grow(0.5).encloses(retreat), "%s: 繼續 %s and 撤退 %s stay inside the frame" % [label, str(resume), str(retreat)])
	_check(not resume.intersects(retreat), "%s: 繼續 and 撤退 do not overlap" % label)
	_check(resume.size.x >= 44.0 and resume.size.y >= 44.0 or resume.size.y >= 42.0, "%s: 繼續 stays tappable (%s)" % [label, str(resume.size)])
	var scroll := _rect(hud.pause_scroll)
	_check(box.grow(0.5).encloses(scroll), "%s: the pause page %s stays inside the frame" % [label, str(scroll)])
	var content: Control = hud.pause_content
	_check(content.size.x <= hud.pause_scroll.size.x + 1.0, "%s: the pause page content is not wider than its frame (%.0f / %.0f)" % [label, content.size.x, hud.pause_scroll.size.x])
	var tabs := _rect(hud.pause_tab_bar)
	_check(box.grow(0.5).encloses(tabs), "%s: the pause tabs stay inside the frame" % label)


# ---------- 升級三選一 ----------

func _check_level_up(device: Dictionary) -> void:
	var name: String = device.name
	var size: Vector2i = device.size
	var portrait := size.y > size.x
	var view := _view(size)
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(screen)
	await _frames(2)
	var options := [
		{"id": "r93_2_a", "name": "裂隙隊長：星環飛刀增幅", "description": LONG_DESCRIPTION},
		{"id": "r93_2_b", "name": "裂隙隊長：磁暴回收", "description": LONG_DESCRIPTION},
		{"id": "r93_2_c", "name": "裂弧斥候：獵隙導引", "description": LONG_DESCRIPTION},
	]
	screen.show_options(options)
	# 最長的情況：每張卡都有三行副資訊
	for button in screen.option_buttons:
		var secondary := button.get_node_or_null("CardSecondary") as Label
		if secondary != null:
			secondary.text = LONG_SECONDARY
	screen._apply_responsive_layout()
	await _frames(6)
	_check(screen.option_buttons.size() == 3, "%s: three upgrade cards" % name)
	var scroll_rect := _rect(screen.card_scroll)
	var screen_rect := Rect2(Vector2.ZERO, Vector2(size))
	_check(screen_rect.grow(0.5).encloses(_rect(screen.panel)), "%s: the upgrade panel stays on screen" % name)
	for index in range(screen.option_buttons.size()):
		var card: Button = screen.option_buttons[index]
		var card_rect := _rect(card)
		var detail := ""
		for part_name in ["CardTitle", "CardDescription", "CardSecondary"]:
			var part := card.get_node_or_null(part_name) as Control
			if part != null:
				detail += " %s@%.0f+%.0f(min %.0f)" % [part_name, part.position.y, part.size.y, part.get_minimum_size().y]
		_check(scroll_rect.grow(1.0).encloses(card_rect), "%s: card %d %s is fully visible without scrolling (area %s)%s" % [name, index + 1, str(card_rect), str(scroll_rect), detail])
		_check_card_text(card, "%s card %d" % [name, index + 1])
	if portrait:
		var floor_h: float = screen.COMPACT_CARD_FLOOR if screen.compact_cards else screen.PORTRAIT_CARD_FLOOR
		_check(screen.option_buttons[0].custom_minimum_size.y >= floor_h, "%s: portrait cards keep the %.0f px readable floor" % [name, floor_h])
	var title := _rect(screen.title_label)
	var title_font: Font = screen.title_label.get_theme_font("font")
	var title_text_h := title_font.get_height(screen.title_label.get_theme_font_size("font_size"))
	var progress := _rect(screen.progress_label)
	_check(title.position.y + (title.size.y + title_text_h) * 0.5 <= progress.position.y + 4.0, "%s: the title (%d px) does not cover the progress line" % [name, screen.title_label.get_theme_font_size("font_size")])
	# 捲動歸零：捲到底再打開下一次升級
	screen.card_scroll.scroll_vertical = 400
	screen.hide_screen()
	screen.show_options(options)
	await _frames(2)
	_check(screen.card_scroll.scroll_vertical == 0, "%s: the next level-up starts at the top" % name)
	view.queue_free()
	await _frames(2)


func _check_card_text(card: Button, label: String) -> void:
	var card_box := Rect2(Vector2.ZERO, card.size)
	var parts: Array[Control] = []
	for part_name in ["UpgradeIcon", "CategoryLabel", "CardTitle", "CardDescription", "CardSecondary"]:
		var part := card.get_node_or_null(part_name) as Control
		if part == null or not part.visible:
			continue
		var box := Rect2(part.position, part.size)
		if part is Label and (part as Label).text != "":
			# 文字實際高度（換行後）要放得進自己的框，框要在卡片裡
			var need := (part as Label).get_minimum_size().y
			_check(need <= part.size.y + 2.0, "%s: %s text fits its box (%.0f / %.0f)" % [label, part_name, need, part.size.y])
		_check(card_box.grow(1.0).encloses(box), "%s: %s %s stays inside the card %s" % [label, part_name, str(box), str(card_box)])
		parts.append(part)
	for i in range(parts.size()):
		for j in range(i + 1, parts.size()):
			var a := Rect2(parts[i].position, parts[i].size).grow(-1.0)
			var b := Rect2(parts[j].position, parts[j].size).grow(-1.0)
			_check(not a.intersects(b), "%s: %s and %s do not overlap" % [label, parts[i].name, parts[j].name])


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_DEVICE_LAYOUT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_DEVICE_LAYOUT_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
