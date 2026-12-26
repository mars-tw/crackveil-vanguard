extends VBoxContainer

signal stage_requested(stage_id: String)
signal content_refreshed
const STAGES := preload("res://scripts/services/stage_catalog.gd")
var stage_index := 0
# R52: the main menu pins the map button under its page (always whole and
# tappable on a phone); the board then leaves it out of the scrolling list.
# A board on its own keeps the button at the end of the list.
var pinned_travel := false

# R53: a column that stacks its children with its own small gap. The phone
# layout widens every BoxContainer's separation to about 16 px, which made a
# mission card 264 px tall (one and a bit cards per screen on a 430 px phone).
class TightColumn extends Container:
	var gap := 3.0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			var y := 0.0
			for child in get_children():
				var control := child as Control
				if control == null or not control.visible:
					continue
				var height := control.get_combined_minimum_size().y
				fit_child_in_rect(control, Rect2(0.0, y, size.x, height))
				y += height + gap
	func _get_minimum_size() -> Vector2:
		var width := 0.0
		var height := 0.0
		var count := 0
		for child in get_children():
			var control := child as Control
			if control == null or not control.visible:
				continue
			var minimum := control.get_combined_minimum_size()
			width = maxf(width, minimum.x)
			height += minimum.y
			count += 1
		return Vector2(width, height + gap * maxi(0, count - 1))

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var stages := STAGES.get_stages()
	for index in range(stages.size()):
		if str(stages[index].id) == GameManager.selected_stage_id:
			stage_index = index
	refresh()

func _text(value: String, font_size: int = 15) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var rows: Array = MetaProgress.get_expedition_rows()
	var complete := 0
	for row in rows:
		if row.status == "completed": complete += 1
	# R52: the stage switch and its missions come first, so on a phone
	# 上一關／下一關 and the first card show before any scrolling; the rules
	# note follows the cards (R53: the journal count is back at the top).
	if not GameManager.pending_expedition_settlements.is_empty():
		add_child(_text("上次任務進度尚未存妥，獎勵還未入帳。", 14))
		var retry := _button("重試保存任務進度")
		retry.pressed.connect(func(): GameManager.retry_expedition_settlements(); refresh())
		add_child(retry)
	var stage: Dictionary = STAGES.get_stages()[stage_index]
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	var previous := _button("上一關")
	var next := _button("下一關")
	previous.pressed.connect(func(): stage_index = posmod(stage_index - 1, STAGES.get_stages().size()); refresh())
	next.pressed.connect(func(): stage_index = posmod(stage_index + 1, STAGES.get_stages().size()); refresh())
	navigation.add_child(previous)
	navigation.add_child(next)
	add_child(navigation)
	# R53: the stage and the whole journal's count sit together at the top
	# (the count had moved under the cards, out of the first screen).
	var heading := TightColumn.new()
	heading.gap = 0.0
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# R53: a plain space keeps 「10／10 時輪工坊」 on one line on a 320 px phone.
	heading.add_child(_text("%02d／%02d %s" % [stage_index + 1, STAGES.get_stages().size(), stage.name], 15))
	var record := _text("遠征紀錄 %d／%d" % [complete, rows.size()], 12)
	record.name = "JournalRecord"
	record.add_theme_color_override("font_color", Color("ffdc82"))
	heading.add_child(record)
	add_child(heading)
	for row in rows:
		if str(row.stage_id) != str(stage.id): continue
		var card := PanelContainer.new()
		card.name = str(row.id)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("102438")
		style.border_color = Color("8ae0b2") if row.status == "completed" else Color("668fae")
		style.set_border_width_all(1)
		# R53: a compact card: name and reward share a row when they fit, the
		# progress bar is a thin line, and the parts sit 3 px apart. The count
		# drops 「最佳」 (the rules line under the list says 單局最佳).
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 7
		style.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", style)
		var body := TightColumn.new()
		card.add_child(body)
		var top := HFlowContainer.new()
		top.add_theme_constant_override("h_separation", 10)
		top.add_theme_constant_override("v_separation", 0)
		var name_label := _text(str(row.name), 15)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.size_flags_horizontal = Control.SIZE_FILL
		top.add_child(name_label)
		var reward_text := "已完成・殘響 %d 已領取" % int(row.reward) if row.status == "completed" else "%d／%d・殘響 +%d" % [int(row.progress), int(row.target), int(row.reward)]
		var reward := _text(reward_text, 12)
		reward.autowrap_mode = TextServer.AUTOWRAP_OFF
		reward.size_flags_horizontal = Control.SIZE_FILL
		reward.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		reward.add_theme_color_override("font_color", Color("9fc6d4"))
		top.add_child(reward)
		body.add_child(top)
		body.add_child(_text(str(row.description), 13))
		var progress := ProgressBar.new()
		progress.custom_minimum_size.y = 8
		progress.max_value = maxf(1.0, float(row.target))
		progress.value = float(row.progress)
		progress.show_percentage = false
		body.add_child(progress)
		if row.status == "completed": body.add_child(_text(str(row.get("lore", "")), 13))
		add_child(card)
	add_child(_text("正式出擊・單局最佳・獎勵限領一次
結算時自動保存並領獎。用地圖代碼練習和無盡模式不算。", 13))
	if not pinned_travel:
		var travel := _button("在地圖查看此戰場")
		travel.pressed.connect(request_stage)
		add_child(travel)
	content_refreshed.emit()

func request_stage() -> void:
	stage_requested.emit(str(STAGES.get_stages()[stage_index].id))
