extends CanvasLayer

# R79: Visual-Novel Style Main Story Dialogue & Tactical Choice Overlay (mobile-scaled & responsive).

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const TRUE_ANIM := preload("res://scripts/animation/true_animation_library.gd")
const STORY_ART_PATH := "res://assets/art/cover.png"

const SPEAKER_SPRITES := {
	"先鋒隊長": "hero_captain",
	"迴響歌者": "hero_echo_singer",
	"裂隙牧者": "hero_shepherd",
	"燼焰擲彈兵": "hero_ember_grenadier",
	"裂光狙擊手": "hero_rift_sniper",
	"虛空織網者": "hero_void_weaver",
}

signal chapter_battle_confirmed(chapter_id: String, choice_buff: String)

var _chapter: Dictionary = {}
var _line_index: int = 0
var _root_ctrl: Control
var _panel: PanelContainer
var _title_lbl: Label
var _portrait_rect: TextureRect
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
	# R94.3B：外圍暗幕加深（0.92 → 0.96），底下村莊看板的字幾乎看不到；對話框完全不透明。
	bg.color = Color(0.02, 0.03, 0.08, 0.96)
	_root_ctrl.add_child(bg)

	_panel = PanelContainer.new()
	_panel.name = "StoryDialoguePanel"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.11, 0.20, 1.0)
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

	if ResourceLoader.exists(STORY_ART_PATH):
		var stex := load(STORY_ART_PATH) as Texture2D
		if stex != null:
			var banner := TextureRect.new()
			banner.name = "StoryBannerArt"
			banner.texture = stex
			banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			banner.custom_minimum_size = Vector2(0.0, 84.0)
			banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vbox.add_child(banner)

	_title_lbl = Label.new()
	_title_lbl.text = "★ 主線劇情：%s" % str(_chapter.get("name", ""))
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color("ffe38a"))
	vbox.add_child(_title_lbl)

	var sp_row := HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 10)
	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "StorySpeakerPortrait"
	_portrait_rect.custom_minimum_size = Vector2(56.0, 56.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp_row.add_child(_portrait_rect)
	var txt_box := VBoxContainer.new()
	txt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_box.add_theme_constant_override("separation", 4)
	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_speaker_lbl.add_theme_color_override("font_color", Color("6fd4ff"))
	txt_box.add_child(_speaker_lbl)
	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(0.0, 62.0)
	_body_lbl.add_theme_font_size_override("font_size", 15)
	_body_lbl.add_theme_color_override("font_color", Color("eef7ff"))
	txt_box.add_child(_body_lbl)
	sp_row.add_child(txt_box)
	vbox.add_child(sp_row)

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
		btn.text = str(ch.get("label", "開始戰鬥"))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		var buff_id := str(ch.get("buff", "dmg"))
		btn.pressed.connect(func():
			chapter_battle_confirmed.emit(str(_chapter.get("id", "")), buff_id)
			queue_free())
		_choice_box.add_child(btn)
	vbox.add_child(_choice_box)

	var close_btn := Button.new()
	close_btn.name = "StoryCloseBtn"
	close_btn.text = "晚點再去（關閉）"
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
	var full_vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	# R93.2：對話框放在系統安全區內（橫拿時底部的「稍後再戰」原本落在手勢條上）。
	var insets := MOBILE_TUNING.safe_insets(full_vp)
	var origin := Vector2(float(insets.left), float(insets.top))
	var vp := full_vp - Vector2(float(insets.left) + float(insets.right), float(insets.top) + float(insets.bottom))
	var w := minf(vp.x - 32.0, 560.0)
	var h := minf(vp.y - 48.0, 440.0)
	# 矮的橫拿畫面（讓開安全區後不到 420）先收起上方的劇情橫幅圖，對話與按鈕才放得進框。
	var banner := _panel.find_child("StoryBannerArt", true, false) as Control
	if banner != null:
		banner.visible = vp.y >= 420.0
	_panel.reset_size()
	_panel.size = Vector2(maxf(240.0, w), maxf(240.0, h))
	_panel.position = origin + Vector2((vp.x - _panel.size.x) * 0.5, (vp.y - _panel.size.y) * 0.5)

func _render_line() -> void:
	var lines: Array = _chapter.get("lines", [])
	if lines.is_empty():
		_show_choices()
		return
	var idx := clampi(_line_index, 0, lines.size() - 1)
	var line: Dictionary = lines[idx]
	var speaker_name := str(line.get("speaker", "先鋒隊長"))
	_speaker_lbl.text = "【%s】　對話 %d/%d" % [speaker_name, idx + 1, lines.size()]
	if is_instance_valid(_portrait_rect):
		var sid := str(SPEAKER_SPRITES.get(speaker_name, "hero_captain"))
		var sf: SpriteFrames = TRUE_ANIM.get_sprite_frames(sid)
		if sf != null and sf.has_animation(&"idle") and sf.get_frame_count(&"idle") > 0:
			_portrait_rect.texture = sf.get_frame_texture(&"idle", 0)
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

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _show_choices() -> void:
	_next_btn.visible = false
	if _skip_btn != null:
		_skip_btn.visible = false
	_choice_box.visible = true
