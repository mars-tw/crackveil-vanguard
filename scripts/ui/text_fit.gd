extends RefCounted

## R93.2：字級不小於 12px、字不被截斷（設備稽核 D2：抽卡子分頁約 8px、單抽與十連鈕約 9px、主線子分頁被截、
## 窄手機的暫停分頁只剩一個字）。排版完成後對整個畫面跑一次：
## - 小於 12px 的字先拉回 12px；
## - 按鈕字放不下時先縮小字級（不低於 12px），還放不下就改成換行並把按鈕加高；
## - 不會把原本放得下的字放大。

const MIN_FONT := 12


static func room_for(button: Button) -> float:
	var room := button.size.x
	var style := button.get_theme_stylebox("normal")
	if style != null:
		room -= style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
	if button.icon != null:
		var icon_width := float(button.icon.get_width())
		if button.expand_icon:
			var vertical := (style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM)) if style != null else 0.0
			icon_width = minf(icon_width, maxf(0.0, button.size.y - vertical))
		room -= icon_width + float(button.get_theme_constant("h_separation"))
	return room


static func text_width(control: Control, text: String, font_size: int) -> float:
	var font := control.get_theme_font("font")
	if font == null:
		return 0.0
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest


## R93.3：數字、英數、百分比兩邊的「／」不要被換行拆開（「Lv.1／30」「+20%／冷卻」「×1／0」）。
## 在這種「／」前後加上不佔寬度的「連字符」（U+2060 WORD JOINER），換行時不會從這裡斷開。
const GLUE_TOKENS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz%+-.×"


static func glue(text: String) -> String:
	if not text.contains("／"):
		return text
	var joiner := String.chr(0x2060)
	var out := ""
	for i in range(text.length()):
		var ch := text[i]
		if ch == "／":
			# 前面是英數／百分比就黏住前面，後面是英數就黏住後面（「+20%／冷卻」不會斷在「%」和「／」之間）
			var glue_before := i > 0 and GLUE_TOKENS.contains(text[i - 1])
			var glue_after := i < text.length() - 1 and GLUE_TOKENS.contains(text[i + 1])
			out += (joiner if glue_before else "") + ch + (joiner if glue_after else "")
		else:
			out += ch
	return out

## R93.4：自己量寬度斷行，不靠引擎的自動換行。
## 網頁版和手機版沒有帶中文斷詞資料，引擎只認得空白是「詞的邊界」；同一顆按鈕裡前面的行出現過空白
## （例如「18 金幣」），後面的中文長行就不會換行，超出卡片的字被截掉（商亭「隨機取得一張可用質變升級。」
## 只剩前半）。這裡照量到的寬度自己插入換行：
## - 英數、數字、百分比、括號連在一起不拆（「XP」「+15%」「(7)」）；
## - 句號、逗號這類標點不放在行首，左括號與上引號不放在行尾；
## - 空白落在斷行處就拿掉。
const WRAP_TOKENS := GLUE_TOKENS + "()（）／/:"
# R94.2（第三次體驗試玩橫 018：「・圓陣時傷害+8%」行首是點）：「・」也不放行首。
# R94.3：升級卡數值之間的「·」（半形間隔號）也不放行首。
const WRAP_NO_START := "。，、！？：；）」』】・·"
const WRAP_NO_END := "（「『【"
# R94.2（手 013：「射程：680／→ 710」）：箭頭和前後的數字黏在一起，不從箭頭斷開。
const ARROWS := "→"
# R94.2（橫 021「『牧長裂約』已／成立」、橫 033「星／盾和聲。」、平 011「縫獵／協議。」）：一行放不下時，
# 寧可在這些字後面斷（標點、引號、間隔號；空白常在數字旁邊，不算），不在一個詞中間斷；斷在這裡的那一行至少要有 STRONG_BREAK_KEEP 寬。
const STRONG_BREAK_AFTER := "，。、！？：；）」』】・｜"
const STRONG_BREAK_KEEP := 0.55
const META_WRAP_SOURCE := "r93_4_wrap_source"


static func line_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## 把一段字拆成「不能再拆的單位」：一個中文字、一串英數、黏著前後字的標點。
## R94.1：數字和後面的量詞不拆（體驗試玩：「約 8／分鐘」「契約券 20／張」「1.5/／秒」「（10／連抽）」）：
## 數字（含後面緊接的「/」「／」「%」）之後的一個空白，和最多 MEASURE_GLUE 個中文字，黏在數字上。
## 標題結尾的裝飾符號（「降臨！ ★」的 ★）跟著前面的驚嘆號，不會自己跑到下一行開頭。
const MEASURE_GLUE := 2
const ORNAMENTS := "★◆◇"
const ORNAMENT_AFTER := "！？。"
static func wrap_units(text: String) -> PackedStringArray:
	var joiner := String.chr(0x2060)
	var units := PackedStringArray()
	var current := ""
	var measure := 0
	for i in range(text.length()):
		var ch := text[i]
		if current == "":
			current = ch
			measure = 0
			continue
		var prev := current[current.length() - 1]
		var stick := (WRAP_TOKENS.contains(prev) and WRAP_TOKENS.contains(ch)) or WRAP_NO_START.contains(ch) or WRAP_NO_END.contains(prev) or ch == joiner or prev == joiner
		# R94.2：箭頭黏住前面（含箭頭前的空白），箭頭後面的空白和數字也黏住。
		var after_arrow := ARROWS.contains(prev) or (prev == " " and current.length() >= 2 and ARROWS.contains(current[current.length() - 2]))
		if ARROWS.contains(ch) or (ch == " " and i + 1 < text.length() and ARROWS.contains(text[i + 1])) or (after_arrow and (ch == " " or WRAP_TOKENS.contains(ch))):
			stick = true
		# R94.3：「3 → 4 · 射程」：空白後面接不放行首的標點（「·」）時，空白和標點一起黏在前面，標點不會落到下一行開頭。
		if ch == " " and i + 1 < text.length() and WRAP_NO_START.contains(text[i + 1]):
			stick = true
		var measure_word := false
		if not stick:
			var next := text[i + 1] if i + 1 < text.length() else ""
			if ch == " " and number_tail(current) and not current.ends_with(" ") and is_cjk(next):
				stick = true
			elif is_cjk(ch) and measure < MEASURE_GLUE and (measure > 0 or number_tail(current)):
				stick = true
				measure_word = true
			elif ch == " " and ORNAMENT_AFTER.contains(prev) and next != "" and ORNAMENTS.contains(next):
				stick = true
			elif ORNAMENTS.contains(ch) and current.ends_with(" ") and current.length() >= 2 and ORNAMENT_AFTER.contains(current[current.length() - 2]):
				stick = true
		if stick:
			current += ch
			measure = measure + 1 if measure_word else (measure if ch == " " else 0)
		else:
			units.append(current)
			current = ch
			measure = 0
	if current != "":
		units.append(current)
	return units


static func is_cjk(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code := ch.unicode_at(0)
	return (code >= 0x4E00 and code <= 0x9FFF) or (code >= 0x3400 and code <= 0x4DBF)


## 字尾是數字（可再接一個空白，或緊接著「/」「／」「%」）。
static func number_tail(text: String) -> bool:
	var t := text.trim_suffix(" ")
	if t == "":
		return false
	var last := t[t.length() - 1]
	if last in "0123456789":
		return true
	return last in "/／%" and t.length() >= 2 and t[t.length() - 2] in "0123456789"


## R94.3（升級卡「數量：2 → 3・穿透：／3 → 4」：名稱和數值被拆開）：pairs 為 true 時，「名稱：數值」「名稱 數值」
## 整組當成一個單位，只在分隔號、標點後面斷。名稱往前找到分隔號、標點、另一個冒號或行首為止，最多 PAIR_NAME_MAX 個字；
## 數值是數字、正負號開頭的那一串（含箭頭與後面的數字、單位）。
const PAIR_NAME_MAX := 6
const PAIR_STOP := "・·｜，、。；！？「」『』（）()／/"
const PAIR_VALUE_START := "0123456789+-×"


static func pair_units(units: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for unit in units:
		if out.is_empty() or unit == "" or not PAIR_VALUE_START.contains(unit[0]):
			out.append(unit)
			continue
		var take := 0
		var name_chars := 0
		var j := out.size() - 1
		while j >= 0:
			var piece: String = out[j]
			var first := take == 0
			if piece == " ":
				# 名稱和數值中間、或名稱裡面（「最大 HP」）的一個空白；前面還要接得到名稱。
				if j == 0:
					break
				take += 1
				j -= 1
				continue
			if piece.ends_with("：") or piece.ends_with(":"):
				if not first:
					break
				var word := piece.substr(0, piece.length() - 1)
				if word == "" or not _pair_word(word):
					break
				name_chars += word.length()
				take += 1
				j -= 1
				continue
			if not _pair_word(piece) or name_chars + piece.length() > PAIR_NAME_MAX:
				break
			name_chars += piece.length()
			take += 1
			j -= 1
		# 往前多拿的空白（前面沒有接到名稱）退回去
		while take > 0 and out[out.size() - take] == " ":
			take -= 1
		if take <= 0 or name_chars <= 0:
			out.append(unit)
			continue
		var merged := ""
		for k in range(out.size() - take, out.size()):
			merged += out[k]
		out.resize(out.size() - take)
		out.append(merged + unit)
	return out


## 名稱的一段：一個中文字，或一串英文字母（「HP」「Lv」）。
static func _pair_word(piece: String) -> bool:
	if piece.length() == 1 and is_cjk(piece):
		return true
	for i in range(piece.length()):
		var ch := piece[i]
		if PAIR_STOP.contains(ch) or not (is_cjk(ch) or (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z")):
			return false
	return piece.length() <= PAIR_NAME_MAX


## 回傳插好換行的字：每一行量起來都不超過 room。原本的換行照留。
## 行數決定後再把每行的長度調勻（最後一行不會只剩一兩個字）。
static func wrap_text(font: Font, font_size: int, text: String, room: float, pairs: bool = false) -> String:
	if font == null or room <= 1.0:
		return text
	var out := PackedStringArray()
	for paragraph in text.split("\n"):
		if paragraph == "" or line_width(font, paragraph, font_size) <= room:
			out.append(paragraph)
			continue
		# R94.2：在標點或引號後面斷（不在詞中間斷）只在不多出一行時才用，卡片、按鈕的高度不變。
		var strong := true
		var lines := _wrap_paragraph(font, font_size, paragraph, room, true, pairs)
		var plain := _wrap_paragraph(font, font_size, paragraph, room, false, pairs)
		if plain.size() < lines.size():
			lines = plain
			strong = false
		var step := maxf(2.0, float(font_size) * 0.5)
		var narrow := room - step
		while lines.size() > 1 and narrow >= room * 0.5:
			var even := _wrap_paragraph(font, font_size, paragraph, narrow, strong, pairs)
			# R94.3：調勻時不接受得照字切開一個單位的寬度（「隊長拾取範／圍：96 → 120」）。
			if even.size() != lines.size() or (pairs and (_forced_split or _colon_split)):
				break
			lines = even
			narrow -= step
		out.append_array(lines)
	return "\n".join(out)


# R94.3：上一次 _wrap_paragraph 有沒有把一個單位照字切開。
static var _forced_split := false
# R94.3：上一次 _wrap_paragraph 有沒有在「名稱：」後面斷開一組數值（一組比一行還寬時才會）。
static var _colon_split := false

static func _wrap_paragraph(font: Font, font_size: int, paragraph: String, room: float, strong: bool = true, pairs: bool = false) -> PackedStringArray:
	_forced_split = false
	_colon_split = false
	var out := PackedStringArray()
	var line := ""
	var units := wrap_units(paragraph)
	if pairs:
		units = pair_units(units)
	for unit in units:
		if line != "" and line_width(font, (line + unit).strip_edges(), font_size) > room:
			# R94.2：斷點落在一個詞中間（前後都是中文字）時，退回這一行裡最後一個標點或引號後面斷。
			var cut := _strong_cut(font, font_size, line, unit, room) if strong else line.length()
			out.append(line.substr(0, cut).strip_edges())
			line = line.substr(cut)
			if line.strip_edges() == "":
				line = ""
		if line == "" and unit.strip_edges() == "":
			continue
		var single := line == ""
		line += unit
		# 單一單位就比一行寬（很長的英數）：只好照字切
		while line.length() > 1 and line_width(font, line, font_size) > room:
			# R94.3：整組「名稱：數值（說明）」一個單位就比一行寬時，先在括號前或冒號後面斷（放得下的最長那一段），數字不拆。
			# 行尾的分隔號（「·」「・」）放不下就省掉：換行本身就分開了兩組。
			var bare := line.strip_edges()
			var no_sep := bare.trim_suffix("·").trim_suffix("・").strip_edges()
			if pairs and single and no_sep != bare and line_width(font, bare, font_size) > room and line_width(font, no_sep, font_size) <= room:
				out.append(no_sep)
				line = ""
				break
			var cut := _pair_cut(font, font_size, line, room) if pairs and single and line_width(font, bare, font_size) > room else -1
			if cut > 0:
				if line[cut - 1] == "：":
					_colon_split = true
				out.append(line.substr(0, cut).strip_edges())
				line = line.substr(cut).strip_edges()
				continue
			var keep := line.length() - 1
			if line_width(font, line.strip_edges(), font_size) > room:
				_forced_split = true
			while keep > 1 and line_width(font, line.substr(0, keep), font_size) > room:
				keep -= 1
			# R94.1：照字切也不把標點留在下一行開頭、不把數字和量詞切開（能退就退一個字）。
			if keep > 1 and (WRAP_NO_START.contains(line[keep]) or (number_tail(line.substr(0, keep)) and is_cjk(line[keep]))):
				keep -= 1
			out.append(line.substr(0, keep))
			line = line.substr(keep)
	if line.strip_edges() != "":
		out.append(line.strip_edges())
	return out


## R94.3：一個「名稱：數值（說明）」單位比一行寬時，可以斷的地方：冒號後面、左括號前面；取放得下的最後一個。
static func _pair_cut(font: Font, font_size: int, line: String, room: float) -> int:
	var best := -1
	for i in range(1, line.length()):
		var good := line[i - 1] == "：" or line[i] == "（" or line[i] == "("
		if good and line_width(font, line.substr(0, i).strip_edges(), font_size) <= room:
			best = i
	return best


## R94.2：line 放不下下一個 unit 時從哪裡斷。line 的最後一個字和 unit 的第一個字都是中文字（斷在詞中間）時，
## 往前找最後一個 STRONG_BREAK_AFTER 的字，斷在它後面（那一行至少 STRONG_BREAK_KEEP 寬）；找不到就照原本整行斷。
static func _strong_cut(font: Font, font_size: int, line: String, unit: String, room: float) -> int:
	var tail := line.strip_edges(false, true)
	var head := unit.strip_edges(true, false)
	if tail == "" or head == "" or not is_cjk(tail[tail.length() - 1]) or not is_cjk(head[0]):
		return line.length()
	for i in range(line.length() - 1, 0, -1):
		if STRONG_BREAK_AFTER.contains(line[i - 1]) and not WRAP_NO_START.contains(line[i]):
			if line_width(font, line.substr(0, i).strip_edges(), font_size) >= room * STRONG_BREAK_KEEP:
				return i
			break
	return line.length()


## 多行按鈕（商亭卡片）：照 box 的寬度自己斷行；行數多到放不進 box 的高度就縮字（最小 12px）。
## 原文記在按鈕上，之後版面或內容變了都從原文重新斷行。回傳最後的字級。
static func wrap_button(button: Button, source: String, box: Vector2, base_size: int, min_size: int = MIN_FONT) -> int:
	if button == null or not is_instance_valid(button):
		return 0
	button.set_meta(META_WRAP_SOURCE, source)
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	# 按鈕的最小寬度不跟著字走（轉方向後舊的行寬不會把卡片撐寬）；每一行都已經量過放得下。
	button.clip_text = true
	var font := button.get_theme_font("font")
	var style := button.get_theme_stylebox("normal")
	var pad := (style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)) if style != null else 8.0
	var room := maxf(1.0, box.x - pad - 2.0)
	var size := maxi(base_size, min_size)
	while true:
		button.add_theme_font_size_override("font_size", size)
		button.text = wrap_text(font, size, source, room)
		if size <= min_size or button.get_minimum_size().y <= box.y:
			break
		size -= 1
	return size


## 按鈕目前顯示的原文（沒有經過 wrap_button 的就是按鈕上的字）。
static func source_text(button: Button) -> String:
	return str(button.get_meta(META_WRAP_SOURCE, button.text))



## 一顆按鈕：縮到放得下（最小 12px）；12px 還放不下就換行並加高。回傳最後的字級。
static func fit_button(button: Button, min_size: int = MIN_FONT) -> int:
	if button == null or not is_instance_valid(button) or button.text.strip_edges() == "" or button.size.x <= 1.0:
		return 0
	var size := maxi(button.get_theme_font_size("font_size"), min_size)
	var room := room_for(button)
	while size > min_size and text_width(button, button.text, size) > room:
		size -= 1
	button.add_theme_font_size_override("font_size", size)
	if text_width(button, button.text, size) > room + 1.0:
		# R93.3：先把左右內距收窄（最少各 4px）再量；短字（例如「村莊(7)」）多半就放得下一行，
		# 不會被拆成「村莊(」「7)」。
		if _trim_side_margins(button):
			room = room_for(button)
			size = maxi(button.get_theme_font_size("font_size"), min_size)
			while size > min_size and text_width(button, button.text, size) > room:
				size -= 1
			button.add_theme_font_size_override("font_size", size)
	if text_width(button, button.text, size) > room + 1.0 and button.autowrap_mode == TextServer.AUTOWRAP_OFF:
		# R93.3：照詞換行（中文照字、英數與括號連在一起），不再照任意字元拆，「×1／0」「XP」不會被拆開。
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.clip_text = false
		var font := button.get_theme_font("font")
		var lines := ceili(text_width(button, button.text, size) / maxf(1.0, room)) + button.text.count("\n")
		var style := button.get_theme_stylebox("normal")
		var pad := (style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM)) if style != null else 8.0
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, font.get_height(size) * lines + pad)
	return size


## 一個標籤：小於 12px 拉回 12px；不換行的標籤放不下時縮字（最小 12px），還放不下就改成換行。
static func fit_label(label: Label, min_size: int = MIN_FONT) -> void:
	if label == null or not is_instance_valid(label) or label.text.strip_edges() == "" or label.size.x <= 1.0:
		return
	var size := maxi(label.get_theme_font_size("font_size"), min_size)
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		while size > min_size and text_width(label, label.text, size) > label.size.x:
			size -= 1
		if text_width(label, label.text, size) > label.size.x + 1.0 and (label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING or label.get_parent() is Container):
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)


## RichTextLabel：一般字級小於 12px 拉回 12px。
static func fit_rich(label: RichTextLabel, min_size: int = MIN_FONT) -> void:
	if label == null or not is_instance_valid(label):
		return
	if label.get_theme_font_size("normal_font_size") < min_size:
		label.add_theme_font_size_override("normal_font_size", min_size)


## 按鈕左右內距收窄到 4px（各狀態的外框都換成複本），有改到就回傳 true。
static func _trim_side_margins(button: Button) -> bool:
	if button.has_meta("r93_3_trimmed"):
		return false
	button.set_meta("r93_3_trimmed", true)
	var changed := false
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state)
		if style == null or (style.get_margin(SIDE_LEFT) <= 4.0 and style.get_margin(SIDE_RIGHT) <= 4.0):
			continue
		var copy := style.duplicate() as StyleBox
		copy.content_margin_left = minf(style.get_margin(SIDE_LEFT), 4.0)
		copy.content_margin_right = minf(style.get_margin(SIDE_RIGHT), 4.0)
		button.add_theme_stylebox_override(state, copy)
		changed = true
	return changed


## 整個畫面跑一次（只看得到的控制項）。
static func fit_tree(root: Node, min_size: int = MIN_FONT) -> void:
	if root == null or not is_instance_valid(root):
		return
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is CanvasItem and not (node as CanvasItem).visible:
			continue
		if node is Button:
			fit_button(node as Button, min_size)
		elif node is Label:
			fit_label(node as Label, min_size)
		elif node is RichTextLabel:
			fit_rich(node as RichTextLabel, min_size)
		for child in node.get_children():
			pending.append(child)
