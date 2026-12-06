extends CanvasLayer

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const EQUIP_ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

var _results: Array = []
var _note: String = ""
var _revealed_all: bool = false
var _close_unlock_msec: int = 0
var _failsafe_timer: float = 0.0
var _active_tween: Tween = null
var _root_ctrl: Control
var _vbox: VBoxContainer
var _phase_label: Label
var _portal_ring: PanelContainer
var _cards_grid: GridContainer
var _cards_scroll: ScrollContainer
var _action_btn: Button
var _card_nodes: Array[Control] = []

static func present(tree: SceneTree, results: Array, note: String = "") -> CanvasLayer:
	if tree == null or tree.root == null or results.is_empty():
		return null
	var existing := tree.root.get_node_or_null("GachaRevealOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/gacha_reveal_overlay.gd")
	var overlay: CanvasLayer = script_res.new()
	overlay.name = "GachaRevealOverlay"
	overlay._results = results.duplicate(true)
	overlay._note = note
	tree.root.add_child(overlay)
	return overlay

func _highest_rarity() -> String:
	var best := "N"
	var order := {"N": 1, "R": 2, "SR": 3, "SSR": 4, "SSS": 5}
	for it in _results:
		var r := str(it.get("rarity", "N"))
		if int(order.get(r, 1)) > int(order.get(best, 1)):
			best = r
	return best

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 55
	var best_r := _highest_rarity()
	var accent := GACHA.rarity_color(best_r)

	_root_ctrl = Control.new()
	_root_ctrl.name = "RevealRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.09, 0.94)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_on_action_pressed())
	_root_ctrl.add_child(bg)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 10)
	_root_ctrl.add_child(_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	var headline := "★ 神話 SSS 降臨！ ★" if best_r == "SSS" else ("★ 傳說金光降臨！ ★" if best_r == "SSR" else ("◆ 史詩紫光覺醒！ ◆" if best_r == "SR" else "◇ 星輝祈願召喚 ◇"))
	_phase_label = Label.new()
	_phase_label.text = "%s（%s）" % [headline, _note] if _note != "" else headline
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phase_label.add_theme_font_size_override("font_size", 20)
	_phase_label.add_theme_color_override("font_color", accent)
	top_bar.add_child(_phase_label)
	var close_top := Button.new()
	close_top.name = "RevealCloseTopBtn"
	# R93：原本是「✕」，字型裡沒有這個字，畫成約 35px 的方塊。改成看得懂的「關閉」，至少 88×48。
	close_top.text = "關閉"
	close_top.add_theme_font_size_override("font_size", 18)
	close_top.custom_minimum_size = Vector2(88.0, 48.0)
	close_top.pressed.connect(queue_free)
	top_bar.add_child(close_top)
	_vbox.add_child(top_bar)

	# Glowing Arcane Portal Ring (Phase 1 Summon Animation)
	_portal_ring = PanelContainer.new()
	_portal_ring.name = "SummonPortalRing"
	_portal_ring.custom_minimum_size = Vector2(132.0, 132.0)
	_portal_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portal_ring.pivot_offset = Vector2(66.0, 66.0)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	pstyle.border_color = accent
	pstyle.set_border_width_all(4)
	pstyle.set_corner_radius_all(66)
	_portal_ring.add_theme_stylebox_override("panel", pstyle)
	var portal_txt := Label.new()
	portal_txt.text = "SSR" if best_r == "SSR" else best_r
	portal_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portal_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portal_txt.add_theme_font_size_override("font_size", 32)
	portal_txt.add_theme_color_override("font_color", accent)
	_portal_ring.add_child(portal_txt)
	_vbox.add_child(_portal_ring)

	# Scrollable Cards Reveal Grid (Phase 2)
	_cards_scroll = ScrollContainer.new()
	_cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards_scroll.scroll_deadzone = 12
	_cards_scroll.visible = false
	_vbox.add_child(_cards_scroll)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "RevealCardsGrid"
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 8)
	_cards_grid.add_theme_constant_override("v_separation", 8)
	_cards_scroll.add_child(_cards_grid)

	for item in _results:
		var r := str(item.get("rarity", "N"))
		var col := GACHA.rarity_color(r)
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.06, 0.12, 0.20, 0.96)
		st.border_color = col
		st.set_border_width_all(2 if r in ["SSS", "SSR", "SR"] else 1)
		st.set_corner_radius_all(8)
		st.content_margin_left = 8
		st.content_margin_right = 8
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", st)
		var tag := "★ 新獲得" if bool(item.get("is_new", false)) else ("升星 Lv.%d" % int(item.get("level", 1)))
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		var icon_rect := TextureRect.new()
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.custom_minimum_size = Vector2(44.0, 44.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = EQUIP_ICONS.get_item_icon(str(item.get("category", "relic")), r, str(item.get("id", "")))
		row.add_child(icon_rect)
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "[%s・%s]\n%s\n%s" % [r, str(item.get("category_label", "聖物")), str(item.get("name", "")), tag]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", col)
		row.add_child(lbl)
		card.add_child(row)
		card.modulate.a = 0.0
		card.scale = Vector2(0.82, 0.82)
		_cards_grid.add_child(card)
		_card_nodes.append(card)

	_action_btn = Button.new()
	_action_btn.name = "RevealActionBtn"
	_action_btn.text = "跳過動畫"
	_action_btn.custom_minimum_size = Vector2(0.0, 50.0)
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.add_theme_font_size_override("font_size", 17)
	_action_btn.pressed.connect(_on_action_pressed)
	_vbox.add_child(_action_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	# R93.2：第一次排版時標題（自動換行）還沒有寬度，會被算成很多行，整欄被撐得比畫面高，
	# 之後不會自己縮回去：橫向十連抽第 10 張卡被切掉、「收下全部」按鈕跑到畫面外。等一格再排一次。
	call_deferred("_apply_layout")
	_play_summon_sequence(best_r)


func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_vbox):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0 or raw_vp.y <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var vp_size := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var insets := MOBILE_TUNING.safe_insets(vp_size)
	var margin_l := maxf(16.0, float(insets.left) + 12.0)
	var margin_r := maxf(16.0, float(insets.right) + 12.0)
	var margin_t := maxf(16.0, float(insets.top) + 12.0)
	var margin_b := maxf(18.0, float(insets.bottom) + 14.0)
	_vbox.position = Vector2(margin_l, margin_t)
	_vbox.size = Vector2(maxf(200.0, vp_size.x - margin_l - margin_r), maxf(240.0, vp_size.y - margin_t - margin_b))
	if is_instance_valid(_cards_grid):
		var is_portrait := vp_size.y > vp_size.x
		var is_mobile := MOBILE_TUNING.use_mobile_ui(vp_size)
		_cards_grid.columns = 2 if (is_portrait or vp_size.x < 760.0) else (3 if is_mobile else (5 if _results.size() >= 5 else maxi(1, _results.size())))

func _play_sfx(sfx_id: String, gain_db: float = -4.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.play_sfx(sfx_id, false, gain_db)

func _process(delta: float) -> void:
	if _revealed_all:
		return
	_failsafe_timer += delta
	if _failsafe_timer >= 1.6:
		_finish_reveal()

func _play_summon_sequence(best_r: String) -> void:
	_play_sfx("gacha_roll", -4.0)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween = tw
	tw.tween_property(_portal_ring, "scale", Vector2(1.22, 1.22), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_portal_ring, "scale", Vector2(0.92, 0.92), 0.14).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		if _revealed_all:
			return
		_portal_ring.visible = false
		_cards_scroll.visible = true
		if best_r in ["SSS", "SSR"]:
			_play_sfx("gacha_ssr", -2.0)
		elif best_r == "SR":
			_play_sfx("gacha_sr", -3.0)
		else:
			_play_sfx("gacha_open", -4.0)
		_reveal_cards_staggered())

func _reveal_cards_staggered() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var ctw := create_tween()
	ctw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween = ctw
	for i in range(_card_nodes.size()):
		var node := _card_nodes[i]
		var r := str(_results[i].get("rarity", "N"))
		ctw.tween_callback(func():
			if _revealed_all or not is_instance_valid(node):
				return
			if i > 0:
				_play_sfx("gacha_ssr" if r == "SSR" else ("gacha_sr" if r == "SR" else "gacha_open"), -6.0))
		ctw.tween_property(node, "modulate:a", 1.0, 0.08)
		ctw.parallel().tween_property(node, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ctw.tween_callback(func():
		_finish_reveal())

func _finish_reveal() -> void:
	_revealed_all = true
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if is_instance_valid(_portal_ring):
		_portal_ring.visible = false
	if is_instance_valid(_cards_scroll):
		_cards_scroll.visible = true
	for node in _card_nodes:
		if is_instance_valid(node):
			node.modulate.a = 1.0
			node.scale = Vector2.ONE
	if is_instance_valid(_action_btn):
		_action_btn.text = "收下全部（關閉）"
	# R93.2：卡片區出現後重排一次，整欄維持在畫面內，卡片多出來的部分在卡片區裡捲動。
	call_deferred("_apply_layout")

func _on_action_pressed() -> void:
	if not _revealed_all:
		_close_unlock_msec = Time.get_ticks_msec() + 400
		_finish_reveal()
		return
	if Time.get_ticks_msec() < _close_unlock_msec:
		return
	queue_free()
