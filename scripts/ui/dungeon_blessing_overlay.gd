extends CanvasLayer

# Real 3-Floor Abyss Dungeon inter-floor blessing selector (1-of-3 real blessings + cashout).

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

signal blessing_chosen(blessing_id: String)
signal cashout_requested

var _floor_cleared: int = 1
var _options: Array = []
var _reward: Dictionary = {}
var _root_ctrl: Control
var _panel: PanelContainer


static func present(tree: SceneTree, floor_cleared: int, options: Array, reward: Dictionary, on_pick: Callable, on_cashout: Callable = Callable()) -> CanvasLayer:
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null("DungeonBlessingOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/dungeon_blessing_overlay.gd")
	var ov: CanvasLayer = script_res.new()
	ov.name = "DungeonBlessingOverlay"
	ov._floor_cleared = floor_cleared
	ov._options = options.duplicate(true)
	ov._reward = reward.duplicate(true)
	if on_pick.is_valid():
		ov.blessing_chosen.connect(on_pick)
	if on_cashout.is_valid():
		ov.cashout_requested.connect(on_cashout)
	tree.root.add_child(ov)
	return ov


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 56
	_root_ctrl = Control.new()
	_root_ctrl.name = "DungeonBlessingRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.09, 0.92)
	_root_ctrl.add_child(bg)

	var center := CenterContainer.new()
	center.name = "DungeonBlessingCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "DungeonBlessingPanel"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.11, 0.21, 1.0)
	st.border_color = Color("77cdda")
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", st)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "★ 通關第 %d 層・選擇裂隙賜福" % _floor_cleared
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("ffe38a"))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "本層獎勵：殘響 +%d・契約券 +%d｜選擇 1 項賜福進入第 %d 層" % [
		int(_reward.get("shards", 0)),
		int(_reward.get("tickets", 0)),
		_floor_cleared + 1,
	]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("bfe8f5"))
	vbox.add_child(sub)

	for opt in _options:
		if not (opt is Dictionary):
			continue
		var bid := str(opt.get("id", ""))
		var btn := Button.new()
		btn.name = "BlessingBtn_%s" % bid
		btn.text = "【%s】\n%s" % [str(opt.get("name", "")), str(opt.get("desc", ""))]
		btn.custom_minimum_size = Vector2(0.0, 60.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 14)
		var bst := StyleBoxFlat.new()
		bst.bg_color = Color("162b42")
		bst.border_color = Color("ffd57a")
		bst.set_border_width_all(2)
		bst.set_corner_radius_all(8)
		bst.content_margin_left = 10
		bst.content_margin_right = 10
		bst.content_margin_top = 6
		bst.content_margin_bottom = 6
		btn.add_theme_stylebox_override("normal", bst)
		btn.pressed.connect(func():
			blessing_chosen.emit(bid)
			queue_free())
		vbox.add_child(btn)

	var cashout := Button.new()
	cashout.name = "DungeonCashoutBtn"
	cashout.text = "見好就收（帶走本層獎勵回大廳）"
	cashout.custom_minimum_size = Vector2(0.0, 44.0)
	cashout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cashout.add_theme_font_size_override("font_size", 13)
	cashout.pressed.connect(func():
		cashout_requested.emit()
		queue_free())
	vbox.add_child(cashout)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()


func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_panel):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(390.0, 844.0)
	if raw_vp.x <= 0.0:
		raw_vp = Vector2(390.0, 844.0)
	var full_vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var insets := MOBILE_TUNING.safe_insets(full_vp)
	var vp := full_vp - Vector2(float(insets.left) + float(insets.right), float(insets.top) + float(insets.bottom))
	var w := maxf(260.0, minf(vp.x - 28.0, 460.0))
	_panel.custom_minimum_size = Vector2(w, 0.0)
	_panel.reset_size()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _options.is_empty():
		get_viewport().set_input_as_handled()
		var first_id := str((_options[0] as Dictionary).get("id", ""))
		blessing_chosen.emit(first_id)
		queue_free()
