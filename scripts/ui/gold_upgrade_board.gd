extends VBoxContainer

## R94C：主選單「金幣強化」頁。金幣跨局累積，這裡用金幣強化隊伍（生命、攻擊、拾取範圍）。
## 自己管字級與按鈕高度（不吃主選單的通用觸控放大），字級表和村莊看板同一套，手機最小 13px、按鈕 ≥44px。
## 窄畫面一條一排；寬畫面（手機橫拿、平板）三條並排，錢包和三顆強化鈕都在第一屏。

signal purchased(track_id: String, level: int)

const GOLD_UPGRADES := preload("res://scripts/services/gold_upgrade_catalog.gd")
const COIN_ICON := "res://assets/sprites/coin.png"
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const TYPE_SCALE := {
	"phone": {"heading": 17, "title": 16, "body": 14, "caption": 13, "button": 15, "min_h": 44.0, "icon": 44.0},
	"tablet": {"heading": 24, "title": 21, "body": 19, "caption": 17, "button": 21, "min_h": 60.0, "icon": 60.0},
	"desktop": {"heading": 17, "title": 15, "body": 14, "caption": 13, "button": 15, "min_h": 44.0, "icon": 44.0},
}

var _type: Dictionary = TYPE_SCALE["desktop"]
var last_note: String = ""
var wallet_label: Label
var buy_buttons: Dictionary = {}
var track_grid: GridContainer
var _built_width := -1.0


func _init() -> void:
	set_meta(MobileTuning.META_KEEP_OWN_SIZES, true)
	name = "GoldUpgradeBoard"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 10)
	resized.connect(func():
		if is_instance_valid(track_grid) and absf(_avail_width() - _built_width) > 1.0:
			_apply_columns()
			_unwrap_labels()
			_wrap_labels_later())
	refresh()


## 寬度變了（轉向）：先把自己斷過行的字放回原文、恢復自動換行，讓版面能縮回來，下一格再照新寬度斷行。
func _unwrap_labels() -> void:
	for node in find_children("*", "Label", true, false):
		var label := node as Label
		if label.has_meta(TEXT_FIT.META_WRAP_SOURCE):
			label.text = str(label.get_meta(TEXT_FIT.META_WRAP_SOURCE))
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## 說明字自己量寬度斷行（網頁版沒有中文斷詞資料，「7 天」「+60」會被拆到下一行開頭）。做法和村莊看板一樣。
func _wrap_labels_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for node in find_children("*", "Label", true, false):
		var label := node as Label
		if label.size.x <= 1.0 or (label.autowrap_mode == TextServer.AUTOWRAP_OFF and not label.has_meta(TEXT_FIT.META_WRAP_SOURCE)):
			continue
		var source := str(label.get_meta(TEXT_FIT.META_WRAP_SOURCE, label.text))
		label.set_meta(TEXT_FIT.META_WRAP_SOURCE, source)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.text = TEXT_FIT.wrap_text(label.get_theme_font("font"), label.get_theme_font_size("font_size"), source, label.size.x - 1.0)


func _avail_width() -> float:
	var parent := get_parent() as Control
	if parent != null:
		var w := maxf(parent.size.x, parent.custom_minimum_size.x)
		if w > 1.0:
			return w
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return (MobileTuning.ui_layout_size(vp.get_visible_rect().size).x - 72.0) if vp != null else 360.0


func _update_type() -> void:
	var tier := "desktop"
	var vp := get_viewport()
	if vp != null:
		tier = MobileTuning.layout_tier_name(MobileTuning.ui_layout_size(vp.get_visible_rect().size))
	_type = TYPE_SCALE.get(tier, TYPE_SCALE["desktop"])


func _size(role: String) -> int:
	return int(_type.get(role, 14))


func _label(text_value: String, role: String, color: Color = Color("eaf7ff")) -> Label:
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", _size(role))
	label.add_theme_color_override("font_color", color)
	return label


func _icon(path: String) -> TextureRect:
	var rect := TextureRect.new()
	var side := float(_type.get("icon", 44.0))
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		rect.texture = load(path) as Texture2D
	return rect


func _card(border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0e2133")
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	return panel


func refresh() -> void:
	_update_type()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	buy_buttons.clear()
	var wallet := MetaProgress.gold_wallet()

	var wallet_card := _card(Color("ffcf5c"))
	wallet_card.name = "GoldWalletCard"
	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 10)
	wallet_card.add_child(wallet_row)
	wallet_row.add_child(_icon(COIN_ICON))
	var wallet_text := VBoxContainer.new()
	wallet_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet_text.add_theme_constant_override("separation", 2)
	wallet_label = _label("金幣 %s" % GOLD_UPGRADES.format_gold(wallet), "heading", Color("ffe38a"))
	wallet_label.name = "GoldWalletLabel"
	wallet_text.add_child(wallet_label)
	wallet_text.add_child(_label("戰鬥賺的金幣會一直留著。強化在之後每一局都有效。", "caption", Color("c9dceb")))
	wallet_row.add_child(wallet_text)
	add_child(wallet_card)

	track_grid = GridContainer.new()
	track_grid.name = "GoldTrackGrid"
	track_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_grid.add_theme_constant_override("h_separation", 8)
	track_grid.add_theme_constant_override("v_separation", 8)
	add_child(track_grid)
	var tall := _tall_tablet()
	for row in MetaProgress.gold_upgrade_rows():
		track_grid.add_child(_track_card_large(row) if tall else _track_card(row))
	_apply_columns()

	if last_note != "":
		var note := _label(last_note, "body", Color("ffe38a"))
		note.name = "GoldUpgradeNote"
		add_child(note)
	var cap_line := _label("上限：生命 +30%、攻擊 +20%、拾取 +60，和天賦、聖物的加成加在一起算。只能在主選單強化。", "caption", Color("9fc3da"))
	cap_line.name = "GoldUpgradeCaps"
	add_child(cap_line)
	_wrap_labels_later()


func _track_card(row: Dictionary) -> PanelContainer:
	var tid := str(row.id)
	var maxed := bool(row.maxed)
	var card := _card(Color("5c8fb0") if not bool(row.affordable) else Color("6fe0c8"))
	card.name = "GoldTrack_" + tid
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(_icon(str(row.icon)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	words.add_child(_label("%s　Lv.%d／%d" % [str(row.name), int(row.level), int(row.max_level)], "title", Color("ffe38a")))
	var effect_line := "%s %s" % [str(row.desc), str(row.now_text)]
	if not maxed:
		effect_line += " → %s" % str(row.next_text)
	words.add_child(_label(effect_line, "body"))
	head.add_child(words)
	# R94.3B：三張並排時說明字行數不同（第二次試玩平 027：中間那張的「強化」鈕比兩旁高），
	# 說明和按鈕中間放一段會撐開的空白，按鈕一律貼卡片底部，三顆同一高度。
	var spacer := Control.new()
	spacer.name = "GoldTrackSpacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	box.add_child(_buy_button(row))
	return card


## R94.3B：平板直拿（畫面高至少 1000）一張一列的大卡。原本三張並排只佔可用高度約四分之一，下面七成空白。
## 大卡多放等級進度條、「現在 → 下一級」和滿級效果，強化鈕放大、左右對齊。
func _track_card_large(row: Dictionary) -> PanelContainer:
	var tid := str(row.id)
	var maxed := bool(row.maxed)
	var card := _card(Color("5c8fb0") if not bool(row.affordable) else Color("6fe0c8"))
	card.name = "GoldTrack_" + tid
	card.set_meta("large", true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var icon := _icon(str(row.icon))
	icon.custom_minimum_size = Vector2(72.0, 72.0)
	head.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 4)
	words.add_child(_label("%s　Lv.%d／%d" % [str(row.name), int(row.level), int(row.max_level)], "heading", Color("ffe38a")))
	words.add_child(_label(str(row.desc), "body", Color("c9dceb")))
	head.add_child(words)
	var bar := ProgressBar.new()
	bar.name = "GoldTrackLevelBar"
	bar.custom_minimum_size = Vector2(0.0, 14.0)
	bar.max_value = float(row.max_level)
	bar.value = float(row.level)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("ffcf5c")
	fill.set_corner_radius_all(4)
	var track_bg := StyleBoxFlat.new()
	track_bg.bg_color = Color("1c3448")
	track_bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", track_bg)
	box.add_child(bar)
	if maxed:
		box.add_child(_label("已滿級：%s %s" % [str(row.desc), str(row.now_text)], "body"))
	else:
		box.add_child(_label("現在 %s → 下一級 %s" % [str(row.now_text), str(row.next_text)], "body"))
		box.add_child(_label("升到 Lv.%d：%s %s" % [int(row.max_level), str(row.desc), GOLD_UPGRADES.effect_text(tid, int(row.max_level))], "caption", Color("9fc3da")))
	box.add_child(_buy_button(row))
	return card


func _buy_button(row: Dictionary) -> Button:
	var tid := str(row.id)
	var maxed := bool(row.maxed)
	var button := Button.new()
	button.name = "GoldUpgradeBuy_" + tid
	button.custom_minimum_size = Vector2(0.0, float(_type.get("min_h", 44.0)))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_font_size_override("font_size", _size("button"))
	button.add_theme_color_override("font_disabled_color", Color(0.62, 0.72, 0.8, 1.0))
	if maxed:
		button.text = "已滿級"
		button.disabled = true
	elif bool(row.affordable):
		button.text = "強化：%s 金幣" % GOLD_UPGRADES.format_gold(int(row.cost))
	else:
		button.text = "還差 %s 金幣" % GOLD_UPGRADES.format_gold(int(row.short))
		button.disabled = true
	button.pressed.connect(_on_buy.bind(tid))
	buy_buttons[tid] = button
	return button


func _apply_columns() -> void:
	if not is_instance_valid(track_grid):
		return
	_built_width = _avail_width()
	# 畫面矮（手機橫拿）或夠寬（平板）就三條並排，三顆強化鈕都在第一屏；手機直拿一條一排。
	var vp := get_viewport()
	var short_view := vp != null and MobileTuning.ui_layout_size(vp.get_visible_rect().size).y < 520.0
	track_grid.columns = 3 if (_built_width >= 600.0 or (short_view and _built_width >= 480.0)) else 1
	if _tall_tablet():
		track_grid.columns = 1


## 平板直拿、畫面夠高：一張一列的大卡。
func _tall_tablet() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var view := MobileTuning.ui_layout_size(vp.get_visible_rect().size)
	return MobileTuning.use_tablet_ui(view) and view.y > view.x and view.y >= 1000.0


func _on_buy(track_id: String) -> void:
	var res: Dictionary = MetaProgress.buy_gold_upgrade(track_id)
	var def := GOLD_UPGRADES.track(track_id)
	if bool(res.get("ok", false)):
		last_note = "%s升到 Lv.%d：%s %s。" % [str(def.name), int(res.level), str(def.desc), GOLD_UPGRADES.effect_text(track_id, int(res.level))]
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.play_sfx("contract")
		purchased.emit(track_id, int(res.level))
	else:
		match str(res.get("reason", "")):
			"gold":
				last_note = "金幣不夠，還差 %s。" % GOLD_UPGRADES.format_gold(int(res.get("short", 0)))
			"max":
				last_note = "%s已經滿級。" % str(def.name)
			"in_run":
				last_note = "戰鬥中不能強化，回到主選單再來。"
			_:
				last_note = "存檔沒有完成，這次沒有扣金幣。"
	refresh()
