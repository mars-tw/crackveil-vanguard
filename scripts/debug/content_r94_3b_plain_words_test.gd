extends SceneTree

## R94.3B 結算、整備、召喚頁白話（第三次試玩 P2-9；第二次試玩 P2-9，手 037、041、103）與彈出視窗不透字（P2-b 延伸）。
## 量：
## 1. 結算（勝利、戰敗、沒帶加成、輸的時候陣形不對）每一頁、每個分頁畫面上的字：不再出現「攻勢中對陣、錯陣反噬、快封、
##    慢封、隊員協同、起始節點、節點增益、未裝節點、零錯陣、全快封」；數字照留（陣形對了幾 %、扣血幾次、最快陣形幾道）。
## 2. 出擊整備四個分頁、每一項：不再出現「三線共用、起始節點、卸下節點、裝備此節點、未裝節點、已裝節點」。
## 3. 局內召喚的機率說明：不再出現「戰術 N%、質變、耗盡的一類、合法候選、保底位、法術位、保底未擁有」，
##    改寫成「一次給 3 張選 1 張…特殊卡」，機率數字和保底次數照樣寫出來。
## 4. 換陣後提示（switch_card_for，三種攻勢 × 三種陣形）：不再出現「快封、慢封」，秒數照樣寫出來。
## 5. 上面每一句的每個字都在字型子集裡（沒有方塊字）。
## 6. 彈出視窗：有字的那一層完全不透明（主選單側頁、出擊整備、村莊 NPC 對話框、劇情對話框、結算、召喚面板）；
##    結算與召喚面板外的暗幕 ≥ 0.95、出擊整備整頁底 ≥ 0.999。

const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")
const RESULT_JARGON := ["攻勢中對陣", "錯陣反噬", "快封", "慢封", "隊員協同", "起始節點", "節點增益", "未裝節點", "零錯陣", "全快封", "・錯陣 "]
const PREP_JARGON := ["三線共用", "起始節點", "卸下節點", "裝備此節點", "未裝節點", "已裝節點"]
const SUMMON_JARGON := ["戰術 ", "質變", "耗盡的一類", "合法候選", "保底位", "法術位", "保底未擁有"]
const SWITCH_JARGON := ["快封", "慢封"]

var checks := 0
var failures: Array[String] = []
var font: FontFile
var missing_glyphs := {}
var meta: Node
var _save_path := ""


class StubDirector extends Node:
	signal changed(state: Dictionary)
	signal draw_committed(result: Dictionary)
	var state := {}

	func get_debug_state() -> Dictionary:
		return state

	func can_draw(_kind: String) -> Dictionary:
		return {"ok": true, "reason": ""}

	func get_pending_result() -> Dictionary:
		return {}


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _glyphs(text: String) -> void:
	for i in range(text.length()):
		var c := text.unicode_at(i)
		if c > 0x7f and c != 0x2060 and c != 0x200b and not font.has_char(c):
			missing_glyphs[char(c)] = true


func _no_jargon(text: String, words: Array, label: String) -> void:
	var hits: Array[String] = []
	for w in words:
		if text.contains(str(w)):
			hits.append(str(w))
	_check(hits.is_empty(), "%s: no jargon %s in 「%s」" % [label, str(hits), text.replace("\n", "/").left(120)])
	_glyphs(text)


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for c in node.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		if ctl is Label:
			out.append(str((ctl as Label).get_meta("r93_4_wrap_source", (ctl as Label).text)))
		elif ctl is Button:
			out.append((ctl as Button).text)
		elif ctl is RichTextLabel:
			out.append((ctl as RichTextLabel).get_parsed_text())
	return "\n".join(out)


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


func _run() -> void:
	font = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	meta = root.get_node("MetaProgress")
	_save_path = "user://r94_3b_plain_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_save_path, true)
	_check_result_lines()
	await _check_result_pages()
	await _check_prep()
	await _check_summon()
	_check_switch_cards()
	_check(missing_glyphs.is_empty(), "every new word is in the UI font subset (missing %s)" % "".join(missing_glyphs.keys()))
	await _check_popups()
	meta.debug_use_save_path("", false)
	for suffix in ["", ".r3-backup", ".r3-journal"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	_finish()


func _check_result_lines() -> void:
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	var line := str(result.formation_read_line({"pressure_seconds": 40.0, "matched_seconds": 30.0, "wrong": 1, "fast_seals": 2, "slow_seals": 1, "synergy_damage": 3615.0}))
	_no_jargon(line, RESULT_JARGON, "result seal lines")
	_check(line.contains("75%") and line.contains("扣血 1 次") and line.contains("最快陣形 2 道") and line.contains("較慢 1 道") and line.contains("30 秒") and line.contains("3615"), "the seal lines keep every number and say what it is (%s)" % line.replace("\n", "/"))
	var badges := str(result.victory_badges({"squad_total": 7, "squad_alive": 7, "seal_state": {"wrong": 0, "fast_seals": 3, "slow_seals": 0}}))
	_no_jargon(badges, RESULT_JARGON, "victory badges")
	_check(badges.contains("陣形全對") and badges.contains("三道都用最快陣形"), "the badges read plainly (%s)" % badges)
	var segment := str(result.campaign_segment_line({"waves": 9, "waves_ok": 8, "wrong": 1}))
	_no_jargon(segment, RESULT_JARGON, "endless campaign segment")
	_check(segment.contains("8/9") and segment.contains("陣形不對 1 次"), "the campaign segment keeps its counts (%s)" % segment)


func _no_node_victory() -> Dictionary:
	var s: Dictionary = FIXTURES.one_page_victory()
	s["starting_build"] = {"team": "assault", "node": "", "benefits": {}}
	return s


func _wrong_defeat() -> Dictionary:
	var s: Dictionary = FIXTURES.endless_defeat()
	s.erase("endless_rotation")
	s["seal_state"] = {"step": 1, "completed": false, "wrong": 2, "pressure_seconds": 40.0, "matched_seconds": 20.0, "fast_seals": 1, "slow_seals": 0, "required": "ring", "accepted": ["ring", "scatter"], "formation": "wedge"}
	return s


func _check_result_pages() -> void:
	var cases := [["victory", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory()], ["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()], ["no node", "res://scripts/ui/stage_victory_screen.gd", _no_node_victory()], ["wrong formation defeat", "res://scripts/ui/game_over_screen.gd", _wrong_defeat()]]
	for case in cases:
		for size in [Vector2i(390, 844), Vector2i(1366, 600)]:
			var view := _view(size)
			var screen: Node = load(case[1]).new()
			view.add_child(screen)
			await _frames(2)
			screen.show_summary(case[2])
			await _frames(3)
			var seen := ""
			for tab in range(3):
				screen.tab = tab
				screen.page = 0
				screen._refresh()
				await _frames(1)
				var pages: int = screen._page_count()
				for page in range(pages):
					screen.page = page
					screen._refresh()
					await _frames(1)
					seen += _texts(screen) + "\n"
			_no_jargon(seen, RESULT_JARGON, "result %s %dx%d" % [case[0], size.x, size.y])
			if case[0] == "no node":
				_check(seen.contains("這局沒帶開局加成"), "a run without a node says so plainly (%dx%d)" % [size.x, size.y])
			if case[0] == "wrong formation defeat":
				_check(seen.contains("陣形不對扣血 2 次"), "the defeat advice counts the wrong-formation hits plainly (%dx%d)" % [size.x, size.y])
			view.queue_free()
			await _frames(2)


func _check_prep() -> void:
	for size in [Vector2i(390, 844), Vector2i(1366, 600)]:
		var view := _view(size)
		var prep: Node = load("res://scripts/ui/r4_build_preparation.gd").new()
		view.add_child(prep)
		await _frames(2)
		prep.open()
		await _frames(2)
		var seen := ""
		for tab in range(4):
			for index in range(3 if tab == 0 else 5):
				prep.tab = tab
				prep.index = index
				prep._refresh()
				await _frames(1)
				seen += _texts(prep) + "\n"
		_no_jargon(seen, PREP_JARGON, "preparation %dx%d" % [size.x, size.y])
		_check(seen.contains("隊員／羈絆／專精共選一個") and seen.contains("開局加成") and seen.contains("卸下加成"), "the preparation page explains the one-slot rule plainly (%dx%d)" % [size.x, size.y])
		view.queue_free()
		await _frames(2)


func _summon_state(pity_active: bool, qualitative: bool) -> Dictionary:
	return {"skill_cost": 80, "pet_cost": 120, "skill_draws": 3, "pet_draws": 1, "skill_pity_remaining": 2, "skill_qualitative_percent": 25 if qualitative else 0, "skill_qualitative_available": qualitative, "skill_pity_active": pity_active, "pet_pity_remaining": 2, "collection": {}, "spell_odds": [{"id": "a", "name": "星落", "percent": 50.0}, {"id": "b", "name": "雷鏈", "percent": 50.0}], "pet_odds": [{"name": "焰尾靈狐", "percent": 100.0}]}


func _check_summon() -> void:
	var view := _view(Vector2i(390, 844))
	var shop: CanvasLayer = load("res://scripts/ui/summon_shop_screen.gd").new()
	view.add_child(shop)
	await _frames(2)
	var stub := StubDirector.new()
	root.add_child(stub)
	for variant in [[false, true], [true, true], [false, false]]:
		stub.state = _summon_state(variant[0], variant[1])
		shop.show_shop(stub)
		await _frames(2)
		var skill := str(shop.skill_odds.text)
		var pet := str(shop.pet_odds.text)
		_no_jargon(skill + "\n" + pet, SUMMON_JARGON, "summon odds %s" % str(variant))
		_check(skill.contains("一次給 3 張，選 1 張") and skill.contains("特殊卡") and skill.contains("再抽 2 次"), "the summon odds explain the draw plainly (%s)" % skill.replace("\n", "/"))
		if bool(variant[1]):
			_check(skill.contains("75%") and skill.contains("25%"), "the summon odds keep the 75%% / 25%% numbers (%s)" % skill.replace("\n", "/"))
		_check(pet.contains("再抽 2 次一定給還沒有的寵物"), "the pet odds explain the pity plainly (%s)" % pet.replace("\n", "/"))
	shop.hide_shop()
	stub.queue_free()
	view.queue_free()
	await _frames(2)


func _check_switch_cards() -> void:
	var relay: GDScript = load("res://scripts/services/formation_relay.gd")
	for kind in ["front", "pincer", "artillery"]:
		for formation in ["wedge", "ring", "scatter"]:
			var card := str(relay.switch_card_for(kind, formation))
			_no_jargon(card, SWITCH_JARGON, "switch card %s/%s" % [kind, formation])
	_check(str(relay.switch_card_for("front", "ring")).contains("較慢 9 秒・增傷 10 秒") and str(relay.switch_card_for("front", "wedge")).contains("最快 6 秒"), "the switch card keeps its seconds")
	# 卡片會推開戰場上別的字：白話後字數不變，寬度和原本一樣。
	var font_size := 18
	for pair in [["front", "ring", "慢封 9 秒・反擊 10 秒"], ["front", "wedge", "快封 6 秒"]]:
		var new_card := str(relay.switch_card_for(pair[0], pair[1]))
		var old_card := new_card.replace("較慢 9 秒・增傷 10 秒", str(pair[2])).replace("最快 6 秒", str(pair[2]))
		_check(absf(font.get_string_size(new_card, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x - font.get_string_size(old_card, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) <= 1.0, "the switch card %s/%s is as wide as before" % [pair[0], pair[1]])


func _check_popups() -> void:
	# 主選單側頁（金幣強化、登入禮、村莊看板）
	var view := _view(Vector2i(390, 844))
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(6)
	menu._show_panel("gold")
	await _frames(2)
	var side_style := (menu.get("side_panel") as Control).get_theme_stylebox("panel") as StyleBoxFlat
	_check(side_style != null and side_style.bg_color.a >= 0.999, "the menu side page (gold, login gift, village) is opaque (%.3f)" % (side_style.bg_color.a if side_style != null else -1.0))
	menu.queue_free()
	view.queue_free()
	await _frames(2)
	# 出擊整備
	var prep_script: GDScript = load("res://scripts/ui/r4_build_preparation.gd")
	var view2 := _view(Vector2i(390, 844))
	var prep: Node = prep_script.new()
	view2.add_child(prep)
	await _frames(2)
	_check(float(prep.BACKDROP_ALPHA) >= 0.999, "the preparation page hides the menu completely (%.3f)" % float(prep.BACKDROP_ALPHA))
	var prep_style := (prep.panel as Control).get_theme_stylebox("panel") as StyleBoxFlat
	_check(prep_style != null and prep_style.bg_color.a >= 0.999, "the preparation panel is opaque")
	view2.queue_free()
	await _frames(2)
	# 結算、召喚：面板不透明，面板外暗幕 ≥ 0.95
	for path in ["res://scripts/ui/stage_victory_screen.gd", "res://scripts/ui/summon_shop_screen.gd"]:
		var v := _view(Vector2i(390, 844))
		var layer: Node = load(path).new()
		v.add_child(layer)
		await _frames(2)
		var panel := layer.get("panel") as Control
		var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
		_check(style != null and style.bg_color.a >= 0.999, "%s: the panel is opaque" % path.get_file())
		var dims: Array = []
		for child in (layer.get("root") as Control).get_children():
			if child is ColorRect:
				dims.append(snappedf((child as ColorRect).color.a, 0.001))
		_check(not dims.is_empty() and dims.all(func(a: float) -> bool: return a >= 0.95), "%s: the dim around the panel hides the battle text (%s)" % [path.get_file(), str(dims)])
		v.queue_free()
		await _frames(2)
	# 村莊橫向場景的 NPC 對話框、劇情對話框
	var village: GDScript = load("res://scripts/ui/village_sidescroll_overlay.gd")
	var ov: Node = village.present(self, func(_f: String) -> void: pass)
	await _frames(3)
	var dlg := ov.find_child("NpcDialoguePanel", true, false) as Control if ov != null else null
	var dlg_style := dlg.get_theme_stylebox("panel") as StyleBoxFlat if dlg != null else null
	_check(dlg_style != null and dlg_style.bg_color.a >= 0.999, "the village NPC dialogue box is opaque (%.3f)" % (dlg_style.bg_color.a if dlg_style != null else -1.0))
	if ov != null:
		ov.queue_free()
	await _frames(2)
	var story_src := FileAccess.get_file_as_string("res://scripts/ui/story_dialogue_overlay.gd")
	_check(story_src.contains("st.bg_color = Color(0.06, 0.11, 0.20, 1.0)") and story_src.contains("bg.color = Color(0.02, 0.03, 0.08, 0.96)"), "the story dialogue box is opaque and its dim hides the board")


func _finish() -> void:
	if failures.is_empty():
		print("R94_3B_PLAIN_WORDS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3B_PLAIN_WORDS_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
