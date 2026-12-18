extends SceneTree

## R94B P1／P2-5：主選單打開的面板（村莊、抽卡、主線、天賦）字級統一、少捲動，主選單有「出擊整備」固定入口，
## 橫拿主選單不擋兩位主角的臉，iPad 主選單按鈕夠大。體驗試玩（手 065、067、074、082、133、135；橫 001；平 001）：
## - 面板資源列約 25px 換三行、子分頁只剩約 10px，同一頁大小字混在一起；常用動作要捲很久才看得到；
## - 關掉再從另一個入口打開，停在上一次捲到的中段；
## - 主選單找不到「出擊整備」；
## - 橫拿按鈕堆蓋在兩位主角臉上；iPad 按鈕偏小。
## 每個裝置都量：
## 1. 面板上看得到的字都 ≥12px（手機看板內容 ≥13px）；同一頁的字級最多 6 種、最大和最小差不到 1.5 倍；
##    站別分頁同一字級、一行放得下；資源列最多兩行；標題 ≤26px、「關閉」≥44px 高。
## 2. 四個面板打開時（捲動位置 0）該頁的主要按鈕整顆在可見範圍內（村莊：前往下一步、抽卡：單抽與十連、
##    主線：繼續主線、天賦：一鍵強化）。
## 3. 先捲到底、關掉，再從另一個入口打開：捲動位置是 0；面板裡換站別也回到 0。
## 4. 「出擊整備」看得到、在安全範圍內、≥44px、不和其他按鈕重疊，按下去打開出擊整備頁。
## 5. 手機橫拿：每顆主選單按鈕都不碰到紫髮騎士與黑髮劍士的臉；直拿：按鈕堆不碰到紫髮騎士的臉。
## 6. 平板：「開始遊戲」≥72px 高、字 ≥28px；快捷鈕 ≥60px 高、字 ≥20px；直拿按鈕堆寬 ≥60% 畫面。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DEVICES := [
	{"size": Vector2i(390, 844), "tablet": false}, {"size": Vector2i(360, 800), "tablet": false},
	{"size": Vector2i(844, 390), "tablet": false}, {"size": Vector2i(915, 412), "tablet": false},
	{"size": Vector2i(667, 375), "tablet": false},
	{"size": Vector2i(1024, 1366), "tablet": true}, {"size": Vector2i(1366, 1024), "tablet": true},
]
## 立繪 r33_keyart.png（1672×941）上兩位主角臉部的範圍（佔圖寬、圖高的比例）。
const KEY_ART_SIZE := Vector2(1672.0, 941.0)
const KNIGHT_FACE := Rect2(0.405, 0.27, 0.075, 0.21)
const SWORDSMAN_FACE := Rect2(0.535, 0.30, 0.145, 0.23)
const PANELS := [
	{"label": "村莊", "button": "RealmHubButton", "primary": ["VillageNextStep"]},
	{"label": "抽卡", "button": "QuickGachaBtn", "primary": ["GachaPull1", "GachaPull10"]},
	{"label": "冒險地圖", "button": "QuickStoryBtn", "primary": ["RecommendedStartBtn"]},
	{"label": "天賦", "button": "QuickTalentBtn", "primary": ["UpgradeAllTalentsBtn"]},
]

var meta: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	meta = root.get_node("MetaProgress")
	var save_path := "user://r94b_menu_panels_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	for device in DEVICES:
		var size: Vector2i = device.size
		var tablet: bool = device.tablet
		var name := "%s %dx%d" % ["tablet" if tablet else "phone", size.x, size.y]
		MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if tablet else PHONE)
		MOBILE_TUNING.set_safe_area_override_for_tests(_insets(size, tablet))
		await _check_device(name, size, tablet)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _insets(size: Vector2i, tablet: bool) -> Dictionary:
	if tablet:
		return {"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0}
	if size.y > size.x:
		return {"top": 47.0, "bottom": 34.0, "left": 0.0, "right": 0.0}
	if size.x == 844:
		return {"top": 0.0, "bottom": 21.0, "left": 47.0, "right": 47.0}
	return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _check_device(name: String, size: Vector2i, tablet: bool) -> void:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var portrait := size.y > size.x
	_check_menu_buttons(menu, name, screen, portrait, tablet)
	await _check_preparation_entry(menu, name, screen)
	var more := menu.find_child("OtherModes",true,false) as Button
	_check(more != null and more.is_visible_in_tree() and not more.disabled and more.size.y >= 44, name+" can open the extra modes")
	if more != null:
		more.pressed.emit()
		await _frames(8)
		_check_menu_buttons(menu, name, screen, portrait, tablet)
		if menu.mobile_home.visible:
			_check(menu.active_panel_id=="more" and menu.side_panel.visible, name+" opens secondary actions")
			_check(menu.side_content.find_child("QuickAdBtn",true,false)!=null, name+" optional supplies in More")
			menu.side_close_button.pressed.emit()
			await _frames(4)
			var dock=menu.mobile_home.buttons
			_check(dock.map.is_visible_in_tree() and dock.village.is_visible_in_tree() and dock.online.is_visible_in_tree(),name+" maps, village and online stay reachable")
		else:
			_check(menu.get("quick_hub_grid").visible and menu.get("realm_button").visible, name+" can reach maps and village")
	for panel in PANELS:
		await _check_panel(menu, name, panel, tablet)
	await _check_scroll_resets(menu, name)
	menu.queue_free()
	view.queue_free()
	await _frames(2)


func _menu_buttons(menu: Node) -> Array[Button]:
	var out: Array[Button] = []
	for node in menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and (menu.get("side_panel") == null or not (menu.side_panel as Control).is_ancestor_of(button)):
			out.append(button)
	return out


func _check_menu_buttons(menu: Node, name: String, screen: Rect2, portrait: bool, tablet: bool) -> void:
	var buttons := _menu_buttons(menu)
	for index in range(buttons.size()):
		var a := buttons[index].get_global_rect()
		_check(a.size.y >= 44.0 - 0.5, "%s: menu button %s is at least 44 px tall (%.0f)" % [name, buttons[index].text, a.size.y])
		for other in range(index + 1, buttons.size()):
			if a.intersects(buttons[other].get_global_rect()):
				_check(false, "%s: menu buttons %s and %s do not overlap" % [name, buttons[index].text, buttons[other].text])
	# 臉部：照立繪實際畫出來的位置（鋪滿裁切）算
	var key_art := menu.get("key_art") as TextureRect
	_check(key_art != null, "%s: key art exists" % name)
	if key_art == null:
		return
	var faces: Array = []
	var roster = menu.mobile_home.roster
	if roster.is_visible_in_tree():
		# The landscape portraits ARE the three interactive buttons. Measure
		# each new face inside its own cropped image, including its title plate.
		_check(roster.badges.size() == 3, name + ": three class portraits")
		for i in 3:
			var image: TextureRect = roster.art[i]
			var bounds := image.get_global_rect()
			var source := image.texture.get_size()
			var ratio := maxf(bounds.size.x/source.x, bounds.size.y/source.y)
			var drawn := Rect2(bounds.get_center() - source*ratio*0.5, source*ratio)
			var face := _face(drawn, Rect2(0.39, 0.215, 0.22, 0.17))
			_check(screen.encloses(bounds) and bounds.encloses(face), name + ": face fits its frame")
			_check(not face.intersects(roster.labels[i].get_global_rect()), name + ": caption below face")
			faces.append(["class %d" % i, face, roster.badges[i]])
	else:
		var art := _drawn_art_rect(key_art)
		faces.append(["knight", _face(art, KNIGHT_FACE), null])
		if not portrait:
			faces.append(["swordsman", _face(art, SWORDSMAN_FACE), null])
	for face in faces:
		var face_rect: Rect2 = (face[1] as Rect2).intersection(screen)
		if face_rect.size.x <= 0.0 or face_rect.size.y <= 0.0:
			continue
		for button in buttons:
			if button == face[2]:
				continue
			_check(not button.get_global_rect().intersects(face_rect), "%s: %s does not cover the %s's face %s / %s" % [name, button.text, face[0], str(button.get_global_rect()), str(face_rect)])
	if tablet:
		var start := (menu.mobile_home.buttons.start if menu.mobile_home.visible else menu.get("start_button")) as Button
		_check(start.get_global_rect().size.y >= 72.0 - 0.5, "%s: tablet start button is at least 72 px tall (%.0f)" % [name, start.get_global_rect().size.y])
		_check(start.get_theme_font_size("font_size") >= 28, "%s: tablet start button font is at least 28 px (%d)" % [name, start.get_theme_font_size("font_size")])
		var quick := menu.find_child("QuickGachaBtn", true, false) as Button
		_check(quick != null and quick.get_global_rect().size.y >= 60.0 - 0.5, "%s: tablet quick buttons are at least 60 px tall" % name)
		_check(quick != null and quick.get_theme_font_size("font_size") >= 20, "%s: tablet quick button font is at least 20 px (%d)" % [name, quick.get_theme_font_size("font_size") if quick != null else 0])
		if portrait:
			var stack := menu.get("menu_box") as Control
			_check(stack.get_global_rect().size.x >= screen.size.x * 0.6 - 0.5, "%s: tablet portrait menu is at least 60%% of the screen wide (%.0f)" % [name, stack.get_global_rect().size.x])


func _drawn_art_rect(art: TextureRect) -> Rect2:
	var box := art.get_global_rect()
	var scale := maxf(box.size.x / KEY_ART_SIZE.x, box.size.y / KEY_ART_SIZE.y)
	var drawn := KEY_ART_SIZE * scale
	return Rect2(box.position + (box.size - drawn) * 0.5, drawn)


func _face(art: Rect2, face_u: Rect2) -> Rect2:
	return Rect2(art.position + face_u.position * art.size, face_u.size * art.size)


func _check_preparation_entry(menu: Node, name: String, screen: Rect2) -> void:
	var entry := menu.find_child("PreparationMenuBtn", true, false) as Button
	_check(entry != null and entry.is_visible_in_tree(), "%s: the main menu shows an 出擊整備 button" % name)
	if entry == null or not entry.is_visible_in_tree():
		return
	var safe := MOBILE_TUNING.safe_rect(screen.size)
	_check(safe.grow(0.5).encloses(entry.get_global_rect()), "%s: 出擊整備 is inside the safe area %s" % [name, str(entry.get_global_rect())])
	_check(entry.text.contains("出擊整備"), "%s: the entry says 出擊整備 (%s)" % [name, entry.text])
	entry.pressed.emit()
	await _frames(4)
	var preparation := menu.get_node_or_null("BuildPreparation")
	_check(preparation != null and (preparation.get("root") as Control).visible, "%s: 出擊整備 opens the preparation page" % name)
	if preparation != null:
		(preparation.get("root") as Control).visible = false
	await _frames(2)


func _open_panel(menu: Node, button_name: String) -> void:
	var button := menu.find_child(button_name, true, false) as Button
	_check(button != null, "entry %s exists" % button_name)
	if button != null:
		button.pressed.emit()
	await _frames(6)
	# Decision A2: RealmHubButton opens the Living Side-Scroll Village first; 1-tap VillageQuickListBtn switches to RealmHubBoard.
	if button_name == "RealmHubButton":
		var live_v := root.get_node_or_null("VillageSideScrollOverlay")
		_check(live_v != null, "RealmHubButton opens Living Side-Scroll Village (Decision A2)")
		if live_v != null:
			var qbtn := live_v.find_child("VillageQuickListBtn", true, false) as Button
			_check(qbtn != null, "Living Village exposes VillageQuickListBtn")
			if qbtn != null:
				qbtn.pressed.emit()
				await _frames(6)


func _close_panel(menu: Node) -> void:
	(menu.get("side_close_button") as Button).pressed.emit()
	await _frames(3)


func _check_panel(menu: Node, name: String, panel: Dictionary, tablet: bool) -> void:
	await _open_panel(menu, str(panel.button))
	var label := "%s %s" % [name, panel.label]
	var scroll := menu.get("side_scroll") as ScrollContainer
	var board := menu.get("realm_board") as Control
	_check(board != null, "%s: the panel shows the village board" % label)
	if board == null:
		await _close_panel(menu)
		return
	_check(scroll.scroll_vertical == 0, "%s: opens at the top (scroll %d)" % [label, scroll.scroll_vertical])
	var view_rect := scroll.get_global_rect()
	# 主要按鈕在第一屏
	for primary in panel.primary:
		var button := board.find_child(str(primary), true, false) as Control
		_check(button != null and button.is_visible_in_tree(), "%s: %s is on the page" % [label, primary])
		if button != null:
			_check(view_rect.grow(0.5).encloses(button.get_global_rect()), "%s: %s is on the first screen %s inside %s" % [label, primary, str(button.get_global_rect()), str(view_rect)])
	# 字級
	var floor_px := 13 if not tablet else 14
	var sizes := {}
	for node in board.find_children("*", "", true, false):
		if not (node is Label or node is Button) or not (node as Control).is_visible_in_tree() or str(node.get("text")).strip_edges() == "":
			continue
		var control := node as Control
		var font := control.get_theme_font_size("font_size")
		sizes[font] = true
		_check(font >= floor_px, "%s: %s「%s」font %d px is at least %d px" % [label, control.get_class(), str(control.get("text")).left(12), font, floor_px])
	var keys := sizes.keys()
	keys.sort()
	_check(keys.size() <= 6, "%s: at most 6 font sizes on the page (%s)" % [label, str(keys)])
	if not keys.is_empty():
		_check(float(keys[keys.size() - 1]) / float(keys[0]) < 1.5, "%s: largest / smallest font below 1.5x (%s)" % [label, str(keys)])
	var stations := board.find_child("VillageStations", true, false)
	if stations != null:
		var station_size := -1
		for child in stations.get_children():
			var tab := child as Button
			if tab == null or not tab.is_visible_in_tree():
				continue
			if station_size < 0:
				station_size = tab.get_theme_font_size("font_size")
			_check(tab.get_theme_font_size("font_size") == station_size, "%s: station tabs share one font size" % label)
			_check(not tab.text.contains("\n") and preload("res://scripts/ui/text_fit.gd").text_width(tab, tab.text, tab.get_theme_font_size("font_size")) <= preload("res://scripts/ui/text_fit.gd").room_for(tab) + 1.0, "%s: station tab %s fits on one line" % [label, tab.text])
	var wallet := board.find_child("RealmWallet", true, false) as Control
	_check(wallet != null, "%s: the wallet row exists" % label)
	if wallet != null:
		var line_h := wallet.get_theme_font("font").get_height(14 if not tablet else 16)
		var chip := wallet.get_child(0) as Control if wallet.get_child_count() > 0 else wallet
		line_h = maxf(line_h, chip.get_combined_minimum_size().y)
		_check(wallet.size.y <= line_h * 2.0 + 6.0, "%s: the wallet takes at most two lines (%.0f px, line %.0f)" % [label, wallet.size.y, line_h])
	var title := menu.get("side_title") as Label
	_check(title.get_theme_font_size("font_size") <= 26, "%s: page title font at most 26 px (%d)" % [label, title.get_theme_font_size("font_size")])
	var close := menu.get("side_close_button") as Button
	_check(close.get_global_rect().size.y >= 44.0 - 0.5, "%s: 關閉 is at least 44 px tall" % label)
	await _close_panel(menu)


func _check_scroll_resets(menu: Node, name: String) -> void:
	await _open_panel(menu, "QuickTalentBtn")
	var scroll := menu.get("side_scroll") as ScrollContainer
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(2)
	var scrolled := scroll.scroll_vertical
	_check(scrolled > 0, "%s: the talent page is long enough to scroll (%d)" % [name, scrolled])
	await _close_panel(menu)
	await _open_panel(menu, "RealmHubButton")
	_check(scroll.scroll_vertical == 0, "%s: reopening from another entry starts at the top (scroll %d)" % [name, scroll.scroll_vertical])
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(2)
	var board := menu.get("realm_board") as Node
	var altar := board.find_child("Station_altar", true, false) as Button if board != null else null
	if altar != null:
		altar.pressed.emit()
		await _frames(4)
	_check(scroll.scroll_vertical == 0, "%s: switching station tab starts at the top (scroll %d)" % [name, scroll.scroll_vertical])
	await _close_panel(menu)


func _finish() -> void:
	if failures.is_empty():
		print("R94B_MENU_PANELS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94B_MENU_PANELS_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
