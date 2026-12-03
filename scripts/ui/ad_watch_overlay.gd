extends CanvasLayer

# R82: Mandatory Rewarded-Ad Countdown Overlay (prevents instant free ad rewards without waiting).

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

const WATCH_DURATION_SEC := 5.0

var _offer_id: String = ""
var _on_earned: Callable = Callable()
var _on_closed: Callable = Callable()
var _remaining: float = WATCH_DURATION_SEC
var _completed: bool = false
var _claimed: bool = false

var _root_ctrl: Control
var _panel: PanelContainer
var _status_lbl: Label
var _progress_bar: ProgressBar
var _claim_btn: Button
var _abandon_btn: Button

static func present(tree: SceneTree, offer_id: String, on_earned: Callable, on_closed: Callable = Callable()) -> CanvasLayer:
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null("AdWatchOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/ad_watch_overlay.gd")
	var ov: CanvasLayer = script_res.new()
	ov.name = "AdWatchOverlay"
	ov._offer_id = offer_id
	ov._on_earned = on_earned
	ov._on_closed = on_closed
	tree.root.add_child(ov)
	return ov

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 62
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_ad_audio_paused"):
		am.call("set_ad_audio_paused", true)

	_root_ctrl = Control.new()
	_root_ctrl.name = "AdWatchRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.05, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(bg)

	_panel = PanelContainer.new()
	_panel.name = "AdWatchPanel"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.10, 0.18, 0.98)
	st.border_color = Color("ffcf5c")
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", st)
	_root_ctrl.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "★ 激勵廣告播放中（看完領取獎勵）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("ffe38a"))
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "請等待倒數完成後點擊領取；提前關閉將無法獲得獎勵。"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color("c9e3f5"))
	vbox.add_child(desc)

	_status_lbl = Label.new()
	_status_lbl.name = "AdCountdownLabel"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 22)
	_status_lbl.add_theme_color_override("font_color", Color("6fd4ff"))
	vbox.add_child(_status_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "AdProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = WATCH_DURATION_SEC
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, 14.0)
	vbox.add_child(_progress_bar)

	_claim_btn = Button.new()
	_claim_btn.name = "AdClaimBtn"
	_claim_btn.text = "廣告播放中（請稍候）"
	_claim_btn.disabled = true
	_claim_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_claim_btn.pressed.connect(_on_claim_pressed)
	vbox.add_child(_claim_btn)

	_abandon_btn = Button.new()
	_abandon_btn.name = "AdAbandonBtn"
	_abandon_btn.text = "放棄獎勵（提前關閉）"
	_abandon_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_abandon_btn.pressed.connect(_on_abandon_pressed)
	vbox.add_child(_abandon_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_update_visuals()

func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_panel):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var w := minf(vp.x - 32.0, 460.0)
	var h := minf(vp.y - 48.0, 320.0)
	_panel.size = Vector2(maxf(240.0, w), maxf(240.0, h))
	_panel.position = Vector2((vp.x - _panel.size.x) * 0.5, (vp.y - _panel.size.y) * 0.5)

func _process(delta: float) -> void:
	if _completed:
		return
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining <= 0.0:
		_completed = true
	_update_visuals()

func advance_time_for_test(seconds: float) -> void:
	_process(seconds)

func _update_visuals() -> void:
	if not is_instance_valid(_status_lbl):
		return
	_progress_bar.value = WATCH_DURATION_SEC - _remaining
	if _completed:
		_status_lbl.text = "✓ 觀看完成！可以領取獎勵"
		_status_lbl.add_theme_color_override("font_color", Color("8ae0b2"))
		_claim_btn.disabled = false
		_claim_btn.text = "✓ 領取獎勵"
		_abandon_btn.visible = false
	else:
		_status_lbl.text = "剩餘 %d 秒" % int(ceil(_remaining))
		_claim_btn.disabled = true
		_claim_btn.text = "廣告播放中（剩 %d 秒）" % int(ceil(_remaining))

func _restore_audio() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_ad_audio_paused"):
		am.call("set_ad_audio_paused", false)

func _on_claim_pressed() -> void:
	if not _completed or _claimed:
		return
	_claimed = true
	_restore_audio()
	if _on_earned.is_valid():
		_on_earned.call(_offer_id)
	if _on_closed.is_valid():
		_on_closed.call()
	queue_free()

func _on_abandon_pressed() -> void:
	_restore_audio()
	if _on_closed.is_valid():
		_on_closed.call()
	queue_free()
