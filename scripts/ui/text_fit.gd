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
