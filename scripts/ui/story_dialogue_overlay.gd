extends CanvasLayer

# R79: Visual-Novel Style Main Story Dialogue & Tactical Choice Overlay (mobile-scaled & responsive).

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

signal chapter_battle_confirmed(chapter_id: String, choice_buff: String)

var _chapter: Dictionary = {}
var _line_index: int = 0
var _root_ctrl: Control
var _panel: PanelContainer
var _title_lbl: Label
var _speaker_lbl: Label
var _body_lbl: Label
var _next_btn: Button
var _skip_btn: Button
var _choice_box: VBoxContainer

static func present(tree: SceneTree, chapter: Dictionary, on_confirm: Callable) -> CanvasLayer:
	if tree == null or tree.root == null or chapter.is_empty():
		return null
	var existing := tree.root.get_node_or_null("StoryDialogueOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/story_dialogue_overlay.gd")
	var ov: CanvasLayer = script_res.new()
	ov.name = "StoryDialogueOverlay"
	ov._chapter = chapter.duplicate(true)
	if on_confirm.is_valid():
		ov.chapter_battle_confirmed.connect(on_confirm)
	tree.root.add_child(ov)
	return ov

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 58
	_root_ctrl = Control.new()
	_root_ctrl.name = "StoryRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.08, 0.92)
	_root_ctrl.add_child(bg)

	_panel = PanelContainer.new()
	_panel.name = "StoryDialoguePanel"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.11, 0.20, 0.97)
	st.border_color = Color("ffcf5c")
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", st)
	_root_ctrl.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "★ 主線劇情：%s" % str(_chapter.get("name", ""))
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color("ffe38a"))
	vbox.add_child(_title_lbl)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_speaker_lbl.add_theme_color_override("font_color", Color("6fd4ff"))
	vbox.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(0.0, 76.0)
	_body_lbl.add_theme_font_size_override("font_size", 16)
	_body_lbl.add_theme_color_override("font_color", Color("eef7ff"))
	vbox.add_child(_body_lbl)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 8)
	_next_btn = Button.new()
	_next_btn.name = "StoryNextBtn"
	_next_btn.text = "下一句 ▶"
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.custom_minimum_size = Vector2(0.0, 46.0)
	_next_btn.pressed.connect(_on_next_pressed)
	nav_row.add_child(_next_btn)
	_skip_btn = Button.new()
	_skip_btn.name = "StorySkipBtn"
	_skip_btn.text = "跳過對話"
	_skip_btn.custom_minimum_size = Vector2(104.0, 46.0)
	_skip_btn.pressed.connect(_show_choices)
	nav_row.add_child(_skip_btn)
	vbox.add_child(nav_row)

	_choice_box = VBoxContainer.new()
	_choice_box.name = "StoryChoiceBox"
	_choice_box.add_theme_constant_override("separation", 8)
	_choice_box.visible = false
	for key in ["choice_a", "choice_b"]:
		var ch: Dictionary = _chapter.get(key, {})
		if ch.is_empty():
			continue
		var btn := Button.new()
		btn.name = "StoryChoice_" + key
		btn.text = "出擊選擇：%s" % str(ch.get("label", "開始戰鬥"))
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		var buff_id := str(ch.get("buff", "dmg"))
		btn.pressed.connect(func():
			chapter_battle_confirmed.emit(str(_chapter.get("id", "")), buff_id)
			queue_free())
		_choice_box.add_child(btn)
	vbox.add_child(_choice_box)

	var close_btn := Button.new()
	close_btn.name = "StoryCloseBtn"
	close_btn.text = "稍後再戰（關閉）"
	close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	close_btn.pressed.connect(queue_free)
	vbox.add_child(close_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_render_line()

func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_panel):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var w := minf(vp.x - 32.0, 560.0)
	var h := minf(vp.y - 48.0, 360.0)
	_panel.size = Vector2(maxf(240.0, w), maxf(240.0, h))
	_panel.position = Vector2((vp.x - _panel.size.x) * 0.5, (vp.y - _panel.size.y) * 0.5)

func _render_line() -> void:
	var lines: Array = _chapter.get("lines", [])
	if lines.is_empty():
		_show_choices()
		return
	var idx := clampi(_line_index, 0, lines.size() - 1)
	var line: Dictionary = lines[idx]
	_speaker_lbl.text = "【%s】　對話 %d/%d" % [str(line.get("speaker", "先鋒隊長")), idx + 1, lines.size()]
	_body_lbl.text = str(line.get("text", ""))
	if idx >= lines.size() - 1:
		_show_choices()
	else:
		_next_btn.visible = true
		if _skip_btn != null:
			_skip_btn.visible = true
		_choice_box.visible = false

func _on_next_pressed() -> void:
	_line_index += 1
	_render_line()

func _show_choices() -> void:
	_next_btn.visible = false
	if _skip_btn != null:
		_skip_btn.visible = false
	_choice_box.visible = true
