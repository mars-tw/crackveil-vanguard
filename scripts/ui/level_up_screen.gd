extends CanvasLayer

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const MOBILE_CONFIRM_WINDOW_MSEC := 350
const ICON_XP := preload("res://assets/art/icon_xp.png")
const ICON_HEALTH := preload("res://assets/art/icon_health.png")
const ICON_GOLD := preload("res://assets/art/icon_gold.png")
const UPGRADE_PREVIEW := preload("res://scripts/services/upgrade_preview.gd")
const PROBE := preload("res://scripts/services/qa_bridge.gd")
const R33_ANIMATION := preload("res://scripts/animation/true_animation_library.gd")
const R9_ICONS := {
	"damage": preload("res://assets/art/r86/icon_damage.webp"),
	"cooldown": preload("res://assets/art/r86/icon_cooldown.webp"),
	"projectiles": preload("res://assets/art/r86/icon_projectiles.webp"),
	"qualitative": preload("res://assets/art/r86/icon_qualitative.webp"),
	"evolution": preload("res://assets/art/r86/icon_evolution.webp"),
	"recruit": preload("res://assets/art/r86/icon_recruit.webp"),
	"speed": preload("res://assets/art/r86/icon_speed.webp"),
	"hp": preload("res://assets/art/r86/icon_hp.webp"),
	"pickup": preload("res://assets/art/r86/icon_pickup.webp"),
	"supply": preload("res://assets/art/r86/icon_supply.webp"),
}
const SPRITE_LOADER := preload("res://scripts/services/sprite_loader.gd")
const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const DRAG_GUARD := preload("res://scripts/ui/drag_guard.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
# R94.1（體驗試玩手 029→030：升級卡剛好在玩家點陣形鈕時跳出，第三張卡就在陣形鈕的位置，點成選卡）：
# 升級卡出現後 TAP_GUARD_SECONDS 秒內不接受點擊；卡片出現時還按著的那根手指，放開也不算（tap_guard.gd，
# 和結算、出擊整備同一套）。鍵盤 1／2／3 不受影響。
const TAP_GUARD := preload("res://scripts/ui/tap_guard.gd")
const TAP_GUARD_SECONDS := 0.5
var tap_guard: Node
# R94.2（第三次體驗試玩手 022、023；橫 011、013、015a、015：陣形鈕在第三張卡的範圍裡，點陣形鈕常變成選卡）：
# 升級卡出現後 HUD_BUTTON_GUARD_SECONDS 秒內，點在陣形鈕（和旁邊的衝刺、技能鈕）位置的那一下不算，不會選到卡。
# 0.5 秒的全畫面保護照舊。橫 015a→015 那一次：試玩的畫面慢，拍完 015a 再點下去時卡片已經出現超過 0.5 秒，
# 0.5 秒保護已經結束，所以照常選卡；真人看到卡片跳出到手指停下也常超過 0.5 秒，所以按鈕位置多擋一段時間。
const HUD_BUTTON_GUARD_SECONDS := 2.0
var hud_button_guard: Node

signal upgrade_selected(upgrade: Dictionary)

var root: Control
var panel: Panel
var title_label: Label
var progress_label: Label
var card_scroll: ScrollContainer
var card_grid: GridContainer
var option_buttons: Array[Button] = []
var ad_take_all_button: Button = null
var ad_prompt: ColorRect
var ad_busy := false
var offer_round := 0
var confirm_after := 0
var _last_options: Array = []
var pending_mobile_confirm_button: Button = null
var pending_mobile_confirm_started_msec: int = 0
# R93.2：直向時三張卡要一次放得下。高度不夠放原本的直式卡（圖示在上）時改成精簡卡（圖示在左上、標題在右）。
var compact_cards := false
const PORTRAIT_CARD_FLOOR := 200.0
# 精簡卡：卡片間距較小；高度不夠時最低 180（390×844 以上的手機算出來都在 200 以上）。
const COMPACT_CARD_GAP := 12.0
const COMPACT_CARD_FLOOR := 180.0
const COMPACT_ICON := 44.0
# 橫向卡片可用高度低於這個值（手機橫拿）也改精簡卡。
const LANDSCAPE_COMPACT_BELOW := 300.0
# 面板最多能長到的高度（_fit_card_text 量到實際字高後，卡片放不下時面板往上下長）。
var _panel_max_height := 0.0
# R94.3：這次排版有沒有套用平板整頁放大（手機、桌機一定是 false）。
var _page_zoomed := false
# R94.3：放大時把整頁錨點改成左上角錨點（不放大時改回來）。
var _zoom_set_anchors := false
# R94.3：放大後的頁面至少要有 iPad mini（744×1133）放大後的大小，三張卡才排得下。
# 比它小的平板（折疊機 673×841 這類）放大後卡片放不下，維持原尺寸。
const PAGE_ZOOM_MIN_SHORT := 540.0
const PAGE_ZOOM_MIN_LONG := 820.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build_ui()
	if not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)
	root.visible = false


func _build_ui() -> void:
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	tap_guard = TAP_GUARD.new()
	tap_guard.watch = root
	add_child(tap_guard)
	hud_button_guard = TAP_GUARD.new()
	hud_button_guard.name = "HudButtonGuard"
	hud_button_guard.watch = root
	add_child(hud_button_guard)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	panel = Panel.new()
	panel.name = "Panel"
	root.add_child(panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(panel, true, Color("6fc4cf"), 24.0)

	title_label = Label.new()
	title_label.text = "選擇升級"
	title_label.anchor_left = 0.0
	title_label.anchor_right = 1.0
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", Color(0.74, 0.97, 1.0, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.36, 0.55, 0.85))
	title_label.add_theme_constant_override("outline_size", 2)
	panel.add_child(title_label)

	progress_label = Label.new()
	progress_label.name = "RunProgress"
	progress_label.anchor_right = 1.0
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress_label.add_theme_color_override("font_color", Color(0.72, 0.86, 0.93))
	panel.add_child(progress_label)

	card_scroll = ScrollContainer.new()
	card_scroll.name = "CardScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.anchor_left = 0.0
	card_scroll.anchor_right = 1.0
	card_scroll.anchor_top = 0.0
	card_scroll.anchor_bottom = 1.0
	panel.add_child(card_scroll)

	card_grid = GridContainer.new()
	card_grid.name = "CardGrid"
	card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_grid.add_theme_constant_override("h_separation", 18)
	card_grid.add_theme_constant_override("v_separation", 14)
	card_scroll.add_child(card_grid)

	# R93：R78 把這顆錨在 root 右上角；手機上 root 是整個畫面、字又被放大，按鈕超出右邊並壓住標題。
	# 改放進面板，由 _layout_take_all_button 排：橫向放在標題列右側（放得下時），否則面板底部一列。
	ad_take_all_button = Button.new()
	ad_take_all_button.name = "AdTakeAllSkillsBtn"
	ad_take_all_button.text = "看廣告領全部升級"
	ad_take_all_button.visible = false
	ad_take_all_button.add_theme_font_size_override("font_size", 14)
	var astyle := StyleBoxFlat.new()
	astyle.bg_color = Color(0.24, 0.16, 0.03, 0.96)
	astyle.border_color = Color("ffcf5c")
	astyle.set_border_width_all(2)
	astyle.set_corner_radius_all(8)
	ad_take_all_button.add_theme_stylebox_override("normal", astyle)
	ad_take_all_button.add_theme_color_override("font_color", Color("ffe89e"))
	ad_take_all_button.pressed.connect(_on_ad_take_all_pressed)
	panel.add_child(ad_take_all_button)
	_build_ad_prompt()
	_apply_responsive_layout()


func _build_ad_prompt() -> void:
	ad_prompt = ColorRect.new()
	ad_prompt.name = "ConfirmReward"
	ad_prompt.color = Color(0.01, 0.025, 0.06, 0.90)
	ad_prompt.set_anchors_preset(Control.PRESET_FULL_RECT)
	ad_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(ad_prompt)
	ad_prompt.hide()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ad_prompt.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 266
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var label := Label.new()
	label.text = "要觀看廣告嗎？\n看完可領取這次全部升級。\n也可以免費選擇一項。"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	box.add_child(label)
	for action in ["Cancel", "Confirm"]:
		var button := Button.new()
		button.name = action
		button.custom_minimum_size.y = 48
		button.text = "返回選擇" if action == "Cancel" else "確認觀看廣告"
		button.add_theme_font_size_override("font_size", 16)
		button.pressed.connect(_cancel_ad if action == "Cancel" else _confirm_ad)
		box.add_child(button)


func show_options(options: Array) -> void:
	offer_round += 1
	ad_busy = false
	ad_prompt.hide()
	_last_options = options.duplicate(true)
	if ad_take_all_button != null:
		var quota_rem: int = MetaProgress.remaining_ad_quota("level_up_all") if MetaProgress.has_method("remaining_ad_quota") else MetaProgress.remaining_ad_rewards_today()
		ad_take_all_button.visible = options.size() >= 2 and (not bool(GameManager.get("run_take_all_used"))) and quota_rem > 0
		ad_take_all_button.disabled = false
	for child in card_grid.get_children():
		card_grid.remove_child(child)
		child.queue_free()
	option_buttons.clear()
	pending_mobile_confirm_button = null
	pending_mobile_confirm_started_msec = 0
	title_label.text = "Lv.%d · 選擇升級" % int(GameManager.level)
	if progress_label != null:
		# R94.2：本局第幾次強化（帶等級開局時不再從跨局等級算起）。
		progress_label.text = "第 %d 次強化 · 經驗 %d／%d" % [maxi(1, int(GameManager.run_level_step()) - 1), int(GameManager.xp), int(GameManager.xp_required)]

	for option in options:
		var button := Button.new()
		var title := str(option.get("name", "升級"))
		button.text = ""
		button.tooltip_text = str(option.get("description", ""))
		button.set_meta("option_key", _option_key(option))
		button.set_meta("upgrade_option", option)
		_build_card_content(button, title, UPGRADE_PREVIEW.card_main_text(option), option)
		_apply_card_style(button, option)
		# R93.2：卡片把拖動交給外層捲動區（直拿時三張卡放不下也能用手指捲），手指移動過就不算點選；
		# 原本卡片吃掉滑動手勢，一滑就把手指下那張選走。
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		DRAG_GUARD.watch(button)
		button.pressed.connect(func():
			if DRAG_GUARD.was_dragged(button):
				return
			_on_upgrade_pressed(option))
		button.mouse_entered.connect(_on_card_focus.bind(button, true))
		button.mouse_exited.connect(_on_card_focus.bind(button, false))
		button.focus_entered.connect(_on_card_focus.bind(button, true))
		button.focus_exited.connect(_on_card_focus.bind(button, false))
		card_grid.add_child(button)
		option_buttons.append(button)

	_apply_responsive_layout()
	# R93.2：每次升級都從第一張卡開始看（上次捲到底，下次打開還停在下面）。
	if card_scroll != null:
		card_scroll.scroll_vertical = 0
	root.visible = true
	if tap_guard != null:
		tap_guard.arm(TAP_GUARD_SECONDS)
	if hud_button_guard != null:
		hud_button_guard.protect_rects = hud_action_rects()
		if not hud_button_guard.protect_rects.is_empty():
			hud_button_guard.arm(HUD_BUTTON_GUARD_SECONDS)
	call_deferred("_animate_cards_in")
	call_deferred("_publish_probe")


func is_tap_guard_active() -> bool:
	return tap_guard != null and tap_guard.is_active()


# 戰鬥畫面右下（手機）或左下（平板）的陣形鈕、衝刺鈕、技能鈕在畫面上的位置（視窗座標）。
# 升級卡出現前遊戲先暫停，暫停時這幾顆按鈕已經藏起來，所以不看是否顯示，只看排過版（有大小）的。
func hud_action_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var hud: Node = GameManager.arena.get_node_or_null("HUD") if GameManager != null and is_instance_valid(GameManager.arena) else null
	if hud == null or not hud.has_method("_should_show_touch_controls") or not bool(hud.call("_should_show_touch_controls")):
		return out
	for key in ["formation_button", "dash_button", "active_ability_button", "phone_equipment_button", "summon_button"]:
		var button: Variant = hud.get(key)
		if not (button is Control) or not is_instance_valid(button) or not (button as Control).is_inside_tree():
			continue
		var control := button as Control
		if control.size.x < 1.0 or control.size.y < 1.0:
			continue
		out.append(control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size))
	return out


func is_hud_button_guard_active() -> bool:
	return hud_button_guard != null and hud_button_guard.is_time_guard_active()


func _on_upgrade_pressed(upgrade: Dictionary) -> void:
	if ad_prompt.visible or ad_busy:
		return
	preload("res://scripts/services/haptics.gd").pulse("upgrade")  # R94 A2：選到升級卡的震動提示（只在手機原生版）
	_reset_pending_mobile_confirm()
	root.visible = false
	_publish_probe()
	upgrade_selected.emit(upgrade)


func _on_ad_take_all_pressed() -> void:
	if not root.visible or not ad_take_all_button.visible or ad_busy or ad_prompt.visible or _last_options.size() < 2 or bool(GameManager.get("run_take_all_used")):
		return
	_reset_pending_mobile_confirm()
	confirm_after = Time.get_ticks_msec() + 400
	ad_prompt.show()
	ad_prompt.move_to_front()
	ad_prompt.find_child("Cancel", true, false).grab_focus()


func _cancel_ad() -> void:
	if ad_busy:
		return
	ad_prompt.hide()
	tap_guard.arm(0.25)


func _confirm_ad() -> void:
	if not root.visible or not ad_prompt.visible or ad_busy or Time.get_ticks_msec() < confirm_after or bool(GameManager.get("run_take_all_used")):
		return
	ad_busy = true
	ad_prompt.hide()
	var request_id := offer_round
	var options := _last_options.duplicate(true)
	AD_REWARDS.request_rewarded_ad(get_tree(), "level_up_take_all", func(_id: String):
		if not is_instance_valid(root) or not root.visible or request_id != offer_round or not ad_busy:
			return
		ad_busy = false
		_reset_pending_mobile_confirm()
		root.visible = false
		_publish_probe()
		GameManager.apply_all_level_up_options(options),
		func():
			if request_id == offer_round and is_instance_valid(root) and root.visible:
				ad_busy = false
				tap_guard.arm(0.35))


func _unhandled_input(event: InputEvent) -> void:
	if root == null or not root.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if ad_prompt.visible or ad_busy:
		if event.keycode == KEY_ESCAPE:
			_cancel_ad()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		# Mandatory choice popup: Esc confirms the first card (same as pressing 1), never leaves the run paused.
		if not option_buttons.is_empty():
			_on_upgrade_pressed(option_buttons[0].get_meta("upgrade_option", {}))
			get_viewport().set_input_as_handled()
		return
	var index := int(event.keycode) - KEY_1
	if index >= 0 and index < option_buttons.size():
		_on_upgrade_pressed(option_buttons[index].get_meta("upgrade_option", {}))
		get_viewport().set_input_as_handled()


# Read-only QA reachability receipt for the card rects and shown card text.
func _publish_probe() -> void:
	if root == null or not is_inside_tree():
		return
	var controls := {}
	var texts: Array[String] = []
	for index in range(option_buttons.size()):
		var button := option_buttons[index]
		if button == null or not is_instance_valid(button):
			continue
		controls["card_%d" % index] = button
		var description := button.get_node_or_null("CardDescription") as Label
		var card_title := button.get_node_or_null("CardTitle") as Label
		texts.append((card_title.text if card_title != null else "") + "|" + (description.text if description != null else ""))
	PROBE.publish("level_up", MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size), controls, {"visible": root.visible, "cards": texts})


func hide_screen() -> void:
	offer_round += 1
	ad_busy = false
	if ad_prompt != null:
		ad_prompt.hide()
	if root != null:
		root.visible = false
		_publish_probe()
	_reset_pending_mobile_confirm()


func _button_for_option(upgrade: Dictionary) -> Button:
	var key := _option_key(upgrade)
	for button in option_buttons:
		if button == null or not is_instance_valid(button):
			continue
		if str(button.get_meta("option_key", "")) == key:
			return button
	return null


func _option_key(option: Dictionary) -> String:
	return "%s|%s|%s" % [
		str(option.get("name", "")),
		str(option.get("description", "")),
		str(option.get("upgrade_category", ""))
	]


func _reset_pending_mobile_confirm() -> void:
	if pending_mobile_confirm_button != null and is_instance_valid(pending_mobile_confirm_button):
		_kill_card_tween(pending_mobile_confirm_button, "selection_tween")
		if bool(pending_mobile_confirm_button.get_meta("confirm_had_normal_override", false)):
			var base_style := pending_mobile_confirm_button.get_meta("confirm_base_normal_style") as StyleBox
			pending_mobile_confirm_button.add_theme_stylebox_override("normal", base_style)
		else:
			pending_mobile_confirm_button.remove_theme_stylebox_override("normal")
		pending_mobile_confirm_button.remove_meta("confirm_had_normal_override")
		pending_mobile_confirm_button.remove_meta("confirm_base_normal_style")
	pending_mobile_confirm_button = null
	pending_mobile_confirm_started_msec = 0
	if title_label != null:
		title_label.text = "Lv.%d · 選擇升級" % int(GameManager.level)


func _set_pending_mobile_confirm(button: Button, now_msec: int) -> void:
	_reset_pending_mobile_confirm()
	if button == null:
		return
	pending_mobile_confirm_button = button
	pending_mobile_confirm_started_msec = now_msec
	button.set_meta("confirm_had_normal_override", button.has_theme_stylebox_override("normal"))
	button.set_meta("confirm_base_normal_style", button.get_theme_stylebox("normal").duplicate())
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = Color(0.08, 0.18, 0.24, 0.98)
	highlight.border_color = Color(0.42, 0.96, 1.0, 1.0)
	highlight.set_border_width_all(4)
	highlight.set_corner_radius_all(8)
	highlight.shadow_color = Color(0.2, 0.88, 1.0, 0.35)
	highlight.shadow_size = 8
	highlight.content_margin_left = 12.0
	highlight.content_margin_right = 12.0
	highlight.content_margin_top = 12.0
	highlight.content_margin_bottom = 12.0
	button.add_theme_stylebox_override("normal", highlight)
	_start_selected_glow(button, highlight)
	if title_label != null:
		title_label.text = "再點高亮卡確認 · 點別張切換"


func _is_evolution_option(option: Dictionary) -> bool:
	return str(option.get("upgrade_category", "")) == "evolution"


func _build_card_content(button: Button, title: String, description: String, option: Dictionary) -> void:
	button.clip_contents = true
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(button, false, _upgrade_accent(option), 14.0)
	var icon := TextureRect.new()
	icon.name = "UpgradeIcon"
	icon.texture = _upgrade_icon(option)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)

	var category := Label.new()
	category.name = "CategoryLabel"
	category.text = _upgrade_category_text(option)
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	category.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	category.mouse_filter = Control.MOUSE_FILTER_IGNORE
	category.add_theme_color_override("font_color", _upgrade_accent(option))
	button.add_child(category)

	var card_title := Label.new()
	card_title.name = "CardTitle"
	card_title.text = title
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_title.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0))
	button.add_child(card_title)

	var card_description := Label.new()
	card_description.name = "CardDescription"
	card_description.text = description
	card_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	card_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_description.add_theme_color_override("font_color", Color(0.78, 0.88, 0.94))
	button.add_child(card_description)
	var card_secondary := Label.new()
	card_secondary.name = "CardSecondary"
	card_secondary.text = UPGRADE_PREVIEW.card_secondary_text(option)
	card_secondary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_secondary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card_secondary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_secondary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_secondary.add_theme_color_override("font_color", Color(0.55, 0.68, 0.76))
	button.add_child(card_secondary)


func card_icon_width_ratio(button: Button) -> float:
	var icon := button.get_node_or_null("UpgradeIcon") as Control
	if icon == null or button.size.x <= 0.0:
		return 0.0
	return icon.size.x / button.size.x
func card_content_fill_ratio(button: Button) -> float:
	if button.size.y <= 0.0:
		return 0.0
	var lowest := 0.0
	for name in ["UpgradeIcon", "CategoryLabel", "CardTitle", "CardDescription", "CardSecondary"]:
		var node := button.get_node_or_null(name) as Control
		if node != null and node.visible:
			lowest = maxf(lowest, node.position.y + node.size.y)
	return clampf(lowest / button.size.y, 0.0, 1.0)
func _upgrade_icon(option: Dictionary) -> Texture2D:
	var key := UPGRADE_PREVIEW.icon_key(option)
	if R9_ICONS.has(key):
		return R9_ICONS[key]
	return ICON_XP

func _upgrade_category_text(option: Dictionary) -> String:
	if str(option.get("id", "")) == "recruit_hero":
		return "招募隊友"
	if _is_evolution_option(option):
		return "武器進化"
	match str(option.get("upgrade_category", "standard")):
		"qualitative":
			# R94.3：「質變強化」改白話（體驗試玩手 013）。
			return "武器新效果"
		"fallback":
			return "裂隙補給"
		_:
			return "戰術升級"


func _upgrade_accent(option: Dictionary) -> Color:
	if _is_evolution_option(option):
		return Color(1.0, 0.78, 0.3)
	if str(option.get("upgrade_category", "")) == "qualitative":
		return Color(0.76, 0.62, 1.0)
	return Color(0.42, 0.9, 1.0)


func _layout_card_content(button: Button, portrait: bool, mobile: bool) -> void:
	var icon := button.get_node_or_null("UpgradeIcon") as TextureRect
	var category := button.get_node_or_null("CategoryLabel") as Label
	var card_title := button.get_node_or_null("CardTitle") as Label
	var description := button.get_node_or_null("CardDescription") as Label
	var secondary := button.get_node_or_null("CardSecondary") as Label
	if icon == null or category == null or card_title == null or description == null:
		return
	if compact_cards:
		_layout_compact_card(icon, category, card_title, description, secondary, mobile)
		return
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var card_width := maxf(button.size.x, button.custom_minimum_size.x)
	var icon_size := clampf(card_width * 0.30, 48.0, 96.0) if card_width > 0.0 else (58.0 if mobile and portrait else 48.0)
	var icon_top := 16.0 if mobile else 14.0
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.offset_left = -icon_size * 0.5
	icon.offset_right = icon_size * 0.5
	icon.offset_top = icon_top
	icon.offset_bottom = icon_top + icon_size
	category.anchor_left = 0.0
	category.anchor_right = 1.0
	category.offset_left = 12.0
	category.offset_right = -12.0
	category.offset_top = icon.offset_bottom + 2.0
	category.offset_bottom = category.offset_top + 24.0
	category.add_theme_font_size_override("font_size", 14 if mobile and portrait else 12)
	card_title.anchor_left = 0.0
	card_title.anchor_right = 1.0
	card_title.offset_left = 14.0
	card_title.offset_right = -14.0
	card_title.offset_top = category.offset_bottom + 2.0
	card_title.offset_bottom = card_title.offset_top + (34.0 if mobile and portrait else 30.0)
	card_title.add_theme_font_size_override("font_size", 19 if mobile and portrait else 17)
	description.anchor_left = 0.0
	description.anchor_right = 1.0
	description.anchor_bottom = 1.0
	description.offset_left = 16.0
	description.offset_right = -16.0
	description.offset_top = card_title.offset_bottom + 5.0
	description.offset_bottom = -54.0
	description.add_theme_font_size_override("font_size", 17 if mobile and portrait else 15 if mobile else 16)
	if secondary != null:
		secondary.anchor_left = 0.0
		secondary.anchor_right = 1.0
		secondary.anchor_top = 1.0
		secondary.anchor_bottom = 1.0
		secondary.offset_left = 16.0
		secondary.offset_right = -16.0
		# Room for two lines: an effect detail plus the bond link.
		secondary.offset_top = -50.0
		secondary.offset_bottom = -10.0
		secondary.add_theme_font_size_override("font_size", 12)
		# Claude R10: grow upward to the real wrapped height (up to three lines)
		# so a third line never runs past the card bottom.
		var secondary_font: Font = secondary.get_theme_font("font")
		var wrap_width := maxf(button.size.x, button.custom_minimum_size.x) - 32.0
		wrap_secondary(secondary, wrap_width)
		if secondary_font != null and wrap_width > 0.0:
			var needed: float = secondary_font.get_multiline_string_size(secondary.text, HORIZONTAL_ALIGNMENT_CENTER, wrap_width, 12).y
			if needed > 38.0:
				secondary.offset_top = -12.0 - needed
				description.offset_bottom = secondary.offset_top - 4.0


## R93.2：精簡卡（直向、高度不夠時）：圖示在左上，分類與標題在圖示右側，說明與副資訊在下方全寬。
## 內容高度約 170～200px，三張卡在手機與平板直拿都能一次看到。
func _layout_compact_card(icon: TextureRect, category: Label, card_title: Label, description: Label, secondary: Label, mobile: bool) -> void:
	var icon_size := COMPACT_ICON
	var pad := 14.0
	icon.anchor_left = 0.0
	icon.anchor_right = 0.0
	icon.offset_left = pad
	icon.offset_right = pad + icon_size
	icon.offset_top = 12.0
	icon.offset_bottom = 12.0 + icon_size
	var text_left := pad + icon_size + 10.0
	category.anchor_left = 0.0
	category.anchor_right = 1.0
	category.offset_left = text_left
	category.offset_right = -pad
	category.offset_top = 12.0
	category.offset_bottom = 32.0
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	category.add_theme_font_size_override("font_size", 13 if mobile else 12)
	card_title.anchor_left = 0.0
	card_title.anchor_right = 1.0
	card_title.offset_left = text_left
	card_title.offset_right = -pad
	card_title.offset_top = 32.0
	card_title.offset_bottom = 12.0 + icon_size + 2.0
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	card_title.add_theme_font_size_override("font_size", 18 if mobile else 17)
	description.anchor_left = 0.0
	description.anchor_right = 1.0
	description.anchor_bottom = 1.0
	description.offset_left = pad
	description.offset_right = -pad
	description.offset_top = 12.0 + icon_size + 4.0
	description.offset_bottom = -44.0
	description.add_theme_font_size_override("font_size", 15)
	if secondary != null:
		secondary.anchor_left = 0.0
		secondary.anchor_right = 1.0
		secondary.anchor_top = 1.0
		secondary.anchor_bottom = 1.0
		secondary.offset_left = pad
		secondary.offset_right = -pad
		secondary.offset_top = -40.0
		secondary.offset_bottom = -8.0
		secondary.add_theme_font_size_override("font_size", 12)
		var compact_card := secondary.get_parent() as Control
		if compact_card != null:
			wrap_secondary(secondary, maxf(compact_card.size.x, compact_card.custom_minimum_size.x) - pad * 2.0)


func _apply_card_style(button: Button, option: Dictionary) -> void:
	var normal := StyleBoxFlat.new()
	var category := str(option.get("upgrade_category", "standard"))
	normal.bg_color = Color(0.035, 0.085, 0.13, 0.97)
	normal.border_color = Color(0.28, 0.72, 0.88, 0.88)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(11)
	normal.shadow_color = Color(0.08, 0.66, 0.86, 0.18)
	normal.shadow_size = 7
	if category == "qualitative":
		normal.bg_color = Color(0.075, 0.055, 0.14, 0.98)
		normal.border_color = Color(0.66, 0.48, 1.0, 0.96)
		normal.shadow_color = Color(0.54, 0.3, 1.0, 0.25)
	elif _is_evolution_option(option):
		normal.bg_color = Color(0.12, 0.07, 0.025, 0.99)
		normal.border_color = Color(1.0, 0.72, 0.22, 1.0)
		normal.set_border_width_all(4)
		normal.shadow_color = Color(1.0, 0.5, 0.12, 0.34)
		normal.shadow_size = 11
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 12.0
	normal.content_margin_bottom = 12.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.08)
	hover.border_color = normal.border_color.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.16)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	var font_color := Color(0.84, 0.96, 1.0)
	if category == "qualitative":
		font_color = Color(0.9, 0.84, 1.0)
	elif _is_evolution_option(option):
		font_color = Color(1.0, 0.91, 0.58)
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color.lightened(0.12))


func _apply_responsive_layout() -> void:
	if panel == null:
		return

	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	viewport_size = MOBILE_TUNING.apply_web_canvas_scale(self, viewport_size, root)
	# R94.3：平板整頁放大（和結算、出擊整備同一套）。iPad 上副資訊、分類、經驗那一行原本只有 12～14px；
	# 頁面照放大前的尺寸排，再整頁放大 1.375 倍。手機、桌機倍數是 1，完全不變。
	var page_zoom := MOBILE_TUNING.page_zoom(viewport_size)
	var page := viewport_size / page_zoom
	if page_zoom > 1.0 and (minf(page.x, page.y) < PAGE_ZOOM_MIN_SHORT or maxf(page.x, page.y) < PAGE_ZOOM_MIN_LONG):
		page_zoom = 1.0
	_page_zoomed = page_zoom > 1.0
	if _page_zoomed:
		# 放大時 root 的大小要自己定；整頁錨點（PRESET_FULL_RECT）會照錨點把大小蓋回去，先改成左上角錨點
		# （網頁版、原生手機版 apply_web_canvas_scale 已經改好，這裡只會在其他情況改）。
		if root.anchor_right != 0.0 or root.anchor_bottom != 0.0:
			root.set_anchors_preset(Control.PRESET_TOP_LEFT)
			_zoom_set_anchors = true
		viewport_size = MOBILE_TUNING.apply_page_zoom(root, viewport_size)
	elif root.scale != Vector2.ONE or _zoom_set_anchors:
		root.scale = Vector2.ONE
		if _zoom_set_anchors:
			root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_zoom_set_anchors = false
		else:
			root.size = viewport_size
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	# R94.3：放大後的頁面比較小，外框留白和手機一樣用 12（畫面上約 16px），卡片才排得下。
	var outer_margin := 12.0 if mobile or _page_zoomed else 28.0
	# R93.2：面板放在系統安全區內（瀏海、動態島、手勢條），原本用整個畫面算，底部按鈕落在手勢條上。
	# 邊距取「原本的外框留白」和安全區的較大值（不疊加），小手機才放得下三張卡。
	var insets := MOBILE_TUNING.safe_insets(viewport_size)
	if _page_zoomed:
		# R94.3：安全區是畫面上的寬度，放大的頁面要換成放大前的單位。
		for key in insets:
			insets[key] = float(insets[key]) / page_zoom
	var pad_left := maxf(outer_margin, float(insets.left))
	var pad_right := maxf(outer_margin, float(insets.right))
	var pad_top := maxf(outer_margin, float(insets.top))
	var pad_bottom := maxf(outer_margin, float(insets.bottom))
	var safe_size := viewport_size - Vector2(pad_left + pad_right - outer_margin * 2.0, pad_top + pad_bottom - outer_margin * 2.0)
	var safe_shift := Vector2(pad_left - pad_right, pad_top - pad_bottom) * 0.5
	var panel_width: float = min(safe_size.x - outer_margin * 2.0, 920.0 if not portrait else 620.0)
	var panel_height: float = min(safe_size.y - (outer_margin * 2.0 if mobile else 54.0), 476.0 if not portrait else 790.0)
	if mobile:
		panel_height = safe_size.y - outer_margin * 2.0
	_panel_max_height = safe_size.y - 24.0
	if _page_zoomed:
		# R94.3：放大後的頁面比較矮，面板往上下長時不可以超出系統安全區（原本最多長到畫面邊 12px，
		# 放大後平板上方的狀態列會被面板蓋到）。
		var center_y := viewport_size.y * 0.5 + safe_shift.y
		_panel_max_height = minf(_panel_max_height, 2.0 * minf(center_y - float(insets.top), viewport_size.y - float(insets.bottom) - center_y))
	# R93.2：直向（平板也一樣）面板高度照「三張卡＋標題列＋底部按鈕列」算，放不下原尺寸的卡時改精簡卡。
	# 平板直拿原本面板最高 790，三張 244 高的卡只放得下兩張半，第三張要拖很細的捲軸才看得到。
	var chrome_top := 92.0 if mobile else 94.0
	# R94.3：平板直拿放大後，「三個技能全都要」放在標題列右側（_layout_take_all_button），底部不用讓出一列。
	var chrome_bottom := (20.0 if mobile else 26.0) + (52.0 if portrait and not _page_zoomed and ad_take_all_button != null and ad_take_all_button.visible else 0.0)
	var card_gap := 22.0 if mobile else 14.0
	var design_card_height := 270.0 if mobile and portrait else 244.0
	compact_cards = false
	if portrait:
		var needed_full := chrome_top + design_card_height * 3.0 + card_gap * 2.0 + chrome_bottom
		if not mobile:
			panel_height = minf(needed_full, safe_size.y - 54.0)
			if panel_height < needed_full:
				panel_height = minf(needed_full, safe_size.y - 24.0)
			if _page_zoomed:
				panel_height = minf(panel_height, _panel_max_height)
		var per_card := (panel_height - chrome_top - chrome_bottom - card_gap * 2.0) / 3.0
		# R94.3：平板直拿放大後，原尺寸的卡（圖示在上）照實際字高排是 260～330 高，三張放不下，
		# 第三張要捲動才看得到；改用精簡卡（和手機、iPad mini 直拿同一種）。
		compact_cards = per_card < design_card_height or (_page_zoomed and not mobile)
		if compact_cards:
			per_card = (panel_height - chrome_top - chrome_bottom - COMPACT_CARD_GAP * 2.0) / 3.0
			design_card_height = clampf(per_card, COMPACT_CARD_FLOOR, design_card_height)
		else:
			design_card_height = clampf(per_card, PORTRAIT_CARD_FLOOR, design_card_height)

	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = safe_shift.x - panel_width * 0.5
	panel.offset_right = safe_shift.x + panel_width * 0.5
	panel.offset_top = safe_shift.y - panel_height * 0.5
	panel.offset_bottom = safe_shift.y + panel_height * 0.5

	title_label.offset_top = 16.0 if mobile else 18.0
	title_label.offset_bottom = title_label.offset_top + (52.0 if mobile else 40.0)
	title_label.add_theme_font_size_override("font_size", (24 if portrait else 28) if mobile else (28 if portrait else 30))
	progress_label.offset_left = 10.0
	progress_label.offset_right = -10.0
	progress_label.offset_top = title_label.offset_bottom - (8.0 if mobile else 0.0)
	progress_label.offset_bottom = progress_label.offset_top + 24.0
	progress_label.add_theme_font_size_override("font_size", 12 if mobile else 14)

	card_grid.columns = 1 if portrait else 3
	card_grid.add_theme_constant_override("h_separation", 26 if mobile else 18)
	card_grid.add_theme_constant_override("v_separation", COMPACT_CARD_GAP if portrait and compact_cards else (22 if mobile else 14))
	if card_scroll != null:
		card_scroll.offset_left = 20.0 if mobile else 26.0
		card_scroll.offset_right = -card_scroll.offset_left
		card_scroll.offset_top = progress_label.offset_bottom + (8.0 if mobile else 12.0)
		card_scroll.offset_bottom = -20.0 if mobile else -26.0
		card_grid.custom_minimum_size = Vector2(max(1.0, panel_width - card_scroll.offset_left * 2.0), 0.0)

	var side_padding := 40.0 if mobile else 52.0
	# R93.2：手機橫拿讓開瀏海後面板變窄，三欄卡片最小寬度放寬到 140（精簡卡排得下），面板才不會被撐出安全區。
	var card_width: float = panel_width - side_padding if portrait else max(140.0 if mobile else 190.0, (panel_width - side_padding - 36.0) / 3.0)
	var card_scroll_top := card_scroll.offset_top if card_scroll != null else title_label.offset_bottom + 14.0
	var available_card_height := panel_height - card_scroll_top - (20.0 if mobile else 26.0)
	if not portrait:
		compact_cards = available_card_height < LANDSCAPE_COMPACT_BELOW
	var card_height: float = design_card_height if portrait else clamp(available_card_height, 224.0 if not mobile else 224.0, 340.0 if not mobile else 280.0)
	if not portrait and compact_cards:
		# 手機橫拿：卡片高度就是可用高度（不再固定至少 224），內容改用精簡卡排。
		card_height = maxf(160.0, available_card_height)
	if compact_cards and card_scroll != null:
		# 精簡卡可能要捲動：卡片區先扣掉捲軸寬度，捲軸出現時捲動區才不會被撐出面板。
		var bar_w := card_scroll.get_v_scroll_bar().get_combined_minimum_size().x + 2.0
		card_grid.custom_minimum_size.x = maxf(1.0, card_grid.custom_minimum_size.x - bar_w)
		if not portrait:
			card_width = maxf(120.0, card_width - bar_w / 3.0)
	for button in option_buttons:
		button.custom_minimum_size = Vector2(card_width, card_height)
	# R25: a landscape offer with fewer than three cards sits centred in the
	# panel instead of leaving an empty third column on the right.
	var card_count := option_buttons.size()
	if not portrait and card_scroll != null and card_count > 0 and card_count < 3:
		card_grid.columns = card_count
		var used_width := card_width * card_count + float(card_grid.get_theme_constant("h_separation")) * (card_count - 1)
		var side := maxf(card_scroll.offset_left, (panel_width - used_width) * 0.5)
		card_scroll.offset_left = side
		card_scroll.offset_right = -side
		card_grid.custom_minimum_size = Vector2(used_width, 0.0)
	MOBILE_TUNING.apply_control_tree(root, viewport_size)
	progress_label.add_theme_font_size_override("font_size", 12 if mobile else 14)
	# R93.2：通用倍率會把卡片間距撐大（取較大的值），精簡卡算好的間距要放回去，三張卡才剛好放得下。
	card_grid.add_theme_constant_override("v_separation", COMPACT_CARD_GAP if portrait and compact_cards else (22 if mobile else 14))
	if mobile and OS.has_feature("web"):
		title_label.add_theme_font_size_override("font_size", 24 if portrait else 22)
	else:
		# R93.2：平板的通用倍率把標題放大到 37px 以上，壓到下面的「第 N 次強化」；鎖回排版字級。
		title_label.add_theme_font_size_override("font_size", (24 if portrait else 28) if mobile else (28 if portrait else 30))
	_layout_take_all_button(panel_width, panel_height, portrait, mobile)
	for button in option_buttons:
		_layout_card_content(button, portrait, mobile)
	call_deferred("_fit_card_text")


## R93：「三個技能全都要」放進面板。橫向且標題旁放得下就放標題列右側；否則（直向、窄面板）放面板底部一列，
## 卡片捲動區讓出這一列。按鈕至少 44px 高，字級固定，不再被通用放大撐出邊界。
func _layout_take_all_button(panel_width: float, panel_height: float, portrait: bool, mobile: bool) -> void:
	if ad_take_all_button == null:
		return
	var bottom_pad := 20.0 if mobile else 26.0
	if card_scroll != null:
		card_scroll.offset_bottom = -bottom_pad
	# R94.3：每次排版先把標題、強化次數放回置中（平板直拿放大時按鈕放標題列，可能改成靠左）。
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.offset_left = 0.0
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not ad_take_all_button.visible:
		return
	ad_take_all_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ad_take_all_button.add_theme_font_size_override("font_size", 15 if mobile else 14)
	var font := ad_take_all_button.get_theme_font("font")
	var style := ad_take_all_button.get_theme_stylebox("normal")
	var pad := (style.get_minimum_size().x if style != null else 0.0) + 24.0
	var width := ceilf(font.get_string_size(ad_take_all_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ad_take_all_button.get_theme_font_size("font_size")).x + pad)
	var height := 44.0
	ad_take_all_button.custom_minimum_size = Vector2(width, height)
	var title_font := title_label.get_theme_font("font")
	var title_width := title_font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_label.get_theme_font_size("font_size")).x
	var title_right := panel_width * 0.5 + title_width * 0.5
	var beside_title := panel_width - 16.0 - width
	if not portrait and beside_title >= title_right + 12.0:
		ad_take_all_button.position = Vector2(beside_title, title_label.offset_top)
		ad_take_all_button.size = Vector2(width, height)
		return
	# R94.3：平板直拿放大後頁面比較矮，按鈕放標題列右側，三張卡不用讓出底部一列。
	# 置中的標題放不下時，標題和強化次數改靠左（左邊留 20）。
	if portrait and _page_zoomed:
		var progress_font := progress_label.get_theme_font("font")
		var progress_width := progress_font.get_string_size(progress_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, progress_label.get_theme_font_size("font_size")).x
		var centered_fits := beside_title >= title_right + 12.0 and beside_title >= (panel_width + progress_width) * 0.5 + 12.0
		var left := 20.0
		if centered_fits or beside_title >= left + maxf(title_width, progress_width) + 12.0:
			if not centered_fits:
				title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				title_label.offset_left = left
				progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				progress_label.offset_left = left
			ad_take_all_button.position = Vector2(beside_title, title_label.offset_top)
			ad_take_all_button.size = Vector2(width, height)
			return
	width = minf(maxf(width, 220.0), panel_width - 40.0)
	ad_take_all_button.position = Vector2((panel_width - width) * 0.5, panel_height - bottom_pad - height)
	ad_take_all_button.size = Vector2(width, height)
	if card_scroll != null:
		card_scroll.offset_bottom = -(bottom_pad + height + 8.0)


func _fit_card_text() -> void:
	if not is_inside_tree():
		return
	# CJK line metrics differ from the fallback font. Fit the actual shaped text
	# once layout has a width, and let the outer scroll reach the complete card.
	await get_tree().process_frame
	for button in option_buttons:
		if button == null or not is_instance_valid(button):
			continue
		var description := button.get_node_or_null("CardDescription") as Label
		if description == null:
			continue
		if compact_cards:
			_reflow_compact_title(button, description)
		elif _page_zoomed:
			_reflow_full_title(button, description)
		# R93.2：副資訊（效果細節、連動、階段）照實際換行後的高度往上長；原本用估計的字型量，
		# 平板橫拿常常實際多一行，最後一行被卡片下緣切掉。
		# R94.2（手 013「射程：680／→ 710」、橫 008「燼脈聯爆／。」、橫 033「星／盾和聲。」）：說明也自己量寬度斷行。
		if description.size.x > 1.0:
			wrap_secondary(description, description.size.x)
		var secondary := button.get_node_or_null("CardSecondary") as Label
		if secondary != null and secondary.size.x > 1.0:
			wrap_secondary(secondary, secondary.size.x)
		if secondary != null and secondary.visible and secondary.text != "":
			var bottom_gap := -secondary.offset_bottom
			var secondary_height := secondary.get_minimum_size().y
			secondary.offset_top = -bottom_gap - secondary_height
			description.offset_bottom = secondary.offset_top - 4.0
		var text_height := description.get_minimum_size().y
		# R93：說明文字下方還有固定的副資訊區（description.offset_bottom 是負值，含「連動：…」兩三行），
		# 原本只留 18px，長說明會壓到副資訊上。卡片高度要容得下「上緣＋說明全文＋下方保留區」。
		var needed_height := description.offset_top + text_height - description.offset_bottom + 4.0
		if needed_height > button.custom_minimum_size.y:
			button.custom_minimum_size.y = ceilf(needed_height)
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree():
		_grow_panel_for_cards()


## R94.1：副資訊（效果細節、連動、階段）自己量寬度斷行：數字和單位不拆、標點不放行首
## （網頁版引擎把「圓陣時回復1.5/秒」斷成「1.5/」「秒」，體驗試玩橫 012）。原文記在標籤上，
## 版面改變時從原文重新斷行；外面直接改了字就把新字當原文。
const META_SECONDARY_SHOWN := "r94_1_secondary_shown"
func wrap_secondary(secondary: Label, width: float) -> void:
	if secondary == null or width <= 1.0:
		return
	var shown := str(secondary.get_meta(META_SECONDARY_SHOWN, ""))
	var source := secondary.text
	if secondary.has_meta(META_SECONDARY_SHOWN) and secondary.text == shown:
		source = str(secondary.get_meta(TEXT_FIT.META_WRAP_SOURCE, secondary.text))
	secondary.set_meta(TEXT_FIT.META_WRAP_SOURCE, source)
	secondary.autowrap_mode = TextServer.AUTOWRAP_OFF
	# R94.3（「數量：2 → 3・穿透：／3 → 4」）：「名稱：數值」整組不拆，只在分隔號後面斷。
	secondary.text = TEXT_FIT.wrap_text(secondary.get_theme_font("font"), secondary.get_theme_font_size("font_size"), source, width - 1.0, true)
	secondary.set_meta(META_SECONDARY_SHOWN, secondary.text)


## R93.2：精簡卡的標題放不進圖示右側（換成兩行以上）時，改放在圖示下方整列，說明往下移。
func _reflow_compact_title(button: Button, description: Label) -> void:
	var icon := button.get_node_or_null("UpgradeIcon") as Control
	var card_title := button.get_node_or_null("CardTitle") as Label
	if icon == null or card_title == null:
		return
	var slot := card_title.offset_bottom - card_title.offset_top
	var title_height := card_title.get_minimum_size().y
	if title_height <= slot + 1.0:
		return
	var font := card_title.get_theme_font("font")
	var font_size := card_title.get_theme_font_size("font_size")
	var width := maxf(1.0, maxf(button.size.x, button.custom_minimum_size.x) - icon.offset_left * 2.0)
	var full_height := font.get_multiline_string_size(card_title.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y + 4.0
	card_title.offset_left = icon.offset_left
	card_title.offset_top = icon.offset_bottom + 4.0
	card_title.offset_bottom = card_title.offset_top + full_height
	description.offset_top = card_title.offset_bottom + 4.0


## R94.3：平板整頁放大後橫拿的卡比較窄，長標題會換成兩行，原本標題框只留一行高，第二行壓到說明。
## 標題框照實際行數長高，說明往下移（卡片放不下時 _fit_card_text 會讓卡片長高）。只用在放大的頁面。
func _reflow_full_title(button: Button, description: Label) -> void:
	var card_title := button.get_node_or_null("CardTitle") as Label
	if card_title == null:
		return
	var slot := card_title.offset_bottom - card_title.offset_top
	var font := card_title.get_theme_font("font")
	var font_size := card_title.get_theme_font_size("font_size")
	var width := maxf(1.0, maxf(button.size.x, button.custom_minimum_size.x) + card_title.offset_right - card_title.offset_left)
	var needed := maxf(card_title.get_minimum_size().y, font.get_multiline_string_size(card_title.text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size).y + 4.0)
	if needed <= slot + 1.0:
		return
	card_title.offset_bottom = card_title.offset_top + ceilf(needed)
	description.offset_top = card_title.offset_bottom + 5.0


## R93.2：卡片量完實際字高後如果比捲動區高，面板在畫面內往上下長（最多到畫面邊 12px），
## 仍放不下才留給捲動。
func _grow_panel_for_cards() -> void:
	if card_scroll == null or card_grid == null or panel == null or not is_instance_valid(panel):
		return
	var need := card_grid.get_combined_minimum_size().y - card_scroll.size.y
	if need <= 0.5:
		return
	var current := panel.offset_bottom - panel.offset_top
	var grow := minf(need, maxf(0.0, _panel_max_height - current))
	if grow <= 0.0:
		return
	panel.offset_top -= grow * 0.5
	panel.offset_bottom += grow * 0.5
	if ad_take_all_button != null and ad_take_all_button.visible and ad_take_all_button.position.y > title_label.offset_bottom:
		ad_take_all_button.position.y += grow


func _animate_cards_in() -> void:
	for index in range(option_buttons.size()):
		var button := option_buttons[index]
		if button == null or not is_instance_valid(button):
			continue
		button.pivot_offset = button.size * 0.5
		button.scale = Vector2.ONE * 0.9
		button.modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2.ONE, 0.42).set_delay(float(index) * 0.08)
		tween.tween_property(button, "modulate:a", 1.0, 0.24).set_delay(float(index) * 0.08)


func _on_card_focus(button: Button, focused: bool) -> void:
	if button == null or not is_instance_valid(button) or button == pending_mobile_confirm_button:
		return
	_kill_card_tween(button, "focus_tween")
	button.pivot_offset = button.size * 0.5
	var tween := create_tween().set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2.ONE * (1.035 if focused else 1.0), 0.14)
	tween.tween_property(button, "modulate", Color(1.12, 1.12, 1.16, 1.0) if focused else Color.WHITE, 0.14)
	button.set_meta("focus_tween", tween)


func _start_selected_glow(button: Button, style: StyleBoxFlat) -> void:
	_kill_card_tween(button, "selection_tween")
	button.pivot_offset = button.size * 0.5
	var tween := create_tween().set_loops().set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(style, "border_color", Color(0.86, 1.0, 1.0, 1.0), 0.46)
	tween.tween_property(style, "shadow_color", Color(0.28, 0.92, 1.0, 0.62), 0.46)
	tween.tween_property(button, "scale", Vector2.ONE * 1.035, 0.46)
	tween.chain().set_parallel(true)
	tween.tween_property(style, "border_color", Color(0.42, 0.96, 1.0, 1.0), 0.46)
	tween.tween_property(style, "shadow_color", Color(0.2, 0.88, 1.0, 0.35), 0.46)
	tween.tween_property(button, "scale", Vector2.ONE, 0.46)
	button.set_meta("selection_tween", tween)


func _kill_card_tween(button: Button, meta_key: String) -> void:
	if button == null or not button.has_meta(meta_key):
		return
	var tween: Variant = button.get_meta(meta_key)
	if tween is Tween and (tween as Tween).is_valid():
		(tween as Tween).kill()
	button.remove_meta(meta_key)
	button.scale = Vector2.ONE
	button.modulate = Color.WHITE
