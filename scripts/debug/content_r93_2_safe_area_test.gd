extends SceneTree

## R93.2 安全區與字級（設備稽核 D1 平板、D2 手機）：
## 每個尺寸都注入假的系統安全區（手機直拿上 59、下 34；手機橫拿左右各 59、下 21；平板上 24、下 20），
## 然後量主要畫面：戰鬥介面、局內暫停、升級三選一、結算、抽卡結果、主選單（含設定、成就、祈願各分頁）。
## 1. 看得到的按鈕都要在安全範圍內（被捲動區裁掉的不算，改量捲動區本身）。
## 2. 戰鬥中的按鈕彼此不重疊；橫拿時捷徑列不在畫面中央（不蓋住隊長）。
## 3. 字級不小於 12px，文字不被截斷、不會一行只放得下一個字。
## 4. R93.4：照網頁版的斷行方式量（網頁版沒有中文斷詞資料，見 _web_lines），每一行都要放得下；
##    商亭每一種商品說明、每一種狀態都要「顯示的字＝原文的字」。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const PHONE_PORTRAIT_SAFE := {"top": 59.0, "bottom": 34.0, "left": 0.0, "right": 0.0}
const PHONE_LANDSCAPE_SAFE := {"top": 0.0, "bottom": 21.0, "left": 59.0, "right": 59.0}
const TABLET_SAFE := {"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0}
const SIZES := [
	Vector2i(375, 667), Vector2i(667, 375), Vector2i(430, 932), Vector2i(932, 430),
	Vector2i(360, 800), Vector2i(800, 360), Vector2i(412, 915), Vector2i(915, 412),
	Vector2i(344, 882), Vector2i(882, 344),
]
const TABLET_SIZES := [
	Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(744, 1133), Vector2i(1133, 744),
	Vector2i(673, 841), Vector2i(841, 673),
]
const MIN_FONT := 12
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const TOKEN := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz()（）×／/.:%+-"
## 商亭說明要量的尺寸（第三次複驗截字的尺寸，加上沒截字的 744×1133 與直拿平板）
const SHOP_SIZES := [
	{"size": Vector2i(375, 667), "tablet": false}, {"size": Vector2i(360, 800), "tablet": false},
	{"size": Vector2i(320, 568), "tablet": false}, {"size": Vector2i(390, 844), "tablet": false},
	{"size": Vector2i(844, 390), "tablet": false}, {"size": Vector2i(667, 375), "tablet": false},
	{"size": Vector2i(1366, 1024), "tablet": true}, {"size": Vector2i(744, 1133), "tablet": true},
	{"size": Vector2i(1024, 1366), "tablet": true},
]
## 每一種商品不能買時顯示的原因
const SHOP_REASONS := {
	"heal_30": "全隊已滿血", "heal_55": "全隊已滿血", "temporary_shield": "沒有存活隊員",
	"random_qualitative": "沒有可套用的質變", "targeted_qualitative": "沒有可指定的質變",
	"squad_damage_boost": "沒有存活隊員", "elite_xp_lure": "下一隻精英已標記",
}

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var only := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(3000.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	only = OS.get_environment("R93_2_DEVICE_FILTER")
	var screens := OS.get_environment("R93_2_SCREEN_FILTER")
	var save_path := "user://r93_2_safe_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	meta.summon_tickets = 30
	var devices := []
	for size in SIZES:
		devices.append({"size": size, "tablet": false})
	for size in TABLET_SIZES:
		devices.append({"size": size, "tablet": true})
	for device in devices:
		var size: Vector2i = device.size
		var name := "%s %dx%d" % ["tablet" if device.tablet else "phone", size.x, size.y]
		if only != "" and not name.contains(only):
			continue
		var portrait := size.y > size.x
		var safe_insets: Dictionary = TABLET_SAFE if device.tablet else (PHONE_PORTRAIT_SAFE if portrait else PHONE_LANDSCAPE_SAFE)
		MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if device.tablet else PHONE)
		MOBILE_TUNING.set_safe_area_override_for_tests(safe_insets)
		var safe := Rect2(Vector2(safe_insets.left, safe_insets.top), Vector2(size) - Vector2(safe_insets.left + safe_insets.right, safe_insets.top + safe_insets.bottom))
		if screens == "" or screens.contains("battle"):
			await _check_battle(name, size, safe)
		if screens == "" or screens.contains("menu"):
			await _check_menu(name, size, safe)
		if screens == "" or screens.contains("overlay"):
			await _check_overlays(name, size, safe)
	for device in SHOP_SIZES:
		var shop_size: Vector2i = device.size
		var shop_name := "%s %dx%d" % ["tablet" if device.tablet else "phone", shop_size.x, shop_size.y]
		if (only != "" and not shop_name.contains(only)) or not (screens == "" or screens.contains("shop")):
			continue
		MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if device.tablet else PHONE)
		MOBILE_TUNING.set_safe_area_override_for_tests(TABLET_SAFE if device.tablet else (PHONE_PORTRAIT_SAFE if shop_size.y > shop_size.x else PHONE_LANDSCAPE_SAFE))
		await _check_shop_texts(shop_name, shop_size)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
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


# ---------- 掃描 ----------

## 走過畫面上看得到的控制項：按鈕要在安全範圍內；字級與截斷照規則量。
func _scan(node: Node, safe: Rect2, label: String, check_safe := true) -> Array[Control]:
	var buttons: Array[Control] = []
	_scan_node(node, safe, label, check_safe, null, buttons)
	return buttons


func _scan_node(node: Node, safe: Rect2, label: String, check_safe: bool, clip: Control, buttons: Array[Control]) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control:
		var control := node as Control
		if control.modulate.a <= 0.05 or control.size.x <= 1.0 or control.size.y <= 1.0:
			return
		var rect := _rect(control)
		var visible_in_clip := clip == null or _rect(clip).grow(1.0).intersects(rect)
		if not visible_in_clip:
			return
		if control is BaseButton:
			buttons.append(control)
			if check_safe:
				var target := rect if clip == null else _rect(clip)
				_check(safe.grow(0.5).encloses(target), "%s: button %s %s is inside the safe area %s" % [label, _name(control), str(target), str(safe)])
		if control is Label or control is Button:
			_check_text(control, label)
		elif control is RichTextLabel and (control as RichTextLabel).get_parsed_text().strip_edges() != "":
			# R93.3：RichTextLabel 原本沒掃到（字級在 normal_font_size）
			var rich_size := float((control as RichTextLabel).get_theme_font_size("normal_font_size")) * (_rect(control).size.y / maxf(1.0, control.size.y))
			_check(rich_size >= float(MIN_FONT) - 0.01, "%s: %s rich text %.1f px is at least %d px" % [label, control.name, rich_size, MIN_FONT])
		if control is ScrollContainer or (control.clip_contents and clip == null):
			if check_safe and control is ScrollContainer:
				_check(safe.grow(0.5).encloses(rect), "%s: scroll area %s %s is inside the safe area" % [label, _name(control), str(rect)])
			clip = control
	for child in node.get_children():
		_scan_node(child, safe, label, check_safe, clip, buttons)


func _name(control: Control) -> String:
	var text := ""
	if control is Button:
		text = (control as Button).text
	elif control is Label:
		text = (control as Label).text
	return "%s「%s」" % [control.name, text.substr(0, 14).replace("\n", " ")]


func _check_text(control: Control, label: String) -> void:
	var text := str(control.get("text"))
	if text.strip_edges() == "":
		return
	var font: Font = control.get_theme_font("font")
	var font_size: int = control.get_theme_font_size("font_size")
	var scale := _rect(control).size.y / maxf(1.0, control.size.y)
	var effective := float(font_size) * scale
	_check(effective >= float(MIN_FONT) - 0.01, "%s: %s font %.1f px is at least %d px" % [label, _name(control), effective, MIN_FONT])
	if font == null:
		return
	var wraps := false
	if control is Label:
		wraps = (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
	elif control is Button:
		wraps = (control as Button).autowrap_mode != TextServer.AUTOWRAP_OFF
	var room_x := control.size.x
	if control is Button:
		room_x = TEXT_FIT.room_for(control as Button)
	if wraps:
		# 換行的字：要放得下兩個字以上（不會一行一個字），換行後的高度放得進框
		var cjk := 0
		for ch in text:
			if ch.unicode_at(0) >= 0x3400:
				cjk += 1
		if cjk >= 2:
			_check(room_x >= float(font_size) * 2.0 - 1.0, "%s: %s is wide enough for two characters per line (%.0f px for %d px text)" % [label, _name(control), room_x, font_size])
		var need := control.get_minimum_size().y
		if control is Label:
			need = (control as Label).get_line_height() * (control as Label).get_line_count()
		_check(need <= control.size.y + 3.0, "%s: %s wrapped text fits (%.0f / %.0f)" % [label, _name(control), need, control.size.y])
		_check_breaks(control, text, font, font_size, room_x, label)
		# R93.4：照網頁版的斷法，每一行也要放得下（放不下的字會超出框被截掉）
		var web_widest := 0.0
		for line in _web_lines(text, font, font_size, room_x, int(control.get("autowrap_mode")), control is Label):
			web_widest = maxf(web_widest, font.get_string_size(line.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		_check(web_widest <= room_x + 2.0, "%s: %s is not cut on the web build (%.0f / %.0f px)" % [label, _name(control), web_widest, room_x])
	else:
		var widest := 0.0
		for line in text.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		_check(widest <= room_x + 2.0, "%s: %s text is not cut (%.0f / %.0f px)" % [label, _name(control), widest, room_x])


## R93.3：換行斷得難看也要抓：
## - 短字（6 個字以內，例如「村莊(7)」）不該換行；
## - 不在英數、數字、括號、×、／ 的中間斷開（「×1／0」「XP」「(7)」）；
## - 不會一行只剩一個中文字（「隨從×0」一字一行）。
## 斷行位置照控制項自己的換行模式，用 TextParagraph 量。
func _check_breaks(control: Control, text: String, font: Font, font_size: int, width: float, label: String) -> void:
	if width <= 1.0:
		return
	var mode: int = control.get("autowrap_mode")
	var para := TextParagraph.new()
	para.add_string(text, font, font_size)
	para.width = width
	var flags := TextServer.BREAK_MANDATORY
	if mode == TextServer.AUTOWRAP_ARBITRARY:
		flags |= TextServer.BREAK_GRAPHEME_BOUND
	elif mode == TextServer.AUTOWRAP_WORD:
		flags |= TextServer.BREAK_WORD_BOUND
	else:
		flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.break_flags = flags
	var lines := para.get_line_count()
	var compact := text.replace(" ", "").replace("\n", "")
	if control is Button and compact.length() <= 6:
		# 字本身分好幾行（例如成就徽章「□」＋名稱）不算
		var designed := text.count("\n") + 1
		_check(lines <= designed, "%s: %s short button text stays on its own lines (%d / %d)" % [label, _name(control), lines, designed])
	var token := TOKEN
	var single_lines := 0
	for i in range(lines):
		var r: Vector2i = para.get_line_range(i)
		var line_text := text.substr(r.x, r.y - r.x).strip_edges()
		var cjk := 0
		for ch in line_text:
			if ch.unicode_at(0) >= 0x3400:
				cjk += 1
		if lines > 1 and line_text.length() == 1 and cjk == 1:
			single_lines += 1
		if i < lines - 1:
			var cut := r.y
			if cut > 0 and cut < text.length():
				var before := text[cut - 1]
				var after := text[cut]
				_check(not (token.contains(before) and token.contains(after)), "%s: %s does not break inside 「%s%s」" % [label, _name(control), before, after])
	# 一字一行：兩行以上只放得下一個字（最後一行剩一個字不算）
	_check(single_lines < 2, "%s: %s keeps more than one character per line (%d single-character lines)" % [label, _name(control), single_lines])


## R93.4：網頁版（和手機版）的斷行方式。這兩種版本沒有帶中文斷詞資料，引擎只認得空白是「詞的邊界」：
## - 照詞換行（聰明）：這一行還沒遇過空白，可以照字斷；遇過空白之後只能在空白斷。
## - 自動斷行後「遇過空白」會歸零，但換行符號不會歸零（按鈕整段字是同一個緩衝）。
##   所以按鈕的前一行有空白（「18 金幣」），下一行的中文長句就整行不換行，超出框的字被截掉。
## - 標籤每一段各自排，段與段之間會歸零（per_paragraph）。
## 跑測試的編輯器版有斷詞資料，直接量量不到這個差別；這裡照引擎的規則自己算，
## 規則已在不帶斷詞資料的匯出範本上逐句核對過。回傳照網頁版斷好的每一行。
func _web_lines(text: String, font: Font, font_size: int, width: float, mode: int, per_paragraph := false) -> PackedStringArray:
	var lines := PackedStringArray()
	if mode == TextServer.AUTOWRAP_OFF:
		return text.split("\n")
	if per_paragraph:
		for paragraph in text.split("\n"):
			lines.append_array(_web_lines(paragraph, font, font_size, width, mode, false))
		return lines
	var line_start := 0
	var last_safe := -1
	var words := 0
	var used := 0.0
	var i := 0
	while i < text.length():
		var ch := text[i]
		var advance := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if width > 0.0 and used + advance > width and last_safe >= 0:
			lines.append(text.substr(line_start, last_safe + 1 - line_start))
			line_start = last_safe + 1
			i = last_safe + 1
			last_safe = -1
			used = 0.0
			words = 0
			continue
		if ch == "\n":
			lines.append(text.substr(line_start, i - line_start))
			line_start = i + 1
			last_safe = -1
			used = 0.0
			i += 1
			continue
		if mode == TextServer.AUTOWRAP_ARBITRARY:
			last_safe = i
		else:
			if ch == " ":
				last_safe = i
				words += 1
			if mode == TextServer.AUTOWRAP_WORD_SMART and words == 0:
				last_safe = i
		used += advance
		i += 1
	if line_start < text.length():
		lines.append(text.substr(line_start))
	return lines


## 網頁版實際看得到的字：照網頁版斷行後，每一行超出寬度的部分看不到。
func _web_shown(text: String, font: Font, font_size: int, width: float, mode: int) -> String:
	var shown := ""
	for raw in _web_lines(text, font, font_size, width, mode):
		var line := raw.strip_edges()
		while line.length() > 0 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width + 2.0:
			line = line.substr(0, line.length() - 1)
		shown += line + "\n"
	return shown


func _no_blank(text: String) -> String:
	return text.replace(" ", "").replace("\n", "").replace(String.chr(0x2060), "")


## 原文裡連在一起的英數（「XP」「+15%」「30」）在畫面上被換行拆開的話，回傳被拆開的兩個字。
func _split_token(source: String, shown: String) -> String:
	var a := _marks(source)
	var b := _marks(shown)
	for k in range(1, mini(a.size(), b.size())):
		if b[k].gap and not a[k].gap and TOKEN.contains(b[k - 1].ch) and TOKEN.contains(b[k].ch):
			return "%s%s" % [b[k - 1].ch, b[k].ch]
	return ""


func _marks(text: String) -> Array:
	var out: Array = []
	var gap := false
	for ch in text:
		if ch == " " or ch == "\n" or ch == String.chr(0x2060):
			gap = gap or ch != String.chr(0x2060)
			continue
		out.append({"ch": ch, "gap": gap})
		gap = false
	return out


# ---------- 商亭說明（R93.4） ----------

## 每一種商品說明、每一種狀態（買得起、金幣不足、不能買的原因、再次點擊購買）：
## 照網頁版的斷法，卡片上看得到的字要和原文一樣多，英數不被拆開，字級不小於 12px，字放得進卡片。
func _check_shop_texts(name: String, size: Vector2i) -> void:
	var view := _view(size)
	var shop: Node = load("res://scripts/ui/rift_shop_screen.gd").new()
	view.add_child(shop)
	await _frames(3)
	var by_id := {}
	for pool_name in gm.SHOP_POOLS:
		for template in gm.SHOP_POOLS[pool_name]:
			var option: Dictionary = template.duplicate(true)
			# 開局 9 分鐘後價格是 1.6 倍（最貴、位數最多）
			option["cost"] = int(ceil(float(option.get("base_cost", 0)) * 1.6))
			option.erase("base_cost")
			by_id[str(option.id)] = option
	var targeted: Dictionary = by_id["targeted_qualitative"].duplicate(true)
	targeted["name"] = "定向改裝：星環飛刀增幅"
	targeted["description"] = "直接取得這張質變升級。"
	# 一次三張（和遊戲裡一樣：補給、強化、賭運各一張）
	var groups := [
		[by_id["heal_30"], by_id["random_qualitative"], by_id["refresh_shop"]],
		[by_id["heal_55"], by_id["targeted_qualitative"], by_id["elite_xp_lure"]],
		[by_id["temporary_shield"], targeted, by_id["elite_xp_lure"]],
		[by_id["heal_30"], by_id["squad_damage_boost"], by_id["refresh_shop"]],
	]
	var old_gold: int = gm.gold
	for group_index in range(groups.size()):
		for state in ["ok", "poor", "blocked"]:
			var options: Array = []
			for template in groups[group_index]:
				var option: Dictionary = template.duplicate(true)
				option["enabled"] = state != "blocked"
				if state == "blocked" and SHOP_REASONS.has(str(option.id)):
					option["disabled_reason"] = SHOP_REASONS[str(option.id)]
				options.append(option)
			gm.gold = 0 if state == "poor" else 999
			shop.show_options(options)
			await _frames(4)
			var label := "%s shop text %d %s" % [name, group_index, state]
			_check(shop.option_buttons.size() == options.size(), "%s: every card is built" % label)
			for index in range(shop.option_buttons.size()):
				_check_shop_card(shop, shop.option_buttons[index], shop._option_text(options[index], gm.gold), label)
			if state != "ok":
				continue
			# 點第一下只顯示「再次點擊購買」，這個狀態多兩行，也要完整顯示
			for index in range(shop.option_buttons.size()):
				var button: Button = shop.option_buttons[index]
				button.pressed.emit()
				await _frames(2)
				_check(shop.pending_mobile_purchase_button == button, "%s: the first tap asks to confirm (%s)" % [label, _name(button)])
				_check_shop_card(shop, button, "再次點擊購買\n\n" + shop._option_text(options[index], gm.gold), label + " confirm")
			shop._reset_pending_mobile_purchase()
			await _frames(2)
			for index in range(shop.option_buttons.size()):
				_check_shop_card(shop, shop.option_buttons[index], shop._option_text(options[index], gm.gold), label + " after confirm")
	gm.gold = old_gold
	view.queue_free()
	await _frames(2)


func _check_shop_card(shop: Node, button: Button, source: String, label: String) -> void:
	var font: Font = button.get_theme_font("font")
	var font_size: int = button.get_theme_font_size("font_size")
	var room := TEXT_FIT.room_for(button)
	var shown := _web_shown(button.text, font, font_size, room, button.autowrap_mode)
	var want := _no_blank(source)
	var got := _no_blank(shown)
	_check(got == want, "%s: %s shows every character (%d / %d shown: 「%s」)" % [label, _name(button), got.length(), want.length(), shown.strip_edges().replace("\n", "｜")])
	var split := _split_token(source, shown)
	_check(split == "", "%s: %s does not break inside 「%s」" % [label, _name(button), split])
	var scale := _rect(button).size.y / maxf(1.0, button.size.y)
	_check(float(font_size) * scale >= float(MIN_FONT) - 0.01, "%s: %s font %.1f px is at least %d px" % [label, _name(button), float(font_size) * scale, MIN_FONT])
	_check(button.get_minimum_size().y <= button.size.y + 0.5, "%s: %s text fits the card height (%.0f / %.0f)" % [label, _name(button), button.get_minimum_size().y, button.size.y])
	var card := _rect(button)
	var area := _rect(shop.card_scroll).grow(1.0)
	_check(card.position.x >= area.position.x and card.end.x <= area.end.x, "%s: %s card %s is inside the list %s" % [label, _name(button), str(card), str(area)])


func _check_no_overlap(buttons: Array[Control], label: String) -> void:
	for i in range(buttons.size()):
		for j in range(i + 1, buttons.size()):
			var a := _rect(buttons[i]).grow(-1.0)
			var b := _rect(buttons[j]).grow(-1.0)
			if a.encloses(b) or b.encloses(a):
				continue
			_check(not a.intersects(b), "%s: %s and %s do not overlap" % [label, _name(buttons[i]), _name(buttons[j])])


# ---------- 戰鬥、暫停、升級、結算 ----------

func _check_battle(name: String, size: Vector2i, safe: Rect2) -> void:
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93206
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := _view(size)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(12)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	hud._apply_responsive_layout()
	await _frames(6)
	var label := "%s battle" % name
	var buttons := _scan(hud.root, safe, label)
	_check(buttons.size() >= 6, "%s: the battle shows its buttons (%d)" % [label, buttons.size()])
	_check_no_overlap(buttons, label)
	for panel_name in ["hud_panel", "score_panel"]:
		var panel: Control = hud.get(panel_name)
		if panel != null and panel.is_visible_in_tree():
			_check(safe.grow(0.5).encloses(_rect(panel)), "%s: %s %s is inside the safe area" % [label, panel_name, str(_rect(panel))])
	var minimap := hud.find_child("*Minimap*", true, false) as Control
	if minimap != null and minimap.is_visible_in_tree():
		_check(safe.grow(0.5).encloses(_rect(minimap)), "%s: the minimap %s is inside the safe area" % [label, str(_rect(minimap))])
	var joystick: Control = hud.virtual_joystick
	if joystick != null and joystick.is_visible_in_tree():
		_check(safe.grow(0.5).encloses(_rect(joystick)), "%s: the joystick %s is inside the safe area" % [label, str(_rect(joystick))])
	_check_panels(hud, buttons, size, label)
	# 轉方向後馬上量一次（任務列在轉向後頭 1.5 秒曾蓋住暫停鍵）
	var turned := Vector2i(size.y, size.x)
	var tablet_device := MOBILE_TUNING.use_tablet_ui(Vector2(size))
	MOBILE_TUNING.set_safe_area_override_for_tests(TABLET_SAFE if tablet_device else (PHONE_PORTRAIT_SAFE if turned.y > turned.x else PHONE_LANDSCAPE_SAFE))
	view.size = turned
	await _frames(3)
	_check_panels(hud, _scan(hud.root, Rect2(Vector2.ZERO, Vector2(turned)), "%s battle turned" % name, false), turned, "%s battle right after turning" % name)
	MOBILE_TUNING.set_safe_area_override_for_tests(TABLET_SAFE if tablet_device else (PHONE_PORTRAIT_SAFE if size.y > size.x else PHONE_LANDSCAPE_SAFE))
	view.size = size
	await _frames(6)
	if size.x > size.y:
		# 橫拿：捷徑列不在畫面中央（中間 40% 寬、上下 25%～85% 是隊長活動的區域）
		var center := Rect2(Vector2(size.x * 0.3, size.y * 0.25), Vector2(size.x * 0.4, size.y * 0.6))
		for button in [hud.hud_village_button, hud.hud_gacha_button, hud.hud_ad_button, hud.battle_journal.button]:
			if button != null and (button as Control).is_visible_in_tree():
				_check(not _rect(button).intersects(center), "%s: shortcut %s stays out of the middle of the battlefield" % [label, _name(button)])

	# 「選單」鍵（手機橫拿）：補給或抽卡有可領的東西時亮小紅點
	if hud.shortcut_menu_button.is_visible_in_tree():
		var dot := hud.shortcut_menu_button.get_node_or_null("MenuDot") as Control
		var has_reward: bool = meta.remaining_ad_rewards_today() > 0
		_check(dot != null and dot.visible == has_reward, "%s battle: the 選單 red dot shows exactly when supply or gacha has rewards (%s)" % [name, str(has_reward)])

	# 暫停
	gm.set_manual_pause(true)
	await _frames(6)
	_scan(hud.pause_overlay, safe, "%s pause" % name)
	if MOBILE_TUNING.use_tablet_ui(Vector2(size)) and size.y > size.x:
		_check(hud.pause_overlay.size.y <= 820.0 and hud.pause_overlay.size.x <= 620.0, "%s pause: the tablet portrait pause frame keeps a maximum size (%s)" % [name, str(hud.pause_overlay.size)])
	for tab in [hud.pause_settings_tab_button, hud.pause_achievements_tab_button, hud.pause_run_tab_button, hud.pause_village_tab_button]:
		tab.pressed.emit()
		await _frames(3)
		_scan(hud.pause_overlay, safe, "%s pause %s" % [name, (tab as Button).text])
	# R93.3：暫停「村莊」頁的四個子分頁都量（原本只量預設的村莊站，抽卡站的單抽／十連鈕、出戰列沒掃到）
	hud.pause_village_tab_button.pressed.emit()
	await _frames(3)
	for station in ["village", "portal", "altar", "honor"]:
		hud.pause_village_board.set_tab(station)
		hud.pause_village_board.refresh()
		await _frames(4)
		_scan(hud.pause_overlay, safe, "%s pause village %s" % [name, station])
	hud.pause_settings_tab_button.pressed.emit()
	gm.set_manual_pause(false)
	await _frames(3)

	# 升級三選一（沿用這一局的升級畫面）
	var level_up: Node = arena.get_node("LevelUpScreen")
	level_up.show_options([
		{"id": "r93_2_a", "name": "裂隙隊長：星環飛刀增幅", "description": "x"},
		{"id": "r93_2_b", "name": "裂隙隊長：磁暴回收", "description": "y"},
		{"id": "r93_2_c", "name": "裂弧斥候：獵隙導引", "description": "z"},
	])
	await _frames(6)
	_scan(level_up.root, safe, "%s level-up" % name)
	# 三張卡一次看得到；畫面太小放不下時，卡片要把拖動交給捲動區（手指移動過不算點選），而且從頂端開始
	var all_visible := true
	for card in level_up.option_buttons:
		all_visible = all_visible and _rect(level_up.card_scroll).grow(1.0).encloses(_rect(card))
	if not all_visible:
		for card in level_up.option_buttons:
			_check(card.mouse_filter == Control.MOUSE_FILTER_PASS and card.has_meta("r93_2_drag_start"), "%s level-up: cards that need scrolling pass the swipe to the list (%s)" % [name, _name(card)])
		_check(level_up.card_scroll.scroll_vertical == 0, "%s level-up: the card list starts at the top" % name)
	level_up.hide_screen()

	# 裂隙商亭（標題曾壓到金幣數字、說明被切）
	var shop: Node = arena.get_node("RiftShopScreen")
	shop.show_options(gm._build_shop_options())
	await _frames(6)
	_scan(shop.root, safe, "%s rift shop" % name)
	var shop_title: Label = shop.title_label
	var shop_gold: Label = shop.gold_label
	if shop_title != null and shop_gold != null and shop_title.is_visible_in_tree() and shop_gold.is_visible_in_tree():
		var title_box := _rect(shop_title)
		var title_w := shop_title.get_theme_font("font").get_string_size(shop_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shop_title.get_theme_font_size("font_size")).x
		var title_text := Rect2(title_box.position.x + (title_box.size.x - title_w) * 0.5, title_box.position.y, title_w, title_box.size.y)
		var gold_w := shop_gold.get_theme_font("font").get_string_size(shop_gold.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shop_gold.get_theme_font_size("font_size")).x
		var gold_box := _rect(shop_gold)
		var gold_x := gold_box.position.x
		if shop_gold.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			gold_x = gold_box.end.x - gold_w
		elif shop_gold.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			gold_x = gold_box.position.x + (gold_box.size.x - gold_w) * 0.5
		_check(not title_text.intersects(Rect2(gold_x, gold_box.position.y, gold_w, gold_box.size.y)), "%s rift shop: the title %s does not cover the gold %s" % [name, str(title_text), str(gold_box)])
	_check(_rect(shop.panel).grow(0.5).encloses(_rect(shop.skip_button)), "%s rift shop: 離開 %s stays inside the panel %s" % [name, str(_rect(shop.skip_button)), str(_rect(shop.panel))])
	shop.root.visible = false
	await _frames(2)

	# 星紋召喚
	if is_instance_valid(gm.summon_director) and is_instance_valid(gm.summon_screen):
		gm.summon_screen.show_shop(gm.summon_director)
		await _frames(6)
		_scan(gm.summon_screen.root, safe, "%s summon shop" % name)
		gm.summon_screen.hide_shop()
		await _frames(2)

	# 結算（戰敗）
	var leader: Node = gm.player
	if leader != null and is_instance_valid(leader):
		leader.current_hp = 0.0
		leader._die()
		var waited := 0
		while not gm.is_game_over and waited < 400:
			await process_frame
			waited += 1
		await _frames(4)
		var screen: Node = arena.get_node("GameOverScreen")
		_check(screen.root.visible, "%s: the defeat result appears" % name)
		_scan(screen.root, safe, "%s result" % name)
		# 最下面一排讓開面板四角的角飾（48px）
		var panel_rect := _rect(screen.panel)
		var bottom_row: Array = [screen.main_menu_button, screen.controls.primary, screen.copy_seed_button]
		if size.x > size.y and screen.ad_promo_button.is_visible_in_tree():
			bottom_row.append(screen.ad_promo_button)
		for button in bottom_row:
			var r := _rect(button)
			_check(r.position.x >= panel_rect.position.x + 47.0 and r.end.x <= panel_rect.end.x - 47.0, "%s result: bottom-row %s stays off the frame corners" % [name, _name(button)])
	paused = false
	gm.game_running = false
	view.queue_free()
	await _frames(2)


## 戰鬥介面的資訊框（血量、擊殺金幣、任務列、連斬、小地圖）不互相重疊、不壓到按鈕、離畫面邊至少 4px。
func _check_panels(hud: Node, buttons: Array[Control], size: Vector2i, label: String) -> void:
	var panels: Array[Control] = []
	for panel_name in ["hud_panel", "score_panel", "tactical_hint"]:
		var panel: Control = hud.get(panel_name)
		if panel != null and panel.is_visible_in_tree():
			panels.append(panel)
	for extra in ["CombatReadout", "LoopMinimap"]:
		var node := hud.root.find_child(extra, true, false) as Control
		if node != null and node.is_visible_in_tree():
			panels.append(node)
	var screen := Rect2(Vector2(4, 4), Vector2(size) - Vector2(8, 8))
	for i in range(panels.size()):
		var a := _rect(panels[i])
		_check(screen.encloses(a), "%s: %s %s keeps 4 px from the screen edge" % [label, panels[i].name, str(a)])
		for j in range(i + 1, panels.size()):
			_check(not a.grow(-1.0).intersects(_rect(panels[j]).grow(-1.0)), "%s: %s %s and %s %s do not overlap" % [label, panels[i].name, str(a), panels[j].name, str(_rect(panels[j]))])
		for button in buttons:
			if button.is_ancestor_of(panels[i]) or panels[i].is_ancestor_of(button):
				continue
			_check(not a.grow(-1.0).intersects(_rect(button).grow(-1.0)), "%s: %s does not cover %s" % [label, panels[i].name, _name(button)])


# ---------- 主選單 ----------

func _check_menu(name: String, size: Vector2i, safe: Rect2) -> void:
	paused = false
	# 有「繼續進度」時主選單多一排（短的橫拿螢幕最下排原本會被切掉）
	meta.saved_run_snapshot = {"level": 3, "stage_id": "moon", "kills": 120}
	var resume_view := _view(size)
	var resume_menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	resume_view.add_child(resume_menu)
	await _frames(8)
	if resume_menu.get("mobile_home") != null and resume_menu.mobile_home.visible:
		var start_btn: Button = resume_menu.mobile_home.buttons.get("start") as Button
		_check(start_btn != null and start_btn.is_visible_in_tree() and start_btn.text.contains("繼續"), "%s menu: the continue button shows with a saved run" % name)
	else:
		_check(resume_menu.continue_run_button.is_visible_in_tree(), "%s menu: the continue button shows with a saved run" % name)
	_scan(resume_menu, safe, "%s menu with saved run" % name)
	resume_view.queue_free()
	meta.saved_run_snapshot = {}
	await _frames(2)
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	_scan(menu, safe, "%s menu" % name)
	# 版本字不貼著按鈕（至少 8px）
	var version: Label = menu.version_label
	if version != null and version.is_visible_in_tree():
		var vbox := _rect(version)
		var vw := version.get_theme_font("font").get_string_size(version.text, HORIZONTAL_ALIGNMENT_LEFT, -1, version.get_theme_font_size("font_size")).x
		var vx := vbox.end.x - vw if version.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else vbox.position.x
		var vtext := Rect2(vx, vbox.position.y, vw, vbox.size.y)
		for button in menu.find_children("*", "BaseButton", true, false):
			if (button as Control).is_visible_in_tree():
				_check(not _rect(button).grow(8.0).intersects(vtext), "%s menu: the version text stays 8 px away from %s" % [name, _name(button)])
	for panel_id in ["settings", "achievements", "realm"]:
		menu._show_panel(panel_id)
		await _frames(4)
		_scan(menu, safe, "%s menu %s" % [name, panel_id])
		if panel_id == "realm" and menu.realm_board != null:
			for tab in ["gacha", "altar", "dungeon", "portal", "village"]:
				menu.realm_board.set_tab(tab)
				await _frames(4)
				_scan(menu, safe, "%s menu realm %s" % [name, tab])
		menu._close_side_panel()
		await _frames(2)
	view.queue_free()
	await _frames(2)


# ---------- 抽卡結果、村莊 ----------

func _check_overlays(name: String, size: Vector2i, safe: Rect2) -> void:
	var view := _view(size)
	var results := []
	for i in range(10):
		results.append({"rarity": ["N", "R", "SR", "SSR"][i % 4], "category_label": "小廢物寵物", "name": "第 %d 張" % (i + 1), "is_new": true, "category": "relic", "id": "r93_2_card_%d" % i})
	var gacha: CanvasLayer = load("res://scripts/ui/gacha_reveal_overlay.gd").new()
	gacha.set("_results", results)
	gacha.set("_note", "10 連抽")
	view.add_child(gacha)
	await _frames(3)
	gacha._finish_reveal()
	await _frames(4)
	_scan(gacha._root_ctrl, safe, "%s gacha 10-pull" % name)
	_check(safe.grow(0.5).encloses(_rect(gacha._action_btn)), "%s gacha 10-pull: 收下全部 %s is inside the safe area" % [name, str(_rect(gacha._action_btn))])
	var scroll: ScrollContainer = gacha._cards_scroll
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(2)
	var last: Control = gacha._card_nodes[gacha._card_nodes.size() - 1]
	_check(_rect(scroll).grow(1.0).encloses(_rect(last)), "%s gacha 10-pull: the 10th card can be scrolled into view" % name)
	gacha.queue_free()
	await _frames(2)

	# 村莊（橫向卷軸）與 NPC 對話框
	var village: CanvasLayer = load("res://scripts/ui/village_sidescroll_overlay.gd").new()
	village.name = "VillageSideScrollOverlay"
	view.add_child(village)
	await _frames(4)
	_scan(village, safe, "%s village" % name)
	village.open_npc_dialogue("npc_chief")
	await _frames(4)
	_scan(village, safe, "%s village npc" % name)
	village.queue_free()
	await _frames(2)

	# 主線劇情對話
	var chapters: Array = load("res://scripts/services/story_campaign_catalog.gd").all_chapters()
	if not chapters.is_empty():
		var story: CanvasLayer = load("res://scripts/ui/story_dialogue_overlay.gd").new()
		story._chapter = (chapters[0] as Dictionary).duplicate(true)
		view.add_child(story)
		await _frames(4)
		_scan(story, safe, "%s story" % name)
		story.queue_free()
		await _frames(2)

	# 世界地圖
	var world: Node = load("res://scenes/ui/WorldMap.tscn").instantiate()
	view.add_child(world)
	await _frames(6)
	_scan(world, safe, "%s world map" % name)
	world.queue_free()
	await _frames(2)
	view.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_SAFE_AREA_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_SAFE_AREA_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
