extends SceneTree

## R94.1 P2：中文斷行（體驗試玩：「約 8／分鐘」手 003、「打一圈／。」橫 002、「1.5/／秒」橫 012、「契約券 20／張」手 043、
## 「傳說金光降臨！★（10／連抽）」手 053、「◆ 史詩紫光覺醒！／◆（星紋召喚）」手 105）。
## 規則：數字和後面的量詞不拆、句號逗號等標點不放在行首；抽卡標題的裝飾符號跟著標題、括號說明整段放一行。
## 1. text_fit.gd 的自量斷行：這幾句在 160～420 px 每 2 px 的寬度（遊戲裡這幾句最窄的地方是 320 寬手機的
##    抽卡標題，約 190 px）、12～20px 字級都不出現上面幾種斷法（括號說明整段一行由 2c 的實際標題檢查）。
## 2. 實際畫面：提示卡內文、升級卡副資訊（連動）、抽卡與寵物揭曉標題都改用自量斷行（不交給網頁版沒有中文斷詞的引擎），
##    在手機直拿、橫拿的實際寬度下每一行都放得下、也沒有上面幾種斷法。
## 舊寫法（679ee30）：數字和量詞之間的空白可以斷；提示卡、升級卡副資訊、抽卡標題交給引擎自動換行。

const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const GUIDE_PATH := "res://scripts/ui/first_run_guide.gd"
const REVEAL_PATH := "res://scripts/ui/gacha_reveal_overlay.gd"
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const NO_START := "。，、！？：；）」』】"
const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const SENTENCES := [
	"撐到最終頭目出現（約 8 分鐘），打倒它就過關。發光的圈能回血、拿金幣。",
	"拖左下搖桿移動，隊友會跟著你。按住「旋斬」打一圈。",
	"連動：「星盾和聲」已成立・圓陣時回復1.5/秒",
	"今天領過了。明天再來領第 2 天：契約券 20 張。",
	"今天可以領第 3 天：契約券 15 張、殘響 40、鍛造核心 2。",
	"★ 傳說金光降臨！ ★（10 連抽）",
	"◆ 史詩紫光覺醒！ ◆（星紋召喚）",
]

var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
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
	if last in "0123456789":
		return true
	return last in "/／%" and t.length() >= 2 and t[t.length() - 2] in "0123456789"


## 這組斷行有沒有壞斷法；回傳第一個壞的地方（空字串＝沒有）。titles：抽卡標題（括號說明要整段一行）。
static func bad_break(text: String, titles: bool = false) -> String:
	var lines := text.split("\n")
	for i in range(lines.size() - 1):
		var a := lines[i].strip_edges()
		var b := lines[i + 1].strip_edges()
		if a == "" or b == "":
			continue
		if NO_START.contains(b[0]):
			return "punctuation starts a line: %s／%s" % [a, b]
		if _number_end(a) and _cjk(b[0]):
			return "a number is split from its measure word: %s／%s" % [a, b]
		if b[0] in "★◆◇" and a.ends_with("！"):
			return "the closing ornament starts a line: %s／%s" % [a, b]
		if titles and a.contains("（") and not a.contains("）"):
			return "the bracketed note is split: %s／%s" % [a, b]
	return ""


func _run() -> void:
	root.get_node("AudioManager").set_muted(true)
	_wrap_widths()
	await _coach_cards()
	await _level_up_secondary()
	await _reveal_titles()
	TUNING.set_device_hints_override_for_tests({})
	_finish()


# 1. 自量斷行在各種寬度與字級都不斷壞
func _wrap_widths() -> void:
	for sentence in SENTENCES:
		var worst := ""
		for size in [12, 14, 16, 18, 20]:
			var width := 160.0
			while width <= 420.0 and worst == "":
				var wrapped := TEXT_FIT.wrap_text(FONT, size, sentence, width)
				var problem := bad_break(wrapped)
				if problem != "":
					worst = "%dpx at %.0f px: %s" % [size, width, problem]
				for line in wrapped.split("\n"):
					if line.length() > 1 and FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width + 0.5 and not line.strip_edges().is_empty():
						# 單一個不能拆的單位比一行還寬時才允許超出（極窄寬度）
						var units := TEXT_FIT.wrap_units(line)
						if units.size() > 1 and worst == "":
							worst = "%dpx at %.0f px: a line is wider than the room (%s)" % [size, width, line]
				width += 2.0
		check(worst == "", "「%s」 wraps without a bad break (%s)" % [sentence, worst])


# 2a. 提示卡內文（直拿 390×844、橫拿 844×390、窄 320×568）
func _coach_cards() -> void:
	for size in [Vector2i(390, 844), Vector2i(320, 568), Vector2i(844, 390)]:
		var view := SubViewport.new()
		view.size = size
		view.disable_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(view)
		var guide_script: GDScript = load(GUIDE_PATH)
		var guide: CanvasLayer = guide_script.new()
		view.add_child(guide)
		await _frames(2)
		guide.call("_build_coach")
		await _frames(1)
		for step in [0, 1]:
			for touch in [true, false]:
				var card: Dictionary = guide_script.coach_card_text(step, touch, 8)
				guide.set("coach_body_source", str(card.body))
				guide.coach_body.text = str(card.body)
				guide.coach_title.text = str(card.title)
				var width := 300.0 if size.x < 400 else 380.0
				if guide.has_method("coach_body_lines"):
					guide.coach_body.text = guide.coach_body_lines(width, 16)
				var label := "coach %d/%s %dx%d" % [step + 1, "touch" if touch else "keys", size.x, size.y]
				check(guide.coach_body.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s: the body is wrapped by the game's own measure, not the web engine" % label)
				var shown := str(guide.coach_body.text)
				check(bad_break(shown) == "", "%s: %s" % [label, bad_break(shown)])
				for line in shown.split("\n"):
					check(FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= width - 0.5, "%s: 「%s」 fits the card" % [label, line])
		view.queue_free()
		await _frames(2)


# 2b. 升級卡副資訊（連動那一行，橫拿 844×390 與直拿 390×844）
func _level_up_secondary() -> void:
	for size in [Vector2i(844, 390), Vector2i(390, 844), Vector2i(1280, 720)]:
		TUNING.set_device_hints_override_for_tests(PHONE if size.x < 1000 else {})
		var view := SubViewport.new()
		view.size = size
		view.disable_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(view)
		var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
		view.add_child(screen)
		await _frames(2)
		screen.show_options([
			{"id": "a", "name": "星環護衛：返刃共振", "description": "迴旋鏢返場可二次命中；每級提高返場傷害與穿透"},
			{"id": "b", "name": "迴響歌者：漸強和聲", "description": "治療量與增傷光環持續時間提升。"},
			{"id": "c", "name": "招募：裂光狙擊手", "description": "長冷卻超遠程狙擊線。"},
		])
		for button in screen.option_buttons:
			var secondary := button.get_node_or_null("CardSecondary") as Label
			if secondary != null:
				secondary.text = "連動：「星盾和聲」已成立・圓陣時回復1.5/秒\n質變階段：0→1／2"
		screen._apply_responsive_layout()
		await _frames(6)
		for index in range(screen.option_buttons.size()):
			var secondary := screen.option_buttons[index].get_node_or_null("CardSecondary") as Label
			var label := "level-up %dx%d card %d" % [size.x, size.y, index + 1]
			check(secondary != null and secondary.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s: the bond line is wrapped by the game's own measure" % label)
			if secondary == null:
				continue
			var shown := str(secondary.text)
			check(shown.contains("1.5/秒") and bad_break(shown) == "", "%s: %s (%s)" % [label, bad_break(shown), shown.replace("\n", "／")])
			var font := secondary.get_theme_font("font")
			var font_size := secondary.get_theme_font_size("font_size")
			for line in shown.split("\n"):
				check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= secondary.size.x + 0.5, "%s: 「%s」 fits the card (%.0f px)" % [label, line, secondary.size.x])
		view.queue_free()
		await _frames(2)


# 2c. 抽卡與寵物揭曉的標題
func _reveal_titles() -> void:
	var cases := [
		["SSR", "10 連抽", "★ 傳說金光降臨！ ★"],
		["SR", "星紋召喚", "◆ 史詩紫光覺醒！ ◆"],
	]
	for size in [Vector2i(390, 844), Vector2i(320, 568)]:
		TUNING.set_device_hints_override_for_tests(PHONE)
		for row in cases:
			var view := SubViewport.new()
			view.size = size
			view.disable_3d = true
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			root.add_child(view)
			var overlay: CanvasLayer = (load(REVEAL_PATH) as GDScript).new()
			overlay.set("_results", [{"rarity": row[0], "name": "測試", "category": "relic"}])
			overlay.set("_note", row[1])
			view.add_child(overlay)
			await _frames(4)
			var headline: Label = overlay.get("_phase_label")
			var label := "%s title %dx%d" % [row[0], size.x, size.y]
			var shown := str(headline.text) if headline != null else ""
			check(headline != null and headline.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s: the title is laid out by the game, not the web engine" % label)
			check(bad_break(shown, true) == "", "%s: %s" % [label, bad_break(shown, true)])
			check(shown.contains(str(row[2])) and shown.contains("（%s）" % str(row[1])), "%s: the headline and its note each stay whole (%s)" % [label, shown.replace("\n", "／")])
			var font_size: int = headline.get_theme_font_size("font_size") if headline != null else 0
			check(font_size >= 14, "%s: the title is at least 14 px (%d)" % [label, font_size])
			if headline != null:
				for line in shown.split("\n"):
					check(headline.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= headline.size.x + 0.5, "%s: 「%s」 fits (%.0f px)" % [label, line, headline.size.x])
			overlay.queue_free()
			view.queue_free()
			await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_LINE_BREAK_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_LINE_BREAK_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
