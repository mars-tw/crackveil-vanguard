extends SceneTree

## R94B P2-3：「主線劇情 → 換地圖」原本是十張一樣的文字卡，說明全是同一句「主線裂隙戰場，擊殺怪物與頭目提升冒險等級。」
## （卡片讀 summary 欄位，關卡資料的欄位叫 description），要捲很久（手 085）。這支檢查：
## 1. 十張地圖卡的說明各不相同，而且就是關卡資料自己的 description；沒有那句共用的預設句。
## 2. 每張卡有縮圖，縮圖來源是現有美術：前六關是世界地圖（r34/world_map.png）上自己的浮島，
##    後四關是 R38 地標圖（r38/landmarks.png）；裁切範圍在圖內；縮圖不是空白（有明暗變化）。
## 3. 標示：已通關的關卡標「已通關」，照順序第一個沒通關的標「推薦」，其他兩個都不標；
##    無盡遠征通關才解鎖，所以已通關標「無盡已解鎖」、其他標「通關後解鎖無盡」（用詞跟世界地圖一致）。最上面有「推薦出擊」卡，
##    按下去出擊推薦的關卡。
## 4. 手機 390×844：十張卡加起來的高度不到 1350px（原本每張約 270～300px、十張約 2700px 以上，少一半以上），每張不超過 150px。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const OLD_PLACEHOLDER := "主線裂隙戰場，擊殺怪物與頭目提升冒險等級。"
const WORLD_MAP_ART := "res://assets/art/r34/world_map.png"
const LANDMARK_ART := "res://assets/art/r38/landmarks.png"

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
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r94b_world_select_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	var saved_clears: Array = gm.campaign_clears.duplicate()
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.campaign_clears.append("garden")
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	MOBILE_TUNING.set_safe_area_override_for_tests({"top": 47.0, "bottom": 34.0, "left": 0.0, "right": 0.0})
	var view := SubViewport.new()
	view.size = Vector2i(390, 844)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(6)
	menu._open_realm_shortcut("dungeon")
	await _frames(3)
	var board: Node = menu.realm_board
	var maps_tab := board.find_child("Portal_maps", true, false) as Button
	_check(maps_tab != null, "the 換地圖 tab exists")
	if maps_tab != null:
		maps_tab.pressed.emit()
	await _frames(6)
	board = menu.realm_board
	_check_cards(board)
	# 推薦出擊：在獨立的看板上按（主選單上按會真的換場景）
	var lone: Node = load("res://scripts/ui/realm_hub_board.gd").new()
	var launched: Array = []
	lone.stage_launch_requested.connect(func(stage_id: String) -> void: launched.append(stage_id))
	lone.portal_sub = "maps"
	lone.active_tab = "portal"
	view.add_child(lone)
	await _frames(3)
	var rec_button := lone.find_child("RecommendedStartBtn", true, false) as Button
	_check(rec_button != null, "the 推薦出擊 button exists")
	if rec_button != null:
		rec_button.pressed.emit()
	_check(launched == ["ember"], "推薦出擊 launches the first stage not cleared yet (%s)" % str(launched))
	lone.queue_free()
	menu.queue_free()
	view.queue_free()
	await _frames(2)
	gm.campaign_clears.clear()
	for stage_id in saved_clears:
		gm.campaign_clears.append(stage_id)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in node.find_children("*", "Label", true, false):
		out.append(str((child as Label).text))
	for child in node.find_children("*", "Button", true, false):
		out.append(str((child as Button).text))
	return out


func _check_cards(board: Node) -> void:
	var stages := STAGE_CATALOG.get_stages()
	var descriptions := {}
	var total_height := 0.0
	for index in range(stages.size()):
		var stage: Dictionary = stages[index]
		var sid := str(stage.id)
		var card := board.find_child("StageCard_" + sid, true, false) as Control
		_check(card != null, "%s has its own stage card" % sid)
		if card == null:
			continue
		total_height += card.get_global_rect().size.y
		_check(card.get_global_rect().size.y <= 150.0, "%s card is at most 150 px tall (%.0f)" % [sid, card.get_global_rect().size.y])
		var texts := _texts(card)
		var joined := "\n".join(texts)
		_check(not joined.contains(OLD_PLACEHOLDER), "%s card drops the shared placeholder line" % sid)
		var desc := card.find_child("StageDescription", true, false) as Label
		# 說明會照寬度自己斷行（插入換行與不佔寬度的連字符），比對時拿掉。
		var shown := desc.text.replace(String.chr(0x2060), "").replace("\r", "").replace("\n", "") if desc != null else ""
		_check(desc != null and shown == str(stage.description), "%s card shows its own description (%s)" % [sid, shown])
		if desc != null:
			descriptions[shown] = true
		_check(joined.contains(str(stage.name)), "%s card shows the stage name" % sid)
		_check(joined.contains(str(stage.boss_name)), "%s card shows the guardian" % sid)
		# 縮圖
		var thumb := card.find_child("StageThumb_" + sid, true, false) as Control
		_check(thumb != null, "%s card has a thumbnail" % sid)
		if thumb != null:
			var art := thumb.find_child("Art", true, false) as TextureRect
			var expected := WORLD_MAP_ART if index < 6 else LANDMARK_ART
			var source := str(thumb.get_meta("thumb_source", ""))
			_check(art != null and art.texture != null and art.texture.get_width() >= 84, "%s thumbnail has a picture (%s)" % [sid, str(art.texture.get_size()) if art != null and art.texture != null else "none"])
			_check(source == expected, "%s thumbnail comes from %s (%s)" % [sid, expected, source])
			if source == expected:
				var whole := load(expected) as Texture2D
				var region: Rect2 = thumb.get_meta("thumb_region", Rect2())
				var bounds := Rect2(Vector2.ZERO, Vector2(whole.get_width(), whole.get_height()))
				_check(bounds.encloses(region) and region.get_area() > 0.0, "%s thumbnail crop %s is inside the art" % [sid, str(region)])
			if art != null and art.texture != null:
				# 不是一片空白或單色：縮圖上要有明暗變化
				var image := art.texture.get_image()
				var lo := 9.0
				var hi := -1.0
				for y in range(4, image.get_height(), 8):
					for x in range(4, image.get_width(), 8):
						var v := image.get_pixel(x, y).get_luminance()
						lo = minf(lo, v)
						hi = maxf(hi, v)
				_check(hi - lo > 0.2, "%s thumbnail shows real art (luminance range %.2f)" % [sid, hi - lo])
			_check(thumb.get_global_rect().size.x >= 60.0 and thumb.get_global_rect().size.y >= 44.0, "%s thumbnail is visible size (%s)" % [sid, str(thumb.get_global_rect().size)])
		# Sequential unlock & tags: moon/garden cleared -> ember unlocked+recommended, storm..forge locked
		var cleared := sid in ["moon", "garden"]
		var unlocked := sid in ["moon", "garden", "ember"]
		var recommended := sid == "ember"
		_check(texts.has("已通關") == cleared, "%s 已通關 tag is %s" % [sid, str(cleared)])
		_check(texts.has("推薦") == recommended, "%s 推薦 tag is %s" % [sid, str(recommended)])
		if unlocked:
			_check(texts.has("無盡已解鎖") == cleared and texts.has("通關後解鎖無盡") == (not cleared), "%s endless tag matches its clear state" % sid)
		else:
			_check(texts.has("鎖 通關前關解鎖"), "%s locked stage shows sequential unlock tag" % sid)
		var go := card.find_child("StartMap_" + sid, true, false) as Button
		_check(go != null and go.get_global_rect().size.y >= 44.0 - 0.5 and go.get_global_rect().size.x >= 44.0 - 0.5, "%s card has a 44 px launch button" % sid)
		_check(go != null and go.disabled == (not unlocked), "%s launch button disabled matches lock state" % sid)
	_check(descriptions.size() == stages.size(), "all %d descriptions differ (%d unique)" % [stages.size(), descriptions.size()])
	_check(total_height > 0.0 and total_height < 1350.0, "ten cards take less than 1350 px on a 390 px phone (%.0f)" % total_height)
	var rec := board.find_child("RecommendedStageCard", true, false) as Control
	_check(rec != null and "\n".join(_texts(rec)).contains("翠晶花園") == false and "\n".join(_texts(rec)).contains("緋星熔庭"), "the 推薦出擊 card shows the first stage not cleared (緋星熔庭)")


func _finish() -> void:
	if failures.is_empty():
		print("R94B_WORLD_SELECT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94B_WORLD_SELECT_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
