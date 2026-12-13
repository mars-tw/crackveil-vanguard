extends SceneTree

## R94.2 P2 小問題（第三次體驗試玩）：
## 1. 彈出視窗半透明，底下面板的標題和「關閉」鈕透出來疊字（手 056 登入禮、手 062 十連結果）：底色不透明。
## 2. 沒人站在封隙上、陣形又不對時任務列寫「還要站 0 秒」（手 022；橫 010）：改「先換陣形」；
##    陣形對、隊長還沒站上去：「站上去開始計時」；站著的時候照舊「還要站 N 秒」。
## 3. 浮動陣形快選小卡「散快 6秒 回8／楔慢 9秒 回16」（平 024）：改「散兵最快／站6秒・回8血」，字放得下牌子；
##    上面那排會壓到右側按鈕就放下面（手 029、038）；陣形不對時快選牌也登記位置，名牌會讓開（平 012）。
## 4. 任務列術語（橫 030）：「兩翼包抄・預警 1.7 秒」「遠射鎖定落點」「圓陣快6秒回8血」「攻勢後計時」「快封／慢封」改白話
##    （「左右夾擊・1.7 秒後來」「遠處砲擊」「圓陣最快6秒回8血／散兵也行9秒回16血」「打完這波再計時」）。
## 5. 斷行：「射程：680／→ 710」（手 013）、「燼脈聯爆／。」（橫 008）、「・圓陣時傷害+8%」（橫 018）、
##    「『牧長裂約』已／成立」（橫 021）、「星／盾和聲。」（橫 033）、「縫獵／協議。」（平 011）、任務列「需／3」（橫 034）。
##    升級卡的說明（不只副資訊）也改自量斷行。
## 6. 頭目名牌「荊棘狼王」和「40 公尺」疊在一起（橫 034）：橫拿只畫距離時也佔位，名牌讓開。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const NO_START := "。，、！？：；）」』】・"
const CARD_TEXTS := [
	{"text": "數量：3 → 4・穿透：0 → 1・射程：680 → 710", "words": ["680 → 710", "3 → 4", "0 → 1"]},
	{"text": "可招募隊友，使用定點範圍爆炸壓制敵群。與燼焰擲彈兵同場：燼脈聯爆。", "words": ["燼脈聯爆"]},
	{"text": "連動：「牧長裂約」已成立・圓陣時傷害+8%（目前）", "words": ["已成立", "牧長裂約"]},
	{"text": "首位輔助隊員，週期治療全隊並提供短暫增傷光環。與星環護衛同場：星盾和聲。", "words": ["星盾和聲"]},
	{"text": "長冷卻超遠程狙擊線，貫穿直線上的高威脅目標。與虛空織網者同場：縫獵協議。", "words": ["縫獵協議"]},
	{"text": "放置減速力場網，拖住敵群並製造隊伍輸出窗口。與裂光狙擊手同場：縫獵協議。", "words": ["縫獵協議"]},
]
const JARGON := ["預警", "兩翼包抄", "遠射鎖定落點", "重盾正面推進", "攻勢後計時", "快封", "慢封"]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	await _opaque_popups()
	_line_breaks()
	_bar_break()
	await _seal_words()
	await _plate_reserve()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_2_SMALL_FIXES_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


# 1. 彈出視窗不透明
func _opaque_popups() -> void:
	var reveal: GDScript = load("res://scripts/ui/gacha_reveal_overlay.gd")
	var results := [{"id": "x", "name": "測試", "rarity": "SR", "category": "relic"}]
	var overlay: CanvasLayer = reveal.present(self, results, "")
	await _frames(3)
	var alphas := []
	if overlay != null:
		var root_ctrl: Node = overlay.get_node_or_null("RevealRoot")
		if root_ctrl != null:
			for child in root_ctrl.get_children():
				if child is ColorRect and (child as ColorRect).anchor_right >= 1.0:
					alphas.append(snappedf((child as ColorRect).color.a, 0.001))
					break
		var veil := overlay.find_child("PetRevealVeil", true, false) as ColorRect
		if veil != null:
			alphas.append(snappedf(veil.color.a, 0.001))
		overlay.queue_free()
	evidence["popup_alpha"] = alphas
	check(not alphas.is_empty() and alphas.all(func(a: float) -> bool: return a >= 0.999), "the reveal popup's backdrop is opaque, nothing shows through (%s)" % str(alphas))
	await _frames(2)


static func _bad(lines: PackedStringArray, words: Array) -> String:
	for i in range(lines.size()):
		var line := lines[i].strip_edges()
		if line == "":
			continue
		if NO_START.contains(line[0]):
			return "line starts with punctuation: %s" % line
		if line.begins_with("→"):
			return "line starts with an arrow: %s" % line
	var joined := "\n".join(lines)
	for word in words:
		if not joined.contains(word):
			return "%s is split" % word
	return ""


# 5. 斷行
func _line_breaks() -> void:
	var worst := {}
	for row in CARD_TEXTS:
		var bad := ""
		# 遊戲裡這些字一行至少放得下 10 個字（升級卡說明與副資訊）；從那個寬度量到 420px。
		for size in [12, 14, 16, 18]:
			var width := maxf(150.0, float(size) * 10.0)
			while width <= 420.0:
				var wrapped := TEXT_FIT.wrap_text(FONT, size, str(row.text), width)
				var problem := _bad(wrapped.split("\n"), row.words)
				if problem != "" and bad == "":
					bad = "%dpx %.0fpx: %s (%s)" % [size, width, problem, wrapped.replace("\n", "／")]
				width += 2.0
		worst[str(row.text)] = bad
		check(bad == "", "card text wraps without bad breaks: %s" % bad)
	evidence["card_breaks"] = worst


func _bar_break() -> void:
	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	var line := "最終頭目 5:05 後・封隙 0/3｜隊員傷害 ×2.0｜第 1 道・封隙上 0 人・需 3"
	var shown := []
	var ok := true
	var room := 300.0
	while room <= 560.0:
		var wrapped: String = hud_script.wrap_bar_text(line, FONT, room)
		for part in wrapped.split("\n"):
			if part.strip_edges() in ["3", "需 3", "需"]:
				ok = false
				shown.append(wrapped.replace("\n", "／"))
		room += 10.0
	evidence["bar_break"] = shown.slice(0, 3)
	check(ok, "the top bar never leaves 需 3 alone on a line (%s)" % str(shown.slice(0, 2)))


func _open(size: Vector2i) -> Dictionary:
	meta.debug_use_save_path("user://r94_2_small_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_small_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	var hints := PHONE.duplicate()
	hints["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94261
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x)))
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


# 2 + 3 + 4：封隙的字
func _seal_words() -> void:
	var ctx := await _open(Vector2i(390, 844))
	var relay: Node = ctx.relay
	var pressure: Node = relay.pressure
	var words := {}
	# 2. 沒人站、陣形不對（兩翼包抄要圓陣或散兵，拿楔形）
	relay.step = 1
	pressure.configure(relay.anchor, 1)
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) + 0.5
	gm.player.global_position = relay.anchor + Vector2(0, 400)
	gm.squad_manager.formation_cooldown = 0.0
	gm.squad_manager.set_formation("wedge", true)
	await _frames(3)
	var wrong_line: String = relay.lesson_seal_line()
	gm.squad_manager.formation_cooldown = 0.0
	gm.squad_manager.set_formation("ring", true)
	await _frames(3)
	var right_line: String = relay.lesson_seal_line()
	words["lesson_wrong"] = wrong_line
	words["lesson_right_off_seal"] = right_line
	check(not wrong_line.contains("還要站 0 秒") and wrong_line.contains("先換陣形"), "nobody on the seal with the wrong formation: no 「還要站 0 秒」 (%s)" % wrong_line)
	check(right_line.contains("站上去開始計時"), "right formation, captain not on the seal yet: 「站上去開始計時」 (%s)" % right_line)
	# 4. 任務列術語
	var statuses := []
	for kind in ["front", "pincer", "artillery"]:
		pressure.kind = kind
		pressure.started = true
		for phase in ["warning", "active", "recovery"]:
			pressure.phase = phase
			statuses.append(str(pressure.status_text()))
	words["status"] = statuses
	var jargon_hits := []
	for text in statuses:
		for word in JARGON:
			if str(text).contains(word):
				jargon_hits.append(text)
	check(jargon_hits.is_empty(), "the bar's wave status reads plainly (%s)" % str(jargon_hits))
	pressure.kind = "pincer"
	var compare: String = relay.compare_text("pincer")
	words["compare"] = compare
	var abbreviated := false
	for name in ["楔形", "圓陣", "散兵"]:
		abbreviated = abbreviated or compare.contains(name + "快") or compare.contains(name + "慢")
	check(compare.contains("最快") and compare.contains("也行") and not abbreviated, "the formation comparison reads plainly (%s)" % compare)
	var plate_source := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	check(not plate_source.contains("\"%d 人・攻勢後計時\"") and not plate_source.contains("(\"・慢封\" if") and not plate_source.contains("(\"快封 %d 秒\" % GameManager.STARTING_BUILD"), "the seal plate and the bar no longer say 攻勢後計時／快封／慢封")
	# 3. 快選小卡
	var detail: String = pressure.pace_detail("front", "wedge")
	words["pace_detail"] = detail
	check(detail.begins_with("站") and detail.contains("秒・回") and detail.ends_with("血"), "the quick-pick tag reads 站N秒・回N血 (%s)" % detail)
	var widest := 0.0
	for pair in [["front", "wedge"], ["front", "ring"], ["pincer", "ring"], ["pincer", "scatter"], ["artillery", "scatter"], ["artillery", "wedge"]]:
		widest = maxf(widest, FONT.get_string_size(pressure.pace_detail(pair[0], pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(pressure.DETAIL_SIZE)).x)
	var title_width := FONT.get_string_size("散兵最快", HORIZONTAL_ALIGNMENT_LEFT, -1, int(pressure.get("TITLE_SIZE") if pressure.get("TITLE_SIZE") != null else 22)).x
	words["tag_fit"] = {"detail": widest, "title": title_width, "tag": float(pressure.TAG_WIDTH)}
	check(widest <= float(pressure.TAG_WIDTH) - 6.0 and title_width <= float(pressure.TAG_WIDTH) - 6.0, "the plain tag words fit the tag (%.0f／%.0f in %.0f)" % [widest, title_width, float(pressure.TAG_WIDTH)])
	var pressure_script: GDScript = pressure.get_script()
	check(pressure_script.has_method("tags_below_for_hud"), "the tags move below when the row above would sit under a HUD button")
	if pressure_script.has_method("tags_below_for_hud"):
		var above := Rect2(300, 400, 200, 50)
		var below := Rect2(300, 530, 200, 50)
		var village := Rect2(460, 380, 80, 44)
		var hud_areas: Array[Rect2] = [village]
		check(bool(pressure_script.tags_below_for_hud(above, below, hud_areas)), "a tag row under 村莊 goes below the badges")
		var none: Array[Rect2] = []
		check(not bool(pressure_script.tags_below_for_hud(above, below, none)), "with nothing above, the tags stay above")
	var src := FileAccess.get_file_as_string("res://scripts/services/encounter_pressure.gd")
	check(src.contains("reserved = reserved.merge(tags_area(center, count, tags_below))"), "with the wrong formation the quick-pick tags are reserved too, so elite plates step aside (平 012)")
	evidence["seal_words"] = words
	await _close(ctx)


# 6. 橫拿：只畫距離時也佔位
func _plate_reserve() -> void:
	var ctx := await _open(Vector2i(915, 412))
	var relay: Node = ctx.relay
	relay.step = 0
	gm.elapsed_time = float(relay.OPEN_TIMES[0]) + 1.0
	gm.player.global_position = relay.anchor + Vector2(-900, 0)
	for i in range(8):
		gm.player.global_position = relay.anchor + Vector2(-900, 0)
		await process_frame
	var marks: Dictionary = relay.get("pointer_marks") if relay.get("pointer_marks") != null else {}
	var box: Rect2 = marks.get("text_box", Rect2())
	var reserved := false
	if box.has_area():
		var screen: Rect2 = (relay.get_viewport().get_canvas_transform() * relay.get_global_transform()) * box
		var enemy_script = load("res://scripts/enemies/enemy.gd")
		var registry: Dictionary = enemy_script._reserved_by_owner
		var entry: Dictionary = registry.get(relay.get_instance_id(), {})
		for rect in entry.get("rects", []):
			if (rect as Rect2).grow(1.0).encloses(screen):
				reserved = true
	evidence["pointer"] = {"text": str(marks.get("text", "")), "box": str(box), "reserved": reserved}
	check(box.has_area(), "landscape fixture shows the seal pointer with its distance (%s)" % str(marks.get("text", "")))
	check(reserved, "the distance words beside the pointer are reserved, so a boss plate steps aside (%s)" % str(box))
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_SMALL_FIXES_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_SMALL_FIXES_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
