extends Node

const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const BACKGROUND_SCRIPT := preload("res://scripts/arena/arena_background.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const WEB_REACHABILITY_PROBE := preload("res://scripts/services/qa_bridge.gd")
const SPRITE_LOADER := preload("res://scripts/services/sprite_loader.gd")
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")

var background: Node2D
var ui_layer: CanvasLayer
var root: Control
var key_art: TextureRect
var logo_glow_label: Label
var logo_label: Label
const MOBILE_HOME := preload("res://scripts/ui/mobile_home.gd")
const CAPTAIN_PATHS := preload("res://scripts/arena/captain_paths.gd")
const MASTERY := preload("res://scripts/services/path_mastery.gd")
var path_note := ""
var mobile_home:MOBILE_HOME
var _task_note:=""
var menu_box: VBoxContainer
var start_button: Button
var world_button: Button
var navigation_row: HBoxContainer
var guide_button: Button
var meta_button: Button
var achievements_button: Button
var bottom_row: HBoxContainer
var continue_run_button: Button
var quick_hub_grid: GridContainer
var other_modes: Button
var beacon_progress: Button
var expanded_modes := false
var realm_button: Button
var settings_button: Button
var realm_board: Node
var seed_row: HBoxContainer
var seed_input: LineEdit
var seed_start_button: Button
var panel_backdrop: ColorRect
var side_panel: Panel
var side_title: Label
var side_close_button: Button
var side_scroll: ScrollContainer
var side_content: VBoxContainer
var achievements_grid: GridContainer
var achievement_dialog: AcceptDialog
var version_label: Label
## R93.4：版本字的擺放（見 _place_version_text）。
const VERSION_MIN_FONT := 12
const VERSION_GAP := 8.0
const VERSION_EDGE := 6.0
var _version_layout_size := Vector2.ZERO
var _version_margin := 16.0
var _version_base_font := 12
const TAB_STYLE := preload("res://scripts/ui/tab_style.gd")
var meta_buttons: Dictionary = {}
var volume_row: HBoxContainer
var volume_label: Label
var volume_slider: HSlider
var settings_toggle_grid: GridContainer
var mute_check: CheckBox
var damage_numbers_check: CheckBox
var screen_shake_check: CheckBox
var force_joystick_check: CheckBox
var high_contrast_check: CheckBox
var ui_scale_label: Label
var ui_scale_slider: HSlider
# R93：UMP 回報需要隱私選項時才顯示，讓玩家重新開啟廣告同意表單。
var privacy_options_button: Button
var syncing_settings: bool = false
var syncing_audio: bool = false
var active_panel_id: String = "meta"
var web_window: JavaScriptObject = null
var web_resize_callback: JavaScriptObject = null
var web_reflow_pending: bool = false
var _last_layout_sig: String = ""
var _layout_watch_timer: float = 0.0
var tactical_page := 0
var tactical_collection_button: Button
var tactical_previous_button: Button
var tactical_next_button: Button
var tactical_detail_label: Label
var preparation_entry_button: Button
var journal_section := "expeditions"
# R52: the expedition page's 在地圖查看此戰場 sits under the scrolling list,
# always whole; a fade over the list's lower edge says more is below.
var side_footer_button: Button
var side_fade: TextureRect
var expedition_board: Node
## R94B：主選單固定的「出擊整備」入口、橫拿左側按鈕底、看板目前這一頁的代號（換頁就捲回最上面）。
var preparation_menu_button: Button
var landscape_rail: TextureRect
## R94C：主選單上方的入口列：「新手登入禮」（7 天領完就收起來）和「金幣強化」（顯示目前金幣）。
const GOLD_UPGRADES := preload("res://scripts/services/gold_upgrade_catalog.gd")
const LOGIN_GIFT := preload("res://scripts/services/login_gift_catalog.gd")
const GOLD_BOARD := preload("res://scripts/ui/gold_upgrade_board.gd")
const LOGIN_BOARD := preload("res://scripts/ui/login_gift_board.gd")
const STRIP_COIN_ICON := "res://assets/sprites/coin.png"
var feature_strip: Control
var login_gift_button: Button
var gold_upgrade_button: Button
var login_gift_board: Node
var gold_upgrade_board: Node
var _strip_refresh_timer := 0.0
var _strip_font := 13
var _realm_section_key: String = ""
## 立繪（r33_keyart.png）上紫髮騎士臉的左緣，佔圖寬的比例；橫拿按鈕堆的右緣不能超過它。
const KEY_ART_FACE_LEFT_U := 0.405
const KEY_ART_ASPECT := 1672.0 / 941.0
const FIT_MIN_FONT := 12


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	GameManager.game_running = false
	GameManager.is_game_over = false
	GameManager.system_pause_owners.clear()
	# 不管從哪裡回到首頁，剛第一次過關的話，出擊鈕就指到下一關
	GameManager._point_to_next_stage()
	if GameManager.has_method("ensure_unlocked_selected_stage"):
		GameManager.ensure_unlocked_selected_stage()
	_build_background()
	_build_ui()
	if GameManager.open_preparation_on_menu:
		GameManager.open_preparation_on_menu=false
		call_deferred("_open_build_preparation")
	elif GameManager.get("open_menu_route_on_return") is Dictionary and not (GameManager.open_menu_route_on_return as Dictionary).is_empty():
		var route: Dictionary = (GameManager.open_menu_route_on_return as Dictionary).duplicate(true)
		GameManager.open_menu_route_on_return = {}
		call_deferred("_open_return_route", route)
	if not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	_install_web_viewport_hooks()
	if MetaProgress.has_signal("progress_changed") and not MetaProgress.progress_changed.is_connected(_refresh_active_panel):
		MetaProgress.progress_changed.connect(_refresh_active_panel)
	if AchievementProgress.has_signal("achievement_unlocked") and not AchievementProgress.achievement_unlocked.is_connected(_on_achievement_changed):
		AchievementProgress.achievement_unlocked.connect(_on_achievement_changed)
	if PlayerSettings.has_signal("settings_changed") and not PlayerSettings.settings_changed.is_connected(_sync_settings_controls):
		PlayerSettings.settings_changed.connect(_sync_settings_controls)
	if AudioManager.has_signal("settings_changed") and not AudioManager.settings_changed.is_connected(_sync_audio_controls):
		AudioManager.settings_changed.connect(_sync_audio_controls)
	var ads := _ad_service()
	if ads != null and ads.has_signal("privacy_options_changed") and not ads.privacy_options_changed.is_connected(_on_privacy_options_changed):
		ads.privacy_options_changed.connect(_on_privacy_options_changed)


func _exit_tree() -> void:
	if web_window != null and web_resize_callback != null:
		web_window.removeEventListener("resize", web_resize_callback)
		web_window.removeEventListener("orientationchange", web_resize_callback)
	web_window = null
	web_resize_callback = null


func _install_web_viewport_hooks() -> void:
	if not OS.has_feature("web"):
		return
	web_window = JavaScriptBridge.get_interface("window")
	if web_window == null:
		return
	web_resize_callback = JavaScriptBridge.create_callback(_on_web_viewport_event)
	web_window.addEventListener("resize", web_resize_callback)
	web_window.addEventListener("orientationchange", web_resize_callback)


func _on_viewport_size_changed() -> void:
	_apply_responsive_layout()
	_queue_browser_reflow()


func _process(delta: float) -> void:
	if expanded_modes and not mobile_home.visible:
		_tick_feature_strip(delta)
		if quick_hub_grid != null and is_instance_valid(quick_hub_grid):
			var p := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
			var gacha_free := MetaProgress.remaining_ad_quota("gacha_limited") if MetaProgress != null and MetaProgress.has_method("remaining_ad_quota") else 0
			var box_rem := MetaProgress.remaining_supply_boxes_today() if MetaProgress != null and MetaProgress.has_method("remaining_supply_boxes_today") else 0
			var ms_ready := MetaProgress.ready_ad_milestone_count() if MetaProgress != null and MetaProgress.has_method("ready_ad_milestone_count") else 0
			var tickets := int(MetaProgress.summon_tickets) if MetaProgress != null else 0
			var ad_tok := int(MetaProgress.ad_summon_tokens) if MetaProgress != null else 0
			var qg := quick_hub_grid.get_node_or_null("QuickGachaBtn") as Button
			if qg != null:
				if gacha_free > 0:
					_set_quick_text(qg, "召喚 · 廣告抽%d次" % gacha_free)
					qg.self_modulate = Color(1.0 + 0.22 * p, 0.96 + 0.16 * p, 0.78 + 0.14 * p, 1.0)
				elif ad_tok > 0:
					_set_quick_text(qg, "★ 抽卡召喚(%d限)" % ad_tok)
					qg.self_modulate = Color(1.0 + 0.22 * p, 0.96 + 0.16 * p, 0.78 + 0.14 * p, 1.0)
				elif tickets > 0:
					_set_quick_text(qg, "★ 抽卡召喚(%d券)" % tickets)
					qg.self_modulate = Color(1.0 + 0.20 * p, 0.96 + 0.14 * p, 0.80 + 0.12 * p, 1.0)
				else:
					_set_quick_text(qg, "★ 抽卡召喚")
					qg.self_modulate = Color.WHITE
			var qa := quick_hub_grid.get_node_or_null("QuickAdBtn") as Button
			if qa != null:
				if ms_ready > 0:
					_set_quick_text(qa, "★ 補給領獎(禮%d)" % ms_ready)
					qa.self_modulate = Color(1.0 + 0.24 * p, 0.96 + 0.18 * p, 0.76 + 0.14 * p, 1.0)
				elif box_rem > 0:
					_set_quick_text(qa, "★ 補給領獎(剩%d)" % box_rem)
					qa.self_modulate = Color(0.86 + 0.18 * p, 1.0 + 0.22 * p, 0.88 + 0.16 * p, 1.0)
				else:
					_set_quick_text(qa, "★ 補給領獎")
					qa.self_modulate = Color.WHITE
			var qs := quick_hub_grid.get_node_or_null("QuickStoryBtn") as Button
			if qs != null and GameManager != null:
				var clear_n := GameManager.campaign_clears.size()
				_set_quick_text(qs, "★ 冒險地圖(%d/10)" % clear_n)
		if realm_button != null and is_instance_valid(realm_button) and MetaProgress != null and MetaProgress.has_method("get_village_badges"):
			var vb: Dictionary = MetaProgress.get_village_badges()
			var v_ready := int(vb.get("village", 0))
			_set_quick_text(realm_button, ("前哨村莊(%d)" % v_ready) if v_ready > 0 else "前哨村莊")
	_layout_watch_timer += delta
	if _layout_watch_timer < 0.15:
		return
	_layout_watch_timer = 0.0
	var vp := get_viewport()
	if vp == null:
		return
	var sig := MOBILE_TUNING.layout_signature(vp.get_visible_rect().size)
	if sig != _last_layout_sig:
		_last_layout_sig = sig
		_apply_responsive_layout()


# R93：快捷 2×2 與底列的字被手機通用放大到約 30px，按鈕寬只放得下三個字，
# 「前哨村莊」「★ 補給領獎(剩10)」被截掉（稽核員直向、橫向都看到）。照 R51 的做法：
# 放得下就保留放大後的字級，放不下才縮到剛好放得下；記下可用寬度，字變長時再量一次。
func _fit_menu_button_texts(menu_width: float) -> void:
	# 「▶ 繼續進度（Lv.23・擊殺 41234）」在直向也會被截，整排寬的按鈕一樣量。
	for wide_value in [continue_run_button, start_button, preparation_menu_button, beacon_progress]:
		var wide := wide_value as Button
		if wide != null and is_instance_valid(wide) and wide.visible:
			var wide_style: StyleBox = wide.get_theme_stylebox("normal")
			# R93.2：併排時每顆只有半寬，照按鈕自己的寬度量。
			var wide_w := minf(menu_width, wide.custom_minimum_size.x) if wide.custom_minimum_size.x > 0.0 else menu_width
			_fit_font(wide, wide_w - (wide_style.get_minimum_size().x if wide_style != null else 0.0) - 4.0)
	var rows: Array = []
	if quick_hub_grid != null and is_instance_valid(quick_hub_grid) and quick_hub_grid.visible:
		rows.append([quick_hub_grid, maxi(1, quick_hub_grid.columns), float(quick_hub_grid.get_theme_constant("h_separation"))])
	if bottom_row != null and is_instance_valid(bottom_row):
		var shown := 0
		for child in bottom_row.get_children():
			if child is Button and (child as Button).visible:
				shown += 1
		rows.append([bottom_row, maxi(1, shown), float(bottom_row.get_theme_constant("separation"))])
	for row in rows:
		var container: Control = row[0]
		var columns: int = row[1]
		var gap: float = row[2]
		var cell := (menu_width - gap * float(columns - 1)) / float(columns)
		var row_buttons: Array[Button] = []
		var row_size := 999
		for child in container.get_children():
			if not (child is Button) or not (child as Button).visible:
				continue
			var button := child as Button
			var style := button.get_theme_stylebox("normal")
			var room := cell - (style.get_minimum_size().x if style != null else 0.0) - 4.0
			button.set_meta("r93_fit_room", room)
			_fit_font(button, room)
			row_buttons.append(button)
			row_size = mini(row_size, button.get_theme_font_size("font_size"))
		# 同一排用同一個字級（取最小的那顆），不會一排大小字混在一起。
		for button in row_buttons:
			if button.get_theme_font_size("font_size") != row_size:
				button.add_theme_font_size_override("font_size", row_size)
				var applied := MOBILE_TUNING.META_FONT_APPLIED_PREFIX + "font_size"
				if button.has_meta(applied):
					button.set_meta(applied, row_size)


func _set_quick_text(button: Button, value: String) -> void:
	if button.text == value:
		return
	button.text = value
	if not button.has_meta("r93_fit_room"):
		return
	_fit_font(button, float(button.get_meta("r93_fit_room")))
	# 字變長而縮小時，同一組快捷鈕跟著用同一個字級。
	var size := button.get_theme_font_size("font_size")
	var parent := button.get_parent()
	if parent == null:
		return
	for sibling in parent.get_children():
		if sibling is Button and sibling != button and (sibling as Button).get_theme_font_size("font_size") > size:
			(sibling as Button).add_theme_font_size_override("font_size", size)
			var applied := MOBILE_TUNING.META_FONT_APPLIED_PREFIX + "font_size"
			if sibling.has_meta(applied):
				sibling.set_meta(applied, size)


func _on_web_viewport_event(_arguments: Array) -> void:
	_queue_browser_reflow()


func _queue_browser_reflow() -> void:
	if web_reflow_pending or not is_inside_tree():
		return
	web_reflow_pending = true
	call_deferred("_apply_browser_reflow")


func _apply_browser_reflow() -> void:
	# orientationchange 與 canvas resize 的事件順序依瀏覽器而異；等兩 frame 讓 CSS innerWidth/innerHeight 收斂。
	for frame in range(2):
		if not is_inside_tree(): return
		var tree := get_tree()
		if not is_instance_valid(tree): return
		await tree.process_frame
		if not is_inside_tree() or not is_instance_valid(tree): return
	web_reflow_pending = false
	_apply_responsive_layout()


func _build_background() -> void:
	background = Node2D.new()
	background.name = "MenuBackground"
	background.z_index = -100
	# Phone key art covers this backdrop. Avoid decoding an unseen gameplay
	# terrain and landmark atlas during the first menu load.
	var layout_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	if not MOBILE_TUNING.use_mobile_ui(layout_size):
		background.set_script(BACKGROUND_SCRIPT)
	add_child(background)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "MenuUI"
	ui_layer.layer = 10
	add_child(ui_layer)

	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)

	key_art = TextureRect.new()
	key_art.name = "R24KeyArt"
	key_art.texture = SPRITE_LOADER.get_texture("res://assets/art/r33/r33_keyart.png")
	key_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	key_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	key_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(key_art)

	# R94B：手機橫拿時按鈕堆在左邊，立繪貼右；左側這條深色漸層墊在按鈕後面，接住立繪的左緣。
	landscape_rail = TextureRect.new()
	landscape_rail.name = "LandscapeMenuRail"
	landscape_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_rail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	landscape_rail.stretch_mode = TextureRect.STRETCH_SCALE
	landscape_rail.visible = false
	root.add_child(landscape_rail)

	# R69: Smooth fade-in from keyart boot splash (replaces abrupt hard-cut on app entry).
	var entry_fade := ColorRect.new()
	entry_fade.name = "EntryFade"
	entry_fade.color = Color(0.015, 0.027, 0.059, 0.92)
	entry_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	entry_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry_fade.z_index = 99
	root.add_child(entry_fade)
	var tw := create_tween()
	tw.tween_property(entry_fade, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(entry_fade.queue_free)

	logo_glow_label = Label.new()
	logo_glow_label.text = "CRACKVEIL VANGUARD"
	logo_glow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_glow_label.add_theme_color_override("font_color", Color(0.18, 0.94, 1.0, 0.2))
	logo_glow_label.add_theme_color_override("font_outline_color", Color(0.08, 0.68, 0.98, 0.24))
	logo_glow_label.add_theme_constant_override("outline_size", 10)
	root.add_child(logo_glow_label)

	logo_label = Label.new()
	logo_label.text = "CRACKVEIL VANGUARD"
	logo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_label.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0, 1.0))
	logo_label.add_theme_color_override("font_outline_color", Color(0.06, 0.42, 0.58, 0.92))
	logo_label.add_theme_constant_override("outline_size", 2)
	root.add_child(logo_label)

	mobile_home=MOBILE_HOME.new()
	mobile_home.visible=false
	mobile_home.action.connect(_home_action)
	root.add_child(mobile_home)
	menu_box = VBoxContainer.new()
	menu_box.name = "MenuBox"
	menu_box.add_theme_constant_override("separation", 10)
	root.add_child(menu_box)

	continue_run_button = _make_menu_button("▶ 繼續上次戰鬥")
	continue_run_button.name = "ContinueRunBtn"
	continue_run_button.visible = false
	continue_run_button.clip_text = true
	continue_run_button.pressed.connect(func():
		GameManager.resume_saved_run())
	menu_box.add_child(continue_run_button)

	start_button = _make_menu_button("開始遊戲")
	if ResourceLoader.exists("res://assets/art/r91/ui_button_gold.webp"):
		var btex := load("res://assets/art/r91/ui_button_gold.webp") as Texture2D
		if btex != null:
			var bst := StyleBoxTexture.new()
			bst.texture = btex
			bst.texture_margin_left = 28.0
			bst.texture_margin_right = 28.0
			bst.texture_margin_top = 14.0
			bst.texture_margin_bottom = 14.0
			bst.content_margin_left = 14.0
			bst.content_margin_right = 14.0
			bst.content_margin_top = 8.0
			bst.content_margin_bottom = 8.0
			start_button.add_theme_stylebox_override("normal", bst)
			start_button.add_theme_stylebox_override("hover", bst)
			start_button.add_theme_stylebox_override("pressed", bst)
			start_button.add_theme_color_override("font_color", Color("fff4cf"))
	start_button.pressed.connect(_on_start_pressed)
	menu_box.add_child(start_button)
	# R94B：手機找不到「出擊整備」（入口只在隱藏的殘響面板裡，手 133、135）。主選單給固定入口：
	# 直拿與平板在「開始遊戲」正下方，手機橫拿和「開始遊戲」同一排。
	preparation_menu_button = _make_menu_button("出擊整備")
	preparation_menu_button.name = "PreparationMenuBtn"
	preparation_menu_button.clip_text = true
	preparation_menu_button.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	preparation_menu_button.pressed.connect(_open_build_preparation)
	menu_box.add_child(preparation_menu_button)
	world_button = _make_menu_button("世界地圖")
	world_button.name = "WorldMapButton"
	world_button.pressed.connect(Callable(GameManager, "return_to_world_map"))
	navigation_row = HBoxContainer.new()
	navigation_row.name = "NavigationRow"
	navigation_row.visible = false
	navigation_row.add_theme_constant_override("separation", 8)
	menu_box.add_child(navigation_row)
	navigation_row.add_child(world_button)

	guide_button = _make_menu_button("玩法")
	guide_button.pressed.connect(_show_panel.bind("guide"))
	navigation_row.add_child(guide_button)

	meta_button = _make_menu_button("殘響升級")
	meta_button.visible = false
	meta_button.text="免費整備・殘響" if MetaProgress.starting_vouchers>0 else "編成・殘響"
	meta_button.pressed.connect(_show_panel.bind("meta"))
	menu_box.add_child(meta_button)

	achievements_button = _make_menu_button("遠征任務・成就")
	achievements_button.visible = false
	achievements_button.pressed.connect(_show_panel.bind("achievements"))
	menu_box.add_child(achievements_button)

	quick_hub_grid = GridContainer.new()
	quick_hub_grid.name = "QuickHubGrid"
	quick_hub_grid.columns = 2
	quick_hub_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_hub_grid.add_theme_constant_override("h_separation", 8)
	quick_hub_grid.add_theme_constant_override("v_separation", 8)
	# R94B：快捷鈕與底列自己管高度與字級（不吃通用觸控放大的 76px），讓出「出擊整備」那一排，按鈕堆不往上蓋到人物的臉。
	quick_hub_grid.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	for qentry in [
		["QuickGachaBtn", "★ 抽卡召喚", "gacha", ""],
		["QuickAdBtn", "★ 補給領獎", "ads", ""],
		["QuickStoryBtn", "★ 冒險地圖", "portal", "maps"],
		["QuickTalentBtn", "★ 戰力整備", "village", "totem"],
	]:
		var qb := _make_menu_button(str(qentry[1]))
		qb.name = str(qentry[0])
		qb.clip_text = true
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var target_tab := str(qentry[2])
		var target_sub := str(qentry[3])
		qb.pressed.connect(func():
			_open_realm_shortcut(target_tab, target_sub))
		quick_hub_grid.add_child(qb)
	menu_box.add_child(quick_hub_grid)

	beacon_progress = _make_menu_button("星燈接力")
	beacon_progress.name = "BeaconProgress"
	beacon_progress.clip_text = true
	beacon_progress.pressed.connect(_on_beacon_progress)
	menu_box.add_child(beacon_progress)
	bottom_row = HBoxContainer.new()
	bottom_row.name = "BottomRow"
	bottom_row.visible = true
	bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_theme_constant_override("separation", 8)
	bottom_row.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	menu_box.add_child(bottom_row)

	realm_button = _make_menu_button("前哨村莊")
	realm_button.name = "RealmHubButton"
	realm_button.clip_text = true
	realm_button.pressed.connect(_open_sidescroll_village)
	bottom_row.add_child(realm_button)

	settings_button = _make_menu_button("設定")
	settings_button.clip_text = true
	settings_button.pressed.connect(_show_panel.bind("settings"))
	other_modes = _make_menu_button("更多玩法")
	other_modes.name = "OtherModes"
	other_modes.clip_text = true
	other_modes.pressed.connect(_toggle_other_modes)
	bottom_row.add_child(other_modes)
	var inventory_button:=_make_menu_button("軍械庫")
	inventory_button.name="DesktopArmory"
	inventory_button.clip_text=true
	inventory_button.custom_minimum_size=Vector2(60,44)
	inventory_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	inventory_button.pressed.connect(_home_action.bind("armory"))
	bottom_row.add_child(inventory_button)
	bottom_row.add_child(settings_button)

	_build_feature_strip()

	seed_row = HBoxContainer.new()
	seed_row.name = "SeedRow"
	seed_row.add_theme_constant_override("separation", 8)
	root.add_child(seed_row)

	seed_input = LineEdit.new()
	seed_input.placeholder_text = "輸入地圖代碼"
	seed_input.text_submitted.connect(_on_seed_submitted)
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_input)

	seed_start_button = Button.new()
	seed_start_button.text = "代碼出擊"
	seed_start_button.pressed.connect(_on_seed_start_pressed)
	seed_row.add_child(seed_start_button)

	# R29 P0-2：面板後全幅暗化 backdrop——擋住並暗化底下主選單，點擊面板外即關閉。
	panel_backdrop = ColorRect.new()
	panel_backdrop.name = "PanelBackdrop"
	panel_backdrop.color = Color(0.008, 0.016, 0.03, 0.62)
	panel_backdrop.visible = false
	panel_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_backdrop.gui_input.connect(_on_backdrop_gui_input)
	root.add_child(panel_backdrop)

	side_panel = Panel.new()
	side_panel.name = "SidePanel"
	side_panel.visible = false
	# R29 P0-2：近不透明深底（alpha 0.97 ≥ 0.94），底下文字不再穿透；視覺語言與主選單按鈕同系。
	# R94.3B：改成完全不透明。金幣強化、登入禮、村莊看板都在這一頁，底下主選單的字一點都不透出來。
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.027, 0.062, 0.094, 1.0)
	panel_style.border_color = Color(0.34, 0.82, 0.94, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(14)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	panel_style.shadow_size = 16
	side_panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(side_panel)

	side_title = Label.new()
	side_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side_title.add_theme_font_size_override("font_size", 24)
	side_title.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	# R94B：頁面標題與「關閉」用固定字級（手機原本被放大成 43px／35px，比內文大三倍）。
	side_title.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	side_panel.add_child(side_title)

	side_close_button = Button.new()
	side_close_button.text = "關閉"
	side_close_button.pressed.connect(_on_close_panel_pressed)
	_apply_menu_button_style(side_close_button)
	side_close_button.add_theme_font_size_override("font_size", 18)
	side_close_button.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	side_panel.add_child(side_close_button)

	side_scroll = ScrollContainer.new()
	side_scroll.name = "SideScroll"
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.scroll_deadzone = 12
	side_scroll.follow_focus = false
	side_panel.add_child(side_scroll)

	side_content = VBoxContainer.new()
	side_content.name = "SideContent"
	side_content.add_theme_constant_override("separation", 12)
	side_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(side_content)

	side_fade = TextureRect.new()
	side_fade.name = "SideFade"
	side_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_fade.stretch_mode = TextureRect.STRETCH_SCALE
	side_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var fade_colors := Gradient.new()
	fade_colors.set_color(0, Color(panel_style.bg_color, 0.0))
	fade_colors.set_color(1, Color(panel_style.bg_color, 0.96))
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade_colors
	fade_texture.fill_from = Vector2(0.5, 0.0)
	fade_texture.fill_to = Vector2(0.5, 1.0)
	fade_texture.width = 4
	fade_texture.height = 32
	side_fade.texture = fade_texture
	side_fade.visible = false
	side_panel.add_child(side_fade)
	side_scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _refresh_side_fade())
	side_scroll.get_v_scroll_bar().changed.connect(_refresh_side_fade)

	side_footer_button = Button.new()
	side_footer_button.name = "SideFooterButton"
	side_footer_button.text = "在地圖查看此戰場"
	side_footer_button.visible = false
	_apply_menu_button_style(side_footer_button)
	side_footer_button.pressed.connect(func():
		if is_instance_valid(expedition_board):
			expedition_board.request_stage())
	side_panel.add_child(side_footer_button)

	# R93：Google 歐盟同意規定要有入口讓玩家之後改選擇。只有設定頁、且 UMP 回報 REQUIRED 才顯示；
	# 網頁版與不需要的地區一律隱藏。跟 R52 的地圖鈕一樣釘在面板底部（捲動區讓出位置），
	# 直向、橫向都不必捲動就按得到，也不會壓到設定清單。
	privacy_options_button = Button.new()
	privacy_options_button.name = "AdPrivacyOptionsButton"
	privacy_options_button.text = "廣告隱私設定"
	privacy_options_button.visible = false
	_apply_menu_button_style(privacy_options_button)
	privacy_options_button.pressed.connect(_on_privacy_options_pressed)
	side_panel.add_child(privacy_options_button)

	version_label = Label.new()
	version_label.text = _build_version_text()
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.add_theme_font_size_override("font_size", 12)
	root.add_child(version_label)

	achievement_dialog = AcceptDialog.new()
	achievement_dialog.title = "成就"
	achievement_dialog.ok_button_text = "關閉"
	ui_layer.add_child(achievement_dialog)
	achievement_dialog.get_ok_button().custom_minimum_size.y = 44.0
	_apply_responsive_layout()


func _make_menu_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(220.0, 48.0)
	button.add_theme_font_size_override("font_size", 20)
	_apply_menu_button_style(button)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(button, false, Color("6fc4cf"), 12.0)
	return button


func _apply_menu_button_style(button: Button) -> void:
	# R29 ART-1：主選單／面板按鈕共用同一組四態（normal/hover/pressed/focus）視覺語言。
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.045, 0.105, 0.15, 0.78)
	normal.border_color = Color(0.34, 0.82, 0.94, 0.72)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.shadow_color = Color(0.05, 0.72, 0.9, 0.18)
	normal.shadow_size = 7
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.07, 0.18, 0.24, 0.92)
	hover.border_color = Color(0.56, 0.96, 1.0, 0.96)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.025, 0.075, 0.11, 0.96)
	pressed.border_color = Color(0.78, 1.0, 1.0, 1.0)
	pressed.content_margin_top = 4.0
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(0.85, 1.0, 1.0, 0.9)
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0))


## R93.2：「繼續進度」與「開始遊戲」併成同一排（短的橫拿螢幕）或分成上下兩排。
var start_row: HBoxContainer


func _arrange_start_row(side_by_side: bool, prep_inline: bool = false) -> void:
	if menu_box == null or start_button == null or continue_run_button == null or preparation_menu_button == null:
		return
	# R94B：手機橫拿時「出擊整備」也併進這一排（直拿另起一排在「開始遊戲」正下方）。
	var members: Array = []
	if side_by_side:
		members.append(continue_run_button)
	if side_by_side or prep_inline:
		members.append(start_button)
	if prep_inline:
		members.append(preparation_menu_button)
	var current: Array = []
	if start_row != null and start_row.get_parent() == menu_box:
		for child in start_row.get_children():
			current.append(child)
	if current == members and (members.size() >= 2 or current.is_empty()) and _start_column_in_order():
		return
	# 先全部放回按鈕堆的固定位置（繼續、開始、出擊整備），再把要併排的移進同一排。
	var base_index := 0
	for button in [continue_run_button, start_button, preparation_menu_button]:
		if (button as Node).get_parent() != menu_box:
			(button as Node).reparent(menu_box, false)
		menu_box.move_child(button as Node, base_index)
		(button as Control).size_flags_stretch_ratio = 1.0
		base_index += 1
	if members.size() < 2:
		if start_row != null and start_row.get_parent() == menu_box:
			menu_box.remove_child(start_row)
			start_row.queue_free()
			start_row = null
		return
	if start_row == null:
		start_row = HBoxContainer.new()
		start_row.name = "StartRow"
		start_row.add_theme_constant_override("separation", 8)
	if start_row.get_parent() != menu_box:
		menu_box.add_child(start_row)
	menu_box.move_child(start_row, (members[0] as Node).get_index())
	for button in members:
		(button as Node).reparent(start_row, false)
		(button as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(button as Control).size_flags_stretch_ratio = 1.35 if button == start_button else 1.0


func _start_column_in_order() -> bool:
	var index := -1
	for button in [continue_run_button, start_button, preparation_menu_button]:
		var node := button as Node
		if node.get_parent() == menu_box:
			if node.get_index() < index:
				return false
			index = node.get_index()
	return true


## R93.2：主選單與側欄排好後（容器在這一格結尾才排完），字級不小於 12px、放不下的字縮小或換行。
func _fit_menu_texts() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree():
		preload("res://scripts/ui/text_fit.gd").fit_tree(self)
		# A collapsed grid has no settled cell width. Fit the actual tablet
		# columns only after the extra controls have completed layout.
		if is_instance_valid(quick_hub_grid) and MOBILE_TUNING.use_tablet_ui(get_viewport().get_visible_rect().size):
			for child in quick_hub_grid.get_children():
				if child is Button:
					child.add_theme_font_size_override("font_size", 24)
			if quick_hub_grid.is_visible_in_tree():
				_fit_menu_button_texts(menu_box.size.x)


# Keep the thumb positions stable across a new run, resume and returning from a panel.
func _home_action(key:String) -> void:
	if _has_blocking_top_overlay():
		return
	if side_panel.visible:
		_close_side_panel()
	if key.begins_with("role_"):
		var role := key.trim_prefix("role_")
		path_note = ""
		if role in MASTERY.ROLES and role != MetaProgress.captain_path and not MetaProgress.has_saved_run():
			if MetaProgress.select_captain_path(role):
				mobile_home.refresh()
				return
			path_note = "無法儲存，本次保留原職業。"
		_show_panel("paths")
		return
	match key:
		"wardrobe":preload("res://scripts/ui/oath_wardrobe.gd").present(get_tree())
		"armory":load("res://scripts/ui/armory_board.gd").present(get_tree())
		"start":_on_start_pressed()
		"resume":
			if MetaProgress.has_saved_run():
				if not GameManager.resume_saved_run():
					_apply_responsive_layout()
			else:
				_apply_responsive_layout()
		"prepare":_open_build_preparation()
		"profile","achievements":
			journal_section="achievements"
			_show_panel("achievements")
		"journal":
			journal_section="expeditions"
			_show_panel("achievements")
		"village":_open_sidescroll_village()
		"map":_open_realm_shortcut("portal","maps")
		"talent":_open_realm_shortcut("village","totem")
		"echo":_show_panel("meta")
		"skills", "legends":
			path_note = ""
			_show_panel(key)
		"paths":
			path_note = ""
			_show_panel("paths")
		"gacha","growth","tower","boss","dungeon","ads":_open_realm_shortcut(key)
		"tasks","more","beacons","login","gold","settings","guide","tactical":
			if key=="tasks":
				_task_note=""
			_show_panel(key)

func _home_panel_button(parent:Control,caption:String,key:String,major:=false) -> Button:
	var b:=Button.new()
	b.custom_minimum_size=Vector2(0,54)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.text=caption
	b.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES,true)
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","pressed","hover","focus","disabled"]:
		var bg:=Color("ffcf71") if major else Color("1b3653")
		if state=="pressed":
			bg=bg.darkened(0.22)
		b.add_theme_stylebox_override(state,mobile_home._skin(bg,Color("6386a4")))
		b.add_theme_color_override("font_"+state+"_color",Color("102136") if major else Color("eff6ff"))
	b.add_theme_color_override("font_color",Color("102136") if major else Color("eff6ff"))
	if not key.is_empty():
		b.pressed.connect(_home_action.bind(key))
	parent.add_child(b)
	return b

func _home_line(text:String,highlight:=false) -> Label:
	var label:=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=text
	label.add_theme_font_size_override("font_size",17 if highlight else 14)
	label.add_theme_color_override("font_color",Color("ffe1a2") if highlight else Color("b3cce0"))
	label.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES,true)
	side_content.add_child(label)
	return label

func _home_grid() -> GridContainer:
	var grid:=GridContainer.new()
	grid.columns=2
	grid.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES,true)
	grid.add_theme_constant_override("v_separation",8)
	grid.add_theme_constant_override("h_separation",8)
	side_content.add_child(grid)
	return grid

func _more_panel() -> void:
	var home:=mobile_home
	var clears: Array=GameManager.campaign_clears
	var grown: bool=home.opened("prepare")
	_home_line("角色養成",true)
	if home.opened("armory"):
		_home_panel_button(side_content, "軍械庫　·　背包、商店、符文與成長", "armory", true)
	if home.opened("wardrobe"):
		_home_panel_button(side_content, "造型　·　英雄與戰寵召喚", "wardrobe")
	_home_panel_button(side_content, "隊長職業　·　" + str(CAPTAIN_PATHS.PATHS[MetaProgress.captain_path][0]), "paths", not grown)
	if grown:
		var g:=_home_grid()
		for item in [["職業技能樹","skills"],["傳說套裝","legends"],["金幣強化","gold"],["殘響升級","echo"],["天賦與圖騰","talent"],["聖物與突破","growth"]]:
			var b:=_home_panel_button(g,item[0],item[1])
			if item[1]=="talent":
				b.name="QuickTalentBtn"
	_home_line("挑戰與收藏",true)
	var grid:=_home_grid()
	_home_panel_button(grid,"遠征任務","journal")
	_home_panel_button(grid,"成就收藏","achievements")
	var stages:=preload("res://scripts/services/stage_catalog.gd")
	var waiting:=false
	for mode in [["地宮","dungeon","dungeon",MetaProgress.dungeon_best_floor>0],["高塔","tower","tower",MetaProgress.spire_best_floor>0],["世界王","boss","world_boss",MetaProgress.world_boss_clears>0]]:
		if stages.is_mode_unlocked(mode[2],clears,mode[3]):
			_home_panel_button(grid,mode[0],mode[1])
		else:
			waiting=true
	if grown:
		_home_panel_button(grid,"戰術收藏","tactical")
	if waiting:
		_home_line("再打過幾關，這裡會多出新的玩法。")
	_home_line("其他",true)
	grid=_home_grid()
	_home_panel_button(grid,"玩法說明","guide")
	_home_panel_button(grid,"補給・自選廣告","ads").name="QuickAdBtn"
	_home_line(_build_version_text())

func _path_panel() -> void:
	var fixed := MetaProgress.has_saved_run()
	var wide := get_viewport().get_visible_rect().size.x >= 600 and get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y
	_home_line("完成目前戰鬥後才能更換職業。" if fixed else "單人模式限定，點選職業即可換裝出擊。", true)
	if not path_note.is_empty():
		_home_line(path_note)
	var cards := _home_grid()
	cards.columns = 3 if wide else 1
	for key in CAPTAIN_PATHS.PATHS:
		var info: Array = CAPTAIN_PATHS.PATHS[key]
		var chosen: bool = key == MetaProgress.captain_path
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(column)
		var button := _home_panel_button(column, str(info[0]) + ("　使用中" if chosen else ""), "", chosen)
		button.name = "Path_" + str(key)
		button.icon = MASTERY.portrait(key)
		button.add_theme_constant_override("icon_max_width", 72)
		button.custom_minimum_size.y = 82
		button.add_theme_constant_override("h_separation", 12)
		button.add_theme_color_override("icon_disabled_color", Color.WHITE)
		button.disabled = chosen or fixed
		button.pressed.connect(_select_path.bind(str(key)))
		var note := _home_line(str(info[2]))
		note.reparent(column)
	var links := _home_grid()
	_home_panel_button(links, "職業技能樹", "skills", true)
	_home_panel_button(links, "傳說套裝", "legends")
	_home_panel_button(side_content, "返回更多", "more")

func _skill_panel() -> void:
	var role: String = MetaProgress.captain_path
	var fixed := MetaProgress.has_saved_run()
	var data: Dictionary = MetaProgress.mastery
	var ranks: Array = data.ranks.get(role, [0, 0])
	var budget := MASTERY.budget(data)
	var left := budget - int(ranks[0]) - int(ranks[1])
	if get_viewport().get_visible_rect().size.x >= 625 and get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y:
		var head := _home_grid()
		head.columns = 3
		_home_panel_button(head, "%s · 剩餘 %d 點" % [CAPTAIN_PATHS.PATHS[role][0],left],"paths")
		var refund := _home_panel_button(head, "免費重配", "")
		refund.disabled = fixed or left == budget
		refund.pressed.connect(_study.bind(0, 0, true))
		_home_panel_button(head, "傳說套裝", "legends")
		for line in 2:
			var branch_data: Array = MASTERY.TREE[role][line]
			var strip := _home_grid()
			strip.columns = 3
			for n in range(1, 4):
				var known: bool = n <= ranks[line]
				var ready_now: bool = not fixed and n == ranks[line]+1 and left > 0
				var prefix := str(branch_data[0]) + " · " if n == 1 else ""
				var state := "已學" if known else "+1" if ready_now else "未學"
				var node := _home_panel_button(strip, "%s%s　%s\n%s" % [prefix,branch_data[n][0],state,branch_data[n][1]], "", ready_now)
				node.disabled = not ready_now
				node.custom_minimum_size.y = 74
				node.add_theme_font_size_override("font_size", 14)
				node.add_theme_color_override("font_disabled_color", Color("8df5cf") if known else Color("adbccc"))
				node.set_meta("branch", line)
				node.set_meta("step", n)
				node.pressed.connect(_study.bind(line, n, false))
		_home_line("本場結束後可重新配點。" if fixed else "由左至右學習。集滿 1、3、6 種首領掉落各得一點。　" + path_note)
		return
	var hero := _home_panel_button(side_content, "%s　剩餘 %d / %d 點" % [CAPTAIN_PATHS.PATHS[role][0], left, budget], "paths")
	hero.icon = MASTERY.portrait(role)
	hero.add_theme_constant_override("icon_max_width", 56)
	_home_line("先完成目前的戰鬥才能改配點。" if fixed else "依序學習。收集 1、2、3、5、8 種首領掉落各得 1 點。")
	if not path_note.is_empty():
		_home_line(path_note, true)
	var grid := _home_grid()
	for branch in 2:
		var line: Array = MASTERY.TREE[role][branch]
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 6)
		grid.add_child(column)
		var title := Label.new()
		title.text = line[0]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_color", Color("7be5ca"))
		column.add_child(title)
		for step in range(1, 4):
			var learned: bool = step <= ranks[branch]
			var can_learn: bool = not fixed and step == ranks[branch] + 1 and left > 0
			var state := "已學" if learned else "+1" if can_learn else "未學"
			var b := _home_panel_button(column, "%s　%s\n%s" % [line[step][0], state, line[step][1]], "", can_learn)
			b.custom_minimum_size.y = 92
			b.add_theme_font_size_override("font_size", 14)
			b.disabled = not can_learn
			b.add_theme_color_override("font_disabled_color", Color("8df5cf") if learned else Color("adbccc"))
			b.set_meta("branch", branch)
			b.set_meta("step", step)
			b.pressed.connect(_study.bind(branch, step, false))
	var actions := _home_grid()
	var reset := _home_panel_button(actions, "免費重配", "")
	reset.disabled = fixed or budget == left
	reset.pressed.connect(_study.bind(0, 0, true))
	_home_panel_button(actions, "返回更多", "more")


func _study(branch: int, step: int, reset: bool) -> void:
	path_note = "點數已退回" if reset else "已學會 " + str(MASTERY.TREE[MetaProgress.captain_path][branch][step][0])
	if not MetaProgress.change_mastery(branch, step, reset):
		path_note = "無法變更技能，已保留原配點。"
	_show_panel("skills")


func _legend_panel() -> void:
	var data: Dictionary = MetaProgress.mastery
	_home_line("首領收藏　%d / 10" % data.pieces.size(), true)
	_home_line("主線通關必得，重打可升至三階。選一套出戰，套內每階提高 2% 職業傷害。")
	if not path_note.is_empty():
		_home_line(path_note, true)
	var groups := _home_grid()
	groups.columns = 3 if get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y and get_viewport().get_visible_rect().size.x >= 740 else 1
	for group in 3:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		groups.add_child(col)
		var info: Array = MASTERY.SETS[group]
		var count := MASTERY.count_set(data.pieces, group)
		var active: bool = group == data.set_id and count > 0
		var b := _home_panel_button(col, "%s　%d / 3　%s" % [info[0], count, "使用中" if active else "啟用" if count else "未取得"], "", active)
		b.disabled = active or count == 0 or MetaProgress.has_saved_run()
		b.pressed.connect(_wear_set.bind(group))
		for key in MASTERY.DROPS:
			if MASTERY.DROPS[key][0] != group:
				continue
			var stage := MASTERY.STAGES.get_stage(key)
			var piece_row := HBoxContainer.new()
			piece_row.add_theme_constant_override("separation", 8)
			col.add_child(piece_row)
			_legend_art(piece_row, key, data.pieces.has(key))
			var piece_line := _home_line("%s　%s　%d 階" % [stage.boss_name, MASTERY.DROPS[key][1], data.pieces.get(key, 0)], data.pieces.has(key))
			piece_line.reparent(piece_row)
			piece_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			piece_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for n in [2, 3]:
			_home_line("%d 件　%s" % [n, info[n-1]], count >= n).reparent(col)
	_home_line("時輪收割者　時輪聖印　%d 階" % data.pieces.get("forge", 0), true)
	_home_line("聖印對三套都有效，每階提高 2% 職業傷害。")
	_home_panel_button(side_content, "返回更多", "more")


func _wear_set(group: int) -> void:
	path_note = "已啟用 " + str(MASTERY.SETS[group][0]) if MetaProgress.equip_legend(group) else "未能更換套裝"
	_show_panel("legends")


func _select_path(key: String) -> void:
	if not MetaProgress.select_captain_path(key):
		path_note = "無法儲存，本次保留原職業。"
	else:
		path_note = "下次出擊：" + str(CAPTAIN_PATHS.PATHS[key][0])
	_show_panel("paths")

func _task_panel() -> void:
	var rows:=MOBILE_HOME.priority_tasks()
	if not _task_note.is_empty():
		_home_line(_task_note,true)
	var shortcuts:=_home_grid()
	_home_panel_button(shortcuts,"遠征任務","journal")
	_home_panel_button(shortcuts,"成就收藏","achievements")
	if rows.is_empty():
		_home_line("教學和里程碑獎勵已全數領取。",true)
		return
	var previous:=""
	for q in rows:
		var section:="可領取" if q.claimable else ("新手任務" if q.kind=="tutorial" else "里程碑")
		if previous!=section:
			_home_line(section,true)
			previous=section
		var row_id:=str(q.id)
		var desc:=MOBILE_HOME.task_name(q)
		var prizes:=PackedStringArray()
		if q.shards>0:prizes.append("%d 殘響" % q.shards)
		if q.tickets>0:prizes.append("%d 張券" % q.tickets)
		if q.cores>0:prizes.append("%d 核心" % q.cores)
		var dest:=MOBILE_HOME.task_dest(q)
		var verb:String={"login":"前往登入禮","gacha":"前往召喚","growth":"前往聖物與突破","dungeon":"前往地宮","tower":"前往高塔","boss":"前往世界王"}.get(dest,"查看")
		_home_line("%s　%d / %d" % [desc,q.progress,q.target])
		var caption:=("領取獎勵" if q.claimable else verb)+"\n"+" · ".join(prizes)
		var b:=_home_panel_button(side_content,caption,"" if q.claimable else dest,q.claimable)
		b.add_theme_font_size_override("font_size",14)
		b.custom_minimum_size.y=58
		b.name="Mission_"+row_id
		if q.claimable:
			b.pressed.connect(_claim_task.bind(row_id,b))

func _claim_task(id:String,b:Button) -> void:
	if not is_instance_valid(b) or b.disabled or not side_panel.visible or active_panel_id!="tasks":
		return
	b.disabled=true
	var result:=MetaProgress.claim_campaign_quest(id)
	if result.get("ok",false):
		_task_note="已領取　%s" % str(result.get("name","任務獎勵")).get_slice("：",1)
		side_scroll.scroll_vertical=0
	else:
		_task_note="目前無法領取，請再確認任務進度。"
	_show_panel("tasks")


func _show_panel(panel_id: String) -> void:
	call_deferred("_fit_menu_texts")
	# A new section opens at its own heading; refreshing an existing section
	# after a purchase preserves the player's reading position.
	# R94B：關著的面板重新打開也一律從最上面開始（手 074：關掉再從「前哨村莊」打開，停在上一次捲到的中段）。
	if panel_id != active_panel_id or not side_panel.visible:
		side_scroll.scroll_vertical = 0
		_realm_section_key = ""
	preparation_entry_button=null
	tactical_collection_button = null
	tactical_previous_button = null
	tactical_next_button = null
	tactical_detail_label = null
	active_panel_id = panel_id
	side_panel.visible = true
	if panel_backdrop != null:
		panel_backdrop.visible = true
	volume_row = null
	volume_slider = null
	volume_label = null
	settings_toggle_grid = null
	mute_check = null
	damage_numbers_check = null
	screen_shake_check = null
	force_joystick_check = null
	high_contrast_check = null
	ui_scale_label = null
	ui_scale_slider = null
	for child in side_content.get_children():
		# 舊的要到下一格才真的消失，先讓出名字，新的按鈕才拿得到原本的名字
		child.name = "Old_" + str(child.get_instance_id())
		child.queue_free()
	meta_buttons.clear()
	achievements_grid = null
	expedition_board = null
	realm_board = null
	login_gift_board = null
	gold_upgrade_board = null
	side_footer_button.visible = false
	privacy_options_button.visible = false
	match panel_id:
		"tasks":
			side_title.text="任務"
			_task_panel()
		"more":
			side_title.text="更多玩法"
			_more_panel()
		"paths":
			side_title.text="隊長職業"
			_path_panel()
		"skills":
			side_title.text="職業技能樹"
			_skill_panel()
		"legends":
			side_title.text="傳說套裝"
			_legend_panel()
		"beacons":
			side_title.text = "星燈接力"
			var go := _make_menu_button("出擊，找第一盞燈")
			go.pressed.connect(_on_start_pressed)
			go.custom_minimum_size.y = 54.0
			side_content.add_child(go)
			for line in ["出擊後附近會亮起一盞星燈，走過去就點亮。", "第二盞可選一條路，兩種效果都持續 18 秒。", "青色護盾　吸收 35 點傷害", "橘色強攻　全隊傷害提高 15%", "第三盞亮起就存檔。每條路線首次完成得 18 殘響，可以先強化生命或拾取範圍。"]:
				var label := Label.new()
				label.text = line
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.custom_minimum_size.y = 34.0
				side_content.add_child(label)
		"realm":
			side_title.text = "地宮・秘境・祈願"
			_build_realm_panel()
		"achievements":
			side_title.text = "遠征任務" if journal_section == "expeditions" else "成就收藏"
			_build_achievements_panel()
		"settings":
			side_title.text = "設定"
			_build_settings_panel()
		"guide":
			side_title.text = "玩法"
			_build_guide_panel()
		"tactical":
			side_title.text = "戰術收藏"
			_build_tactical_panel()
		"login":
			side_title.text = "新手登入禮"
			login_gift_board = LOGIN_BOARD.new()
			login_gift_board.claimed.connect(func(_day: int): _refresh_feature_strip())
			side_content.add_child(login_gift_board)
		"gold":
			side_title.text = "金幣強化"
			gold_upgrade_board = GOLD_BOARD.new()
			gold_upgrade_board.purchased.connect(func(_track: String, _level: int): _refresh_feature_strip())
			side_content.add_child(gold_upgrade_board)
		_:
			active_panel_id = "meta"
			side_title.text = "殘響升級"
			_build_meta_panel()
	_apply_responsive_layout()


func _build_meta_panel() -> void:
	var preparation := Button.new()
	preparation_entry_button=preparation
	preparation.text="出擊整備"
	preparation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	preparation.custom_minimum_size.y=44
	preparation.pressed.connect(_open_build_preparation)
	side_content.add_child(preparation)
	var summary := MetaProgress.get_progress_summary() if MetaProgress.has_method("get_progress_summary") else {}
	var summary_label := Label.new()
	summary_label.text = "殘響 %d    累積 %d" % [int(summary.get("shards", 0)), int(summary.get("lifetime_shards", 0))]
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side_content.add_child(summary_label)

	for track in MetaProgress.get_track_definitions():
		var track_id := str(track.get("id", ""))
		var button := Button.new()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# R29 P1-3：已滿級（disabled）軌道文字補對比，深底上維持 ≥4.5:1。
		button.add_theme_color_override("font_disabled_color", Color(0.62, 0.72, 0.8, 1.0))
		button.pressed.connect(_on_meta_upgrade_pressed.bind(track_id))
		side_content.add_child(button)
		meta_buttons[track_id] = button

	var unlock_label := Label.new()
	unlock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unlock_label.text = _unlock_text()
	side_content.add_child(unlock_label)
	var collection := Button.new()
	collection.name = "TacticalCollection"
	collection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tactical_collection_button = collection
	collection.custom_minimum_size.y = 44
	collection.text = "戰術收藏 %d/30｜傷害 +%d%%" % [MetaProgress.get_tactical_medal_count(), roundi(MetaProgress.get_tactical_damage_bonus()*100)]
	collection.pressed.connect(_show_panel.bind("tactical"))
	side_content.add_child(collection)
	side_content.move_child(collection, 1)
	_refresh_meta_buttons()


func _build_tactical_panel() -> void:
	var catalog := preload("res://scripts/services/tactical_catalog.gd")
	var stages := catalog.STAGES.get_stages()
	tactical_page = clampi(tactical_page, 0, stages.size()-1)
	var stage: Dictionary = stages[tactical_page]
	var row := HBoxContainer.new()
	side_content.add_child(row)
	for step in [-1, 1]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(96,44)
		button.text = "上一關" if step == -1 else "下一關"
		button.disabled = tactical_page + step < 0 or tactical_page + step >= stages.size()
		button.pressed.connect(func() -> void:
			tactical_page += step
			_show_panel("tactical"))
		row.add_child(button)
		if step == -1:
			tactical_previous_button = button
		else:
			tactical_next_button = button
	var text := Label.new()
	tactical_detail_label = text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 14)
	var mask := int(MetaProgress.tactical_medals.get(str(stage.id),0))
	text.text = "%d/10 %s　%d/3\n" % [tactical_page+1, stage.name, MetaProgress.get_tactical_medal_count(str(stage.id))]
	text.text += "封印石：%s（第一次封完 +4 殘響）\n" % ("已完成" if MetaProgress.formation_seals.get(str(stage.id), false) else "未完成")
	for medal in catalog.MEDALS:
		text.text += "%s %s　首取 +%d 殘響\n" % ["[已]" if mask & int(medal.bit) else "[未]", medal.name, medal.reward]
	text.text += str(catalog.RECORDS[str(stage.id)]) if mask == 7 else "三枚徽記這樣拿：\n・在戰場上多走動\n・打倒兩隻菁英\n・打倒守關首領\n集齊一關，全隊傷害 +1%（最多 5%）。"
	side_content.add_child(text)


func _refresh_meta_buttons() -> void:
	if not MetaProgress.has_method("get_track_definitions"):
		return
	var summary := MetaProgress.get_progress_summary()
	for track in MetaProgress.get_track_definitions():
		var track_id := str(track.get("id", ""))
		var button: Button = meta_buttons.get(track_id)
		if button == null:
			continue
		var level := int(MetaProgress.get_upgrade_level(track_id))
		var max_level := int(track.get("max_level", 1))
		var cost := int(MetaProgress.get_upgrade_cost(track_id))
		button.text = "%s  %d/%d\n%s\n%s" % [
			str(track.get("name", "")),
			level,
			max_level,
			str(track.get("description", "")),
			"已滿" if level >= max_level else "消耗 %d" % cost
		]
		button.disabled = level >= max_level or int(summary.get("shards", 0)) < cost


func _unlock_text() -> String:
	if not MetaProgress.has_method("get_unlock_definitions"):
		return ""
	# R30 R1-04：U+25A1 WHITE SQUARE 不在既有子集；鎖定態改用確定涵蓋的 CJK「鎖」。
	var lines: Array[String] = ["解鎖入口"]
	for unlock in MetaProgress.get_unlock_definitions():
		var unlock_id := str(unlock.get("id", ""))
		var unlocked := MetaProgress.has_unlock(unlock_id)
		lines.append("%s %s（累積 %d 殘響解鎖）" % [
			"✓" if unlocked else "鎖",
			str(unlock.get("name", "")),
			int(unlock.get("required_lifetime_shards", 0))
		])
	return "\n".join(lines)


func _open_sidescroll_village() -> void:
	var ov_script := preload("res://scripts/ui/village_sidescroll_overlay.gd")
	ov_script.present(get_tree(), _on_sidescroll_village_feature)


func _open_return_route(route: Dictionary) -> void:
	var panel := str(route.get("panel", ""))
	if panel == "realm":
		_open_realm_shortcut(str(route.get("tab", "village")), str(route.get("sub", "")))
	elif panel != "":
		_show_panel(panel)


func _on_sidescroll_village_feature(target_id: String) -> void:
	match target_id:
		"quick_list":
			_open_realm_shortcut("village", "quests")
		"story":
			_open_realm_shortcut("portal", "maps")
		"gacha":
			_open_realm_shortcut("gacha")
		"talent":
			_open_realm_shortcut("village", "totem")
		"ads":
			_open_realm_shortcut("ads")
		"start_run":
			_on_start_pressed()
		_:
			_show_panel("realm")


func _open_realm_shortcut(tab_id: String, sub_id: String = "") -> void:
	_show_panel("realm")
	if realm_board != null and is_instance_valid(realm_board) and realm_board.has_method("set_tab"):
		realm_board.set_tab(tab_id)
		if sub_id != "":
			match realm_board.active_tab:
				"village":
					realm_board.village_sub = sub_id
				"portal":
					realm_board.portal_sub = sub_id
				"altar", "gacha":
					realm_board.altar_sub = sub_id
				"honor", "ads":
					realm_board.honor_sub = sub_id
			realm_board.refresh()


func _build_realm_panel() -> void:
	var board := preload("res://scripts/ui/realm_hub_board.gd").new()
	board.name = "RealmHubBoard"
	realm_board = board
	board.content_refreshed.connect(func():
		if side_title != null and is_instance_valid(board) and board.has_method("current_section_title"):
			side_title.text = str(board.current_section_title())
		# R94B：換了站別、子分頁或卡池就回到最上面；同一頁領獎、升級後重整維持原位置。
		if is_instance_valid(board) and board.has_method("section_key"):
			var key := str(board.section_key())
			if key != _realm_section_key:
				_realm_section_key = key
				_scroll_side_to_top()
		call_deferred("_apply_responsive_layout"))
	board.stage_launch_requested.connect(func(stage_id: String): GameManager.start_campaign_stage(stage_id))
	board.dungeon_launch_requested.connect(func(floor_num: int): GameManager.start_dungeon_run(floor_num))
	board.bonus_launch_requested.connect(func(): GameManager.start_bonus_stage_run())
	board.world_boss_launch_requested.connect(func(boss_id: String): GameManager.start_world_boss_run(boss_id))
	board.spire_launch_requested.connect(func(floor_num: int): GameManager.start_spire_run(floor_num))
	board.pvp_launch_requested.connect(func(opp_id: String): GameManager.start_pvp_duel_run(opp_id))
	board.daily_rift_launch_requested.connect(func(rift_id: String): GameManager.start_daily_rift_run(rift_id))
	board.special_trial_launch_requested.connect(func(trial_id: String): GameManager.start_special_trial_run(trial_id))
	board.elemental_stage_launch_requested.connect(func(elem_id: String): GameManager.start_elemental_stage_run(elem_id))
	board.boss_rush_launch_requested.connect(func(tier_id: String): GameManager.start_boss_rush_run(tier_id))
	board.story_chapter_launch_requested.connect(func(ch_id: String, buff_id: String): GameManager.start_story_chapter_run(ch_id, buff_id))
	side_content.add_child(board)


func _build_achievements_panel() -> void:
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	side_content.add_child(navigation)
	for id in ["expeditions", "achievements"]:
		var button := Button.new()
		button.text = "遠征任務" if id == "expeditions" else "成就收藏"
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# R51: the open section is lit; it was disabled, which read as locked.
		TAB_STYLE.apply(button, journal_section == id)
		button.pressed.connect(func():
			if journal_section == id:
				return
			journal_section = id
			_show_panel("achievements"))
		navigation.add_child(button)
	if journal_section == "expeditions":
		var board := preload("res://scripts/ui/expedition_board.gd").new()
		board.name = "ExpeditionBoard"
		board.pinned_travel = true
		expedition_board = board
		side_footer_button.visible = true
		board.content_refreshed.connect(func(): call_deferred("_apply_responsive_layout"))
		board.stage_requested.connect(func(stage_id: String): GameManager.select_stage(stage_id); GameManager.return_to_world_map())
		side_content.add_child(board)
		return
	achievements_grid = GridContainer.new()
	achievements_grid.name = "AchievementsGrid"
	achievements_grid.columns = 3
	achievements_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	achievements_grid.add_theme_constant_override("h_separation", 8)
	achievements_grid.add_theme_constant_override("v_separation", 8)
	side_content.add_child(achievements_grid)
	_refresh_achievement_grid()


func _refresh_achievement_grid() -> void:
	if achievements_grid == null or AchievementProgress == null or not AchievementProgress.has_method("get_display_rows"):
		return
	for child in achievements_grid.get_children():
		achievements_grid.remove_child(child)
		child.queue_free()
	for row in AchievementProgress.get_display_rows():
		achievements_grid.add_child(_make_achievement_badge(row))


func _make_achievement_badge(row: Dictionary) -> Button:
	var unlocked := bool(row.get("unlocked", false))
	var button := Button.new()
	button.text = " \n" + str(row.get("name", ""))
	ICONS.top_art(button, "medal" if unlocked else "locked")
	button.tooltip_text = str(row.get("description", ""))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(104.0, 64.0)
	button.pressed.connect(_on_achievement_badge_pressed.bind(row))
	_apply_achievement_badge_style(button, unlocked)
	return button


func _apply_achievement_badge_style(button: Button, unlocked: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.16, 0.14, 0.9) if unlocked else Color(0.035, 0.04, 0.052, 0.82)
	normal.border_color = Color(0.52, 1.0, 0.74, 0.88) if unlocked else Color(0.24, 0.29, 0.34, 0.88)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.07, 0.22, 0.2, 0.96) if unlocked else Color(0.06, 0.07, 0.09, 0.92)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.025, 0.1, 0.095, 1.0) if unlocked else Color(0.025, 0.03, 0.04, 1.0)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(0.85, 1.0, 1.0, 0.9)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color(0.9, 1.0, 0.92, 1.0) if unlocked else Color(0.5, 0.56, 0.62, 1.0))
	button.add_theme_font_size_override("font_size", 13)


func _on_achievement_badge_pressed(row: Dictionary) -> void:
	if achievement_dialog == null:
		return
	var status := "已解鎖" if bool(row.get("unlocked", false)) else "未解鎖"
	achievement_dialog.title = "%s  %s" % [status, str(row.get("name", ""))]
	achievement_dialog.dialog_text = str(row.get("description", ""))
	var viewport_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var dialog_size := Vector2i(
		int(min(360.0, max(220.0, viewport_size.x - 24.0))),
		int(min(180.0, max(132.0, viewport_size.y - 24.0)))
	)
	achievement_dialog.get_ok_button().custom_minimum_size.y = maxf(44.0, MOBILE_TUNING.touch_target(viewport_size))
	achievement_dialog.popup_centered(dialog_size)


## 首領掉落的手繪圖；還沒拿到的壓暗，看得出缺哪一件。
func _legend_art(parent: Control, stage_id: String, owned: bool) -> void:
	var art := TextureRect.new()
	art.name = "LegendArt"
	art.texture = ICONS.painted("drop_" + stage_id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(40, 40)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color.WHITE if owned else Color(0.42, 0.48, 0.58, 0.85)
	parent.add_child(art)


func _build_settings_panel() -> void:
	# R29 P0-1：音量標籤＋滑桿併一列省直向高度；滑桿流式寬（EXPAND_FILL）不再固定 240px 溢出。
	volume_row = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	volume_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_content.add_child(volume_row)

	volume_label = Label.new()
	volume_label.text = "音量"
	volume_row.add_child(volume_label)

	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(0.0, 44.0)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_slider.value_changed.connect(_on_volume_slider_changed)
	volume_row.add_child(volume_slider)

	# R29 P0-1：欄數不再固定兩欄；由 _apply_responsive_layout 依版面寬決定（<700px 一律單欄）。
	settings_toggle_grid = GridContainer.new()
	settings_toggle_grid.columns = 1
	settings_toggle_grid.add_theme_constant_override("h_separation", 10)
	settings_toggle_grid.add_theme_constant_override("v_separation", 6)
	settings_toggle_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_content.add_child(settings_toggle_grid)

	mute_check = CheckBox.new()
	mute_check.text = "靜音"
	mute_check.add_theme_font_size_override("font_size", 14)
	mute_check.toggled.connect(_on_mute_toggled)
	settings_toggle_grid.add_child(mute_check)

	damage_numbers_check = CheckBox.new()
	damage_numbers_check.text = "顯示傷害數字"
	damage_numbers_check.add_theme_font_size_override("font_size", 14)
	damage_numbers_check.toggled.connect(_on_damage_numbers_toggled)
	settings_toggle_grid.add_child(damage_numbers_check)

	screen_shake_check = CheckBox.new()
	screen_shake_check.text = "螢幕震動"
	screen_shake_check.add_theme_font_size_override("font_size", 14)
	screen_shake_check.toggled.connect(_on_screen_shake_toggled)
	settings_toggle_grid.add_child(screen_shake_check)

	force_joystick_check = CheckBox.new()
	force_joystick_check.text = "強制顯示搖桿"
	force_joystick_check.add_theme_font_size_override("font_size", 14)
	force_joystick_check.toggled.connect(_on_force_joystick_toggled)
	settings_toggle_grid.add_child(force_joystick_check)

	high_contrast_check = CheckBox.new()
	high_contrast_check.text = "高對比"
	high_contrast_check.add_theme_font_size_override("font_size", 14)
	high_contrast_check.toggled.connect(_on_high_contrast_toggled)
	settings_toggle_grid.add_child(high_contrast_check)

	ui_scale_label = Label.new()
	ui_scale_label.text = "介面大小"
	side_content.add_child(ui_scale_label)

	ui_scale_slider = HSlider.new()
	ui_scale_slider.min_value = 0.0
	ui_scale_slider.max_value = 2.0
	ui_scale_slider.step = 1.0
	ui_scale_slider.tick_count = 3
	ui_scale_slider.ticks_on_borders = true
	ui_scale_slider.custom_minimum_size = Vector2(0.0, 44.0)
	ui_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_scale_slider.value_changed.connect(_on_ui_scale_slider_changed)
	side_content.add_child(ui_scale_slider)

	# R94 A2（A2 線加的最小一段）：手機震動開關，和暫停設定同步（PlayerSettings.haptics_enabled）。
	# 放在設定面板最後：放進上面的勾選格會把「介面大小」擠出手機直拿的第一屏（R14 檢查）。
	var haptics_check := CheckBox.new()
	haptics_check.name = "MenuHapticsCheck"
	haptics_check.set_meta("r94a2_haptics_toggle", true)
	haptics_check.text = "手機震動"
	haptics_check.add_theme_font_size_override("font_size", 14)
	haptics_check.toggled.connect(func(value: bool) -> void:
		if not syncing_settings and PlayerSettings != null and PlayerSettings.has_method("set_haptics_enabled"):
			PlayerSettings.set_haptics_enabled(value))
	side_content.add_child(haptics_check)

	# Unified settings parity with Pause Menu (music, sfx, joystick size, guide, reset progress).
	# Stacked vertically below ui_scale_slider to preserve narrow-phone width and R14 first-screen layout.
	var music_chk := CheckBox.new()
	music_chk.name = "MenuMusicCheck"
	music_chk.text = "背景音樂"
	music_chk.add_theme_font_size_override("font_size", 14)
	music_chk.button_pressed = AudioManager.music_enabled if AudioManager != null else true
	music_chk.toggled.connect(func(v: bool):
		if not syncing_settings and AudioManager != null and AudioManager.has_method("set_music_enabled"):
			AudioManager.set_music_enabled(v))
	side_content.add_child(music_chk)

	var sfx_chk := CheckBox.new()
	sfx_chk.name = "MenuSfxCheck"
	sfx_chk.text = "戰鬥音效"
	sfx_chk.add_theme_font_size_override("font_size", 14)
	sfx_chk.button_pressed = AudioManager.sfx_enabled if AudioManager != null else true
	sfx_chk.toggled.connect(func(v: bool):
		if not syncing_settings and AudioManager != null and AudioManager.has_method("set_sfx_enabled"):
			AudioManager.set_sfx_enabled(v))
	side_content.add_child(sfx_chk)

	var joy_lbl := Label.new()
	joy_lbl.text = "搖桿大小"
	side_content.add_child(joy_lbl)
	var joy_slider := HSlider.new()
	joy_slider.name = "MenuJoystickSizeSlider"
	joy_slider.min_value = 0.0
	joy_slider.max_value = 2.0
	joy_slider.step = 1.0
	joy_slider.tick_count = 3
	joy_slider.ticks_on_borders = true
	joy_slider.custom_minimum_size = Vector2(0.0, 44.0)
	joy_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joy_slider.value = float(PlayerSettings.get("joystick_size_index")) if PlayerSettings != null else 1.0
	joy_slider.value_changed.connect(func(v: float):
		if not syncing_settings and PlayerSettings != null and PlayerSettings.has_method("set_joystick_size_index"):
			PlayerSettings.set_joystick_size_index(int(round(v))))
	side_content.add_child(joy_slider)

	var guide_open_btn := _make_menu_button("玩法說明")
	guide_open_btn.name = "SettingsGuideBtn"
	guide_open_btn.clip_text = true
	guide_open_btn.custom_minimum_size = Vector2(0.0, 44.0)
	guide_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_open_btn.pressed.connect(_show_panel.bind("guide"))
	side_content.add_child(guide_open_btn)

	for entry in [["SettingsBackupBtn", "存檔備份（換手機用）", _open_backup.bind("home")], ["SettingsPrivacyBtn", "隱私說明", _open_privacy_page], ["SettingsEraseBtn", "刪除雲端資料", _open_backup.bind("erase")]]:
		if entry[0] == "SettingsEraseBtn" and preload("res://scripts/services/backup_account.gd").saved_token() == "":
			continue
		var backup_btn := _make_menu_button(str(entry[1]))
		backup_btn.name = str(entry[0])
		backup_btn.clip_text = true
		backup_btn.custom_minimum_size = Vector2(0.0, 44.0)
		backup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		backup_btn.pressed.connect(entry[2])
		side_content.add_child(backup_btn)

	var version_line := Label.new()
	version_line.name = "SettingsVersion"
	version_line.text = _build_version_text()
	version_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_line.add_theme_font_size_override("font_size", 13)
	version_line.add_theme_color_override("font_color", Color("9fb4c8"))
	side_content.add_child(version_line)

	_sync_privacy_options_button(false)
	_sync_audio_controls()
	_sync_settings_controls()


func _ad_service() -> Node:
	return get_node_or_null("/root/AdMobService")


func _sync_privacy_options_button(relayout: bool = true) -> void:
	if privacy_options_button == null or not is_instance_valid(privacy_options_button):
		return
	var ads := _ad_service()
	var required := ads != null and ads.has_method("is_privacy_options_required") and bool(ads.call("is_privacy_options_required"))
	var show := required and active_panel_id == "settings" and side_panel != null and side_panel.visible
	if privacy_options_button.visible == show:
		return
	privacy_options_button.visible = show
	if relayout:
		_apply_responsive_layout()


func _on_privacy_options_changed(_required: bool) -> void:
	_sync_privacy_options_button()


func _visible_pinned_footer() -> Button:
	if side_footer_button != null and side_footer_button.visible:
		return side_footer_button
	if privacy_options_button != null and is_instance_valid(privacy_options_button) and privacy_options_button.visible:
		return privacy_options_button
	return null


func _on_privacy_options_pressed() -> void:
	var ads := _ad_service()
	if ads == null or not ads.has_method("open_privacy_options"):
		return
	ads.call("open_privacy_options", Callable(self, "_sync_privacy_options_button"))


func _build_guide_panel() -> void:
	# R29 P1-4＋文案潤飾：整段長文改逐則列表、字級基準 15（手機縮放後約 29px），
	# 數字改中文（九人／等級七）、ASCII 詞移離斷行孤兒位，消除「擊敗 Boss／後可繼續」式硬拆。
	var guide_rows := [
		["封印石", ("拖左下搖桿移動，按住「旋斬」攻擊、放開回能。" if MOBILE_TUNING.has_confirmed_touch() else "WASD 移動，按住空白鍵旋斬、放開回能。P 暫停。") + "每一關會依序升起三座封印石。走到石頭旁邊就開始封印，隊員會自己跟上；中間走開，進度會慢慢退，回來可以接著封。封好一座，全隊回血、增傷 5 秒，最終頭目也會變弱。封印時守衛會打過來，地面裂開發紅就先閃。時間到或三座都封好，最終頭目就會出現，打倒牠就過關。每關第一次全部封完有四枚殘響。"],
		["無盡", "打倒最終頭目之後可續戰無盡敵潮，衝擊更高紀錄。"],
		["契約", "用地圖代碼出擊，或打「契約高難」試煉，進場前會先選一張契約，風險和獎勵一起變大；一般出擊直接開打。"],
		["隊伍", "十三位隊員可招募，隊伍最多九人。新隊員包括貫槍突擊的星焰槍騎、緩速與回復的潮汐魔導，以及返場雙刀的影刃遊俠。隊長倒下，全隊撤退。"],
		["新魔物", "新境會出現曜砂甲蟲、沙境獵將、潮汐海妖、珊瑚巨像、月花靈與機械收割者；留意砂彈、衝鋒、範圍重擊與敵方治療。"],
		["羈絆", "特定成員同隊會啟用羈絆，改變武器、治療或防禦。"],
		["裝備", "靠近白、藍、紫字裝備即可拾取。較強的自動換上，較弱的拆成金幣。灰字殘裝自動回收。菁英必掉本局稀有以上，首領必掉本局傳說。耀金與赤曜會永久保留。"],
		["進化", "武器進化需要本局等級七、指定的新效果等級與傷害強化等級。"],
		["召喚", "點按「召喚」可花金幣抽技能與隊友升級卡、抽永久寵物。技能卡的招募選項需有空位；重複寵物會升星。"],
	]
	for row in guide_rows:
		var row_label := Label.new()
		row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_label.text = "「%s」%s" % [str(row[0]), str(row[1])]
		row_label.add_theme_font_size_override("font_size", 15)
		row_label.add_theme_color_override("font_color", Color(0.87, 0.93, 0.97, 1.0))
		side_content.add_child(row_label)

	var tip_label := Label.new()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.text = "進局後也可從暫停選單重看情境教學。"
	tip_label.add_theme_font_size_override("font_size", 14)
	tip_label.add_theme_color_override("font_color", Color(0.64, 0.79, 0.89, 1.0))
	side_content.add_child(tip_label)


func _open_backup(first_page: String) -> void:
	preload("res://scripts/ui/save_backup.gd").present(get_tree(), first_page)


func _open_privacy_page() -> void:
	OS.shell_open(preload("res://scripts/ui/save_backup.gd").PRIVACY)


func _toggle_other_modes() -> void:
	expanded_modes = not expanded_modes
	_apply_responsive_layout()
	other_modes.grab_focus()


func _on_beacon_progress() -> void:
	if MetaProgress.beacon_routes > 0 or MetaProgress.shards >= 16:
		_show_panel("meta")
	else:
		_show_panel("beacons")


func _on_start_pressed() -> void:
	_start_run("")


func _on_seed_submitted(text_value: String) -> void:
	_start_run(text_value, true)


func _on_seed_start_pressed() -> void:
	_start_run(seed_input.text if seed_input != null else "", true)


func _start_run(seed_text: String, tactical := false) -> void:
	GameManager.retry_starting_settlements()
	var stage := GameManager.ensure_unlocked_selected_stage()
	var selected_seed := GameManager.seed_from_text(seed_text) if seed_text.strip_edges() != "" else 0
	# Use the same reset path as the map. Seed settings apply to this run only.
	if GameManager._start_stage(stage, "campaign"):
		GameManager.forced_run_seed = selected_seed
		GameManager.tactical_launch = tactical

func _open_build_preparation() -> void:
	_close_side_panel()
	var preparation := get_node_or_null("BuildPreparation")
	if preparation==null:
		preparation=preload("res://scripts/ui/build_preparation.gd").new()
		preparation.name="BuildPreparation"
		add_child(preparation)
		preparation.launch_requested.connect(_on_start_pressed)
		# R32: the menu's version string would show half-cut under the page frame.
		preparation.root.visibility_changed.connect(func():
			version_label.visible=not preparation.root.visible
			_refresh_version_visibility()
			if key_art != null:
				key_art.modulate.a = _key_art_alpha()
		)
	preparation.open()
	version_label.visible = not preparation.root.visible
	if key_art != null:
		key_art.modulate.a = _key_art_alpha()
	_refresh_version_visibility()


func _on_close_panel_pressed() -> void:
	_close_side_panel()


func _close_side_panel() -> void:
	side_panel.visible = false
	if panel_backdrop != null:
		panel_backdrop.visible = false
	_refresh_version_visibility()
	call_deferred("_publish_settled_reachability_probe")


func _has_blocking_top_overlay() -> bool:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return false
	if tree.root.has_node("PetPartyBoard"):return true
	for ov_name in ["ExpeditionArmory", "OathWardrobe", "SaveBackup","AdWatchOverlay", "AdMobLoadingOverlay", "DungeonBlessingOverlay", "GachaRevealOverlay", "VillageSideScrollOverlay", "StoryDialogueOverlay"]:
		if tree.root.get_node_or_null(ov_name) != null:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	# R29 P0-2 / R91：ui_cancel（Esc／Android back）關閉面板，若有更高層彈窗則不搶鍵。
	if _has_blocking_top_overlay():
		return
	if side_panel != null and side_panel.visible and event.is_action_pressed("ui_cancel"):
		_close_side_panel()
		get_viewport().set_input_as_handled()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	# R29 P0-2：面板外點擊／觸控即關閉。
	var mouse_pressed := event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var touch_pressed := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if mouse_pressed or touch_pressed:
		_close_side_panel()


func _on_meta_upgrade_pressed(track_id: String) -> void:
	if MetaProgress.has_method("buy_upgrade") and MetaProgress.buy_upgrade(track_id):
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("contract")
	_show_panel("meta")


func _refresh_active_panel() -> void:
	_refresh_feature_strip()
	if is_instance_valid(beacon_progress) and not expanded_modes:
		var lamps: int = MetaProgress.beacon_routes
		var stars := int(lamps & 1) + int((lamps >> 1) & 1) + int((lamps >> 2) & 1)
		if lamps > 0 or MetaProgress.shards >= 16:
			beacon_progress.text = "星燈 %d/3　強化 · %d 殘響" % [stars, MetaProgress.shards]
	if side_panel != null and side_panel.visible and active_panel_id in ["login", "gold"]:
		var board: Node = login_gift_board if active_panel_id == "login" else gold_upgrade_board
		if board != null and is_instance_valid(board):
			board.refresh()
			return
	if is_instance_valid(meta_button): meta_button.text="免費整備・殘響" if MetaProgress.starting_vouchers>0 else "編成・殘響"
	if side_panel != null and side_panel.visible:
		if active_panel_id in ["tasks", "paths", "skills", "legends"]:
			return
		if active_panel_id == "realm" and realm_board != null and is_instance_valid(realm_board) and realm_board.has_method("refresh"):
			realm_board.refresh()
			return
		_show_panel(active_panel_id)


func _on_achievement_changed(_achievement: Dictionary) -> void:
	if active_panel_id == "achievements":
		_refresh_active_panel()


func _sync_audio_controls() -> void:
	if volume_slider == null or mute_check == null or AudioManager == null:
		return
	syncing_audio = true
	volume_slider.value = float(AudioManager.get("master_volume"))
	mute_check.button_pressed = bool(AudioManager.get("muted"))
	syncing_audio = false


func _sync_settings_controls() -> void:
	if PlayerSettings == null:
		return
	syncing_settings = true
	# R94 A2（A2 線加的最小一段）：手機震動開關同步。
	for haptics_check in (side_content.get_children() if is_instance_valid(side_content) else []):
		if haptics_check is CheckBox and haptics_check.has_meta("r94a2_haptics_toggle") and not haptics_check.is_queued_for_deletion():
			haptics_check.button_pressed = bool(PlayerSettings.get("haptics_enabled"))
	if damage_numbers_check != null:
		damage_numbers_check.button_pressed = bool(PlayerSettings.get("damage_numbers_enabled"))
	if screen_shake_check != null:
		screen_shake_check.button_pressed = bool(PlayerSettings.get("screen_shake_enabled"))
	if force_joystick_check != null:
		force_joystick_check.button_pressed = bool(PlayerSettings.get("force_joystick_visible"))
	if high_contrast_check != null:
		high_contrast_check.button_pressed = bool(PlayerSettings.get("high_contrast_enabled"))
	if ui_scale_slider != null:
		ui_scale_slider.value = float(PlayerSettings.get("ui_scale_index"))
	if ui_scale_label != null:
		ui_scale_label.text = "介面大小：%s" % _ui_scale_label(int(PlayerSettings.get("ui_scale_index")))
	syncing_settings = false
	_apply_accessibility_palette()


func _on_volume_slider_changed(value: float) -> void:
	if syncing_audio or AudioManager == null:
		return
	AudioManager.set_master_volume(value)


func _on_mute_toggled(value: bool) -> void:
	if syncing_audio or AudioManager == null:
		return
	AudioManager.set_muted(value)


func _on_damage_numbers_toggled(value: bool) -> void:
	if syncing_settings or PlayerSettings == null:
		return
	PlayerSettings.set_damage_numbers_enabled(value)


func _on_screen_shake_toggled(value: bool) -> void:
	if syncing_settings or PlayerSettings == null:
		return
	PlayerSettings.set_screen_shake_enabled(value)


func _on_force_joystick_toggled(value: bool) -> void:
	if syncing_settings or PlayerSettings == null:
		return
	PlayerSettings.set_force_joystick_visible(value)
	_apply_responsive_layout()


func _on_high_contrast_toggled(value: bool) -> void:
	if syncing_settings or PlayerSettings == null:
		return
	PlayerSettings.set_high_contrast_enabled(value)
	_apply_responsive_layout()


func _on_ui_scale_slider_changed(value: float) -> void:
	if syncing_settings or PlayerSettings == null:
		return
	var index := int(round(value))
	PlayerSettings.set_ui_scale_index(index)
	if ui_scale_label != null:
		ui_scale_label.text = "介面大小：%s" % _ui_scale_label(index)
	_apply_responsive_layout()


func _ui_scale_label(index: int) -> String:
	match clamp(index, 0, 2):
		0:
			return "精簡"
		2:
			return "大"
		_:
			return "標準"


# R54: the preparation page's right column was fighting the menu portrait.
# While that page is open the portrait drops back; the page's own veil is
# raised separately (BACKDROP_ALPHA).
func _key_art_alpha() -> float:
	var preparation := get_node_or_null("BuildPreparation")
	if preparation != null and preparation.get("root") is CanvasItem and (preparation.root as CanvasItem).visible:
		return 0.26
	var viewport_size := get_viewport().get_visible_rect().size
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	return 0.96 if mobile and portrait else 1.0


func _apply_responsive_layout() -> void:
	# 換場景的那一刻存檔訊號還會進來，頁面已經離開畫面就不用再排
	if not is_inside_tree():
		return
	call_deferred("_fit_menu_texts")
	if root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	viewport_size = MOBILE_TUNING.apply_web_canvas_scale(ui_layer, viewport_size, root)
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	var insets := MOBILE_TUNING.safe_insets(viewport_size)
	var safe_top := float(insets.top)
	var safe_bottom := float(insets.bottom)
	var safe_left := float(insets.left)
	var safe_right := float(insets.right)
	var margin := 28.0 if not portrait else 18.0
	if mobile:
		margin = 16.0 if portrait else 14.0
	var touch_height := MOBILE_TUNING.touch_target(viewport_size)
	# R93：手機橫向主按鈕回到 56px（R14 門檻、也是橫向觸控目標）；R68 為擠進 iPhone 橫向改成 52px，
	# 現在按鈕堆改用實際高度定位（見本函式結尾），56px 在 390px 高也放得下。
	var button_height := (56.0 if mobile and not portrait else 60.0) if mobile else 48.0
	var button_gap := 8.0 if mobile else 10.0
	var ui_multiplier := _ui_scale_multiplier()
	if key_art != null:
		# Select the safe crop by aspect ratio as well as device class.  A narrow
		# desktop browser must not fall back to the 16:9 composition simply because
		# its pointer is fine-grained.
		var key_art_path := "res://assets/art/r33/r33_keyart.png"
		key_art.texture = SPRITE_LOADER.get_texture(key_art_path)
		key_art.set_offsets_preset(Control.PRESET_FULL_RECT)
		key_art.modulate = Color(1.0, 1.0, 1.0, _key_art_alpha())

	logo_glow_label.anchor_left = 0.0
	logo_glow_label.anchor_right = 1.0
	logo_label.anchor_left = 0.0
	logo_label.anchor_right = 1.0
	var mobile_logo_text := "CRACKVEIL\nVANGUARD" if portrait else "CRACKVEIL VANGUARD"
	logo_label.text = mobile_logo_text if mobile else "CRACKVEIL VANGUARD"
	logo_glow_label.text = logo_label.text
	var logo_top := (safe_top + 12.0) if mobile and portrait else (safe_top + 4.0) if mobile else (44.0 if not portrait else 29.0)
	var logo_height := 118.0 if mobile and portrait else 42.0 if mobile else 66.0
	logo_label.offset_top = logo_top
	logo_label.offset_bottom = logo_top + logo_height
	logo_label.add_theme_font_size_override("font_size", (36 if portrait else 20) if mobile else (48 if not portrait else 32))

	logo_glow_label.offset_top = logo_label.offset_top
	logo_glow_label.offset_bottom = logo_label.offset_bottom
	logo_glow_label.add_theme_font_size_override("font_size", (36 if portrait else 20) if mobile else (48 if not portrait else 32))

	menu_box.add_theme_constant_override("separation", button_gap)
	var usable_w := maxf(240.0, viewport_size.x - safe_left - safe_right - margin * 2.0)
	navigation_row.visible = false
	meta_button.visible = false
	achievements_button.visible = false
	bottom_row.visible = true
	seed_row.visible = false
	var has_resume: bool = MetaProgress != null and MetaProgress.has_method("has_saved_run") and bool(MetaProgress.has_saved_run())
	var resume_h := (46.0 if mobile else 44.0) if has_resume else 0.0
	if continue_run_button != null:
		continue_run_button.visible = has_resume
		if has_resume:
			var snap: Dictionary = MetaProgress.saved_run_snapshot
			continue_run_button.text = "▶ 繼續進度（Lv.%d・擊殺 %d）" % [int(snap.get("level", 1)), int(snap.get("kills", 0))]
			if not portrait and viewport_size.y < 400.0:
				# 跟「開始遊戲」併排時只剩半寬，寫短一點才不會換成兩行把整排撐高。
				continue_run_button.text = "▶ 繼續（Lv.%d）" % int(snap.get("level", 1))
	# R94B：平板（iPad）主選單按鈕偏小（平 001）：按鈕堆加寬、按鈕加高、字放大。
	var tablet := MOBILE_TUNING.use_tablet_ui(viewport_size)
	var phone_landscape := (mobile or viewport_size.y <= 500.0) and not portrait
	var start_h := 76.0 if tablet else (58.0 if (mobile or portrait) else 54.0)
	# R94B：快捷鈕與底列自己管高度（手機 56／52px，原本被觸控放大到 76px），讓出「出擊整備」那一排，整個按鈕堆反而比原本矮 4px。
	# 桌機照舊至少 48px（原本靠通用的 48px 觸控下限撐高，現在自管高度要自己給）。
	var quick_btn_h := 64.0 if tablet else (56.0 if mobile else (50.0 if portrait else 48.0))
	var quick_rows_h := quick_btn_h * 2.0 + 8.0
	var bottom_h := 60.0 if tablet else ((52.0 if portrait else 56.0) if mobile else 48.0)
	var prep_h := 60.0 if tablet else (52.0 if mobile else 48.0)
	var quick_font := 24 if tablet else ((17 if portrait else 16) if mobile else (16 if portrait else 14))
	var bottom_font := 22 if tablet else ((16 if portrait else 15) if mobile else (15 if portrait else 16))
	var prep_font := 26 if tablet else ((19 if portrait else 17) if mobile else 18)
	# R93.2：短的橫拿螢幕（高度不到 400，例如 667×375、800×360、882×344）有「繼續進度」時多一排，
	# 最下排被切掉。這時「繼續進度」併進「開始遊戲」那一排（左右各半），不另外佔一排。
	var short_resume := has_resume and not portrait and viewport_size.y < 400.0
	# R94B：手機橫拿「出擊整備」和「開始遊戲」同一排，按鈕堆不多一排。
	_arrange_start_row(short_resume, phone_landscape)
	if short_resume:
		resume_h = 0.0
	# R93：直向主按鈕至少佔畫面寬 84%（R14 的手機可讀性門檻）；R91 只取可用寬 90%，390px 寬時只有 82.6%。
	var portrait_width := maxf(usable_w * 0.90, viewport_size.x * 0.84)
	var menu_width: float = clampf(portrait_width if portrait else usable_w * 0.46, 300.0, minf(usable_w, 560.0 if portrait else 440.0))
	if tablet:
		menu_width = clampf(viewport_size.x * (0.66 if portrait else 0.5), 300.0, minf(usable_w, 720.0 if portrait else 640.0))
	var menu_x := safe_left + margin + (usable_w - menu_width) * 0.5
	if phone_landscape:
		# R94B：橫拿按鈕堆擋住兩位主角的臉（橫 001）。按鈕堆靠左，立繪以高度為準貼右；
		# 按鈕堆右緣不超過紫髮騎士臉的左緣，放不下就把立繪再往右推一點（右邊只切到背景）。
		var art_w := viewport_size.y * KEY_ART_ASPECT
		var fit_x := viewport_size.x - art_w
		menu_x = safe_left + margin
		menu_width = clampf(fit_x + KEY_ART_FACE_LEFT_U * art_w - 8.0 - menu_x, 280.0, minf(440.0, usable_w))
		_layout_landscape_art(viewport_size, maxf(fit_x, menu_x + menu_width + 8.0 - KEY_ART_FACE_LEFT_U * art_w), art_w, menu_x + menu_width)
		for logo in [logo_label, logo_glow_label]:
			(logo as Label).anchor_left = 0.0
			(logo as Label).anchor_right = 0.0
			(logo as Label).offset_left = menu_x
			(logo as Label).offset_right = menu_x + menu_width
	else:
		_layout_landscape_art(viewport_size, 0.0, 0.0, 0.0)
		for logo in [logo_label, logo_glow_label]:
			(logo as Label).offset_left = 0.0
			(logo as Label).offset_right = 0.0
	var bottom_pad := maxf(safe_bottom + 24.0, 28.0 if portrait else 16.0)
	if short_resume:
		bottom_pad = maxf(safe_bottom + 8.0, 12.0)
	var row_members := (2 if short_resume else 1) + (1 if phone_landscape else 0)
	var start_w := (menu_width - 8.0 * float(row_members - 1)) / float(row_members) if row_members > 1 else menu_width
	if start_button != null:
		var sid := GameManager.ensure_unlocked_selected_stage() if GameManager != null and GameManager.has_method("ensure_unlocked_selected_stage") else "moon"
		var sidx := STAGE_CATALOG.stage_index(sid)
		var st := STAGE_CATALOG.get_stage(sid)
		if row_members > 1:
			start_button.text = "出擊 第%d關" % (sidx + 1)
		else:
			start_button.text = "出擊・第%d關 %s" % [sidx + 1, str(st.get("name", "蒼月空庭"))]
	var prep_row_h := 0.0 if phone_landscape else prep_h + float(button_gap)
	var menu_block_height := start_h + prep_row_h + quick_rows_h + bottom_h + float(button_gap) * 2.0 + (resume_h + float(button_gap) if has_resume and not short_resume else 0.0)
	var menu_y := clampf(viewport_size.y - bottom_pad - menu_block_height, logo_label.offset_bottom + 8.0, maxf(logo_label.offset_bottom + 8.0, viewport_size.y - bottom_pad - menu_block_height))
	menu_box.size = Vector2(menu_width, menu_block_height)
	menu_box.position = Vector2(menu_x, menu_y)
	if continue_run_button != null and has_resume:
		continue_run_button.custom_minimum_size = Vector2(start_w, start_h if short_resume else resume_h)
		continue_run_button.add_theme_font_size_override("font_size", 16 if mobile else 15)
	start_button.custom_minimum_size = Vector2(start_w, start_h)
	start_button.add_theme_font_size_override("font_size", int(round(float(22 if (mobile or portrait) else 20) * ui_multiplier)))
	if preparation_menu_button != null:
		preparation_menu_button.visible = true
		preparation_menu_button.custom_minimum_size = Vector2(start_w if phone_landscape else menu_width, start_h if phone_landscape else prep_h)
		preparation_menu_button.add_theme_font_size_override("font_size", int(round(float(prep_font) * ui_multiplier)))
	if quick_hub_grid != null:
		quick_hub_grid.visible = true
		quick_hub_grid.custom_minimum_size = Vector2(menu_width, quick_rows_h)
		for child in quick_hub_grid.get_children():
			if child is Button:
				(child as Button).custom_minimum_size = Vector2(0.0, quick_btn_h)
				(child as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
				(child as Button).add_theme_font_size_override("font_size", int(round(float(quick_font) * ui_multiplier)))
	bottom_row.custom_minimum_size = Vector2(menu_width, bottom_h)
	for button in [world_button, guide_button]:
		button.custom_minimum_size = Vector2((menu_width - 8.0) * 0.5, button_height)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 20 if mobile and portrait else 16 if mobile else 18)
	for child in bottom_row.get_children():
		if child is Button:
			var b := child as Button
			b.custom_minimum_size = Vector2(0.0, bottom_h)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", int(round(float(bottom_font) * ui_multiplier)))

	var seed_height := 56.0 if mobile and not portrait else touch_height
	var seed_gap: float = float(ceil(MOBILE_TUNING.BASE_CONTAINER_SEPARATION * MOBILE_TUNING.spacing_scale(viewport_size)))
	# R30 R1-02：先清掉上一方向寫入的 min-size，避免 HBox 以橫向寬度拒絕縮回直向。
	seed_row.custom_minimum_size = Vector2.ZERO
	seed_input.custom_minimum_size = Vector2.ZERO
	seed_start_button.custom_minimum_size = Vector2.ZERO
	if mobile and not portrait:
		var seed_width: float = min(MOBILE_TUNING.SEED_ROW_MAX_WIDTH, max(280.0, viewport_size.x - menu_width - margin * 3.0))
		seed_row.position = Vector2(menu_box.position.x + menu_width + margin, menu_y)
		seed_row.size = Vector2(seed_width, seed_height)
		seed_input.custom_minimum_size = Vector2(max(140.0, seed_width - 132.0 - seed_gap), seed_height)
		seed_start_button.custom_minimum_size = Vector2(132.0, seed_height)
	else:
		seed_row.position = menu_box.position + Vector2(0.0, menu_box.size.y + (16.0 if mobile else 16.0))
		var seed_width: float = min(MOBILE_TUNING.SEED_ROW_MAX_WIDTH, menu_width)
		seed_row.size = Vector2(seed_width, seed_height)
		# 390px 直向的 CJK 文字本身約需 136px；預留 148px，避免 intrinsic minimum 撐寬整列。
		var seed_button_width := 148.0 if mobile else 108.0
		seed_input.custom_minimum_size = Vector2(max(140.0, seed_width - seed_button_width - seed_gap), seed_height)
		seed_start_button.custom_minimum_size = Vector2(seed_button_width, seed_height)

	var panel_width: float = min(viewport_size.x - margin * 2.0, 520.0 if not portrait else viewport_size.x - margin * 2.0)
	var panel_height: float = min(viewport_size.y - margin * 2.0, 520.0 if not portrait else viewport_size.y - 430.0)
	var panel_y := 154.0 if not portrait else 398.0
	if not mobile and not portrait and viewport_size.y <= 640.0:
		panel_y = 96.0
	var panel_x := viewport_size.x - panel_width - margin
	if mobile or portrait:
		# R68/R72/R91: On mobile and portrait screens, open SidePanel as a
		# full safe-area modal sheet with zero overflow or wasted gap.
		panel_x = safe_left + 12.0
		panel_y = safe_top + 10.0
		panel_width = viewport_size.x - safe_left - safe_right - 24.0
		panel_height = viewport_size.y - safe_top - safe_bottom - 20.0
	elif tablet:
		# R94B：平板橫拿的頁面改成右側一整條（原本 520×520，主要按鈕要捲才看得到）。
		panel_width = minf(viewport_size.x - margin * 2.0, 640.0)
		panel_x = viewport_size.x - safe_right - margin - panel_width
		panel_y = safe_top + 24.0
		panel_height = viewport_size.y - safe_top - safe_bottom - 48.0
	# R29 P0-1b：面板寬統一收口 ≤ viewport−24px，任何檔位不得水平溢出。
	# R29.1 L1：加 160px 正值下限——極小視口不得算出零寬/負寬面板。
	panel_width = maxf(minf(panel_width, viewport_size.x - safe_left - safe_right - 24.0), 160.0)
	panel_x = clampf(panel_x, safe_left + 12.0, maxf(safe_left + 12.0, viewport_size.x - safe_right - panel_width - 12.0))
	var available_panel_height: float = max(1.0, viewport_size.y - panel_y - maxf(safe_bottom + 8.0, margin if not mobile else 8.0))
	var minimum_panel_height: float = min(260.0 if not mobile else 164.0, available_panel_height)
	panel_height = clamp(panel_height, minimum_panel_height, available_panel_height)
	if panel_backdrop != null:
		panel_backdrop.position = Vector2.ZERO
		panel_backdrop.size = viewport_size
	side_panel.position = Vector2(panel_x, panel_y)
	side_panel.size = Vector2(panel_width, panel_height)

	# R94B：標題與「關閉」自己管字級（手機原本被放大成 43px／35px）；「關閉」52px 高（≥44px），標題列變矮，內容多一點進第一屏。
	var close_h := (44.0 if phone_landscape else 52.0) if (mobile or tablet) else touch_height
	side_title.position = Vector2(22.0, 14.0 if mobile else 18.0)
	side_title.size = Vector2(panel_width - (154.0 if mobile else 132.0), close_h if mobile else 34.0)
	side_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	side_title.add_theme_font_size_override("font_size", 22 if mobile else (26 if tablet else 24))
	side_close_button.position = Vector2(panel_width - (126.0 if mobile else 92.0), 14.0)
	side_close_button.size = Vector2(104.0 if mobile else 82.0, close_h)
	side_close_button.custom_minimum_size = Vector2(0.0, close_h)
	side_close_button.add_theme_font_size_override("font_size", 17 if mobile else (20 if tablet else 18))
	if side_scroll != null:
		var scroll_y := maxf(72.0 if phone_landscape else 76.0, 14.0 + close_h + 14.0)
		# R29 P0-1：直向手機面板底部原保留 84px 空帶（無任何控件），縮到 24px 還給設定控制。
		var scroll_bottom := 0.0 if mobile and not portrait else 24.0 if mobile else 92.0
		side_scroll.position = Vector2(24.0 if mobile else 28.0, scroll_y)
		var scroll_height := panel_height - scroll_y - scroll_bottom
		var pinned_footer := _visible_pinned_footer()
		if pinned_footer != null:
			# R52: the pinned footer button takes the bottom of the page and
			# keeps the panel's rounded rim (14 px) below it.
			# R93：設定頁的「廣告隱私設定」用同一個釘底位置。
			var footer_bottom := maxf(scroll_bottom, 14.0)
			pinned_footer.custom_minimum_size = Vector2(0.0, touch_height)
			pinned_footer.position = Vector2(side_scroll.position.x, panel_height - footer_bottom - touch_height)
			pinned_footer.size = Vector2(panel_width - (48.0 if mobile else 56.0), touch_height)
			scroll_height = pinned_footer.position.y - 10.0 - scroll_y
		side_scroll.size = Vector2(panel_width - (48.0 if mobile else 56.0), scroll_height)
		side_fade.position = Vector2(side_scroll.position.x, side_scroll.position.y + scroll_height - 32.0)
		side_fade.size = Vector2(side_scroll.size.x, 32.0)
		call_deferred("_refresh_side_fade")
	if side_content != null:
		# R29.1 R2：雙向 clamp——240px 下限僅在捲動區容得下時生效；極窄視口以
		# 捲動區內寬與 viewport−48 取小者收口，任何視口不得橫向溢出。
		var side_inner_width: float = maxf(0.0, panel_width - (48.0 if mobile else 56.0))
		var side_content_cap: float = minf(side_inner_width, maxf(0.0, viewport_size.x - 48.0))
		side_content.custom_minimum_size = Vector2(minf(maxf(240.0, side_inner_width), side_content_cap), 0.0)
	if settings_toggle_grid != null and is_instance_valid(settings_toggle_grid):
		# R29 P0-1：以版面寬決定欄數——窄版面（<700px，含手機直向）一律單欄流式。
		settings_toggle_grid.columns = 1 if viewport_size.x < 700.0 else 2
	if volume_row != null and is_instance_valid(volume_row):
		volume_row.visible = true
		if side_content != null and volume_row.get_parent() == side_content:
			side_content.move_child(volume_row, -1 if (mobile and not portrait) else 0)
	if volume_label != null:
		volume_label.visible = true
	if volume_slider != null:
		volume_slider.visible = true
	if achievements_grid != null and is_instance_valid(achievements_grid):
		var grid_width: float = max(240.0, side_content.custom_minimum_size.x if side_content != null else panel_width - 56.0)
		var columns: int = 4 if grid_width >= 430.0 else 3 if grid_width >= 310.0 else 2
		achievements_grid.columns = columns
		var gap: float = 8.0
		var badge_width: float = max(86.0, floor((grid_width - gap * float(columns - 1)) / float(columns)))
		var badge_height: float = 72.0 if mobile else 64.0
		for child in achievements_grid.get_children():
			if child is Button:
				(child as Button).custom_minimum_size = Vector2(badge_width, badge_height)
	if force_joystick_check != null:
		force_joystick_check.visible = MOBILE_TUNING.has_confirmed_touch() and not (mobile and not portrait)

	version_label.anchor_left = 1.0
	version_label.anchor_right = 1.0
	version_label.anchor_top = 1.0
	version_label.anchor_bottom = 1.0
	version_label.offset_left = -320.0
	version_label.offset_right = -margin
	version_label.offset_top = -32.0
	version_label.offset_bottom = -10.0
	seed_input.add_theme_font_size_override("font_size", 14)
	seed_start_button.add_theme_font_size_override("font_size", 14)
	MOBILE_TUNING.apply_control_tree(root, viewport_size)
	_fit_scaled_texts(viewport_size, margin)
	# Container sizing follows the actual touch font metrics. Reset inherited
	# font growth here so a sixth action cannot widen or push down the menu.
	menu_box.add_theme_constant_override("separation", int(button_gap))
	for child in menu_box.get_children():
		if child is Button and child != preparation_menu_button:
			(child as Button).add_theme_font_size_override("font_size", int(round(float(22 if mobile else 20) * ui_multiplier)))
			(child as Button).custom_minimum_size = Vector2(menu_width, button_height)
	for button in [world_button, guide_button]:
		button.custom_minimum_size = Vector2((menu_width - 8.0) * 0.5, button_height)
		button.add_theme_font_size_override("font_size", 22 if mobile and portrait else 16 if mobile else 18)
	navigation_row.add_theme_constant_override("separation", 8)
	if mobile and not portrait:
		menu_box.add_theme_constant_override("separation", int(button_gap))
		for child in menu_box.get_children():
			if child is Button and child != preparation_menu_button:
				(child as Button).custom_minimum_size = Vector2(menu_width, button_height)
		seed_input.custom_minimum_size.y = seed_height
		seed_start_button.custom_minimum_size.y = seed_height
	if short_resume or phone_landscape:
		# 併排的按鈕不在 menu_box 第一層，上面的字級重設沒套到，通用倍率會把字放大到 41px、按鈕撐到 76px 高。
		# R94B：手機橫拿「出擊整備」也在這一排；沒有「繼續進度」時「開始遊戲」維持 22px（R14 門檻）。
		var row_buttons: Array = start_row.get_children() if start_row != null and start_row.get_parent() == menu_box else []
		var ratio_total := 0.0
		for member in row_buttons:
			ratio_total += (member as Control).size_flags_stretch_ratio
		var row_room := menu_width - 8.0 * float(maxi(0, row_buttons.size() - 1))
		for member in row_buttons:
			var half := member as Button
			if half == null:
				continue
			half.custom_minimum_size = Vector2(floorf(row_room * half.size_flags_stretch_ratio / maxf(ratio_total, 1.0)) - 1.0, button_height)
			var half_font := 15.0
			if half == start_button:
				half_font = 18.0 if short_resume else 22.0
			elif half == preparation_menu_button:
				half_font = float(prep_font) if not short_resume else 15.0
			half.add_theme_font_size_override("font_size", int(round(half_font * ui_multiplier)))
	if preparation_menu_button != null and not phone_landscape:
		preparation_menu_button.custom_minimum_size = Vector2(menu_width, prep_h)
		preparation_menu_button.add_theme_font_size_override("font_size", int(round(float(prep_font) * ui_multiplier)))
	if tablet:
		# R94B：平板的「開始遊戲」76px 高、32px 字（原本 48px 高、約 20px 字，在 iPad 上偏小）。
		start_button.custom_minimum_size = Vector2(start_w, start_h)
		start_button.add_theme_font_size_override("font_size", int(round(32.0 * ui_multiplier)))
		if continue_run_button != null and has_resume:
			continue_run_button.custom_minimum_size = Vector2(start_w, 60.0)
			continue_run_button.add_theme_font_size_override("font_size", int(round(22.0 * ui_multiplier)))
	_apply_accessibility_palette()
	# Web CanvasLayer 已換算為 CSS 像素；在此鎖視覺字級，避免通用可讀性倍率二次放大。
	if mobile and OS.has_feature("web"):
		logo_label.add_theme_font_size_override("font_size", 36 if portrait else 22)
		logo_glow_label.add_theme_font_size_override("font_size", 36 if portrait else 22)
		for child in menu_box.get_children():
			if child is Button and child != preparation_menu_button:
				(child as Button).add_theme_font_size_override("font_size", int(round(float(25 if portrait else 18) * ui_multiplier)))
		seed_input.add_theme_font_size_override("font_size", int(round(float(18 if portrait else 16) * ui_multiplier)))
		seed_start_button.add_theme_font_size_override("font_size", int(round(float(18 if portrait else 16) * ui_multiplier)))
	if is_instance_valid(tactical_collection_button):
		tactical_collection_button.add_theme_font_size_override("font_size",16)
		tactical_collection_button.custom_minimum_size.y=44
		tactical_collection_button.reset_size()
	if is_instance_valid(tactical_detail_label):
		tactical_detail_label.add_theme_font_size_override("font_size",14)
	for button in [tactical_previous_button,tactical_next_button]:
		if is_instance_valid(button):
			button.add_theme_font_size_override("font_size",16)
			button.custom_minimum_size=Vector2(96,44)
			button.reset_size()
	_apply_accessibility_palette()
	# R93：手機的觸控放大（apply_control_tree）把快捷鈕與底列拉到觸控高度（直向 76px），
	# 實際按鈕堆比上面的估計值高約 90px；原本用估計值定位，直向時底列（前哨村莊／逛村莊／設定）
	# 被推出畫面下緣。改用量到的實際最小高度重新定位，並讓出右下角版本字的高度。
	# One primary action and one goal. Returning players can always resume.
	var focused := not expanded_modes
	quick_hub_grid.visible = not focused
	feature_strip.visible = not focused
	realm_button.visible = not focused
	other_modes.text = "收起" if expanded_modes else "更多玩法"
	beacon_progress.visible = focused
	beacon_progress.custom_minimum_size = Vector2(0, bottom_h)
	beacon_progress.add_theme_font_size_override("font_size", bottom_font)
	var lamps: int = MetaProgress.beacon_routes
	var stars := int(lamps & 1) + int((lamps >> 1) & 1) + int((lamps >> 2) & 1)
	if lamps == 0 and MetaProgress.shards < 16:
		beacon_progress.text = "點亮三盞星燈 · 首次 +18 殘響"
	else:
		beacon_progress.text = "星燈 %d/3　強化 · %d 殘響" % [stars,MetaProgress.shards]
	if focused and not has_resume and lamps == 0 and not preload("res://scripts/services/first_run_flags.gd").returning_player():
		start_button.text = "首次出擊" if phone_landscape else "首次出擊 · 星燈接力"
	var measured_block := menu_box.get_combined_minimum_size().y
	if focused:
		menu_block_height = measured_block
	if measured_block > menu_block_height + 0.5:
		menu_block_height = measured_block
	# 手機的版本字放大後幾乎橫跨整個寬度，按鈕堆要讓出它的高度；桌機版本字只在右下角，不受影響。
	# R93.4：手機的版本字縮到 12px 放在按鈕堆下方，讓出「安全範圍下緣＋12px 字高＋8px 間距」。
	var version_clearance := (maxf(safe_bottom, VERSION_EDGE) + ceilf(version_label.get_theme_font("font").get_height(VERSION_MIN_FONT)) + VERSION_GAP + 1.0) if mobile else 0.0
	var stack_bottom_pad := maxf(bottom_pad, version_clearance)
	var stack_top_limit := safe_top + 5.0
	var room_above := viewport_size.y - stack_bottom_pad - menu_block_height
	logo_label.visible = room_above >= logo_label.offset_bottom + 6.0
	logo_glow_label.visible = logo_label.visible
	menu_y = maxf(stack_top_limit, room_above)
	menu_box.position = Vector2(menu_box.position.x, menu_y)
	_layout_feature_strip(viewport_size, portrait, tablet, phone_landscape, insets, margin, menu_x, menu_width, menu_y)
	_fit_menu_button_texts(menu_width)
	_refresh_version_visibility()
	call_deferred("_publish_settled_reachability_probe")
	# Font/minimum notifications are deferred by containers. Apply the measured
	# width after those notifications so a previous orientation cannot persist.
	menu_box.set_deferred("size", Vector2(menu_width, menu_block_height))
	var use_dock:=mobile or tablet or portrait or OS.has_feature("mobile") or OS.has_feature("web")
	if use_dock:
		menu_box.hide()
		feature_strip.hide()
		logo_glow_label.hide()
		logo_label.hide()
		version_label.hide()
		mobile_home.show()
		mobile_home.arrange(viewport_size,insets,tablet)
	else:
		mobile_home.hide()
		menu_box.show()
		_refresh_version_visibility()


## R94B：手機橫拿的立繪與左側按鈕底。art_w 為 0 時恢復成鋪滿整個畫面（直拿、平板、桌機）。
## 立繪以高度為準、從 art_x 開始畫；左側按鈕底在立繪左緣之前是不透明的深藍，之後漸漸透出立繪。
func _layout_landscape_art(viewport_size: Vector2, art_x: float, art_w: float, menu_right: float) -> void:
	if key_art == null:
		return
	if art_w <= 0.0:
		key_art.set_anchors_preset(Control.PRESET_FULL_RECT)
		key_art.set_offsets_preset(Control.PRESET_FULL_RECT)
		if landscape_rail != null:
			landscape_rail.visible = false
		return
	key_art.set_anchors_preset(Control.PRESET_TOP_LEFT)
	key_art.position = Vector2(art_x, 0.0)
	key_art.size = Vector2(art_w, viewport_size.y)
	if landscape_rail == null:
		return
	var rail_w := maxf(menu_right + 56.0, art_x + 24.0)
	var solid_end := clampf(art_x / rail_w, 0.0, 0.85)
	var rail_color := Color(0.02, 0.035, 0.08)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(rail_color, 0.97))
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(rail_color, 0.0))
	gradient.add_point(solid_end, Color(rail_color, 0.94))
	gradient.add_point(clampf(solid_end + (1.0 - solid_end) * 0.55, solid_end, 1.0), Color(rail_color, 0.62))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 4
	landscape_rail.texture = texture
	landscape_rail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	landscape_rail.position = Vector2.ZERO
	landscape_rail.size = Vector2(rail_w, viewport_size.y)
	landscape_rail.visible = true


# R51: phone scaling (up to x1.96) made texts wider than their place: the
# version string ran off the right edge (and over an open page's frame), the
# page title ran under 關閉 at 320 px, and button rows (遠征任務／成就收藏,
# 上一關／下一關) and the achievement grid widened the page past the screen.
# Each keeps the scaled size when it fits and only shrinks to its own width.
func _fit_scaled_texts(viewport_size: Vector2, margin: float) -> void:
	_fit_font(version_label, viewport_size.x - margin * 2.0)
	_version_layout_size = viewport_size
	_version_margin = margin
	_version_base_font = version_label.get_theme_font_size("font_size")
	var version_height := version_label.get_theme_font("font").get_height(version_label.get_theme_font_size("font_size"))
	version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version_label.offset_left = -(viewport_size.x - margin)
	version_label.offset_right = -margin
	version_label.offset_bottom = -6.0
	version_label.offset_top = -6.0 - ceilf(version_height)
	var title_width := side_panel.size.x - (154.0 if MOBILE_TUNING.use_mobile_ui(viewport_size) else 132.0)
	_fit_font(side_title, title_width - 4.0)
	side_title.size.x = title_width
	if side_content != null:
		var width := side_content.custom_minimum_size.x
		for node in side_content.find_children("*", "Button", true, false):
			var button := node as Button
			var row := button.get_parent()
			# Wrapping buttons (upgrades, entries) already fit by wrapping.
			if row is GridContainer or button.autowrap_mode != TextServer.AUTOWRAP_OFF:
				continue
			# R94B：看板自己排字（同一排同一字級、太長就斷行），這裡不再把它的按鈕縮到 10px。
			if _keeps_own_sizes(button):
				continue
			var room := width
			if row is HBoxContainer:
				var count := 0
				for child in row.get_children():
					if child is Control and (child as Control).visible:
						count += 1
				var gap := float(row.get_theme_constant("separation"))
				room = (width - gap * float(maxi(0, count - 1))) / float(maxi(1, count))
			var style := button.get_theme_stylebox("normal")
			_fit_font(button, room - (style.get_minimum_size().x if style != null else 0.0) - 4.0)
			button.custom_minimum_size.x = minf(button.custom_minimum_size.x, room)
		if achievements_grid != null and is_instance_valid(achievements_grid):
			var columns := maxi(1, achievements_grid.columns)
			var grid_gap := float(achievements_grid.get_theme_constant("h_separation"))
			var badge_width := floorf((width - grid_gap * float(columns - 1)) / float(columns))
			for child in achievements_grid.get_children():
				if child is Button:
					(child as Button).custom_minimum_size.x = minf((child as Button).custom_minimum_size.x, badge_width)
		# The page was sized before these fits; size it again so a page that
		# was wider (another section, a larger font) shrinks back.
		if side_scroll != null:
			side_scroll.size.x = side_panel.size.x - (48.0 if MOBILE_TUNING.use_mobile_ui(viewport_size) else 56.0)
		# R52: the pinned map button fits its words like the page's buttons.
		var pinned_footer := _visible_pinned_footer()
		if pinned_footer != null:
			var footer_style := pinned_footer.get_theme_stylebox("normal")
			_fit_font(pinned_footer, side_scroll.size.x - (footer_style.get_minimum_size().x if footer_style != null else 0.0) - 4.0)
			pinned_footer.size.x = side_scroll.size.x
	_refresh_version_visibility()


func _scroll_side_to_top() -> void:
	if side_scroll == null:
		return
	side_scroll.scroll_vertical = 0
	side_scroll.set_deferred("scroll_vertical", 0)


## R94B：這個節點在「自己管字級」的區塊裡（看板、快捷列…），主選單的縮字不碰它。
func _keeps_own_sizes(node: Node) -> bool:
	var current := node
	while current != null and current != root:
		if current.has_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES):
			return true
		current = current.get_parent()
	return false


# R52: the fade shows only while the list continues below its lower edge.
func _refresh_side_fade() -> void:
	if side_fade == null or side_scroll == null:
		return
	var bar := side_scroll.get_v_scroll_bar()
	side_fade.visible = side_panel.visible and bar.max_value - bar.page > 1.0 and bar.value < bar.max_value - bar.page - 1.0


func _fit_font(control: Control, width: float) -> void:
	var font := control.get_theme_font("font")
	var size := control.get_theme_font_size("font_size")
	var start := size
	# R94B：最小 12px（手機上所有字不得小於 12px）；原本最低縮到 10px。
	while size > FIT_MIN_FONT and _widest_line(control, font, size) > width:
		size -= 1
	if size != start:
		control.add_theme_font_size_override("font_size", size)
		# Keep the phone scaling's own record of the size it applied, so the
		# next layout scales from the original size instead of this one.
		var applied := MOBILE_TUNING.META_FONT_APPLIED_PREFIX + "font_size"
		if control.has_meta(applied):
			control.set_meta(applied, size)


func _widest_line(control: Control, font: Font, size: int) -> float:
	var widest := 0.0
	for line in str(control.get("text")).split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest


# The version string is hidden while a page or the preparation covers it.
func _refresh_version_visibility() -> void:
	if is_instance_valid(mobile_home) and mobile_home.visible:
		version_label.hide()
		return
	if version_label == null:
		return
	var preparation := get_node_or_null("BuildPreparation")
	var prepared: bool = preparation != null and preparation.root.visible
	version_label.visible = not prepared and _place_version_text()


## R93.4：版本字找得到不擋按鈕的位置就顯示。先用目前字級放右下角，再試左下、右上、左上；
## 都放不下就縮小一級再試（最小 12px）。位置要在安全範圍內，離每顆按鈕、標題、打開的頁面至少 8px；
## 真的沒有位置才隱藏。R93.3 拿整條版本字框（手機上和畫面差不多寬）去比，又只試右下角，
## 所有手機尺寸都被隱藏。
func _place_version_text() -> bool:
	var area_size := root.size if root.size.x > 1.0 and root.size.y > 1.0 else _version_layout_size
	if area_size.x <= 1.0 or area_size.y <= 1.0:
		return false
	var insets := MOBILE_TUNING.safe_insets(_version_layout_size if _version_layout_size.x > 1.0 else area_size)
	var left := float(insets.left) + _version_margin
	var right := area_size.x - float(insets.right) - _version_margin
	var top := float(insets.top) + VERSION_EDGE
	var bottom := area_size.y - maxf(float(insets.bottom), VERSION_EDGE)
	var blockers := _version_blockers()
	var font := version_label.get_theme_font("font")
	var size := maxi(_version_base_font, VERSION_MIN_FONT)
	while size >= VERSION_MIN_FONT:
		var text_w := ceilf(font.get_string_size(version_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) + 1.0
		var text_h := ceilf(font.get_height(size))
		for corner in [Vector2(1, 1), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]:
			var x := right - text_w if corner.x > 0.5 else left
			var y := bottom - text_h if corner.y > 0.5 else top
			var spot := Rect2(x, y, text_w, text_h)
			if x < left - 0.5 or x + text_w > right + 0.5 or y < top - 0.5 or y + text_h > bottom + 0.5:
				continue
			var clear := true
			for blocker in blockers:
				if (blocker as Rect2).grow(VERSION_GAP).intersects(spot):
					clear = false
					break
			if not clear:
				continue
			_set_version_font(size)
			version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if corner.x > 0.5 else HORIZONTAL_ALIGNMENT_LEFT
			version_label.anchor_left = 0.0
			version_label.anchor_right = 0.0
			version_label.anchor_top = 0.0
			version_label.anchor_bottom = 0.0
			version_label.offset_left = spot.position.x
			version_label.offset_top = spot.position.y
			version_label.offset_right = spot.end.x
			version_label.offset_bottom = spot.end.y
			return true
		size -= 1
	return false


## 版本字不能壓到的範圍（主選單本身的座標）：看得到的按鈕、按鈕堆、標題、打開的頁面與遮罩。
func _version_blockers() -> Array:
	var to_root := root.get_global_transform().affine_inverse()
	var out: Array = []
	for node in root.find_children("*", "BaseButton", true, false):
		var button := node as Control
		# 按鈕堆裡的按鈕這一格可能還在上一次的位置（容器下一格才排），改用整個按鈕堆的範圍。
		if button != null and button.is_visible_in_tree() and not menu_box.is_ancestor_of(button):
			out.append(to_root * button.get_global_rect())
	if menu_box.is_visible_in_tree():
		out.append(to_root * Rect2(menu_box.global_position, menu_box.get_combined_minimum_size()))
	for control in [logo_label, side_panel, panel_backdrop]:
		if control != null and is_instance_valid(control) and (control as Control).is_visible_in_tree():
			out.append(to_root * (control as Control).get_global_rect())
	return out


func _set_version_font(size: int) -> void:
	version_label.add_theme_font_size_override("font_size", size)
	# 觸控放大會記下它套上的字級；同步更新，下次排版才會從原本的字級重新放大。
	var applied := MOBILE_TUNING.META_FONT_APPLIED_PREFIX + "font_size"
	if version_label.has_meta(applied):
		version_label.set_meta(applied, size)


func _publish_settled_reachability_probe() -> void:
	# Container/font minimums settle after deferred notifications. Publish the
	# actual final rectangles rather than the previous orientation's width.
	for frame in range(2):
		if not is_inside_tree(): return
		var tree := get_tree()
		if not is_instance_valid(tree): return
		await tree.process_frame
		if not is_inside_tree() or not is_instance_valid(tree): return
	# R93.4：容器排完後再找一次版本字的位置（按鈕堆的實際大小這時才定下來）。
	_refresh_version_visibility()
	_publish_reachability_probe(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size))


func _publish_reachability_probe(viewport_size: Vector2) -> void:
	var dock := mobile_home != null and mobile_home.visible and not mobile_home.buttons.is_empty()
	var cards := dock and mobile_home.roster.visible
	WEB_REACHABILITY_PROBE.publish("main_menu", viewport_size, {
		"wardrobe": mobile_home.buttons.wardrobe if dock else null,
		"captain": mobile_home.roster.badges[0] if cards else null,
		"necromancer": mobile_home.roster.badges[1] if cards else null,
		"storm": mobile_home.roster.badges[2] if cards else null,
		"skills": mobile_home.roster.skills if cards else null,
		"sets": mobile_home.roster.sets if cards else null,
		"start": (mobile_home.buttons.get("start") as Control) if dock else start_button,
		"world_map": (mobile_home.buttons.get("map") as Control) if dock else world_button,
		"guide": guide_button,
		"meta": (mobile_home.buttons.get("echo") as Control) if dock else meta_button,
		"build_preparation": (mobile_home.buttons.get("prepare") as Control) if dock else preparation_entry_button,
		"achievements": achievements_button,
		"settings": (mobile_home.buttons.get("settings") as Control) if dock else settings_button,
		"ui_scale": ui_scale_slider,
		"seed_row": seed_row,
		"seed_input": seed_input,
		"seed_start": seed_start_button,
		"side_panel": side_panel,
		"side_close": side_close_button,
		"tactical_collection": tactical_collection_button,
		"tactical_previous": tactical_previous_button,
		"tactical_next": tactical_next_button,
		# R94C：入口列與兩個新頁面的主要按鈕（網頁版自動測試與截圖用）。
		"login_gift": (mobile_home.buttons.get("login") as Control) if dock else login_gift_button,
		"gold_upgrade": (mobile_home.buttons.get("gold") as Control) if dock else gold_upgrade_button,
		"login_gift_claim": login_gift_board.claim_button if login_gift_board != null and is_instance_valid(login_gift_board) else null,
		"gold_buy_hp": gold_upgrade_board.buy_buttons.get("gold_hp") if gold_upgrade_board != null and is_instance_valid(gold_upgrade_board) else null,
		"gold_buy_attack": gold_upgrade_board.buy_buttons.get("gold_attack") if gold_upgrade_board != null and is_instance_valid(gold_upgrade_board) else null,
		"gold_buy_pickup": gold_upgrade_board.buy_buttons.get("gold_pickup") if gold_upgrade_board != null and is_instance_valid(gold_upgrade_board) else null
	}, {
		"side_panel_visible": side_panel != null and side_panel.visible,
		"panel_id": active_panel_id,
		"tactical_page": tactical_page,
		"seal_saved": bool(MetaProgress.formation_seals.get(GameManager.selected_stage_id, false)),
		"shards": MetaProgress.shards,
		"ui_scale_index": PlayerSettings.ui_scale_index,
		"free_choice_entry": meta_button.text,
		"confirmed_touch": MOBILE_TUNING.has_confirmed_touch(),
		"login_gift_days": int(MetaProgress.get("login_gift_days")),
		"wallet_gold": int(GameManager.wallet_gold)
	})


func _ui_scale_multiplier() -> float:
	if PlayerSettings != null and PlayerSettings.has_method("get_ui_scale_multiplier"):
		return float(PlayerSettings.get_ui_scale_multiplier())
	return 1.0


func _apply_accessibility_palette() -> void:
	var high_contrast := PlayerSettings != null and bool(PlayerSettings.get("high_contrast_enabled"))
	if side_panel != null:
		# R29 P0-2：面板不再半透明（原 0.88 讓底下選單文字穿透、內文對比不足）。
		side_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var labels: Array = [logo_label, logo_glow_label, side_title, version_label, ui_scale_label]
	for control in labels:
		var label := control as Label
		if label == null:
			continue
		_apply_label_contrast(label, high_contrast)
	if side_content != null:
		_apply_label_contrast_recursive(side_content, high_contrast)


func _apply_label_contrast_recursive(node: Node, high_contrast: bool) -> void:
	for child in node.get_children():
		if child is Label:
			_apply_label_contrast(child as Label, high_contrast)
		_apply_label_contrast_recursive(child, high_contrast)


func _apply_label_contrast(label: Label, high_contrast: bool) -> void:
	if high_contrast:
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 3)
	else:
		label.remove_theme_constant_override("outline_size")


func _build_version_text() -> String:
	return "版本 " + str(ProjectSettings.get_setting("application/config/version", "")).get_slice("-", 0)


# --- R94C：主選單入口列（新手登入禮、金幣強化） ---

var _strip_layout_args: Array = []
## 左右內距要讓開按鈕框的角飾（rift_frame_ornament 的角約 12～16px），字才不會被角飾蓋住。
const STRIP_PAD_LEFT := 14.0
const STRIP_PAD_RIGHT := 12.0


func _build_feature_strip() -> void:
	feature_strip = Control.new()
	feature_strip.name = "FeatureStrip"
	feature_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 自己管字級與高度：不吃主選單的通用觸控放大（手機會把字放大近兩倍、按鈕拉到 76px）。
	feature_strip.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	root.add_child(feature_strip)
	login_gift_button = _make_strip_button("LoginGiftBtn", LOGIN_GIFT.ICON_GIFT)
	login_gift_button.pressed.connect(_show_panel.bind("login"))
	gold_upgrade_button = _make_strip_button("GoldUpgradeBtn", STRIP_COIN_ICON)
	gold_upgrade_button.pressed.connect(_show_panel.bind("gold"))
	_refresh_feature_strip()


func _make_strip_button(node_name: String, icon_path: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_menu_button_style(button)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(button, false, Color("6fc4cf"), 12.0)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path) as Texture2D
	button.add_child(icon)
	feature_strip.add_child(button)
	return button


func _refresh_feature_strip() -> void:
	if is_instance_valid(mobile_home) and mobile_home.visible:
		mobile_home.refresh()
	if feature_strip == null or not is_instance_valid(feature_strip) or MetaProgress == null or not MetaProgress.has_method("login_gift_status"):
		return
	var st: Dictionary = MetaProgress.login_gift_status()
	var claimed := int(st.claimed_days)
	var tail := "今天可領" if bool(st.claimable) else ("日期不對" if str(st.reason) == "rolled_back" else "明天再來")
	var login_text := "新手登入禮 %d／7\n%s %s" % [claimed, LOGIN_GIFT.progress_marks(claimed), tail]
	var show_login := not bool(st.complete)
	var gold_text := "金幣強化\n金幣 %s" % GOLD_UPGRADES.format_gold(MetaProgress.gold_wallet())
	var affordable := false
	for row in MetaProgress.gold_upgrade_rows():
		if bool(row.affordable):
			affordable = true
			break
	login_gift_button.set_meta("claimable", bool(st.claimable))
	gold_upgrade_button.set_meta("affordable", affordable)
	var changed := login_gift_button.text != login_text or gold_upgrade_button.text != gold_text or login_gift_button.visible != show_login
	login_gift_button.text = login_text
	gold_upgrade_button.text = gold_text
	login_gift_button.visible = show_login
	if changed and not _strip_layout_args.is_empty():
		callv("_layout_feature_strip", _strip_layout_args)
		call_deferred("_publish_settled_reachability_probe")


## 今天可領時登入禮會發亮；買得起強化時金幣鈕也微微發亮。每秒重算一次（跨過午夜就變成可領）。
func _tick_feature_strip(delta: float) -> void:
	if feature_strip == null or not is_instance_valid(feature_strip):
		return
	_strip_refresh_timer += delta
	if _strip_refresh_timer >= 1.0:
		_strip_refresh_timer = 0.0
		_refresh_feature_strip()
	var p := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
	if is_instance_valid(login_gift_button):
		login_gift_button.self_modulate = Color(1.0 + 0.25 * p, 0.97 + 0.18 * p, 0.78 + 0.12 * p, 1.0) if bool(login_gift_button.get_meta("claimable", false)) else Color.WHITE
	if is_instance_valid(gold_upgrade_button):
		gold_upgrade_button.self_modulate = Color(1.0 + 0.14 * p, 0.98 + 0.10 * p, 0.84 + 0.06 * p, 1.0) if bool(gold_upgrade_button.get_meta("affordable", false)) else Color.WHITE


## 立繪上紫髮騎士臉部的上下緣（直拿時立繪鋪滿畫面、以高度為準裁切）。和 B 線測試用的臉部範圍一樣（圖高 27%～48%）。
func _knight_face_band() -> Vector2:
	if key_art == null:
		return Vector2(INF, -INF)
	var box := key_art.get_rect()
	var drawn_h := maxf(box.size.y, box.size.x / KEY_ART_ASPECT)
	var art_top := box.position.y + (box.size.y - drawn_h) * 0.5
	return Vector2(art_top + 0.27 * drawn_h, art_top + 0.48 * drawn_h)


## 標題字實際畫出來的高度（標題框比字高，字貼在框的上緣）。
func _logo_text_height() -> float:
	return logo_label.get_minimum_size().y


func _logo_text_width() -> float:
	var font := logo_label.get_theme_font("font")
	var font_size := logo_label.get_theme_font_size("font_size")
	var widest := 0.0
	for line in logo_label.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest


## 位置：直拿（手機、iPad）在標題字下方、立繪的臉上方，和按鈕堆同寬置中；手機橫拿在右上角（臉部以上的天空），
## 不壓左邊的標題和按鈕堆；iPad 橫拿與桌機在左上角，不碰置中的標題字（放不下才改到標題下方）。
func _layout_feature_strip(viewport_size: Vector2, portrait: bool, tablet: bool, phone_landscape: bool, insets: Dictionary, margin: float, menu_x: float, menu_width: float, menu_y: float) -> void:
	if feature_strip == null or not is_instance_valid(feature_strip):
		return
	_strip_layout_args = [viewport_size, portrait, tablet, phone_landscape, insets, margin, menu_x, menu_width, menu_y]
	var phone := MOBILE_TUNING.use_mobile_ui(viewport_size)
	_strip_font = 20 if tablet else (13 if phone else 14)
	var vpad := 6.0 if tablet else (3.0 if phone_landscape else 5.0)
	var font := login_gift_button.get_theme_font("font")
	var strip_h := maxf(44.0, ceilf(font.get_height(_strip_font) * 2.0 + vpad * 2.0))
	var top := float(insets.get("top", 0.0))
	var align := "center"
	var x := 0.0
	var y := 0.0
	var w := 0.0
	if phone_landscape:
		var right := viewport_size.x - float(insets.get("right", 0.0)) - margin
		w = clampf(right - (menu_x + menu_width + 16.0), 0.0, 440.0)
		x = right - w
		y = top + 8.0
		align = "right"
	elif not portrait:
		var glyph_left := (viewport_size.x - _logo_text_width()) * 0.5
		x = float(insets.get("left", 0.0)) + margin
		w = clampf(glyph_left - 12.0 - x, 0.0, 460.0)
		y = top + 8.0
		align = "left"
		if w < 300.0:
			w = minf(menu_width, 460.0)
			x = menu_x + (menu_width - w) * 0.5
			y = logo_label.offset_top + _logo_text_height() + 6.0
			align = "center"
	else:
		w = minf(menu_width, 560.0 if tablet else 480.0)
		x = menu_x + (menu_width - w) * 0.5
		# 直拿：先放標題字下方、紫髮騎士的臉上方；放不下（標題字被放大、或多了「繼續」那一排）改放臉的下方、
		# 按鈕堆的上方；兩邊都不夠高就把入口壓到 44px 再試；還是不夠才貼在臉的上緣（只會壓到標題字，不蓋臉、不蓋按鈕）。
		var face := _knight_face_band()
		var logo_bottom := logo_label.offset_top + _logo_text_height()
		var heights: Array = [strip_h] if strip_h <= 44.0 else [strip_h, 44.0]
		var placed := false
		for try_h in heights:
			var h := float(try_h)
			if face.x - 4.0 - (logo_bottom + 4.0) >= h:
				y = logo_bottom + 4.0
			elif (menu_y - 8.0) - (face.y + 4.0) >= h:
				y = menu_y - 8.0 - h
			else:
				continue
			strip_h = h
			placed = true
			break
		if not placed:
			strip_h = 44.0
			y = maxf(top + 4.0, face.x - 4.0 - strip_h)
		vpad = maxf(2.0, floorf((strip_h - font.get_height(_strip_font) * 2.0) * 0.5))
	var gap := 8.0
	var show_login := login_gift_button.visible
	var login_w := floorf((w - gap) * 0.6) if show_login else 0.0
	var gold_w := (w - gap - login_w) if show_login else floorf(maxf(150.0, (w - gap) * 0.42))
	var start_x := 0.0
	if not show_login:
		if align == "right":
			start_x = w - gold_w
		elif align == "center":
			start_x = (w - gold_w) * 0.5
	feature_strip.position = Vector2(x, y)
	feature_strip.size = Vector2(w, strip_h)
	if show_login:
		_fit_strip_button(login_gift_button, start_x, login_w, strip_h, vpad, tablet)
		start_x += login_w + gap
	_fit_strip_button(gold_upgrade_button, start_x, gold_w, strip_h, vpad, tablet)


## 一顆入口鈕：圖示畫在左邊（不用 Button.icon，免得通用縮字把整張圖的寬度當成占位），兩行字放得下就保留圖示；
## 放不下先拿掉圖示，再縮字，最小 12px。
func _fit_strip_button(button: Button, bx: float, bw: float, strip_h: float, vpad: float, tablet: bool) -> void:
	var icon := button.get_node_or_null("Icon") as TextureRect
	var icon_side := minf(strip_h - vpad * 2.0 - 2.0, 48.0 if tablet else 32.0)
	var font := button.get_theme_font("font")
	var font_size := _strip_font
	var show_icon := icon != null and icon.texture != null
	var left := STRIP_PAD_LEFT
	while true:
		left = STRIP_PAD_LEFT + ((icon_side + 6.0) if show_icon else 0.0)
		var room := bw - left - STRIP_PAD_RIGHT
		var widest := 0.0
		for line in button.text.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		if widest <= room:
			break
		if show_icon:
			show_icon = false
			continue
		if font_size > 12:
			font_size -= 1
			continue
		break
	for state in ["normal", "hover", "pressed"]:
		var style := button.get_theme_stylebox(state) as StyleBoxFlat
		if style == null:
			continue
		style.content_margin_left = left
		style.content_margin_right = STRIP_PAD_RIGHT
		style.content_margin_top = vpad + (1.0 if state == "pressed" else 0.0)
		style.content_margin_bottom = vpad
	button.add_theme_font_size_override("font_size", font_size)
	button.custom_minimum_size = Vector2(0.0, strip_h)
	button.position = Vector2(bx, 0.0)
	button.size = Vector2(bw, strip_h)
	if icon != null:
		icon.visible = show_icon
		icon.position = Vector2(STRIP_PAD_LEFT - 2.0, (strip_h - icon_side) * 0.5)
		icon.size = Vector2(icon_side, icon_side)
