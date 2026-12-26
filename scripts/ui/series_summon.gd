extends CanvasLayer

const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const POOL := preload("res://scripts/services/gacha_catalog.gd")
const REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")
const PRIZES := preload("res://scripts/services/summon_prizes.gd")
const GOLD := Color("ffd78a")
const SEA := Color("79e7cf")
var root: ColorRect
var frame: VBoxContainer
var action: Button
var replay: Button
var details: Label
var status: Label
var details_button: Button
var steps: Array[Label] = []
var closing := false
var _ready_after := 0

static func present(tree: SceneTree) -> void:
	if tree.root.has_node("SpecialSeries"):
		return
	var overlay: CanvasLayer = load("res://scripts/ui/series_summon.gd").new()
	overlay.name = "SpecialSeries"
	tree.root.add_child(overlay)


func _label(parent: Control, text: String, px: int, tint := Color.WHITE) -> Label:
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size",px)
	lbl.add_theme_color_override("font_color",tint)
	parent.add_child(lbl)
	return lbl


func _button(parent: Control, caption: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size",16)
	for key in ["normal","hover","pressed","disabled","focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.bg_color = GOLD if primary else Color("183752")
		if key == "pressed":
			style.bg_color = style.bg_color.darkened(0.18)
		if key == "disabled":
			style.bg_color = Color("233548")
		b.add_theme_stylebox_override(key,style)
		b.add_theme_color_override("font_"+key+"_color",Color("132336") if primary and key!="disabled" else Color.WHITE)
	b.add_theme_color_override("font_color",Color("132336") if primary else Color.WHITE)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _ready() -> void:
	layer = 54
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = ColorRect.new()
	root.color = Color("081526")
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	frame = VBoxContainer.new()
	frame.add_theme_constant_override("separation",7)
	root.add_child(frame)
	var title := HBoxContainer.new()
	frame.add_child(title)
	var heading := _label(title,"特殊連續十連抽",21,GOLD)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var close := _button(title,"關閉",_close)
	close.custom_minimum_size.x = 82
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",8)
	scroll.add_child(main)
	var row := HBoxContainer.new()
	main.add_child(row)
	for i in 3:
		var mark := _label(row,"",16,SEA)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		steps.append(mark)
	_label(main,"完整看完 3 支獎勵廣告，領取 3 次十連抽，共 30 件隨機物品。每天可領一次，不消耗契約券或殘響。",16)
	_label(main,"每抽機率　SSR %d%%、SR %d%%、R %d%%、N %d%%。" % [POOL.RARITY_RATES.SSR,POOL.RARITY_RATES.SR,POOL.RARITY_RATES.R,POOL.RARITY_RATES.N]+PRIZES.rate(),14,GOLD)
	_label(main,"每支由你決定是否觀看。中途關閉不計這支，已完成的進度會保留。不看廣告的話，用契約券或殘響照樣能抽同一個池。",14,Color("bfd4ee"))
	status = _label(main,"",15,SEA)
	var tools := HBoxContainer.new()
	main.add_child(tools)
	details_button = _button(tools,"機率與完整獎池",_toggle_details)
	replay = _button(tools,"回顧上次 30 抽",_replay)
	details = _label(main,"",14,Color("d8e8f8"))
	details.hide()
	var footer := HBoxContainer.new()
	frame.add_child(footer)
	_button(footer,"稍後再來",_close)
	action = _button(footer,"",_act,true)
	action.size_flags_stretch_ratio = 1.75
	MetaProgress.series_updated.connect(_update)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_update()


func _layout() -> void:
	var size := MOBILE.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,root)
	var safe := MOBILE.safe_insets(size)
	var w := minf(size.x-safe.left-safe.right-24, 756)
	frame.position = Vector2(safe.left+(size.x-safe.left-safe.right-w)/2, safe.top+8)
	frame.size = Vector2(w,size.y-safe.top-safe.bottom-16)


func _toggle_details() -> void:
	if details.text.is_empty():
		var lines := PackedStringArray(["綜合池，沿用契約券保底。每 5 抽至少 SR，每 15 抽至少 SSR。首次綜合召喚優先聖物。已有物品可升星並返還殘響，滿星時優先抽同稀有度的其他物品。"])
		lines.append(PRIZES.rate()+"珍品只會從本職或通用裝備中抽出，抽中會自動鎖定。")
		for grade in ["gold","red"]:
			var pool:=PackedStringArray()
			for item in PRIZES.CATALOG.all_items():
				if item.kind==grade and item.role in ["all",MetaProgress.captain_path]:pool.append(item.name)
			lines.append("額外%s　%s"%[PRIZES.LABELS[grade],"、".join(pool)])
		for rarity in ["SSR","SR","R","N"]:
			var names := PackedStringArray()
			for row in POOL.standard_pool_by_rarity(rarity):
				names.append(str(row.name))
			lines.append("%s　基本機率 %d%%\n%s" % [rarity, POOL.RARITY_RATES[rarity], "、".join(names)])
		details.text = "\n\n".join(lines)
	details.visible = not details.visible
	details_button.text = "收起獎池" if details.visible else "機率與完整獎池"


func _update() -> void:
	var done := MetaProgress.series_done_today()
	var n: int = MetaProgress.series_step
	for i in 3:
		var earned := i < n or done
		steps[i].text = "%d　%s" % [i+1, "已完成" if earned else "待觀看"]
		steps[i].add_theme_color_override("font_color", SEA if earned else Color("91acc7"))
	status.text = MetaProgress.series_notice
	replay.visible = not MetaProgress.series_last.is_empty()
	replay.disabled = MetaProgress.series_busy
	action.disabled = MetaProgress.series_busy or done
	if done:
		action.text = "今日已領取"
	elif MetaProgress.series_busy:
		action.text = "等待廣告結束"
	elif MetaProgress.series_unsaved:
		action.text = "重試儲存"
	elif n == 3:
		action.text = "領取 30 抽"
	else:
		action.text = "看廣告　第 %d / 3 支" % (n+1)
		if not AdMobService.is_native_mobile_enabled():
			action.disabled = true
			status.text = "獎勵廣告限手機 App。一般抽卡不受影響。"
	_ready_after = Time.get_ticks_msec() + 450


func _act() -> void:
	if closing or action.disabled or Time.get_ticks_msec() < _ready_after:
		return
	if MetaProgress.series_unsaved:
		MetaProgress.retry_series_save()
	elif MetaProgress.series_step < 3:
		MetaProgress.watch_series_ad()
	else:
		var result := MetaProgress.claim_series()
		if result.get("ok",false):
			_show_results(result.results)


func _replay() -> void:
	if not closing and not MetaProgress.series_busy:
		_show_results(MetaProgress.series_last)


func _show_results(results: Array) -> void:
	if results.size()!=30:
		return
	REVEAL.present(get_tree(),results.slice(0,10),"第一輪 · 1 / 3",{"series_next":results.slice(10),"series_part":1})
	_close()


func _close() -> void:
	closing = true
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
