extends VBoxContainer

## R94C：主選單「新手登入禮」頁。原本新手 100 抽一鍵就領完；改成 7 天登入禮（累積 7 天，不用連續），
## 每天領一天，領取時播 B 線的揭曉演出。領取鈕排在 7 天格子上面，手機直拿、橫拿、平板都在第一屏。
## 自己管字級與按鈕高度，字級表和村莊看板同一套。

signal claimed(day: int)

const LOGIN_GIFT := preload("res://scripts/services/login_gift_catalog.gd")
const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const TYPE_SCALE := {
	"phone": {"heading": 17, "title": 16, "body": 14, "caption": 13, "button": 16, "min_h": 48.0, "icon": 40.0, "day_icon": 30.0},
	"tablet": {"heading": 24, "title": 21, "body": 19, "caption": 17, "button": 22, "min_h": 64.0, "icon": 60.0, "day_icon": 52.0},
	"desktop": {"heading": 17, "title": 15, "body": 14, "caption": 13, "button": 16, "min_h": 48.0, "icon": 40.0, "day_icon": 30.0},
}

var _type: Dictionary = TYPE_SCALE["desktop"]
var claim_button: Button
var status_label: Label
var day_grid: GridContainer
var _built_width := -1.0


func _init() -> void:
	set_meta(MobileTuning.META_KEEP_OWN_SIZES, true)
	name = "LoginGiftBoard"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 10)
	resized.connect(func():
		if is_instance_valid(day_grid) and absf(_avail_width() - _built_width) > 1.0:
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


## 說明字自己量寬度斷行（網頁版沒有中文斷詞資料，「7 天」「300、」會被拆到下一行開頭）。做法和村莊看板一樣。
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


## 畫面矮（手機橫拿）：7 天格子拿掉圖示，格子變矮，整排在第一屏多露一點。
func _short_view() -> bool:
	var vp := get_viewport()
	return vp != null and MobileTuning.ui_layout_size(vp.get_visible_rect().size).y < 520.0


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


func _label(text_value: String, role: String, color: Color = Color("eaf7ff"), center := false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _size(role))
	label.add_theme_color_override("font_color", color)
	return label


func _icon(path: String, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if ResourceLoader.exists(path):
		rect.texture = load(path) as Texture2D
	return rect


func _card(border: Color, fill: Color = Color("0e2133"), width: int = 1) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func status_text(status: Dictionary) -> String:
	var reward: Dictionary = status.get("reward", {})
	match str(status.get("reason", "")):
		"complete":
			return "7 天的禮物都領完了。" if not bool(status.get("legacy", false)) else "你已經一次領過新手 100 抽，這份禮物不會再發。"
		"rolled_back":
			return "手機日期比上次領的那天還早。把日期調回正確時間，就能繼續領。"
		"claimed_today":
			return "今天領過了。明天再來領第 %d 天：契約券 %d 張。" % [int(status.get("next_day", 1)), int(reward.get("tickets", 0))]
	return "今天可以領第 %d 天：契約券 %d 張、殘響 %d、鍛造核心 %d。" % [int(status.get("next_day", 1)), int(reward.get("tickets", 0)), int(reward.get("shards", 0)), int(reward.get("cores", 0))]


## 領一天並播揭曉演出。主選單入口、這一頁、抽卡頁的小卡都走這裡。
static func claim_and_present(tree: SceneTree) -> Dictionary:
	var res: Dictionary = MetaProgress.claim_login_gift()
	if bool(res.get("ok", false)) and tree != null:
		var day := int(res.day)
		GACHA_REVEAL.present(tree, LOGIN_GIFT.reveal_items(day), "", {
			"headline": "新手登入禮・第 %d 天" % day,
			"portal_text": "第 %d 天" % day,
		})
	return res


func refresh() -> void:
	_update_type()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var status: Dictionary = MetaProgress.login_gift_status()
	var claimed_days := int(status.claimed_days)
	var totals := LOGIN_GIFT.totals()

	var head := _card(Color("ffcf5c"))
	head.name = "LoginGiftHeader"
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	head.add_child(head_row)
	head_row.add_child(_icon(LOGIN_GIFT.ICON_GIFT, float(_type.get("icon", 40.0))))
	var head_text := VBoxContainer.new()
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.add_theme_constant_override("separation", 2)
	head_text.add_child(_label("新手登入禮　7 天送 %d 抽" % int(totals.tickets), "heading", Color("ffe38a")))
	head_text.add_child(_label("累積登入 7 天就領完，不用連續。每天可以領一天。　%s %d／7" % [LOGIN_GIFT.progress_marks(claimed_days), claimed_days], "caption", Color("c9dceb")))
	head_row.add_child(head_text)
	add_child(head)

	status_label = _label(status_text(status), "body", Color("e6f4ff") if bool(status.claimable) else Color("9fc3da"))
	status_label.name = "LoginGiftStatus"
	add_child(status_label)

	claim_button = Button.new()
	claim_button.name = "LoginGiftClaimBtn"
	claim_button.custom_minimum_size = Vector2(0.0, float(_type.get("min_h", 48.0)))
	claim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim_button.add_theme_font_size_override("font_size", _size("button"))
	claim_button.add_theme_color_override("font_disabled_color", Color(0.62, 0.72, 0.8, 1.0))
	if bool(status.claimable):
		claim_button.text = "領取第 %d 天　契約券 ×%d" % [int(status.next_day), int(status.reward.tickets)]
		claim_button.add_theme_stylebox_override("normal",_gift_style())
		claim_button.add_theme_color_override("font_color",Color("162137"))
	elif str(status.reason) == "complete":
		claim_button.text = "已全部領完"
		claim_button.disabled = true
	elif str(status.reason) == "rolled_back":
		claim_button.text = "日期不對，暫時不能領"
		claim_button.disabled = true
	else:
		claim_button.text = "明天再來"
		claim_button.disabled = true
	claim_button.pressed.connect(_on_claim)
	add_child(claim_button)

	day_grid = GridContainer.new()
	day_grid.name = "LoginGiftDays"
	day_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	day_grid.add_theme_constant_override("h_separation", 6)
	day_grid.add_theme_constant_override("v_separation", 6)
	add_child(day_grid)
	for day in range(1, LOGIN_GIFT.DAYS + 1):
		day_grid.add_child(_day_cell(day, claimed_days, status))
	_apply_columns()
	_wrap_labels_later()


func _gift_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("ffcf78")
	style.set_corner_radius_all(10)
	return style


func _day_cell(day: int, claimed_days: int, status: Dictionary) -> PanelContainer:
	var reward := LOGIN_GIFT.reward(day)
	var done := day <= claimed_days
	var is_next := not bool(status.complete) and day == int(status.next_day)
	var today := is_next and bool(status.claimable)
	var border := Color("ffcf5c") if today else (Color("6fe0c8") if done else (Color("c98bff") if day == LOGIN_GIFT.DAYS else Color("3d5a70")))
	var fill := Color("1c3247") if today else (Color("0b1a28") if done else Color("0e2133"))
	var cell := _card(border, fill, 2 if today else 1)
	cell.name = "LoginGiftDay%d" % day
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_child(box)
	var dim := Color("7f97a8")
	box.add_child(_label("第 %d 天" % day, "caption", Color("ffe38a") if not done else dim, true))
	if not _short_view():
		var icon := _icon(LOGIN_GIFT.ICON_TICKET, float(_type.get("day_icon", 30.0)))
		if done:
			icon.modulate = Color(1, 1, 1, 0.45)
		box.add_child(icon)
	box.add_child(_label("券 ×%d" % int(reward.tickets), "body", Color("eaf7ff") if not done else dim, true))
	box.add_child(_label("殘響 %d" % int(reward.shards), "caption", Color("c9dceb") if not done else dim, true))
	box.add_child(_label("核心 %d" % int(reward.cores), "caption", Color("c9dceb") if not done else dim, true))
	var state := "✓ 已領" if done else ("今天" if today else ("明天" if is_next else ""))
	var state_label := _label(state if state != "" else " ", "caption", Color("6fe0c8") if done else Color("ffcf5c"), true)
	state_label.name = "LoginGiftDayState%d" % day
	box.add_child(state_label)
	return cell


func _apply_columns() -> void:
	if not is_instance_valid(day_grid):
		return
	_built_width = _avail_width()
	day_grid.columns = 7 if _built_width >= 560.0 else 4


func _on_claim() -> void:
	var res := claim_and_present(get_tree())
	if bool(res.get("ok", false)):
		claimed.emit(int(res.day))
	refresh()
