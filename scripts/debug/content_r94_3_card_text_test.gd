extends SceneTree

## R94.3 第 3 項：升級卡的術語和斷行（第三次體驗試玩手 013、014、P2-9）。
## 1. 術語改白話：卡上不再出現「質變」「連動」「選後進化」「增幅 0／3」「強化階段」。
##    連動 → 同隊加成、質變 → 武器新效果、選後進化 → 武器進化、強化階段 → 強化等級。
##    （R94.3 整合：「同隊加成」統一成「羈絆」，和結算、主選單說明、出擊整備同一個詞；句子照舊。）
## 2. 斷行：「名稱：數值」整組不拆（「數量：2 → 3・穿透：／3 → 4」這種不行），數字不拆，標點不放行首。
## 掃描所有升級卡：13 位英雄分兩隊（隊伍最多 9 人）招進來，產生升級池裡每一張卡（武器傷害、冷卻、數量、
## 武器新效果、進化、隊長的三張、招募），拿卡上真的會顯示的字（主文、副資訊、類別）：
##   a. 照實際升級畫面排版：手機直拿 390×844、橫拿 844×390、iPad 直拿 1024×1366、橫拿 1366×1024，
##      每張卡的主文與副資訊都由遊戲自己斷行，量每一行；
##   b. 再用同一個斷行函式在 150～420 px、12～16px 掃一遍（各種手機寬度都不出現壞斷法）。
## 3. 戰報（主控轉 B 線意見）：封隙預警後半截「・慢封反擊10秒」改白話「・較慢陣形・反擊 10 秒」，戰報留整句，
##    上方提示照新字切掉後半截。
## 舊寫法（66eea90）：卡上有「質變強化」「連動：」「選後進化：增幅0／3・質變0／2」；副資訊不認「名稱：數值」，
## 會斷成「穿透：／3 → 4」「射程：680／→ 710」這類。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const TABLET := {"ua_phone": false, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "tablet"}
const NO_START := "。，、！？：；）」』】・·"
const JARGON: Array[String] = ["質變", "連動", "選後", "增幅", "強化階段"]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var cards: Array[Dictionary] = []
var pair_regex := RegEx.new()
var spaced_regex := RegEx.new()
var PREVIEW: GDScript


func check(condition: bool, label: String) -> void:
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


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	PREVIEW = load("res://scripts/services/upgrade_preview.gd")
	# 「名稱：數值」與「名稱 數值」（名稱 1～6 個中文字或英文字母，數值以數字或正負號開頭）
	pair_regex.compile("([\\x{4e00}-\\x{9fff}A-Za-z]{1,6}(?: [A-Za-z]{1,4})?)：\\s?([-+×]?[0-9][0-9.]*(?:%|／[0-9]+)?(?: ?→ ?[-+×]?[0-9][0-9.]*(?:%|／[0-9]+)?)?(?: ?[秒級張次倍點])?)")
	spaced_regex.compile("^([\\x{4e00}-\\x{9fff}]{2,6}) ([-+]?[0-9][0-9.]*(?:／[0-9]+|%)?)$")
	meta.debug_use_save_path("user://r94_3_card_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_card_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	await _collect_cards()
	_jargon()
	await _battle_log_words()
	await _laid_out()
	_sweep()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	evidence["cards"] = cards.size()
	print("R94_3_CARD_TEXT_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _open(size: Vector2i, hints: Dictionary) -> Dictionary:
	var device := hints.duplicate()
	if not device.is_empty():
		device["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(device)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94331
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	gm.next_shop_time = 1.0e9
	return {"view": view, "arena": arena}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


# 產生所有升級卡：兩隊（第一隊招前 8 位，第二隊招其餘），再加招募卡與隊長三張卡。
func _collect_cards() -> void:
	var seen := {}
	for batch in range(2):
		var ctx := await _open(Vector2i(1280, 720), {})
		var squad: Node = gm.squad_manager
		var heroes: Array = []
		for hero_data in squad.get("squad_data").get("available_heroes"):
			if hero_data != null:
				heroes.append(str(hero_data.get("id")))
		var pick: Array = heroes.slice(0, 8) if batch == 0 else heroes.slice(8)
		for hero_id in pick:
			squad.recruit_hero(str(hero_id))
		# 讓部分卡片有進度（強化等級、進化條件、同隊加成已生效）
		gm.level = 7
		await _frames(2)
		var pool: Array = squad.build_upgrade_pool(gm.PLAYER_UPGRADE_POOL.duplicate(true))
		var screen: Node = ctx.arena.get_node("LevelUpScreen") if ctx.arena.has_node("LevelUpScreen") else null
		for option in pool:
			var key := "%s|%s|%s|%s" % [str(option.get("id", "")), str(option.get("hero_id", "")), str(option.get("weapon_id", "")), str(option.get("upgrade_kind", ""))]
			if seen.has(key):
				continue
			seen[key] = true
			var category := str(screen.call("_upgrade_category_text", option)) if screen != null else ""
			cards.append({"key": key, "option": option.duplicate(true), "main": PREVIEW.card_main_text(option), "secondary": PREVIEW.card_secondary_text(option), "category": category, "name": str(option.get("name", ""))})
		await _close(ctx)
	check(cards.size() >= 60, "the scan covers every upgrade card (%d cards)" % cards.size())


# 1. 術語
func _jargon() -> void:
	var hits: Array[String] = []
	var samples := {}
	for card in cards:
		var shown := "%s\n%s\n%s" % [str(card.category), str(card.main), str(card.secondary)]
		for word in JARGON:
			if shown.contains(word):
				hits.append("%s: %s" % [str(card.name), word])
		for line in str(card.secondary).split("\n"):
			for head in ["羈絆", "武器進化", "強化等級", "新效果等級"]:
				if line.begins_with(head) and not samples.has(head):
					samples[head] = line
		if str(card.category) != "" and not samples.has("category:" + str(card.category)):
			samples["category:" + str(card.category)] = str(card.name)
	evidence["plain_samples"] = samples
	check(hits.is_empty(), "no upgrade card shows 質變／連動／選後進化／增幅／強化階段 (%d hits: %s)" % [hits.size(), str(hits.slice(0, 6))])
	for head in ["羈絆", "武器進化", "強化等級", "新效果等級"]:
		check(samples.has(head), "the plain wording 「%s」 shows on some card" % head)
	check(samples.has("category:武器新效果"), "weapon-effect cards are called 武器新效果 (%s)" % str(samples.keys()))


static func _cjk(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code := ch.unicode_at(0)
	return (code >= 0x4E00 and code <= 0x9FFF) or (code >= 0x3400 and code <= 0x4DBF)


static func _number_end(text: String) -> bool:
	var t := text.strip_edges()
	if t == "":
		return false
	var last := t[t.length() - 1]
	return last in "0123456789." or (last in "/／%" and t.length() >= 2 and t[t.length() - 2] in "0123456789")


# 原文裡每一組「名稱：數值」「名稱 數值」。
func _pairs(source: String) -> PackedStringArray:
	var out := PackedStringArray()
	for paragraph in source.split("\n"):
		for found in pair_regex.search_all(paragraph):
			out.append(found.get_string(0).strip_edges())
		# 「傷害強化 1／3・新效果 0／2」這種用分隔號隔開的一組組數值（句子裡的「第 2 級提高至 20%」不算）
		for segment in paragraph.replace("·", "・").split("・"):
			for found in spaced_regex.search_all(segment.strip_edges()):
				out.append(found.get_string(0).strip_edges())
	return out


## 一組斷好的字有沒有壞斷法；空字串＝沒有。font／font_size／room：整組「名稱：數值」一組就比一行還寬時，
## 只准從冒號後面斷（名稱一行、數值一行，數值整段不拆）。
func bad_break(source: String, wrapped: String, font: Font = null, font_size: int = 0, room: float = 0.0) -> String:
	var lines := wrapped.split("\n")
	var flat := PackedStringArray()
	for line in lines:
		flat.append(line.strip_edges())
	for i in range(flat.size() - 1):
		var a := flat[i]
		var b := flat[i + 1]
		if a == "" or b == "":
			continue
		if NO_START.contains(b[0]):
			return "punctuation starts a line: %s／%s" % [a, b]
		# 行尾是「名稱：」、下一行開頭是數值（數字、正負號）才算拆開；「進化條件：」後面接一串條件可以換行。
		if (a.ends_with("：") or a.ends_with(":")) and b[0] in "0123456789+-×" and not _too_wide(_last_name(a) + _first_value(b), font, font_size, room):
			return "a name is split from its value: %s／%s" % [a, b]
		if b.begins_with("→") or a.ends_with("→") or b.begins_with("／") or b.begins_with("/"):
			return "a number is split: %s／%s" % [a, b]
		if _number_end(a) and (b[0] in "0123456789.%" or (_cjk(b[0]) and "秒級張次倍點".contains(b[0]))):
			return "a number is split from its unit: %s／%s" % [a, b]
	for pair in _pairs(source):
		var whole := false
		for line in flat:
			if line.contains(pair):
				whole = true
				break
		if not whole and not (_too_wide(pair, font, font_size, room) and _split_at_colon(pair, flat)):
			return "a name and its value are split: 「%s」 in %s" % [pair, "／".join(flat)]
	return ""


func _too_wide(text: String, font: Font, font_size: int, room: float) -> bool:
	return font != null and room > 0.0 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room


# 行尾那一組名稱（從最後一個分隔號或空白之後算起，含冒號）
func _last_name(line: String) -> String:
	var start := 0
	for i in range(line.length() - 1):
		if line[i] in "・·｜，、":
			start = i + 1
	return line.substr(start).strip_edges()


# 行首那一段數值（到「（」或分隔號為止）
func _first_value(line: String) -> String:
	var out := ""
	for i in range(line.length()):
		if line[i] in "（(・·｜":
			break
		out += line[i]
	return out.strip_edges()


# 比一行寬的那組是在冒號後面斷開，而且數值整段在下一行開頭
func _split_at_colon(pair: String, flat: PackedStringArray) -> bool:
	var colon := pair.find("：")
	if colon < 0:
		return false
	var name := pair.substr(0, colon + 1)
	var value := pair.substr(colon + 1).strip_edges()
	for i in range(flat.size() - 1):
		if flat[i].ends_with(name) and flat[i + 1].begins_with(value):
			return true
	return false


# 3. 戰報與預警提示
func _battle_log_words() -> void:
	var pressure: GDScript = load("res://scripts/services/encounter_pressure.gd")
	var line := str(pressure.choice_text("pincer", ""))
	evidence["warning"] = line
	check(line.contains("較慢陣形・反擊 10 秒") and not line.contains("慢封"), "the battle log keeps the slower formation's counter window in plain words (%s)" % line)
	var ctx := await _open(Vector2i(390, 844), PHONE)
	var hud: Node = ctx.arena.get_node("HUD")
	hud.toast_queue.clear()
	hud.toast_showing = false
	hud.toast_current_text = ""
	hud.call("_on_battle_notice", "兩翼包抄｜預警・" + line, "seal", true)
	await _frames(2)
	var shown := str(hud.toast_current_text) if str(hud.toast_current_text) != "" else (str(hud.toast_queue[0]) if not (hud.toast_queue as Array).is_empty() else "")
	evidence["warning_toast"] = shown
	check(shown.contains("圓陣最快／散兵也行") and not shown.contains("反擊") and not shown.contains("較慢陣形"), "the warning notice drops the counter window, the battle log keeps it (%s)" % shown)
	await _close(ctx)


# 2a. 實際升級畫面
func _laid_out() -> void:
	var rows := {}
	for row in [[Vector2i(390, 844), PHONE], [Vector2i(844, 390), PHONE], [Vector2i(1024, 1366), TABLET], [Vector2i(1366, 1024), TABLET]]:
		var size: Vector2i = row[0]
		var label := "%dx%d" % [size.x, size.y]
		var ctx := await _open(size, row[1])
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
		var screen: Node = ctx.arena.get_node("LevelUpScreen")
		var bad: Array[String] = []
		var overflow: Array[String] = []
		var shown_cards := 0
		var index := 0
		while index < pool.size():
			var batch: Array = pool.slice(index, index + 3)
			index += 3
			screen.show_options(batch)
			await _frames(4)
			for button in screen.option_buttons:
				for part in ["CardDescription", "CardSecondary"]:
					var node := button.get_node_or_null(part) as Label
					if node == null or not node.visible or str(node.text).strip_edges() == "":
						continue
					var source := str(node.get_meta("r93_4_wrap_source", node.text))
					var font: Font = node.get_theme_font("font")
					var font_size: int = node.get_theme_font_size("font_size")
					var problem := bad_break(source, str(node.text), font, font_size, node.size.x - 1.0)
					if problem != "":
						bad.append("%s %s: %s" % [label, part, problem])
					for line in str(node.text).split("\n"):
						if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > node.size.x + 1.0:
							overflow.append("%s %s: 「%s」 %.0f > %.0f" % [label, part, line, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, node.size.x])
					if font_size < 12:
						overflow.append("%s %s: %dpx" % [label, part, font_size])
				shown_cards += 1
		gm.waiting_for_upgrade = false
		gm.system_pause_owners.clear()
		paused = false
		rows[label] = {"cards": shown_cards, "bad": bad.size(), "overflow": overflow.size()}
		check(shown_cards >= 30, "%s: every card in the pool is laid out (%d)" % [label, shown_cards])
		check(bad.is_empty(), "%s: no bad line break on the cards (%d: %s)" % [label, bad.size(), str(bad.slice(0, 3))])
		check(overflow.is_empty(), "%s: every card line fits at 12px or more (%d: %s)" % [label, overflow.size(), str(overflow.slice(0, 3))])
		await _close(ctx)
	evidence["laid_out"] = rows


# 2b. 同一個斷行函式在各種寬度與字級
func _sweep() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(800, 600)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(screen)
	var probe := Label.new()
	view.add_child(probe)
	var worst: Array[String] = []
	var tried := 0
	var sources := {}
	for card in cards:
		for text in [str(card.main), str(card.secondary)]:
			if text.strip_edges() != "":
				sources[text] = true
	# 試玩報告與 R94.2 回報裡的原句
	sources["數量：2 → 3 · 穿透：3 → 4"] = true
	sources["數量：3 → 4 · 穿透：0 → 1 · 射程：680 → 710"] = true
	for text in sources.keys():
		for font_size in [12, 13, 14, 15, 16]:
			probe.add_theme_font_size_override("font_size", font_size)
			var width := 150.0
			while width <= 420.0:
				probe.text = str(text)
				probe.remove_meta("r94_1_secondary_shown")
				screen.wrap_secondary(probe, width)
				tried += 1
				var problem := bad_break(str(text), probe.text, probe.get_theme_font("font"), font_size, width - 1.0)
				if problem != "" and worst.size() < 8:
					worst.append("%dpx at %.0f px: %s" % [font_size, width, problem])
				width += 6.0
	evidence["sweep"] = {"texts": sources.size(), "tried": tried, "bad": worst.size()}
	check(worst.is_empty(), "the card wrap never splits a name from its value or a number at 150-420 px, 12-16px (%s)" % str(worst))
	view.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_CARD_TEXT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_CARD_TEXT_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
