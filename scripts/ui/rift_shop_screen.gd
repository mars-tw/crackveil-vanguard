extends CanvasLayer

const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const SHOP_ART := {
	"heal_30": "shop_heal_30", "heal_55": "shop_heal_55", "temporary_shield": "shop_shield",
	"random_qualitative": "shop_random", "targeted_qualitative": "shop_targeted", "squad_damage_boost": "shop_overload",
	"refresh_shop": "shop_refresh", "elite_xp_lure": "shop_lure",
	"premium_heal": "shop_heal_55", "premium_damage": "shop_order", "premium_upgrade": "shop_random",
}
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const QA_BRIDGE := preload("res://scripts/services/qa_bridge.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const DRAG_GUARD := preload("res://scripts/ui/drag_guard.gd")

signal purchase_selected(option: Dictionary)

var root: Control
var panel: Panel
var title_label: Label
var gold_label: Label
var card_scroll: ScrollContainer
var card_grid: GridContainer
var skip_button: Button
var gear_button: Button
var gear_page := false
var stock: Array = []
var option_buttons: Array[Button] = []
var pending_mobile_purchase_button: Button = null
var card_box := Vector2.ZERO
var card_font := 15


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	_build_ui()
	if not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)
	if not GameManager.stats_changed.is_connected(_on_stats_changed):
		GameManager.stats_changed.connect(_on_stats_changed)
	root.visible = false


func _build_ui() -> void:
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	panel = Panel.new()
	panel.name = "Panel"
	root.add_child(panel)

	title_label = Label.new()
	title_label.text = "裂隙商亭"
	title_label.anchor_left = 0.0
	title_label.anchor_right = 1.0
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color(0.32, 0.12, 0.04, 0.88))
	title_label.add_theme_constant_override("outline_size", 2)
	panel.add_child(title_label)

	gold_label = Label.new()
	gold_label.anchor_left = 0.0
	gold_label.anchor_right = 1.0
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_label.add_theme_font_size_override("font_size", 18)
	panel.add_child(gold_label)

	card_scroll = ScrollContainer.new()
	card_scroll.name = "CardScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card_scroll.anchor_left = 0.0
	card_scroll.anchor_right = 1.0
	card_scroll.anchor_top = 0.0
	card_scroll.anchor_bottom = 1.0
	panel.add_child(card_scroll)

	card_grid = GridContainer.new()
	card_grid.name = "CardGrid"
	card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_grid.add_theme_constant_override("h_separation", 18)
	card_grid.add_theme_constant_override("v_separation", 14)
	card_scroll.add_child(card_grid)

	skip_button = Button.new()
	skip_button.text = "離開"
	skip_button.pressed.connect(_on_skip_pressed)
	panel.add_child(skip_button)
	gear_button=Button.new()
	gear_button.name="BattleGear"
	gear_button.text="本局裝備"
	gear_button.hide()
	gear_button.pressed.connect(_switch_page)
	panel.add_child(gear_button)
	_apply_responsive_layout()


func show_options(options: Array) -> void:
	stock=options.duplicate(true)
	gear_page=false
	gear_button.visible=not GameManager.battle_gear_options().is_empty()
	_show_stock(stock)


func _switch_page() -> void:
	if not GameManager.waiting_for_shop:return
	gear_page=not gear_page
	_show_stock(GameManager.battle_gear_options() if gear_page else stock)


func _show_stock(options:Array) -> void:
	title_label.text="本局裝備" if gear_page else "裂隙商亭"
	gear_button.text="回商亭" if gear_page else "本局裝備"
	card_scroll.scroll_vertical=0
	for child in card_grid.get_children():
		card_grid.remove_child(child)
		child.queue_free()
	option_buttons.clear()
	pending_mobile_purchase_button = null
	gold_label.text = "金幣 %d" % GameManager.gold

	for option in options:
		var button := Button.new()
		# R93.4：說明自己量寬度斷行（TEXT_FIT.wrap_button），不靠引擎自動換行。R93.3 改回引擎的照詞換行後，
		# 網頁版因為「18 金幣」那行有空白，下面較長的說明整行不換行、超出卡片被截掉。
		_show_option_text(button, _option_text(option, GameManager.gold))
		button.disabled = _option_disabled(option, GameManager.gold)
		button.set_meta("shop_option", option)
		button.add_theme_font_size_override("font_size", 19)
		if int(option.get("premium_tier", 0)) > 0:
			_style_premium(button, int(option.get("premium_tier", 0)))
		# R93.4：卡片在捲動區裡，手指滑動超過 12px 就不算點選（平板原本一滑就買下並關閉商亭）。
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		DRAG_GUARD.watch(button)
		button.pressed.connect(_on_purchase_pressed.bind(option))
		ICONS.corner_art(button, str(SHOP_ART.get(str(option.get("id", "")), "")))
		card_grid.add_child(button)
		option_buttons.append(button)

	_apply_responsive_layout()
	root.visible = true
	call_deferred("_publish_probe")


# R94.3：高階商品卡用金色外框、金色字，一眼分得出比旁邊三張貴、效果也大。內距照原本的卡片，斷行寬度不變。
func _style_premium(button: Button, tier: int) -> void:
	button.set_meta("premium_tier", tier)
	var gold_line := Color("ffd36b") if tier >= 2 else Color("e8b85a")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var base := button.get_theme_stylebox(state)
		var style := StyleBoxFlat.new()
		if base is StyleBoxFlat:
			style = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
		elif base != null:
			style.content_margin_left = base.get_margin(SIDE_LEFT)
			style.content_margin_right = base.get_margin(SIDE_RIGHT)
			style.content_margin_top = base.get_margin(SIDE_TOP)
			style.content_margin_bottom = base.get_margin(SIDE_BOTTOM)
		if state != "focus":
			style.bg_color = Color(0.20, 0.13, 0.04, 0.96) if state != "disabled" else Color(0.12, 0.10, 0.07, 0.90)
		style.border_color = gold_line if state != "disabled" else gold_line.darkened(0.45)
		style.set_border_width_all(3)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("ffe7a8"))
	button.add_theme_color_override("font_hover_color", Color("fff2cc"))
	button.add_theme_color_override("font_disabled_color", Color(0.78, 0.70, 0.52, 0.85))


# R48: read-only QA receipt (web review builds only) so the review bot can
# leave a timed shop instead of stalling the run.
func _publish_probe() -> void:
	if root == null or not is_inside_tree():
		return
	QA_BRIDGE.publish("shop", MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size), {"skip": skip_button}, {"visible": root.visible})


func _on_purchase_pressed(option: Dictionary) -> void:
	var pressed_button := _button_for_option(option)
	if pressed_button != null and DRAG_GUARD.was_dragged(pressed_button):
		return
	# R93.4：平板和手機一樣要點兩次才買（第一次只顯示「再次點擊購買」）；原本只有手機有，平板點一下就扣錢。
	var viewport_size := get_viewport().get_visible_rect().size
	if MOBILE_TUNING.use_mobile_ui(viewport_size) or MOBILE_TUNING.use_tablet_ui(viewport_size):
		if pressed_button != null and pressed_button != pending_mobile_purchase_button:
			_reset_pending_mobile_purchase()
			pending_mobile_purchase_button = pressed_button
			var base_text := TEXT_FIT.source_text(pressed_button)
			pressed_button.set_meta("shop_base_text", base_text)
			_show_option_text(pressed_button, "再次點擊購買\n\n" + base_text)
			return
		_reset_pending_mobile_purchase()
	purchase_selected.emit(option)


## 卡片上的字：記下原文，照卡片目前的寬高斷行、必要時縮字（最小 12px）。
func _show_option_text(button: Button, source: String) -> void:
	if card_box.x <= 1.0 or not button.is_inside_tree():
		# 還沒排版：先放原文，排版時再斷行。最小寬度不跟著字走，長說明不會把捲動區撐寬。
		button.set_meta(TEXT_FIT.META_WRAP_SOURCE, source)
		button.clip_text = true
		button.text = source
		return
	TEXT_FIT.wrap_button(button, source, card_box, card_font)


func _on_skip_pressed() -> void:
	purchase_selected.emit({"id": "skip"})


func hide_screen() -> void:
	if root != null:
		root.visible = false
		_publish_probe()
	_reset_pending_mobile_purchase()


func _button_for_option(option: Dictionary) -> Button:
	for button in option_buttons:
		if button != null and button.get_meta("shop_option", {}) == option:
			return button
	return null


func _reset_pending_mobile_purchase() -> void:
	if pending_mobile_purchase_button != null and is_instance_valid(pending_mobile_purchase_button):
		_show_option_text(pending_mobile_purchase_button, str(pending_mobile_purchase_button.get_meta("shop_base_text", TEXT_FIT.source_text(pending_mobile_purchase_button))))
	pending_mobile_purchase_button = null


func _on_stats_changed(stats: Dictionary) -> void:
	if root == null:
		return
	if not bool(stats.get("waiting_for_shop", false)):
		root.visible = false
		return

	var current_gold := int(stats.get("gold", GameManager.gold))
	if gold_label != null:
		gold_label.text = "金幣 %d" % current_gold
	for button in option_buttons:
		var option: Dictionary = button.get_meta("shop_option", {})
		if button != pending_mobile_purchase_button:
			_show_option_text(button, _option_text(option, current_gold))
		button.disabled = _option_disabled(option, current_gold)


func _apply_responsive_layout() -> void:
	if panel == null:
		return

	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	viewport_size = MOBILE_TUNING.apply_web_canvas_scale(self, viewport_size, root)
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	var compact_landscape := mobile and not portrait
	var outer_margin := 12.0 if mobile else 28.0
	var touch_height := MOBILE_TUNING.touch_target(viewport_size)
	# R93.2：面板放在系統安全區內；邊距取原本的外框留白和安全區的較大值。
	var insets := MOBILE_TUNING.safe_insets(viewport_size)
	var pad_left := maxf(outer_margin, float(insets.left))
	var pad_right := maxf(outer_margin, float(insets.right))
	var pad_top := maxf(outer_margin, float(insets.top))
	var pad_bottom := maxf(outer_margin, float(insets.bottom))
	var inner := viewport_size - Vector2(pad_left + pad_right, pad_top + pad_bottom)
	var panel_width: float = min(inner.x, 900.0 if not portrait else 620.0)
	var panel_height: float = min(viewport_size.y - (outer_margin * 2.0 if mobile else 54.0), 460.0 if not portrait else 620.0)
	panel_height = minf(panel_height, inner.y)
	if mobile and not portrait:
		panel_height = inner.y

	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.position = Vector2(pad_left, pad_top) + Vector2((inner.x - panel_width) * 0.5, (inner.y - panel_height) * 0.5)
	panel.size = Vector2(panel_width, panel_height)

	title_label.offset_top = 12.0 if compact_landscape else 16.0 if mobile else 18.0
	title_label.offset_bottom = title_label.offset_top + (40.0 if compact_landscape else 48.0 if mobile else 36.0)
	title_label.add_theme_font_size_override("font_size", (24 if portrait else 22) if mobile else 30)
	gold_label.offset_top = title_label.offset_bottom
	gold_label.offset_bottom = gold_label.offset_top + (26.0 if compact_landscape else 34.0 if mobile else 24.0)
	gold_label.add_theme_font_size_override("font_size", (15 if portrait else 17) if mobile else 18)

	# R94.3：多了高階商品（四張）時橫拿排成一列四張，不用捲動；直拿照舊兩欄（兩列剛好）。
	var card_columns: int = 2 if portrait else (4 if option_buttons.size() >= 4 else 3)
	if gear_page:card_columns=2 if portrait or panel_width<520 else 3
	card_grid.columns = card_columns
	if card_scroll != null:
		var scroll_left: float = 20.0 if mobile else 26.0
		var scroll_top: float = gold_label.offset_bottom + (12.0 if mobile else 14.0)
		var scroll_bottom: float = touch_height + 30.0 if mobile else 82.0
		card_scroll.anchor_left = 0.0
		card_scroll.anchor_right = 0.0
		card_scroll.anchor_top = 0.0
		card_scroll.anchor_bottom = 0.0
		card_scroll.position = Vector2(scroll_left, scroll_top)
		# R93.2：先把卡片區的最小寬度歸零再設捲動區大小；轉方向後舊的最小寬度會把捲動區卡在橫拿的寬度。
		card_grid.custom_minimum_size = Vector2.ZERO
		for button in option_buttons:
			button.custom_minimum_size = Vector2.ZERO
		card_scroll.size = Vector2(max(1.0, panel_width - scroll_left * 2.0), max(1.0, panel_height - scroll_top - scroll_bottom))
		card_grid.custom_minimum_size = Vector2(max(1.0, card_scroll.size.x), 0.0)

	var side_padding: float = 40.0 if mobile else 52.0
	var card_gap: float = 12.0 if mobile else 18.0
	card_grid.add_theme_constant_override("h_separation", int(card_gap))
	card_grid.add_theme_constant_override("v_separation", int(card_gap))
	var card_width: float = max(130.0 if mobile else 160.0, (panel_width - side_padding - card_gap * float(card_columns - 1)) / float(card_columns))
	var available_card_height: float = card_scroll.size.y if card_scroll != null else panel_height - gold_label.offset_bottom - touch_height - 42.0
	var card_rows: int = int(ceil(float(max(1, option_buttons.size())) / float(card_columns)))
	var row_gap_total: float = card_gap * float(max(0, card_rows - 1))
	var compact_portrait_height: float = floor((available_card_height - row_gap_total) / float(max(1, card_rows)))
	var card_height: float = clamp(compact_portrait_height, 132.0, 172.0) if portrait else clamp(available_card_height, 132.0 if compact_landscape else 174.0, 206.0 if mobile else 240.0)
	for button in option_buttons:
		button.custom_minimum_size = Vector2(card_width, card_height)
		button.add_theme_font_size_override("font_size", 15 if mobile and portrait else 18 if portrait else 19)

	var skip_width: float = 216.0 if mobile else 172.0
	var skip_height: float = touch_height
	skip_button.anchor_left = 0.0
	skip_button.anchor_right = 0.0
	skip_button.anchor_top = 0.0
	skip_button.anchor_bottom = 0.0
	skip_button.position = Vector2((panel_width - skip_width) * 0.5, panel_height - skip_height - (18.0 if mobile else 24.0))
	skip_button.size = Vector2(skip_width, skip_height)
	MOBILE_TUNING.apply_control_tree(root, viewport_size)
	# R93.2：通用倍率把標題放大到 40px 以上、壓到下面的金幣數字；標題與金幣字級鎖回排版值，金幣放在標題實際高度之下。
	title_label.add_theme_font_size_override("font_size", (24 if portrait else 22) if mobile else 30)
	gold_label.add_theme_font_size_override("font_size", (15 if portrait else 17) if mobile else 18)
	var title_bottom := title_label.offset_top + title_label.get_combined_minimum_size().y
	if gold_label.offset_top < title_bottom:
		var shift := title_bottom - gold_label.offset_top
		gold_label.offset_top += shift
		gold_label.offset_bottom += shift
		if card_scroll != null:
			card_scroll.position.y += shift
			card_scroll.size.y = maxf(1.0, card_scroll.size.y - shift)
	# R93.4：卡片寬高和字級定下來後，從原文重新斷行；放不進卡片就縮字（最小 12px）。
	# The mobile theme increases the separation. Use that final gap for both
	# pages, including refreshes and narrow devices with side insets.
	var gap_x:=float(card_grid.get_theme_constant("h_separation"))
	var reserve:=card_scroll.get_v_scroll_bar().get_combined_minimum_size().x+4.0 if gear_page else 2.0
	card_width=floorf((card_scroll.size.x-gap_x*(card_columns-1)-reserve)/card_columns)
	card_grid.custom_minimum_size.x=card_scroll.size.x-reserve
	if gear_page:
		card_height=152.0 if mobile else 160.0
	card_box = Vector2(card_width, card_height)
	card_font = 15 if mobile and portrait else 16 if mobile else 18 if portrait else 19
	for button in option_buttons:
		button.custom_minimum_size = card_box
		_show_option_text(button, TEXT_FIT.source_text(button))
	if mobile and OS.has_feature("web"):
		title_label.add_theme_font_size_override("font_size", 24 if portrait else 22)
		gold_label.add_theme_font_size_override("font_size", 16 if portrait else 15)
		skip_button.add_theme_font_size_override("font_size", 18 if portrait else 16)
	# R93.3：「離開」鍵的字被通用倍率放大後按鈕撐高，橫拿時壓出面板下框；字級鎖回、照實際高度貼齊面板底部。
	if not (mobile and OS.has_feature("web")):
		skip_button.add_theme_font_size_override("font_size", 18 if portrait else 16)
	var skip_h := maxf(skip_button.custom_minimum_size.y, skip_button.get_combined_minimum_size().y)
	skip_button.size.y = skip_h
	skip_button.position.y = panel_height - skip_h - (12.0 if compact_landscape else 18.0 if mobile else 24.0)
	if gear_button.visible:
		var half:=minf(200.0,floorf((panel_width-44.0)/2.0))
		gear_button.add_theme_font_size_override("font_size",16)
		gear_button.custom_minimum_size=Vector2.ZERO
		gear_button.size=Vector2(half,skip_h)
		gear_button.position=Vector2(panel_width*0.5-half-5,skip_button.position.y)
		skip_button.position.x=panel_width*0.5+5
		skip_button.size.x=half
	if card_scroll != null and card_scroll.position.y + card_scroll.size.y > skip_button.position.y - 8.0:
		card_scroll.size.y = maxf(1.0, skip_button.position.y - 8.0 - card_scroll.position.y)
	# R94.3：直拿時照實際的列距（通用倍率會把列距放大）和最後的捲動區高度再算一次卡片高度，
	# 兩列卡片（三張或加上高階商品的四張）在矮手機上也整張看得到，不用捲動；不低於 132px。
	if portrait and card_scroll != null and not option_buttons.is_empty():
		var rows := int(ceil(float(option_buttons.size()) / float(card_columns)))
		var gap := float(card_grid.get_theme_constant("v_separation"))
		var fit_height := floorf((card_scroll.size.y - gap * float(rows - 1)) / float(rows))
		if fit_height >= 132.0 and fit_height < card_box.y:
			card_box.y = fit_height
			for button in option_buttons:
				button.custom_minimum_size = card_box
				_show_option_text(button, TEXT_FIT.source_text(button))


func _option_disabled(option: Dictionary, current_gold: int) -> bool:
	if not bool(option.get("enabled", true)):
		return true
	return current_gold < int(option.get("cost", 0))


func _option_text(option: Dictionary, current_gold: int) -> String:
	var cost := int(option.get("cost", 0))
	var suffix := ""
	var disabled_reason := _disabled_reason(option, current_gold)
	if disabled_reason != "":
		suffix = "\n\n%s" % disabled_reason
	return "%s%s\n%d 金幣\n\n%s%s" % [
		"★ " if int(option.get("premium_tier", 0)) > 0 else "",
		str(option.get("name", "商品")),
		cost,
		str(option.get("description", "")),
		suffix
	]


func _disabled_reason(option: Dictionary, current_gold: int) -> String:
	if not bool(option.get("enabled", true)):
		return str(option.get("disabled_reason", "暫時無法購買"))
	if current_gold < int(option.get("cost", 0)):
		return "金幣不足"
	return ""
