extends SceneTree

## R94.3 整合：iPad 升級卡接上平板整頁放大（B 線 mobile_tuning.gd 的 apply_page_zoom，和結算、出擊整備同一套）。
## 第三次試玩 P2-8：iPad 上升級卡的副資訊、分類、「第 N 次強化」只有 12～14px。
## 量（字級 × 畫面縮放＝畫面上實際的字高）：
## 1. 平板 1024×1366、1366×1024、744×1133、1133×744，網頁版與原生版兩種裝置資訊：
##    a. 真的升級池（兩隊英雄、Lv.7）每一批三張卡；
##    b. 最長的卡（說明兩行、副資訊三行），有「三個技能全都要」鈕與沒有兩種；
##    整頁放大 1.375 倍；畫面上看得到的字都 ≥ 15px；三張卡整張看得到（不用捲動、在畫面內）、互不重疊；
##    卡片裡的圖示、分類、標題、說明、副資訊各自放得下、互不重疊；標題不蓋「第 N 次強化」；
##    廣告鈕 ≥ 44px、在畫面內、不壓卡片；面板在安全區內。
## 2. 同一個升級畫面直拿、橫拿來回轉：每次都重新放大、排版正確。
## 3. 手機 390×844、844×390、360×800、320×568、桌機 1280×720，以及比 iPad mini 小的折疊機 673×841、841×673
##    （放大後三張卡放不下，維持原尺寸）：不放大（root 縮放 1），面板、卡片位置與字級和接上之前（f4a43b5）一模一樣。
## 舊寫法（f4a43b5，升級卡沒有接整頁放大）：平板 root 縮放 1，副資訊、分類 12px。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const WEB_PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const WEB_TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const NATIVE_TABLET := {"ua_phone": false, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "tablet"}
const DESKTOP := {"mobile_os": false, "ua_mobile": false, "ua_phone": false, "ua_tablet": false, "touch_available": false, "primary_coarse": false, "mouse_available": true}
const TABLETS := [Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(744, 1133), Vector2i(1133, 744)]
const MIN_TABLET_PX := 15.0
const ZOOM := 1.375
const LONG_DESCRIPTION := "基礎傷害：8 → 10.5（+31.2%）\n適用：裂隙隊長"
const LONG_SECONDARY := "飛彈轉向更快；第 2 級提高重取目標頻率與鎖定距離\n新效果等級：1→2／2\n羈絆「牧長契約」已生效・圓陣時傷害 +8%"
## 接上之前（f4a43b5）手機、桌機、折疊機量到的排版：面板、三張卡（畫面座標，取整數）、標題與說明字級。
const PHONE_BASELINE := {
	"390x844": "panel=12,47,366,763 cards=32,139,326,209|32,360,326,209|32,581,326,209 title=24 desc=15 sec=12 progress=12",
	"844x390": "panel=47,12,750,357 cards=67,104,221,245|314,104,221,245|561,104,221,245 title=28 desc=15 sec=12 progress=12",
	"360x800": "panel=12,47,336,719 cards=32,139,296,194|32,345,296,194|32,551,296,194 title=24 desc=15 sec=12 progress=12",
	"320x568": "panel=12,47,296,487 cards=32,139,256,201|32,352,256,201|32,565,256,201 title=24 desc=15 sec=12 progress=12",
	"1280x720": "panel=180,122,920,476 cards=206,216,277,340|501,216,277,340|796,216,277,340 title=30 desc=16 sec=12 progress=14",
	"673x841": "panel=28,12,617,817 cards=54,106,565,224|54,342,565,224|54,578,565,224 title=28 desc=15 sec=12 progress=14",
	"841x673": "panel=28,99,785,476 cards=54,193,232,340|304,193,232,340|554,193,232,340 title=30 desc=16 sec=12 progress=14",
}

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var record_only := false
var _meta_path := ""
var _campaign_path := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1500.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	record_only = OS.get_cmdline_user_args().has("record")
	_meta_path = "user://r94_3i_zoom_meta_%d.cfg" % Time.get_ticks_usec()
	_campaign_path = "user://r94_3i_zoom_campaign_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_meta_path, true)
	gm.campaign_save_path = _campaign_path
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	if not record_only:
		for size in TABLETS:
			await _long_cards(size, WEB_TABLET, "web")
		await _rotate()
		for size in TABLETS:
			await _pool_cards(size)
	await _phones()
	TUNING.set_device_hints_override_for_tests({})
	TUNING.set_safe_area_override_for_tests({})
	meta.debug_use_save_path("", false)
	for path in [_meta_path, _campaign_path]:
		for suffix in ["", ".r3-backup", ".r3-journal", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)
	print("R94_3I_TABLET_ZOOM_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _hints(size: Vector2i, hints: Dictionary) -> void:
	var device := hints.duplicate()
	if bool(device.get("mobile_os", false)):
		device["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(device)
	if bool(hints.get("ua_tablet", false)) or str(hints.get("native_form_factor", "")) == "tablet":
		TUNING.set_safe_area_override_for_tests({"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0})
	elif bool(hints.get("ua_phone", false)):
		if size.y > size.x:
			TUNING.set_safe_area_override_for_tests({"top": 47.0, "bottom": 34.0, "left": 0.0, "right": 0.0})
		else:
			TUNING.set_safe_area_override_for_tests({"top": 0.0, "bottom": 21.0, "left": 47.0, "right": 47.0})
	else:
		TUNING.set_safe_area_override_for_tests({})


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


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


## 卡片進場動畫（縮放 0.9 → 1、淡入）播完再量。
func _settle(screen: Node) -> void:
	for i in range(90):
		await process_frame
		var done := true
		for button in screen.option_buttons:
			if not (button as Control).scale.is_equal_approx(Vector2.ONE) or (button as Control).modulate.a < 0.999:
				done = false
		if done:
			break
	await _frames(2)


## 畫面上看得到的字：最小字級與小於門檻的字。
func _small_texts(node: Node, limit: float) -> Dictionary:
	var smallest := 999.0
	var small := {}
	var count := 0
	for c in node.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not (ctl is Label or ctl is Button or ctl is RichTextLabel):
			continue
		if not ctl.is_visible_in_tree() or _text(ctl).strip_edges() == "":
			continue
		count += 1
		var p := _px(ctl)
		smallest = minf(smallest, p)
		if p < limit - 0.01:
			small[_text(ctl).replace("\n", "/").left(16)] = snappedf(p, 0.1)
	return {"min": smallest, "small": small, "count": count}


## 整張升級畫面的共同檢查（平板）。
func _check_tablet_screen(screen: Node, size: Vector2i, name: String) -> Dictionary:
	var screen_rect := Rect2(Vector2.ZERO, Vector2(size))
	var root_ctrl: Control = screen.root
	_check(root_ctrl.scale.is_equal_approx(Vector2.ONE * ZOOM), "%s: the level-up page is zoomed %.3fx on a tablet (%s)" % [name, ZOOM, str(root_ctrl.scale)])
	_check(screen_rect.grow(1.0).encloses(_rect(root_ctrl)) and _rect(root_ctrl).size.x >= float(size.x) - 1.0 and _rect(root_ctrl).size.y >= float(size.y) - 1.0, "%s: the zoomed page covers the whole screen %s" % [name, str(_rect(root_ctrl))])
	var m := _small_texts(screen.root, MIN_TABLET_PX)
	_check((m.small as Dictionary).is_empty(), "%s: every word on screen is at least %.0f px (min %.1f, small %s)" % [name, MIN_TABLET_PX, float(m.min), JSON.stringify(m.small).left(300)])
	_check(int(m.count) >= 2 + 3 * screen.option_buttons.size(), "%s: the cards have their words (%d)" % [name, int(m.count)])
	var safe := TUNING.safe_rect(Vector2(size))
	_check(safe.grow(0.5).encloses(_rect(screen.panel)), "%s: the panel %s stays in the safe area %s" % [name, str(_rect(screen.panel)), str(safe)])
	var scroll_rect := _rect(screen.card_scroll)
	var card_rects: Array[Rect2] = []
	for index in range(screen.option_buttons.size()):
		var card: Button = screen.option_buttons[index]
		var r := _rect(card)
		card_rects.append(r)
		_check(scroll_rect.grow(1.0).encloses(r), "%s: card %d %s is fully visible without scrolling (area %s)" % [name, index + 1, str(r), str(scroll_rect)])
		_check(screen_rect.grow(0.5).encloses(r), "%s: card %d is on screen" % [name, index + 1])
		_check(r.size.y >= 44.0, "%s: card %d is at least 44 px tall" % [name, index + 1])
		_check_card_parts(card, "%s card %d" % [name, index + 1])
	for i in range(card_rects.size()):
		for j in range(i + 1, card_rects.size()):
			_check(not card_rects[i].grow(-1.0).intersects(card_rects[j].grow(-1.0)), "%s: cards %d and %d do not overlap" % [name, i + 1, j + 1])
	var title: Label = screen.title_label
	var title_h := title.get_theme_font("font").get_height(title.get_theme_font_size("font_size")) * title.get_global_transform_with_canvas().get_scale().y
	var title_box := _rect(title)
	var progress := _rect(screen.progress_label)
	_check(title_box.position.y + (title_box.size.y + title_h) * 0.5 <= progress.position.y + 4.0 * ZOOM + 0.5, "%s: the title does not cover the progress line (title %s text %.1f px font %d, progress %s)" % [name, str(title_box), title_h, title.get_theme_font_size("font_size"), str(progress)])
	var ad: Button = screen.ad_take_all_button
	if ad != null and ad.is_visible_in_tree():
		var ar := _rect(ad)
		_check(ar.size.y >= 44.0 - 0.5, "%s: the take-all button is at least 44 px tall (%.1f)" % [name, ar.size.y])
		_check(screen_rect.grow(0.5).encloses(ar) and _rect(screen.panel).grow(0.5).encloses(ar), "%s: the take-all button stays in the panel" % name)
		for index in range(card_rects.size()):
			_check(not ar.grow(-1.0).intersects(card_rects[index].grow(-1.0)), "%s: the take-all button does not cover card %d" % [name, index + 1])
		var title_text := _text_rect(title)
		_check(not ar.grow(-1.0).intersects(title_text), "%s: the take-all button does not cover the title %s / %s" % [name, str(ar), str(title_text)])
		var progress_text := _text_rect(screen.progress_label)
		_check(not ar.grow(-1.0).intersects(progress_text), "%s: the take-all button does not cover the progress line %s / %s" % [name, str(ar), str(progress_text)])
	return {"min": snappedf(float(m.min), 0.1), "compact": bool(screen.compact_cards), "panel": str(_rect(screen.panel)), "ad": ad != null and ad.is_visible_in_tree()}


## 單行標籤的字實際佔的範圍（照對齊方式）。
static func _text_rect(label: Label) -> Rect2:
	var box := _rect(label)
	var scale := label.get_global_transform_with_canvas().get_scale().y
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * scale
	var h := font.get_height(size) * scale
	var x := box.position.x
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x = box.get_center().x - w * 0.5
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x = box.end.x - w
	return Rect2(x, box.position.y + (box.size.y - h) * 0.5, w, h)


## 卡片裡每一塊各自放得下、在卡片裡、互不重疊。
func _check_card_parts(card: Button, label: String) -> void:
	var card_box := Rect2(Vector2.ZERO, card.size)
	var parts: Array[Control] = []
	for part_name in ["UpgradeIcon", "CategoryLabel", "CardTitle", "CardDescription", "CardSecondary"]:
		var part := card.get_node_or_null(part_name) as Control
		if part == null or not part.visible:
			continue
		var box := Rect2(part.position, part.size)
		if part is Label and (part as Label).text != "":
			var need := (part as Label).get_minimum_size().y
			_check(need <= part.size.y + 2.0, "%s: %s text fits its box (%.0f / %.0f)" % [label, part_name, need, part.size.y])
		_check(card_box.grow(1.0).encloses(box), "%s: %s %s stays inside the card %s" % [label, part_name, str(box), str(card_box)])
		parts.append(part)
	for i in range(parts.size()):
		for j in range(i + 1, parts.size()):
			var a := Rect2(parts[i].position, parts[i].size).grow(-1.0)
			var b := Rect2(parts[j].position, parts[j].size).grow(-1.0)
			_check(not a.intersects(b), "%s: %s and %s do not overlap" % [label, parts[i].name, parts[j].name])


func _long_options() -> Array:
	return [
		{"id": "r94_3i_a", "name": "裂隙隊長：星環飛刀", "description": LONG_DESCRIPTION, "upgrade_category": "standard"},
		{"id": "r94_3i_b", "name": "裂隙隊長：磁暴回收", "description": LONG_DESCRIPTION, "upgrade_category": "qualitative"},
		{"id": "r94_3i_c", "name": "裂弧斥候：獵隙導引", "description": LONG_DESCRIPTION, "upgrade_category": "evolution"},
	]


func _show_long(screen: Node) -> void:
	screen.show_options(_long_options())
	for button in screen.option_buttons:
		var secondary := button.get_node_or_null("CardSecondary") as Label
		if secondary != null:
			secondary.text = LONG_SECONDARY
	screen._apply_responsive_layout()
	await _settle(screen)


# 1b. 最長的卡，有／沒有廣告鈕
func _long_cards(size: Vector2i, hints: Dictionary, kind: String) -> void:
	_hints(size, hints)
	var view := _view(size)
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(screen)
	await _frames(2)
	for with_ad in [true, false]:
		var name := "%s tablet %dx%d long cards%s" % [kind, size.x, size.y, " + take-all" if with_ad else ""]
		await _show_long(screen)
		if not with_ad:
			screen.ad_take_all_button.visible = false
			screen._apply_responsive_layout()
			await _settle(screen)
		elif not screen.ad_take_all_button.visible:
			failures.append("%s: the take-all button is shown on a fresh save" % name)
		evidence[name] = _check_tablet_screen(screen, size, name)
	view.queue_free()
	await _frames(2)


# 2. 直拿、橫拿來回轉
func _rotate() -> void:
	var sizes := [Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(1024, 1366)]
	_hints(sizes[0], WEB_TABLET)
	var view := _view(sizes[0])
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(screen)
	await _frames(2)
	await _show_long(screen)
	for step in range(sizes.size()):
		var size: Vector2i = sizes[step]
		if step > 0:
			view.size = size
			await _frames(3)
			await _settle(screen)
		var name := "rotate step %d %dx%d" % [step, size.x, size.y]
		_check(view.size == size, "%s: the view turned" % name)
		evidence[name] = _check_tablet_screen(screen, size, name)
		_check((screen.root as Control).size.is_equal_approx(Vector2(size) / ZOOM), "%s: the page is laid out at the pre-zoom size (%s)" % [name, str((screen.root as Control).size)])
	view.queue_free()
	await _frames(2)


# 1a. 真的升級池
func _pool_cards(size: Vector2i) -> void:
	_hints(size, NATIVE_TABLET)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94391
	gm.system_pause_owners.clear()
	paused = false
	var view := _view(size)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	gm.next_shop_time = 1.0e9
	var squad: Node = gm.squad_manager
	var heroes: Array = []
	for hero_data in squad.get("squad_data").get("available_heroes"):
		if hero_data != null:
			heroes.append(str(hero_data.get("id")))
	for hero_id in heroes.slice(0, 8):
		squad.recruit_hero(str(hero_id))
	gm.level = 7
	await _frames(2)
	var pool: Array = squad.build_upgrade_pool(gm.PLAYER_UPGRADE_POOL.duplicate(true))
	var screen: Node = arena.get_node("LevelUpScreen")
	var batches := 0
	var mins: Array[float] = []
	var failed_before := failures.size()
	var index := 0
	while index < pool.size():
		var batch: Array = pool.slice(index, index + 3)
		index += 3
		screen.show_options(batch)
		await _settle(screen)
		var name := "native tablet %dx%d pool batch %d" % [size.x, size.y, batches + 1]
		var row := _check_tablet_screen(screen, size, name)
		mins.append(float(row.min))
		batches += 1
	_check(batches >= 10, "native tablet %dx%d: the whole upgrade pool is laid out (%d batches)" % [size.x, size.y, batches])
	evidence["native tablet %dx%d pool" % [size.x, size.y]] = {"batches": batches, "min_px": mins.min() if not mins.is_empty() else 0.0, "failed": failures.size() - failed_before}
	gm.waiting_for_upgrade = false
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	view.queue_free()
	await _frames(2)


static func _r(r: Rect2) -> String:
	return "%d,%d,%d,%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]


# 3. 手機與桌機不變
func _phones() -> void:
	for row in [[Vector2i(390, 844), WEB_PHONE], [Vector2i(844, 390), WEB_PHONE], [Vector2i(360, 800), WEB_PHONE], [Vector2i(320, 568), WEB_PHONE], [Vector2i(1280, 720), DESKTOP], [Vector2i(673, 841), WEB_TABLET], [Vector2i(841, 673), WEB_TABLET]]:
		var size: Vector2i = row[0]
		var key := "%dx%d" % [size.x, size.y]
		_hints(size, row[1])
		var view := _view(size)
		var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
		view.add_child(screen)
		await _frames(2)
		await _show_long(screen)
		screen.ad_take_all_button.visible = false
		screen._apply_responsive_layout()
		await _settle(screen)
		var cards: Array[String] = []
		for card in screen.option_buttons:
			cards.append(_r(_rect(card)))
		var first: Button = screen.option_buttons[0]
		var desc := first.get_node("CardDescription") as Label
		var sec := first.get_node("CardSecondary") as Label
		var got := "panel=%s cards=%s title=%d desc=%d sec=%d progress=%d" % [_r(_rect(screen.panel)), "|".join(cards), screen.title_label.get_theme_font_size("font_size"), desc.get_theme_font_size("font_size"), sec.get_theme_font_size("font_size"), screen.progress_label.get_theme_font_size("font_size")]
		print("R94_3I_PHONE_LAYOUT %s %s" % [key, got])
		if not record_only:
			_check((screen.root as Control).scale.is_equal_approx(Vector2.ONE), "%s: phones and desktops are not zoomed (%s)" % [key, str((screen.root as Control).scale)])
			_check(got == str(PHONE_BASELINE.get(key, "")), "%s: the layout is the same as before the tablet zoom (got %s, before %s)" % [key, got, str(PHONE_BASELINE.get(key, ""))])
		evidence["phone " + key] = got
		view.queue_free()
		await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3I_TABLET_ZOOM_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3I_TABLET_ZOOM_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 600))])
	quit(0 if failures.is_empty() else 1)
