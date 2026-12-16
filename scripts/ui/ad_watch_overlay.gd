extends CanvasLayer

# R82/R91: Rewarded-Ad Countdown Overlay with CenterContainer layout, clear reward preview,
# high-contrast claim CTA, and guaranteed floating reward confirmation toast.

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")

const WATCH_DURATION_SEC := 3.0

var _offer_id: String = ""
var _on_earned: Callable = Callable()
var _on_closed: Callable = Callable()
var _remaining: float = WATCH_DURATION_SEC
const TITLE_COUNTING := "★ 激勵補給倒數中"
const TITLE_DONE := "★ 激勵補給已完成"
const STATUS_FONT_SIZE := 22
const STATUS_FONT_MIN := 12
var _completed: bool = false
var _claimed: bool = false

var _root_ctrl: Control
var _center: CenterContainer
var _panel: PanelContainer
var _status_lbl: Label
var _title_lbl: Label
var _progress_bar: ProgressBar
var _claim_btn: Button
var _abandon_btn: Button
var _btn_wait_style: StyleBoxFlat
var _btn_ready_style: StyleBoxFlat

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
	bg.color = Color(0.01, 0.02, 0.05, 0.90)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(bg)

	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(_center)

	_panel = PanelContainer.new()
	_panel.name = "AdWatchPanel"
	_panel.custom_minimum_size = Vector2(320.0, 0.0)
	if ResourceLoader.exists("res://assets/art/r91/ui_panel_frame.webp"):
		var ptex := load("res://assets/art/r91/ui_panel_frame.webp") as Texture2D
		if ptex != null:
			var pst := StyleBoxTexture.new()
			pst.texture = ptex
			pst.texture_margin_left = 36.0
			pst.texture_margin_right = 36.0
			pst.texture_margin_top = 36.0
			pst.texture_margin_bottom = 36.0
			pst.content_margin_left = 26.0
			pst.content_margin_right = 26.0
			pst.content_margin_top = 34.0
			pst.content_margin_bottom = 26.0
			_panel.add_theme_stylebox_override("panel", pst)
	if not _panel.has_theme_stylebox_override("panel"):
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.06, 0.11, 0.20, 0.98)
		st.border_color = Color("ffcf5c")
		st.set_border_width_all(2)
		st.set_corner_radius_all(14)
		st.content_margin_left = 20
		st.content_margin_right = 20
		st.content_margin_top = 18
		st.content_margin_bottom = 18
		_panel.add_theme_stylebox_override("panel", st)
	_center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(vbox)

	var title := Label.new()
	title.name = "AdWatchTitle"
	title.text = TITLE_COUNTING
	_title_lbl = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("ffe38a"))
	vbox.add_child(title)

	var gm := get_node_or_null("/root/GameManager")
	var clears_n := (gm.get("campaign_clears") as Array).size() if gm != null and gm.get("campaign_clears") is Array else 0
	var offer := AD_REWARDS.dynamic_offer(_offer_id, clears_n)
	var reward_summary := _build_reward_preview(offer)
	var desc := Label.new()
	desc.text = reward_summary
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color("d8f0ff"))
	vbox.add_child(desc)

	_status_lbl = Label.new()
	_status_lbl.name = "AdCountdownLabel"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", STATUS_FONT_SIZE)
	# R94 A2：倒數中與完成後狀態列一樣高、不撐寬面板（字放不下就縮字，最小 12px），領獎鍵才不會跳。
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.custom_minimum_size = Vector2(0.0, ceilf(_status_lbl.get_theme_font("font").get_height(STATUS_FONT_SIZE)))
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

	_btn_wait_style = StyleBoxFlat.new()
	_btn_wait_style.bg_color = Color(0.14, 0.18, 0.26, 0.90)
	_btn_wait_style.border_color = Color(0.36, 0.45, 0.56, 0.85)
	_btn_wait_style.set_border_width_all(1)
	_btn_wait_style.set_corner_radius_all(10)

	_btn_ready_style = StyleBoxFlat.new()
	_btn_ready_style.bg_color = Color(0.09, 0.48, 0.30, 1.0)
	_btn_ready_style.border_color = Color("ffe38a")
	_btn_ready_style.set_border_width_all(2)
	_btn_ready_style.set_corner_radius_all(10)

	_claim_btn = Button.new()
	_claim_btn.name = "AdClaimBtn"
	_claim_btn.text = "廣告播放中（請稍候）"
	_claim_btn.disabled = true
	_claim_btn.custom_minimum_size = Vector2(0.0, 52.0)
	_claim_btn.add_theme_font_size_override("font_size", 17)
	_claim_btn.add_theme_stylebox_override("disabled", _btn_wait_style)
	_claim_btn.add_theme_stylebox_override("normal", _btn_ready_style)
	_claim_btn.add_theme_stylebox_override("hover", _btn_ready_style)
	_claim_btn.add_theme_stylebox_override("pressed", _btn_ready_style)
	_claim_btn.add_theme_color_override("font_color", Color("ffffff"))
	_claim_btn.pressed.connect(_on_claim_pressed)
	vbox.add_child(_claim_btn)

	_abandon_btn = Button.new()
	_abandon_btn.name = "AdAbandonBtn"
	_abandon_btn.text = "放棄獎勵（提前關閉）"
	_abandon_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_abandon_btn.add_theme_font_size_override("font_size", 13)
	_abandon_btn.pressed.connect(_on_abandon_pressed)
	vbox.add_child(_abandon_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_update_visuals()

func _build_reward_preview(offer: Dictionary) -> String:
	if not offer.is_empty():
		var detail := AD_REWARDS.offer_reward_summary(offer)
		return "【%s】\n%s\n倒數完成後點擊下方綠色按鈕即可入袋！" % [str(offer.get("name", "補給獎勵")), detail]
	match _offer_id:
		"victory_2x_loot":
			return "【結算雙倍獎勵】\n本局殘響＋金幣雙倍，再加贈 契約券 +1！\n倒數完成後點擊下方綠色按鈕即可入袋！"
		"defeat_revive":
			return "【戰場滿血復活】\n隊長立即滿血原地復活並獲得 3 秒無敵清場！\n倒數完成後點擊下方綠色按鈕繼續戰鬥！"
		"level_up_take_all":
			return "【升級三招全拿】\n本輪三個強化選項一次全部收入囊中！\n倒數完成後點擊下方綠色按鈕即可生效！"
		"ad_limited_pull":
			return "【每日免費限定召喚】\n免費抽取廣告限定頂級神裝池（5 抽必中 SSR+）！\n倒數完成後點擊下方綠色按鈕立即揭曉！"
		"afk_double":
			return "【離線巡邏雙倍領取】\n本次掛機巡邏收益全部翻倍（×2）！\n倒數完成後點擊下方綠色按鈕立即入袋！"
		"boss_wheel_free_spin":
			return "【首領幸運轉盤免費轉】\n免消耗鑰匙轉動一次首領轉盤，必得殘響、核心或契約券！\n倒數完成後點擊下方綠色按鈕立即揭曉！"
		_:
			return "倒數完成後點擊下方綠色按鈕即可領取獎勵；提前關閉將無法獲得獎勵。"

func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_panel):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var w := clampf(vp.x - 40.0, 280.0, 460.0)
	_panel.custom_minimum_size = Vector2(w, 0.0)
	_panel.size = Vector2(w, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _completed:
			_on_claim_pressed()
		else:
			_on_abandon_pressed()
	elif event.is_action_pressed("ui_accept") and _completed:
		get_viewport().set_input_as_handled()
		_on_claim_pressed()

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
		# R93.2：倒數結束後標題還寫「倒數中」，跟下面的「觀看完成」矛盾。
		if is_instance_valid(_title_lbl):
			_title_lbl.text = TITLE_DONE
		_status_lbl.text = "✓ 觀看完成！請點擊下方領取"
		_status_lbl.add_theme_color_override("font_color", Color("8ae0b2"))
		_claim_btn.disabled = false
		_claim_btn.text = "✓ 立即領取獎勵"
		# R94 A2：原本把「放棄獎勵」藏起來，面板矮 52px、置中後領獎鍵往下跳約 26px（手 016→017），
		# 手指放在原位會點空。改成透明、停用、點不到，但保留原本的位置。
		_abandon_btn.disabled = true
		_abandon_btn.modulate.a = 0.0
		_abandon_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_abandon_btn.focus_mode = Control.FOCUS_NONE
		_fit_status_font()
	else:
		_status_lbl.text = "剩餘 %d 秒" % int(ceil(_remaining))
		_claim_btn.disabled = true
		_claim_btn.text = "廣告播放中（剩 %d 秒）" % int(ceil(_remaining))
		_fit_status_font()


func _fit_status_font() -> void:
	# 狀態列寬度固定跟著面板；字太長就縮字，不換行、不撐高。
	var font := _status_lbl.get_theme_font("font")
	var available := _status_lbl.size.x if _status_lbl.size.x > 1.0 else _panel.custom_minimum_size.x - 52.0
	var font_size := STATUS_FONT_SIZE
	while font_size > STATUS_FONT_MIN and font.get_string_size(_status_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		font_size -= 1
	_status_lbl.add_theme_font_size_override("font_size", font_size)

func _restore_audio() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_ad_audio_paused"):
		am.call("set_ad_audio_paused", false)

static func _show_reward_toast(tree: SceneTree, offer_id: String) -> void:
	if tree == null or tree.root == null:
		return
	var offer := AD_REWARDS.offer_def(offer_id)
	var msg := "✓ 獎勵已領取入袋！"
	if not offer.is_empty():
		var parts: Array[String] = []
		if int(offer.get("shards", 0)) > 0:
			parts.append("殘響 +%d" % int(offer.shards))
		if int(offer.get("tickets", 0)) > 0:
			parts.append("契約券 +%d" % int(offer.tickets))
		if int(offer.get("cores", 0)) > 0:
			parts.append("核心 +%d" % int(offer.cores))
		msg = "✓ 已領取【%s】（%s）" % [str(offer.get("name", "補給")), "・".join(parts)]
	var old := tree.root.get_node_or_null("AdRewardToast")
	if old != null:
		old.queue_free()
	var toast := CanvasLayer.new()
	toast.name = "AdRewardToast"
	toast.layer = 64
	toast.process_mode = Node.PROCESS_MODE_ALWAYS
	var wrap := CenterContainer.new()
	wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wrap.offset_top = 24.0
	wrap.offset_bottom = 84.0
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(wrap)
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.24, 0.16, 0.96)
	st.border_color = Color("8ae0b2")
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	box.add_theme_stylebox_override("panel", st)
	wrap.add_child(box)
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color("ffe38a"))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)
	tree.root.add_child(toast)
	var tw := toast.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(2.0)
	tw.tween_property(box, "modulate:a", 0.0, 0.35)
	tw.tween_callback(toast.queue_free)

func _on_claim_pressed() -> void:
	if not _completed or _claimed:
		return
	_claimed = true
	_restore_audio()
	var tree := get_tree()
	if _on_earned.is_valid():
		_on_earned.call(_offer_id)
	if _on_closed.is_valid():
		_on_closed.call()
	_show_reward_toast(tree, _offer_id)
	queue_free()

func _on_abandon_pressed() -> void:
	if _claimed:
		return
	_claimed = true
	_restore_audio()
	if _on_closed.is_valid():
		_on_closed.call()
	queue_free()
