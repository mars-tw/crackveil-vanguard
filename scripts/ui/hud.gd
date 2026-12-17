extends CanvasLayer

const VIRTUAL_JOYSTICK_SCENE := preload("res://scripts/ui/virtual_joystick.gd")
const WEB_REACHABILITY_PROBE := preload("res://scripts/services/qa_bridge.gd")
const COOLDOWN_RING_SCRIPT := preload("res://scripts/ui/cooldown_ring.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const MINIMAP := preload("res://scripts/ui/r36_minimap.gd")
const COMBAT_READOUT := preload("res://scripts/ui/combat_readout.gd")
const EQUIPMENT_PANEL := preload("res://scripts/ui/equipment_panel.gd")
const R33_LOOT_BANNER := preload("res://scripts/ui/r33_loot_banner.gd")
const FORMATION_PICKER := preload("res://scripts/ui/formation_picker.gd")
const BATTLE_LAYOUT := preload("res://scripts/ui/battle_layout.gd")
const BATTLE_JOURNAL := preload("res://scripts/ui/r4_battle_journal.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const DAMAGE_NUMBER := preload("res://scripts/vfx/damage_number.gd")
# R51: the desktop warning banner folds into the top bar; edge hints for
# high-threat areas hidden under the HUD.
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
const EDGE_HINTS := preload("res://scripts/ui/hud_edge_hints.gd")
# R94：新手引導旗標（重置進度時一起清掉）。
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")
var battle_journal: Control
# R94：暫停→設定的「複製種子／重看教學」那一排（手機橫拿時移到勾選下面，不再被「繼續／撤退」切掉）。
var pause_tool_row: HBoxContainer
# R94.1：暫停設定的「手機震動」（橫拿時和「介面大小」滑桿排在同一列，見 _place_pause_tools）。
var pause_haptics_check: CheckBox
var pause_scale_row: HBoxContainer

var root: Control
var hud_panel: Panel
var score_panel: Panel
var hp_icon: TextureRect
var xp_icon: TextureRect
var gold_icon: TextureRect
var hp_label: Label
# R42: the HP ratio drawn behind the HP text; the cyan bar below is experience.
var hp_bar: ProgressBar
var level_label: Label
var xp_readout_label: Label
var xp_bar: ProgressBar
var theme_label: Label
var time_label: Label
var score_label: Label
var pause_button: Button
var hud_village_button: Button
var hud_gacha_button: Button
var hud_ad_button: Button
var _gacha_glow_time: float = 0.0
var _gacha_glow_style: StyleBoxFlat
var _gacha_normal_style: StyleBoxFlat
var _ad_glow_style: StyleBoxFlat
var _ad_normal_style: StyleBoxFlat
var dash_button: Button
const DASH_BUTTON_SIZE := Vector2(56.0, 48.0)
const DASH_FONT_SIZE := 16
var _dash_place_frames := 0
# R93.2：暫停框這次排版給「繼續／撤退」的高度、離框底的距離，以及捲動區寬度。
var _pause_button_height := 0.0
var _pause_button_bottom_pad := 14.0
var _pause_scroll_width := 0.0
var _pause_layout_state := false
var _pause_layout_tab := ""
var _last_hud_layout_sig: String = ""
var _hud_layout_watch_timer: float = 0.0
var quick_controls: Control
var quick_mute_button: Button
var quick_screen_shake_button: Button
var quick_joystick_size_button: Button
var version_label: Label
# R53 (B5): the build string is for bug reports, not for play: it shows only
# on the pause page (desktop), never over the battlefield (R52 18、20).
var version_label_allowed := false
var audio_prompt_button: Button
var active_ability_button: Button
var active_ability_cooldown: TextureProgressBar
var active_ability_cooldown_ring: Control
var active_ability_label: Label
var energy_panel: Panel
var energy_label: Label
var energy_bar: ProgressBar
var summon_button: Button
var auto_button: Button
var phone_equipment_button: Button
var shortcut_menu_button: Button
var shortcut_menu_open := false
var shortcuts_collapsed := false
var formation_button: Button
var formation_hint_shown := false
var formation_picker: PanelContainer
var formation_hold_time := 0.0
var formation_press_active := false
var formation_long_press := false
var tactical_hint: Label
var formation_touch_index := -1
var formation_touch_cancelled := false
var pause_auto_button: Button
var touch_input_blocked := false
var auto_mode := false
var toast_panel: Panel
var toast_label: Label
var level_flash_rect: ColorRect
var captain_hit_flash_rect: TextureRect
var combo_pulse_rect: TextureRect
var milestone_label: Label
var combo_break_label: Label
var boss_intro_rect: ColorRect
var boss_intro_label: Label
var pause_overlay: Panel
var pause_backdrop: ColorRect
var pause_scroll: ScrollContainer
var pause_content: VBoxContainer
var pause_title_label: Label
var pause_tab_bar: HBoxContainer
var pause_settings_tab_button: Button
var pause_achievements_tab_button: Button
var pause_run_tab_button: Button
var pause_village_tab_button: Button
var pause_settings_page: VBoxContainer
var pause_achievements_page: VBoxContainer
var pause_run_page: VBoxContainer
var pause_village_page: VBoxContainer
var pause_village_board: Control
var pause_volume_label: Label
var pause_volume_slider: HSlider
var pause_settings_toggle_grid: GridContainer
var pause_mute_check: CheckBox
var pause_music_check: CheckBox
var pause_sfx_check: CheckBox
var pause_damage_numbers_check: CheckBox
var pause_screen_shake_check: CheckBox
var pause_force_joystick_check: CheckBox
var pause_high_contrast_check: CheckBox
var pause_joystick_size_label: Label
var pause_joystick_size_slider: HSlider
var pause_ui_scale_label: Label
var pause_ui_scale_slider: HSlider
var pause_seed_button: Button
var pause_reset_meta_button: Button
var pause_guide_button: Button
var pause_run_stats_label: Label
var run_gear: VBoxContainer
var pause_achievements_label: RichTextLabel
var pause_achievements_grid: GridContainer
var pause_achievement_dialog: AcceptDialog
var pause_resume_button: Button
var pause_menu_button: Button
var retreat_pending := false
var retreat_confirm_armed := false
var virtual_joystick: Control
var pause_active_tab: String = "settings"
var force_touch_controls_visible: bool = false
var syncing_audio_controls: bool = false
var syncing_settings_controls: bool = false
var toast_token: int = 0
var _fitted_toast_text := ""
# R51 (integration): the 連斬 box, whose drawn height the portrait notice lane
# starts under.
var _combat_readout: Control
var toast_queue: Array[String] = []
var toast_showing: bool = false
var toast_current_text := ""
var toast_remaining := 0.0
# R93.5：提示框讓開任務列時縮過的字級（縮之前的字級、縮之後套上的字級），以及上次排提示框時的依據
# （提示框原本的上緣、任務列實際下緣）；依據變了才重排。
var _toast_font_base := 0
var _toast_font_applied := 0
var _toast_fit_key := Vector2(-1.0, -1.0)
var seal_notice_in_bar := false
# R94.2：直拿手機的提示借用連斬框的位置（連斬框先讓開）；_toast_base_y 是這次排版選的上緣（讓開任務列之前）。
var notice_in_combo_slot := false
var _toast_base_y := -1.0
var reset_meta_confirm_pending: bool = false
var level_flash_tween: Tween = null
var captain_hit_flash_tween: Tween = null
var combo_pulse_tween: Tween = null
var milestone_tween: Tween = null
var combo_break_tween: Tween = null
var boss_intro_tween: Tween = null
# R25: the stage whose title card has been shown this run (第2關・翠晶花園).
var stage_title_shown := ""
var screenshot_beauty_active: bool = false
var captain_hurt_direction := Vector2.RIGHT
var captain_hurt_timer := 0.0
var captain_hurt_marker: Polygon2D
var low_hp_edges: Array[ColorRect] = []
var low_hp_ratio := 1.0
var last_level_value: int = 1
var last_xp_value: int = 0
var last_xp_required_value: int = 1
var equipment_panel: Control = null
var ability_layout_signature: Array = []
var ability_layout_updates: int = 0
var phone_equipment_open := false


func attach_equipment_panel(director: Node) -> void:
	if is_instance_valid(equipment_panel):
		equipment_panel.queue_free()
	equipment_panel = EQUIPMENT_PANEL.new()
	equipment_panel.name = "EquipmentPanel"
	root.add_child(equipment_panel)
	equipment_panel.configure(director)
	var loot_banner := R33_LOOT_BANNER.new()
	loot_banner.name = "LootBanner"
	root.add_child(loot_banner)
	director.loot_collected.connect(_on_battle_loot)
	_layout_equipment_panel()
	ability_layout_signature.clear()

func _on_battle_loot(item: Dictionary,_replaced: Dictionary,equipped: bool) -> void:
	if is_instance_valid(battle_journal):
		var pending: Dictionary = GameManager.loot_director.offers.get(item.get("slot", ""), {}) if is_instance_valid(GameManager.loot_director) else {}
		var result := "待比較" if pending.get("uid", -1) == item.get("uid", 0) else "裝備回收"
		battle_journal.record("%s・%s\n%s" % ["已裝備" if equipped else result,str(item.get("name","裝備")),str(item.get("description",""))],"loot")


func _layout_equipment_panel() -> void:
	if not is_instance_valid(equipment_panel):
		return
	var viewport_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	equipment_panel.set_battle_hidden(mobile and not phone_equipment_open)
	var portrait := viewport_size.y > viewport_size.x
	# R93.2：平板的三格裝備欄加寬，「武裝核心 · 空」才放得下（原本 410 寬每格只剩約 60px 寫字）。
	var tablet := MOBILE_TUNING.use_tablet_ui(viewport_size)
	var width := minf(560.0 if tablet else 410.0 if not mobile else 300.0, viewport_size.x - 24.0)
	var height := maxf(56.0, MOBILE_TUNING.touch_target(viewport_size)) if _should_show_touch_controls() else 38.0
	# R93.2：讓開底部安全區（平板手勢條）。
	var y := viewport_size.y - height - 8.0 - float(MOBILE_TUNING.safe_insets(viewport_size).bottom)
	if _should_show_touch_controls() and portrait and virtual_joystick != null:
		y = virtual_joystick.position.y - height - 12.0
	equipment_panel.position = Vector2((viewport_size.x - width) * 0.5, y)
	equipment_panel.size = Vector2(width, height)
	var blockers: Array[Rect2] = []
	# R29: the bottom item row blocks world text on every layout, so a 擊破
	# card lifts above it instead of being covered by the three slots.
	blockers.append(Rect2(equipment_panel.position, equipment_panel.size))
	DAMAGE_NUMBER.hud_blockers = blockers
	for button in equipment_panel.buttons:
		button.custom_minimum_size = Vector2(0.0, height)
		button.add_theme_font_size_override("font_size", 12 if mobile else 14)
	equipment_panel.slot_row.add_theme_constant_override("separation", 5)
	equipment_panel.details_label.add_theme_font_size_override("font_size", 13)
	equipment_panel.set_compact(mobile)


func _ready() -> void:
	tree_exiting.connect(_drop_ground_marks)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	_build_ui()
	battle_journal=BATTLE_JOURNAL.new()
	root.add_child(battle_journal)
	if not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)

	if not GameManager.stats_changed.is_connected(_on_stats_changed):
		GameManager.stats_changed.connect(_on_stats_changed)
	if not GameManager.pause_changed.is_connected(_on_pause_changed):
		GameManager.pause_changed.connect(_on_pause_changed)
	GameManager.battle_notice_requested.connect(_on_battle_notice)
	if GameManager.has_signal("captain_hurt_requested") and not GameManager.captain_hurt_requested.is_connected(show_captain_hurt):
		GameManager.captain_hurt_requested.connect(show_captain_hurt)
	if GameManager.has_signal("level_flash_requested") and not GameManager.level_flash_requested.is_connected(_on_level_flash_requested):
		GameManager.level_flash_requested.connect(_on_level_flash_requested)
	if GameManager.has_signal("captain_ability_hit_flash_requested") and not GameManager.captain_ability_hit_flash_requested.is_connected(_on_captain_ability_hit_flash_requested):
		GameManager.captain_ability_hit_flash_requested.connect(_on_captain_ability_hit_flash_requested)
	if GameManager.has_signal("combo_pulse_requested") and not GameManager.combo_pulse_requested.is_connected(_on_combo_pulse_requested):
		GameManager.combo_pulse_requested.connect(_on_combo_pulse_requested)
	if GameManager.has_signal("combo_milestone_requested") and not GameManager.combo_milestone_requested.is_connected(_on_combo_milestone_requested):
		GameManager.combo_milestone_requested.connect(_on_combo_milestone_requested)
	if GameManager.has_signal("combo_break_requested") and not GameManager.combo_break_requested.is_connected(_on_combo_break_requested):
		GameManager.combo_break_requested.connect(_on_combo_break_requested)
	if GameManager.has_signal("boss_intro_requested") and not GameManager.boss_intro_requested.is_connected(_on_boss_intro_requested):
		GameManager.boss_intro_requested.connect(_on_boss_intro_requested)
	if GameManager.has_signal("boss_phase_transition_requested") and not GameManager.boss_phase_transition_requested.is_connected(_on_boss_phase_transition_requested):
		GameManager.boss_phase_transition_requested.connect(_on_boss_phase_transition_requested)
	if AudioManager != null and AudioManager.has_signal("settings_changed") and not AudioManager.settings_changed.is_connected(_sync_audio_controls):
		AudioManager.settings_changed.connect(_sync_audio_controls)
	if AudioManager != null and AudioManager.has_signal("audio_unlocked") and not AudioManager.audio_unlocked.is_connected(_refresh_audio_prompt):
		AudioManager.audio_unlocked.connect(_refresh_audio_prompt)
	if PlayerSettings != null and PlayerSettings.has_signal("settings_changed") and not PlayerSettings.settings_changed.is_connected(_sync_settings_controls):
		PlayerSettings.settings_changed.connect(_sync_settings_controls)
	if AchievementProgress != null and AchievementProgress.has_signal("achievement_unlocked") and not AchievementProgress.achievement_unlocked.is_connected(_on_achievement_unlocked):
		AchievementProgress.achievement_unlocked.connect(_on_achievement_unlocked)

	if not CLARITY.r50_layout:
		root.add_child(EDGE_HINTS.new())
	_on_stats_changed(GameManager.get_stats())
	_refresh_audio_prompt()
	_sync_settings_controls()
	_refresh_achievement_list()
	_drain_pending_toasts()
	if OS.is_debug_build() and OS.get_cmdline_args().has("--screenshot-beauty"):
		set_screenshot_beauty_mode(true)
	# R93：第一次排版時部分元件的最小尺寸（字級、觸控放大）還沒生效。以前靠版面監看器
	# 約 0.15 秒後「誤判變更」再排一次；現在監看器只在尺寸真的改變時才排，改在第一格結束時
	# 明確補排一次（那時玩家還來不及按任何東西，不會清掉操作）。
	call_deferred("_apply_responsive_layout")


func _process(_delta: float) -> void:
	_hud_layout_watch_timer += _delta
	if _hud_layout_watch_timer >= 0.15:
		_hud_layout_watch_timer = 0.0
		var vp := get_viewport()
		if vp != null:
			var sig := MOBILE_TUNING.layout_signature(vp.get_visible_rect().size)
			if sig != _last_hud_layout_sig:
				_last_hud_layout_sig = sig
				_apply_responsive_layout()
	_sync_exp_caption()
	_sync_hp_bar()
	_maybe_show_stage_title()
	_update_hud_gacha_glow(_delta)
	var blocked := get_tree().paused or not GameManager.game_running
	if blocked and not touch_input_blocked:
		_reset_touch_input()
	touch_input_blocked = blocked
	if blocked:
		_close_formation_picker()
	elif formation_press_active:
		formation_hold_time += _delta
		if formation_hold_time >= 0.35 and not formation_long_press:
			formation_long_press = true
			_open_formation_picker()
	if is_instance_valid(formation_picker) and formation_picker.visible and is_instance_valid(GameManager.squad_manager):
		formation_picker.refresh(GameManager.squad_manager)
	_update_tactical_hint()
	_reserve_hud_areas()
	_refresh_active_ability_button()
	var loot_notice := root.get_node_or_null("LootBanner")
	var squad: Node = GameManager.squad_manager
	var bond_active: bool = is_instance_valid(squad) and squad.bond_reveal_timer > 0.0 and not _dangerous_battle()
	var urgent := has_urgent_toast()
	toast_label.text = squad.bond_reveal_text if bond_active and not urgent else toast_current_text
	if urgent and is_instance_valid(loot_notice):
		loot_notice.hide()
	if captain_hurt_timer > 0.0:
		captain_hurt_timer = maxf(0.0, captain_hurt_timer - _delta)
		if is_instance_valid(captain_hurt_marker):
			captain_hurt_marker.visible = captain_hurt_timer > 0.0
			captain_hurt_marker.modulate.a = clampf(captain_hurt_timer / 1.2, 0.0, 1.0)
	var duplicate_notice := toast_showing and is_instance_valid(tactical_hint) and tactical_hint.visible and notices_duplicate(tactical_hint.text, toast_current_text)
	toast_panel.visible = (toast_showing or bond_active) and not blocked and not duplicate_notice and not formation_picker.visible and (urgent or bond_active or not (is_instance_valid(loot_notice) and loot_notice.visible))
	if seal_notice_in_bar:
		toast_panel.visible = false
	if toast_panel.visible and toast_label.text != _fitted_toast_text:
		_fitted_toast_text = toast_label.text
		_fit_toast_panel()
	elif toast_panel.visible and _toast_needs_refit():
		_fit_toast_panel()
	# R94.2：提示借用連斬框的位置時，連斬框先讓開；提示收起來就回來。
	if is_instance_valid(_combat_readout):
		var take_slot := toast_panel.visible and notice_in_combo_slot
		_combat_readout.set("yield_to_notice", take_slot)
		# 讓位時馬上藏起來；回來由連斬框自己每 0.1 秒的更新處理。
		if take_slot:
			_combat_readout.visible = false
	# R40: ground answer tags and stamps step around the notice while it shows.
	Enemy.clear_label_areas(toast_panel)
	if toast_panel.visible:
		Enemy.reserve_label_area(toast_panel.get_global_rect(), toast_panel)
	# Hidden routine notices keep their readable time instead of expiring behind
	# loot, bond reveals or a modal. Urgent battle messages own the notice lane.
	# R43: a notice merged into the phone top bar keeps its time running there.
	var merged_notice := duplicate_notice and urgent and merges_urgent_notice(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size), MOBILE_TUNING.use_mobile_ui(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)), true)
	merged_notice = merged_notice or seal_notice_in_bar
	if toast_showing and (toast_panel.visible or merged_notice) and (urgent or not bond_active):
		toast_remaining -= _delta
		if toast_remaining <= 0.0:
			_play_toast_queue()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_reset_touch_input()
	# Background time must never silently kill the squad. Resume is explicit.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_inside_tree() and GameManager.game_running:
		GameManager.set_manual_pause(true)


func _reset_touch_input() -> void:
	_close_formation_picker()
	formation_touch_index = -1
	if is_instance_valid(virtual_joystick):
		virtual_joystick.reset_input()
	GameManager.set_touch_move_vector(Vector2.ZERO)
	var actor := GameManager.player
	if is_instance_valid(actor) and actor.has_method("set_active_ability_held"):
		actor.set_active_ability_held(false)


func _input(event: InputEvent) -> void:
	# Handle an independent finger; the first finger can keep the joystick held.
	var point := Vector2.ZERO
	# Browsers synthesize a mouse press after ScreenTouch. The touch path owns
	# the formation gesture; letting Button also receive that mouse release
	# cycles a second time after a long hold (often selecting the next option
	# before the player can tap it). Real mouse input keeps its normal signals.
	if event is InputEventMouseButton and event.device == -1 and is_instance_valid(formation_button):
		var mouse_point: Vector2 = root.get_canvas_transform().affine_inverse() * event.position
		if formation_button.get_global_rect().has_point(mouse_point):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		point = root.get_canvas_transform().affine_inverse() * event.position
	# R94：手機橫拿的選單打開時，點戰場（選單以外的地方）就收起來；這一下照常交給搖桿或按鈕。
	if shortcut_menu_open and ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		_close_shortcut_menu_on_field_tap(root.get_canvas_transform().affine_inverse() * event.position)
	if event is InputEventScreenTouch:
		if event.pressed and formation_touch_index == -1 and not get_tree().paused and GameManager.game_running and is_instance_valid(formation_button) and formation_button.is_visible_in_tree() and not formation_button.disabled and formation_button.get_global_rect().has_point(point):
			formation_touch_index = event.index
			formation_touch_cancelled = false
			_on_formation_down()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == formation_touch_index:
			formation_press_active = false
			formation_touch_index = -1
			if not formation_touch_cancelled and formation_button.get_global_rect().has_point(point):
				_cycle_formation()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == formation_touch_index:
		if not formation_button.get_global_rect().has_point(point) and not formation_long_press:
			formation_touch_cancelled = true
			formation_press_active = false
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			_open_summon_shop()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F12 and OS.is_debug_build():
			set_screenshot_beauty_mode(not screenshot_beauty_active)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			GameManager.toggle_pause()
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	hud_panel = Panel.new()
	hud_panel.name = "HUDPanel"
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(hud_panel, false, Color("6fc4cf"), 12.0)

	score_panel = Panel.new()
	score_panel.name = "ScorePanel"
	score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(score_panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(score_panel, false, Color("6fc4cf"), 12.0)

	hp_icon = _make_hud_icon("HealthIcon", ART_RESOURCES.get_health_icon())
	root.add_child(hp_icon)

	xp_icon = _make_hud_icon("XPIcon", ART_RESOURCES.get_xp_icon())
	root.add_child(xp_icon)

	gold_icon = _make_hud_icon("GoldIcon", ART_RESOURCES.get_gold_icon())
	root.add_child(gold_icon)

	hp_bar = ProgressBar.new()
	hp_bar.name = "HPBar"
	hp_bar.min_value = 0.0
	hp_bar.max_value = 1.0
	hp_bar.value = 1.0
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_back := StyleBoxFlat.new()
	hp_back.bg_color = Color("2a1018", 0.7)
	hp_back.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("background", hp_back)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color("c23a4e", 0.78)
	hp_fill.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	root.add_child(hp_bar)

	hp_label = Label.new()
	hp_label.name = "HPLabel"
	hp_label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 1.0))
	hp_label.add_theme_constant_override("outline_size", 4)
	hp_label.position = Vector2(50.0, 12.0)
	hp_label.add_theme_font_size_override("font_size", 20)
	root.add_child(hp_label)

	level_label = Label.new()
	level_label.name = "LevelLabel"
	level_label.position = Vector2(50.0, 42.0)
	level_label.add_theme_font_size_override("font_size", 16)
	root.add_child(level_label)

	xp_readout_label = Label.new()
	xp_readout_label.name = "XPReadoutLabel"
	xp_readout_label.visible = false
	xp_readout_label.add_theme_font_size_override("font_size", 16)
	root.add_child(xp_readout_label)

	xp_bar = ProgressBar.new()
	xp_bar.name = "XPBar"
	xp_bar.position = Vector2(16.0, 68.0)
	xp_bar.size = Vector2(260.0, 14.0)
	xp_bar.min_value = 0.0
	xp_bar.max_value = 1.0
	xp_bar.show_percentage = false
	root.add_child(xp_bar)
	var exp_caption := Label.new()
	exp_caption.name = "ExpCaption"
	exp_caption.text = "EXP"
	exp_caption.add_theme_font_size_override("font_size",9)
	exp_caption.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0, 1.0))
	exp_caption.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.09, 1.0))
	exp_caption.add_theme_constant_override("outline_size", 3)
	exp_caption.position = Vector2(6, 1)
	exp_caption.size = Vector2(40, 14)
	exp_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bar.add_child(exp_caption)

	theme_label = Label.new()
	theme_label.name = "ThemeLabel"
	theme_label.position = Vector2(50.0, 84.0)
	theme_label.add_theme_font_size_override("font_size", 13)
	theme_label.modulate = Color(0.74, 0.92, 0.86, 0.9)
	root.add_child(theme_label)

	time_label = Label.new()
	time_label.name = "TimeLabel"
	time_label.anchor_left = 0.5
	time_label.anchor_right = 0.5
	time_label.offset_left = -78.0
	time_label.offset_right = 78.0
	time_label.offset_top = 12.0
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.add_theme_font_size_override("font_size", 24)
	root.add_child(time_label)

	score_label = Label.new()
	score_label.name = "ScoreLabel"
	score_label.anchor_left = 1.0
	score_label.anchor_right = 1.0
	score_label.offset_left = -320.0
	score_label.offset_right = -86.0
	score_label.offset_top = 14.0
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", 18)
	root.add_child(score_label)

	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.text = "暫停"
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -88.0
	pause_button.offset_right = -16.0
	pause_button.offset_top = 10.0
	pause_button.offset_bottom = 50.0
	pause_button.pressed.connect(_on_pause_button_pressed)
	root.add_child(pause_button)

	hud_village_button = Button.new()
	hud_village_button.name = "HudVillageButton"
	hud_village_button.text = "村莊"
	hud_village_button.clip_text = true
	hud_village_button.anchor_left = 1.0
	hud_village_button.anchor_right = 1.0
	hud_village_button.offset_left = -168.0
	hud_village_button.offset_right = -96.0
	hud_village_button.offset_top = 10.0
	hud_village_button.offset_bottom = 50.0
	hud_village_button.pressed.connect(func():
		_reset_touch_input()
		GameManager.set_manual_pause(true)
		_show_pause_tab("village"))
	root.add_child(hud_village_button)

	hud_gacha_button = Button.new()
	hud_gacha_button.name = "HudGachaButton"
	hud_gacha_button.text = "★抽卡"
	hud_gacha_button.clip_text = true
	hud_gacha_button.anchor_left = 1.0
	hud_gacha_button.anchor_right = 1.0
	hud_gacha_button.offset_left = -246.0
	hud_gacha_button.offset_right = -176.0
	hud_gacha_button.offset_top = 10.0
	hud_gacha_button.offset_bottom = 50.0
	_gacha_normal_style = StyleBoxFlat.new()
	_gacha_normal_style.bg_color = Color(0.08, 0.14, 0.24, 0.90)
	_gacha_normal_style.border_color = Color(0.45, 0.72, 0.95, 0.80)
	_gacha_normal_style.set_border_width_all(1)
	_gacha_normal_style.set_corner_radius_all(8)
	_gacha_glow_style = StyleBoxFlat.new()
	_gacha_glow_style.bg_color = Color(0.24, 0.16, 0.04, 0.95)
	_gacha_glow_style.border_color = Color("ffcf5c")
	_gacha_glow_style.set_border_width_all(2)
	_gacha_glow_style.set_corner_radius_all(8)
	_gacha_glow_style.shadow_color = Color(1.0, 0.82, 0.25, 0.65)
	_gacha_glow_style.shadow_size = 6
	hud_gacha_button.add_theme_stylebox_override("normal", _gacha_normal_style)
	hud_gacha_button.pressed.connect(func():
		_reset_touch_input()
		GameManager.set_manual_pause(true)
		_show_pause_tab("village")
		if pause_village_board != null and is_instance_valid(pause_village_board) and pause_village_board.has_method("set_tab"):
			pause_village_board.set_tab("gacha"))
	root.add_child(hud_gacha_button)

	hud_ad_button = Button.new()
	hud_ad_button.name = "HudAdButton"
	hud_ad_button.text = "★補給"
	hud_ad_button.clip_text = true
	hud_ad_button.anchor_left = 1.0
	hud_ad_button.anchor_right = 1.0
	hud_ad_button.offset_left = -324.0
	hud_ad_button.offset_right = -254.0
	hud_ad_button.offset_top = 10.0
	hud_ad_button.offset_bottom = 50.0
	_ad_normal_style = StyleBoxFlat.new()
	_ad_normal_style.bg_color = Color(0.06, 0.16, 0.18, 0.90)
	_ad_normal_style.border_color = Color(0.42, 0.85, 0.72, 0.80)
	_ad_normal_style.set_border_width_all(1)
	_ad_normal_style.set_corner_radius_all(8)
	_ad_glow_style = StyleBoxFlat.new()
	_ad_glow_style.bg_color = Color(0.06, 0.24, 0.16, 0.95)
	_ad_glow_style.border_color = Color("7cf2b4")
	_ad_glow_style.set_border_width_all(2)
	_ad_glow_style.set_corner_radius_all(8)
	_ad_glow_style.shadow_color = Color(0.45, 0.98, 0.70, 0.65)
	_ad_glow_style.shadow_size = 6
	hud_ad_button.add_theme_stylebox_override("normal", _ad_normal_style)
	hud_ad_button.pressed.connect(func():
		_reset_touch_input()
		GameManager.set_manual_pause(true)
		_show_pause_tab("village")
		if pause_village_board != null and is_instance_valid(pause_village_board) and pause_village_board.has_method("set_tab"):
			pause_village_board.set_tab("ads"))
	root.add_child(hud_ad_button)

	dash_button = Button.new()
	dash_button.name = "DashButton"
	dash_button.text = "衝刺"
	dash_button.clip_text = true
	dash_button.visible = false
	dash_button.add_theme_font_size_override("font_size", 14)
	var dstyle := StyleBoxFlat.new()
	dstyle.bg_color = Color(0.05, 0.14, 0.24, 0.88)
	dstyle.border_color = Color(0.45, 0.90, 1.0, 0.85)
	dstyle.set_border_width_all(2)
	dstyle.set_corner_radius_all(24)
	# R93.2：原本只換了 normal 的外框；按過之後按鈕停在 hover／focus／pressed，改用主題預設外框，
	# 左右內距變大，「衝刺」被裁成只剩「衝」。每個狀態都用同一組內距，觸控鈕也不留焦點。
	dstyle.content_margin_left = 4.0
	dstyle.content_margin_right = 4.0
	dash_button.focus_mode = Control.FOCUS_NONE
	dash_button.add_theme_stylebox_override("normal", dstyle)
	var dstyle_hot := dstyle.duplicate() as StyleBoxFlat
	dstyle_hot.bg_color = Color(0.08, 0.22, 0.34, 0.92)
	for state in ["hover", "pressed", "hover_pressed"]:
		dash_button.add_theme_stylebox_override(state, dstyle_hot)
	var dstyle_off := dstyle.duplicate() as StyleBoxFlat
	dstyle_off.bg_color = Color(0.04, 0.09, 0.15, 0.82)
	dstyle_off.border_color = Color(0.45, 0.90, 1.0, 0.45)
	dash_button.add_theme_stylebox_override("disabled", dstyle_off)
	dash_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	dash_button.pressed.connect(func():
		# R93：原本找 "player" 群組，但隊長在 "players" 群組，衝刺鈕按了沒反應；改用目前的隊長。
		var leader: Node = GameManager.player
		if leader != null and is_instance_valid(leader) and leader.has_method("try_dash_dodge"):
			leader.try_dash_dodge())
	root.add_child(dash_button)

	_build_quick_controls()

	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.text = _build_version_text()
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.add_theme_font_size_override("font_size", 12)
	root.add_child(version_label)

	audio_prompt_button = Button.new()
	audio_prompt_button.name = "AudioPromptButton"
	audio_prompt_button.text = "點擊開始"
	audio_prompt_button.pressed.connect(_on_audio_prompt_pressed)
	root.add_child(audio_prompt_button)

	active_ability_button = Button.new()
	active_ability_button.name = "ActiveAbilityButton"
	active_ability_button.text = "旋斬"
	active_ability_button.tooltip_text = "點按拔刀；按住持續旋斬"
	active_ability_button.button_down.connect(_on_active_ability_button_down)
	active_ability_button.button_up.connect(_on_active_ability_button_up)
	_apply_active_ability_glass_style()
	root.add_child(active_ability_button)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(active_ability_button, false, Color("6fc4cf"), 12.0)

	active_ability_cooldown_ring = COOLDOWN_RING_SCRIPT.new()
	active_ability_cooldown_ring.name = "ActiveAbilityCooldownRing"
	active_ability_cooldown_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(active_ability_cooldown_ring)

	active_ability_cooldown = TextureProgressBar.new()
	active_ability_cooldown.name = "ActiveAbilityCooldown"
	active_ability_cooldown.min_value = 0.0
	active_ability_cooldown.max_value = 1.0
	active_ability_cooldown.value = 0.0
	active_ability_cooldown.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	active_ability_cooldown.texture_progress = ART_RESOURCES.get_radial_glow()
	active_ability_cooldown.tint_progress = Color(0.26, 0.88, 1.0, 0.48)
	active_ability_cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(active_ability_cooldown)

	active_ability_label = Label.new()
	active_ability_label.name = "ActiveAbilityLabel"
	active_ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	active_ability_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	active_ability_label.add_theme_font_size_override("font_size", 16)
	active_ability_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(active_ability_label)
	energy_panel = Panel.new()
	energy_panel.name = "CaptainEnergyReadout"
	energy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var energy_style := StyleBoxFlat.new()
	energy_style.bg_color = Color(0.018, 0.03, 0.055, 0.90)
	energy_style.border_color = Color("bdae78")
	energy_style.set_border_width_all(1)
	energy_style.set_corner_radius_all(7)
	energy_panel.add_theme_stylebox_override("panel", energy_style)
	root.add_child(energy_panel)
	energy_label = Label.new()
	energy_label.position = Vector2(10, 4)
	energy_label.size = Vector2(204, 24)
	energy_label.add_theme_font_size_override("font_size", 14)
	energy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	energy_panel.add_child(energy_label)
	energy_bar = ProgressBar.new()
	energy_bar.position = Vector2(10, 31)
	energy_bar.size = Vector2(204, 6)
	energy_bar.show_percentage = false
	energy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var energy_fill := StyleBoxFlat.new()
	energy_fill.bg_color = Color("e8c87e")
	energy_fill.set_corner_radius_all(3)
	energy_bar.add_theme_stylebox_override("fill", energy_fill)
	energy_panel.add_child(energy_bar)
	energy_panel.visible = false
	var minimap := MINIMAP.new()
	minimap.name = "LoopMinimap"
	root.add_child(minimap)
	summon_button = Button.new()
	summon_button.name = "SummonButton"
	summon_button.text = "技能／寵物召喚"
	summon_button.pressed.connect(_open_summon_shop)
	root.add_child(summon_button)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(summon_button, false, Color("6fc4cf"), 12.0)
	auto_button = Button.new()
	auto_button.name = "AutoBattleButton"
	auto_button.pressed.connect(_toggle_auto_battle)
	root.add_child(auto_button)
	phone_equipment_button = Button.new()
	phone_equipment_button.name = "PhoneEquipmentButton"
	phone_equipment_button.text = "裝備"
	phone_equipment_button.focus_mode = Control.FOCUS_NONE
	phone_equipment_button.pressed.connect(_open_phone_equipment)
	root.add_child(phone_equipment_button)
	# R93.2：手機橫拿時，戰報／村莊／抽卡／補給收進這顆「選單」鍵（放在召喚、裝備旁邊），
	# 原本四顆排在畫面正中央，蓋住隊長，882×344 時還壓到衝刺和陣形鍵。
	shortcut_menu_button = Button.new()
	shortcut_menu_button.name = "HudMenuButton"
	shortcut_menu_button.text = "選單"
	shortcut_menu_button.focus_mode = Control.FOCUS_NONE
	shortcut_menu_button.visible = false
	shortcut_menu_button.pressed.connect(func():
		shortcut_menu_open = not shortcut_menu_open
		_layout_battle_shortcuts(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)))
	root.add_child(shortcut_menu_button)
	formation_button = Button.new()
	formation_button.name = "FormationButton"
	formation_button.text = "陣形"
	formation_button.focus_mode = Control.FOCUS_NONE
	formation_button.tooltip_text = "切換小隊陣形（Q）：楔形突擊 → 圓陣護衛 → 散兵游擊"
	formation_button.pressed.connect(_cycle_formation)
	formation_button.button_down.connect(_on_formation_down)
	formation_button.button_up.connect(func() -> void: formation_press_active = false)
	formation_button.mouse_exited.connect(func() -> void: formation_press_active = false)
	root.add_child(formation_button)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(formation_button, false, Color("6fc4cf"), 12.0)
	formation_picker = FORMATION_PICKER.new()
	root.add_child(formation_picker)
	formation_picker.selected.connect(_select_formation)
	formation_picker.visibility_changed.connect(_refresh_objective_marker)
	tactical_hint = Label.new()
	# R93.2：任務列寬度固定在任務區，太長的字換行而不是把框撐寬（橫拿窄畫面曾蓋到小地圖、擊殺框）。
	tactical_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	tactical_hint.name = "TacticalHint"
	tactical_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactical_hint.add_theme_font_size_override("font_size", 14)
	tactical_hint.add_theme_color_override("font_outline_color", Color("101b30"))
	tactical_hint.add_theme_constant_override("outline_size", 1)
	tactical_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tactical_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tactical_hint.clip_text = false
	var mission_surface := StyleBoxFlat.new()
	mission_surface.bg_color = Color(0.02,0.035,0.06,1.0)
	mission_surface.border_color = Color("718399")
	mission_surface.set_border_width_all(1)
	mission_surface.set_corner_radius_all(6)
	mission_surface.set_content_margin_all(4)
	# Leave the R9 vector frame corners clear of each line's first character.
	mission_surface.content_margin_left = 18.0
	mission_surface.content_margin_right = 18.0
	tactical_hint.add_theme_stylebox_override("normal",mission_surface)
	root.add_child(tactical_hint)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(tactical_hint, false, Color("6fc4cf"), 12.0)

	toast_panel = Panel.new()
	toast_panel.name = "ToastPanel"
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(toast_panel, false, Color("6fc4cf"), 12.0)

	toast_label = Label.new()
	toast_label.name = "ToastLabel"
	toast_label.anchor_left = 0.0
	toast_label.anchor_right = 1.0
	toast_label.anchor_top = 0.0
	toast_label.anchor_bottom = 1.0
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.offset_left = 12.0
	toast_label.offset_right = -12.0
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(toast_label)

	level_flash_rect = ColorRect.new()
	level_flash_rect.name = "LevelFlash"
	level_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	level_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(level_flash_rect)

	captain_hit_flash_rect = TextureRect.new()
	captain_hit_flash_rect.name = "CaptainHitFlash"
	captain_hit_flash_rect.texture = ART_RESOURCES.get_vignette()
	captain_hit_flash_rect.material = ART_RESOURCES.get_additive_material()
	captain_hit_flash_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	captain_hit_flash_rect.stretch_mode = TextureRect.STRETCH_SCALE
	captain_hit_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	captain_hit_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	captain_hit_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(captain_hit_flash_rect)

	captain_hurt_marker = Polygon2D.new()
	captain_hurt_marker.name = "CaptainHurtMarker"
	captain_hurt_marker.polygon = PackedVector2Array([Vector2(0, -30), Vector2(20, 18), Vector2(0, 7), Vector2(-20, 18)])
	captain_hurt_marker.name = "CaptainHurtMarker"
	captain_hurt_marker.color = Color(1.0, 0.12, 0.16, 1.0)
	captain_hurt_marker.visible = false
	captain_hurt_marker.z_index = 40
	root.add_child(captain_hurt_marker)
	for edge_spec in ["top", "bottom", "left", "right"]:
		var edge := ColorRect.new()
		edge.name = "LowHpEdge" + edge_spec.capitalize()
		edge.color = Color(1.0, 0.10, 0.14, 0.78)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.visible = false
		root.add_child(edge)
		low_hp_edges.append(edge)
	combo_pulse_rect = TextureRect.new()
	combo_pulse_rect.name = "ComboPulse"
	combo_pulse_rect.texture = ART_RESOURCES.get_radial_glow()
	combo_pulse_rect.material = ART_RESOURCES.get_additive_material()
	combo_pulse_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	combo_pulse_rect.stretch_mode = TextureRect.STRETCH_SCALE
	combo_pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_pulse_rect.visible = false
	root.add_child(combo_pulse_rect)

	boss_intro_rect = ColorRect.new()
	boss_intro_rect.name = "BossIntroDim"
	boss_intro_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	boss_intro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_intro_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(boss_intro_rect)

	boss_intro_label = Label.new()
	boss_intro_label.name = "BossIntroLabel"
	boss_intro_label.visible = false
	boss_intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_intro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_intro_label.add_theme_font_size_override("font_size", 46)
	boss_intro_label.modulate = Color(1.0, 0.78, 0.42, 0.0)
	root.add_child(boss_intro_label)

	milestone_label = Label.new()
	milestone_label.name = "ComboMilestoneLabel"
	milestone_label.visible = false
	milestone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	milestone_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	milestone_label.add_theme_font_size_override("font_size", 34)
	milestone_label.modulate = Color(1.0, 0.78, 0.24, 0.0)
	root.add_child(milestone_label)

	combo_break_label = Label.new()
	combo_break_label.name = "ComboBreakLabel"
	combo_break_label.visible = false
	combo_break_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_break_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_break_label.add_theme_font_size_override("font_size", 22)
	combo_break_label.modulate = Color(0.86, 0.92, 0.96, 0.0)
	root.add_child(combo_break_label)

	_build_virtual_joystick()
	var combat_readout := COMBAT_READOUT.new()
	combat_readout.name = "CombatReadout"
	root.add_child(combat_readout)
	_combat_readout = combat_readout
	_build_pause_overlay()
	_apply_responsive_layout()


func _build_quick_controls() -> void:
	quick_controls = Control.new()
	quick_controls.name = "QuickControls"
	root.add_child(quick_controls)

	quick_mute_button = _make_quick_icon_button("M", "靜音", true)
	quick_mute_button.toggled.connect(_on_mute_toggled)
	quick_controls.add_child(quick_mute_button)

	quick_screen_shake_button = _make_quick_icon_button("S", "螢幕震動", true)
	quick_screen_shake_button.toggled.connect(_on_screen_shake_toggled)
	quick_controls.add_child(quick_screen_shake_button)

	quick_joystick_size_button = _make_quick_icon_button("J", "搖桿大小", false)
	quick_joystick_size_button.pressed.connect(_on_quick_joystick_size_pressed)
	quick_controls.add_child(quick_joystick_size_button)


func _make_quick_icon_button(text_value: String, tooltip_value: String, toggle: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.tooltip_text = tooltip_value
	button.toggle_mode = toggle
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(38.0, 38.0)
	button.add_theme_font_size_override("font_size", 14)
	_apply_quick_button_style(button, false)
	return button


func _build_pause_overlay() -> void:
	pause_backdrop = ColorRect.new()
	pause_backdrop.name = "PauseBackdrop"
	pause_backdrop.color = Color(0.005, 0.009, 0.02, 0.72)
	pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_backdrop.visible = false
	root.add_child(pause_backdrop)
	pause_overlay = Panel.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.anchor_left = 0.5
	pause_overlay.anchor_right = 0.5
	pause_overlay.anchor_top = 0.5
	pause_overlay.anchor_bottom = 0.5
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("0b1424")
	surface.border_color = Color("718399")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(12)
	pause_overlay.add_theme_stylebox_override("panel", surface)
	pause_overlay.z_index = 30
	pause_backdrop.z_index = 29
	root.add_child(pause_overlay)

	pause_title_label = Label.new()
	pause_title_label.text = "暫停"
	pause_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_title_label.add_theme_font_size_override("font_size", 24)
	pause_overlay.add_child(pause_title_label)

	var tab_group := ButtonGroup.new()
	pause_tab_bar = HBoxContainer.new()
	pause_tab_bar.name = "PauseTabs"
	pause_tab_bar.add_theme_constant_override("separation", 6)
	pause_overlay.add_child(pause_tab_bar)

	pause_settings_tab_button = _make_pause_tab_button("設定", "settings", tab_group)
	pause_achievements_tab_button = _make_pause_tab_button("成就", "achievements", tab_group)
	pause_run_tab_button = _make_pause_tab_button("本局", "run", tab_group)
	pause_village_tab_button = _make_pause_tab_button("村莊", "village", tab_group)
	pause_tab_bar.add_child(pause_settings_tab_button)
	pause_tab_bar.add_child(pause_achievements_tab_button)
	pause_tab_bar.add_child(pause_run_tab_button)
	pause_tab_bar.add_child(pause_village_tab_button)

	pause_scroll = ScrollContainer.new()
	pause_scroll.name = "PausePageScroll"
	pause_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pause_scroll.scroll_deadzone = 12
	pause_scroll.follow_focus = false
	pause_overlay.add_child(pause_scroll)

	pause_content = VBoxContainer.new()
	pause_content.name = "PausePages"
	pause_content.add_theme_constant_override("separation", 10)
	pause_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_scroll.add_child(pause_content)

	_build_pause_settings_page()
	_build_pause_achievements_page()
	_build_pause_run_page()
	_build_pause_village_page()

	pause_resume_button = Button.new()
	pause_resume_button.text = "繼續"
	pause_resume_button.custom_minimum_size = Vector2(160.0, 42.0)
	pause_resume_button.pressed.connect(_on_resume_button_pressed)
	pause_overlay.add_child(pause_resume_button)
	pause_menu_button = Button.new()
	pause_menu_button.text = "撤退"
	pause_menu_button.tooltip_text = "結束本局並回主選單，已取得的永久紀錄會保留。"
	pause_menu_button.custom_minimum_size = Vector2(100, 44)
	pause_menu_button.pressed.connect(_on_pause_menu_pressed)
	pause_overlay.add_child(pause_menu_button)

	pause_achievement_dialog = AcceptDialog.new()
	pause_achievement_dialog.title = "成就"
	pause_achievement_dialog.ok_button_text = "關閉"
	root.add_child(pause_achievement_dialog)
	pause_achievement_dialog.get_ok_button().custom_minimum_size.y = 44.0

	_show_pause_tab("settings")
	_sync_audio_controls()
	_sync_settings_controls()
	_refresh_achievement_list()


func _make_pause_tab_button(text_value: String, tab_id: String, tab_group: ButtonGroup) -> Button:
	var button := Button.new()
	button.text = text_value
	button.toggle_mode = true
	button.button_group = tab_group
	button.custom_minimum_size = Vector2(96.0, 36.0)
	button.pressed.connect(_show_pause_tab.bind(tab_id))
	return button


func _build_pause_settings_page() -> void:
	pause_settings_page = VBoxContainer.new()
	pause_settings_page.name = "SettingsPage"
	pause_settings_page.add_theme_constant_override("separation", 10)
	pause_settings_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_content.add_child(pause_settings_page)
	pause_volume_label = Label.new()
	pause_volume_label.text = "音量"
	pause_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_settings_page.add_child(pause_volume_label)

	pause_volume_slider = HSlider.new()
	pause_volume_slider.min_value = 0.0
	pause_volume_slider.max_value = 1.0
	pause_volume_slider.step = 0.05
	pause_volume_slider.custom_minimum_size = Vector2(240.0, 28.0)
	pause_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_volume_slider.value_changed.connect(_on_volume_slider_changed)
	pause_settings_page.add_child(pause_volume_slider)

	pause_settings_toggle_grid = GridContainer.new()
	pause_settings_toggle_grid.columns = 2
	pause_settings_toggle_grid.add_theme_constant_override("h_separation", 12)
	pause_settings_toggle_grid.add_theme_constant_override("v_separation", 8)
	pause_settings_toggle_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_settings_page.add_child(pause_settings_toggle_grid)

	pause_mute_check = CheckBox.new()
	pause_mute_check.text = "靜音"
	pause_mute_check.toggled.connect(_on_mute_toggled)
	pause_settings_toggle_grid.add_child(pause_mute_check)

	pause_music_check = CheckBox.new()
	pause_music_check.name = "PauseMusicCheck"
	pause_music_check.text = "背景音樂"
	pause_music_check.toggled.connect(_on_music_toggled)
	pause_settings_toggle_grid.add_child(pause_music_check)

	pause_sfx_check = CheckBox.new()
	pause_sfx_check.name = "PauseSfxCheck"
	pause_sfx_check.text = "戰鬥音效"
	pause_sfx_check.toggled.connect(_on_sfx_toggled)
	pause_settings_toggle_grid.add_child(pause_sfx_check)

	pause_damage_numbers_check = CheckBox.new()
	pause_damage_numbers_check.text = "傷害數字"
	pause_damage_numbers_check.toggled.connect(_on_damage_numbers_toggled)
	pause_settings_toggle_grid.add_child(pause_damage_numbers_check)

	pause_screen_shake_check = CheckBox.new()
	pause_screen_shake_check.text = "螢幕震動"
	pause_screen_shake_check.toggled.connect(_on_screen_shake_toggled)
	pause_settings_toggle_grid.add_child(pause_screen_shake_check)

	pause_force_joystick_check = CheckBox.new()
	pause_force_joystick_check.text = "強制搖桿"
	pause_force_joystick_check.toggled.connect(_on_force_joystick_toggled)
	pause_settings_toggle_grid.add_child(pause_force_joystick_check)

	pause_high_contrast_check = CheckBox.new()
	pause_high_contrast_check.text = "高對比"
	pause_high_contrast_check.toggled.connect(_on_high_contrast_toggled)
	pause_settings_toggle_grid.add_child(pause_high_contrast_check)

	pause_ui_scale_label = Label.new()
	pause_ui_scale_label.text = "介面大小"
	pause_ui_scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_settings_page.add_child(pause_ui_scale_label)

	pause_ui_scale_slider = HSlider.new()
	pause_ui_scale_slider.min_value = 0.0
	pause_ui_scale_slider.max_value = 2.0
	pause_ui_scale_slider.step = 1.0
	pause_ui_scale_slider.tick_count = 3
	pause_ui_scale_slider.ticks_on_borders = true
	pause_ui_scale_slider.custom_minimum_size = Vector2(240.0, 28.0)
	pause_ui_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_ui_scale_slider.value_changed.connect(_on_ui_scale_slider_changed)
	pause_settings_page.add_child(pause_ui_scale_slider)

	pause_joystick_size_label = Label.new()
	pause_joystick_size_label.text = "搖桿大小"
	pause_joystick_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_settings_page.add_child(pause_joystick_size_label)

	pause_joystick_size_slider = HSlider.new()
	pause_joystick_size_slider.min_value = 0.0
	pause_joystick_size_slider.max_value = 2.0
	pause_joystick_size_slider.step = 1.0
	pause_joystick_size_slider.tick_count = 3
	pause_joystick_size_slider.ticks_on_borders = true
	pause_joystick_size_slider.custom_minimum_size = Vector2(240.0, 28.0)
	pause_joystick_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_joystick_size_slider.value_changed.connect(_on_joystick_size_slider_changed)
	pause_settings_page.add_child(pause_joystick_size_slider)

	var tool_row := HBoxContainer.new()
	tool_row.name = "PauseToolRow"
	tool_row.add_theme_constant_override("separation", 8)
	tool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_settings_page.add_child(tool_row)
	pause_tool_row = tool_row

	pause_seed_button = Button.new()
	pause_seed_button.text = "本局情報"
	pause_seed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_seed_button.pressed.connect(func(): _show_pause_tab("run"))
	tool_row.add_child(pause_seed_button)

	pause_guide_button = Button.new()
	pause_guide_button.text = "重看教學"
	pause_guide_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_guide_button.pressed.connect(_on_rewatch_guide_pressed)
	tool_row.add_child(pause_guide_button)

	# R94 A2（A2 線加的最小一段）：手機震動開關，和主選單設定同步（PlayerSettings.haptics_enabled）。
	# 放在設定頁最後：放進上面的勾選格會把「高對比」「介面大小」擠出橫拿的第一屏（R14 檢查）。
	pause_haptics_check = CheckBox.new()
	pause_haptics_check.name = "PauseHapticsCheck"
	pause_haptics_check.text = "手機震動"
	pause_haptics_check.toggled.connect(func(value: bool) -> void:
		if not syncing_settings_controls and PlayerSettings != null and PlayerSettings.has_method("set_haptics_enabled"):
			PlayerSettings.set_haptics_enabled(value))
	pause_settings_page.add_child(pause_haptics_check)


func _build_pause_achievements_page() -> void:
	pause_achievements_page = VBoxContainer.new()
	pause_achievements_page.name = "AchievementsPage"
	pause_achievements_page.add_theme_constant_override("separation", 10)
	pause_achievements_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_content.add_child(pause_achievements_page)

	pause_achievements_grid = GridContainer.new()
	pause_achievements_grid.name = "PauseAchievementGrid"
	pause_achievements_grid.columns = 3
	pause_achievements_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_achievements_grid.add_theme_constant_override("h_separation", 8)
	pause_achievements_grid.add_theme_constant_override("v_separation", 8)
	pause_achievements_page.add_child(pause_achievements_grid)


func _build_pause_run_page() -> void:
	pause_run_page = VBoxContainer.new()
	pause_run_page.name = "RunPage"
	pause_run_page.add_theme_constant_override("separation", 14)
	pause_run_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_content.add_child(pause_run_page)
	pause_auto_button = Button.new()
	pause_auto_button.name = "PauseAutoBattleButton"
	pause_auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_auto_button.pressed.connect(_toggle_auto_battle)
	pause_run_page.add_child(pause_auto_button)
	run_gear = preload("res://scripts/ui/run_gear.gd").new()
	pause_run_page.add_child(run_gear)
	pause_run_page.move_child(run_gear, 0)

	pause_run_stats_label = Label.new()
	pause_run_stats_label.name = "PauseRunStatsLabel"
	pause_run_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_run_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_run_stats_label.add_theme_font_size_override("font_size", 15)
	pause_run_page.add_child(pause_run_stats_label)

	pause_reset_meta_button = Button.new()
	pause_reset_meta_button.text = "重置殘響"
	pause_reset_meta_button.custom_minimum_size = Vector2(180.0, 44.0)
	pause_reset_meta_button.pressed.connect(_on_reset_meta_pressed)
	pause_reset_meta_button.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	pause_reset_meta_button.add_theme_font_size_override("font_size", 14)
	pause_settings_page.add_child(pause_reset_meta_button)


func _build_pause_village_page() -> void:
	pause_village_page = VBoxContainer.new()
	pause_village_page.name = "PauseVillagePage"
	pause_village_page.visible = false
	pause_village_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_village_page.add_theme_constant_override("separation", 8)
	pause_content.add_child(pause_village_page)
	var board := preload("res://scripts/ui/realm_hub_board.gd").new()
	board.name = "InGameVillageHub"
	pause_village_board = board
	var guard_mid_run := func(_arg1 = null, _arg2 = null):
		GameManager.show_toast("請先結束或撤退本局再切換關卡")
	board.stage_launch_requested.connect(guard_mid_run)
	board.dungeon_launch_requested.connect(guard_mid_run)
	board.bonus_launch_requested.connect(guard_mid_run)
	board.world_boss_launch_requested.connect(guard_mid_run)
	board.spire_launch_requested.connect(guard_mid_run)
	board.pvp_launch_requested.connect(guard_mid_run)
	board.daily_rift_launch_requested.connect(guard_mid_run)
	board.special_trial_launch_requested.connect(guard_mid_run)
	board.elemental_stage_launch_requested.connect(guard_mid_run)
	board.boss_rush_launch_requested.connect(guard_mid_run)
	board.story_chapter_launch_requested.connect(guard_mid_run)
	# R93.4：暫停框重排時的通用觸控放大不套到村莊看板上。原本每次切進村莊頁，看板的字級和按鈕高度
	# 都被放大（資訊列變兩行、站別分頁被縮到最小還放不下），要再點一次分頁讓看板重建才正常。
	board.set_meta(MOBILE_TUNING.META_KEEP_OWN_SIZES, true)
	pause_village_page.add_child(board)


func _refresh_menu_dot(has_reward: bool) -> void:
	if shortcut_menu_button == null or not is_instance_valid(shortcut_menu_button):
		return
	var dot := shortcut_menu_button.get_node_or_null("MenuDot") as Panel
	if dot == null:
		dot = Panel.new()
		dot.name = "MenuDot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("ff4d4d")
		style.border_color = Color("fff0f0")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		dot.add_theme_stylebox_override("panel", style)
		dot.size = Vector2(12, 12)
		shortcut_menu_button.add_child(dot)
	dot.position = Vector2(shortcut_menu_button.size.x - 10.0, -2.0)
	dot.visible = has_reward and not shortcut_menu_open


func _update_hud_gacha_glow(delta: float) -> void:
	if hud_gacha_button == null or not is_instance_valid(hud_gacha_button):
		return
	var gacha_rem := MetaProgress.remaining_ad_quota("gacha_limited") if MetaProgress != null and MetaProgress.has_method("remaining_ad_quota") else 0
	var box_rem := MetaProgress.remaining_supply_boxes_today() if MetaProgress != null and MetaProgress.has_method("remaining_supply_boxes_today") else 0
	var ms_ready := MetaProgress.ready_ad_milestone_count() if MetaProgress != null and MetaProgress.has_method("ready_ad_milestone_count") else 0
	var ad_has_reward := box_rem > 0 or ms_ready > 0
	# R93.3: When shortcuts collapse into Menu in phone landscape, show dot if either gacha or ad has rewards.
	_refresh_menu_dot(gacha_rem > 0 or ad_has_reward)
	if gacha_rem > 0 or ad_has_reward:
		_gacha_glow_time += delta
	var pulse := 0.5 + 0.5 * sin(_gacha_glow_time * 5.0)
	if gacha_rem > 0:
		hud_gacha_button.text = "★抽卡"
		if _gacha_glow_style != null:
			_gacha_glow_style.border_color = Color("ffcf5c").lerp(Color("fff6b8"), pulse)
			hud_gacha_button.add_theme_stylebox_override("normal", _gacha_glow_style)
		hud_gacha_button.self_modulate = Color(1.0 + 0.22 * pulse, 0.96 + 0.16 * pulse, 0.78 + 0.14 * pulse, 1.0)
	else:
		hud_gacha_button.text = "抽卡"
		if _gacha_normal_style != null:
			hud_gacha_button.add_theme_stylebox_override("normal", _gacha_normal_style)
		hud_gacha_button.self_modulate = Color.WHITE
	if hud_ad_button != null and is_instance_valid(hud_ad_button):
		if ad_has_reward:
			hud_ad_button.text = "★補給"
			if _ad_glow_style != null:
				_ad_glow_style.border_color = Color("7cf2b4").lerp(Color("d8ffea"), pulse)
				hud_ad_button.add_theme_stylebox_override("normal", _ad_glow_style)
			hud_ad_button.self_modulate = Color(0.88 + 0.20 * pulse, 1.0 + 0.22 * pulse, 0.92 + 0.16 * pulse, 1.0)
		else:
			hud_ad_button.text = "補給"
			if _ad_normal_style != null:
				hud_ad_button.add_theme_stylebox_override("normal", _ad_normal_style)
			hud_ad_button.self_modulate = Color.WHITE


func _show_pause_tab(tab_id: String) -> void:
	var entering := pause_active_tab != tab_id or not pause_overlay.visible
	pause_active_tab = tab_id
	if pause_settings_page != null:
		pause_settings_page.visible = tab_id == "settings"
	if pause_achievements_page != null:
		pause_achievements_page.visible = tab_id == "achievements"
	if pause_run_page != null:
		pause_run_page.visible = tab_id == "run"
		if tab_id == "run" and is_instance_valid(run_gear):
			run_gear.call("refresh", entering)
	if pause_village_page != null:
		pause_village_page.visible = tab_id == "village"
		if tab_id == "village" and pause_village_board != null and pause_village_board.has_method("refresh"):
			pause_village_board.refresh()
	if pause_settings_tab_button != null:
		pause_settings_tab_button.button_pressed = tab_id == "settings"
	if pause_achievements_tab_button != null:
		pause_achievements_tab_button.button_pressed = tab_id == "achievements"
	if pause_run_tab_button != null:
		pause_run_tab_button.button_pressed = tab_id == "run"
	if pause_village_tab_button != null:
		pause_village_tab_button.button_pressed = tab_id == "village"
	if pause_scroll != null and (entering or tab_id != "run"):
		pause_scroll.scroll_vertical = 0
	# R93.2：換分頁後照目前畫面重排一次（成就頁的徽章寬度、捲動區寬度跟著這次的框寬）；同一頁重複打開不重排。
	if pause_overlay != null and pause_overlay.visible and tab_id != _pause_layout_tab:
		_pause_layout_tab = tab_id
		call_deferred("_apply_responsive_layout")


func _build_pause_overlay_legacy_unused() -> void:
	pause_overlay = Panel.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.anchor_left = 0.5
	pause_overlay.anchor_right = 0.5
	pause_overlay.anchor_top = 0.5
	pause_overlay.anchor_bottom = 0.5
	pause_overlay.offset_left = -140.0
	pause_overlay.offset_right = 140.0
	pause_overlay.offset_top = -82.0
	pause_overlay.offset_bottom = 82.0
	root.add_child(pause_overlay)

	var title := Label.new()
	title.text = "暫停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.custom_minimum_size = Vector2(0.0, 38.0)

	pause_scroll = ScrollContainer.new()
	pause_scroll.name = "PauseScroll"
	pause_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pause_scroll.anchor_left = 0.0
	pause_scroll.anchor_right = 1.0
	pause_scroll.anchor_top = 0.0
	pause_scroll.anchor_bottom = 1.0
	pause_overlay.add_child(pause_scroll)

	pause_content = VBoxContainer.new()
	pause_content.name = "PauseContent"
	pause_content.add_theme_constant_override("separation", 12)
	pause_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_scroll.add_child(pause_content)
	pause_content.add_child(title)

	pause_volume_label = Label.new()
	pause_volume_label.text = "音量"
	pause_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_content.add_child(pause_volume_label)

	pause_volume_slider = HSlider.new()
	pause_volume_slider.min_value = 0.0
	pause_volume_slider.max_value = 1.0
	pause_volume_slider.step = 0.05
	pause_volume_slider.custom_minimum_size = Vector2(240.0, 28.0)
	pause_volume_slider.value_changed.connect(_on_volume_slider_changed)
	pause_content.add_child(pause_volume_slider)

	pause_mute_check = CheckBox.new()
	pause_mute_check.text = "靜音"
	pause_mute_check.toggled.connect(_on_mute_toggled)
	pause_content.add_child(pause_mute_check)

	pause_damage_numbers_check = CheckBox.new()
	pause_damage_numbers_check.text = "顯示傷害數字"
	pause_damage_numbers_check.toggled.connect(_on_damage_numbers_toggled)
	pause_content.add_child(pause_damage_numbers_check)

	pause_screen_shake_check = CheckBox.new()
	pause_screen_shake_check.text = "螢幕震動"
	pause_screen_shake_check.toggled.connect(_on_screen_shake_toggled)
	pause_content.add_child(pause_screen_shake_check)

	pause_force_joystick_check = CheckBox.new()
	pause_force_joystick_check.text = "強制顯示搖桿"
	pause_force_joystick_check.toggled.connect(_on_force_joystick_toggled)
	pause_content.add_child(pause_force_joystick_check)

	pause_joystick_size_label = Label.new()
	pause_joystick_size_label.text = "搖桿大小：中"
	pause_joystick_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_content.add_child(pause_joystick_size_label)

	pause_joystick_size_slider = HSlider.new()
	pause_joystick_size_slider.min_value = 0.0
	pause_joystick_size_slider.max_value = 2.0
	pause_joystick_size_slider.step = 1.0
	pause_joystick_size_slider.tick_count = 3
	pause_joystick_size_slider.ticks_on_borders = true
	pause_joystick_size_slider.custom_minimum_size = Vector2(240.0, 28.0)
	pause_joystick_size_slider.value_changed.connect(_on_joystick_size_slider_changed)
	pause_content.add_child(pause_joystick_size_slider)

	pause_guide_button = Button.new()
	pause_guide_button.text = "重看教學"
	pause_guide_button.pressed.connect(_on_rewatch_guide_pressed)
	pause_content.add_child(pause_guide_button)

	pause_run_stats_label = Label.new()
	pause_run_stats_label.name = "PauseRunStatsLabel"
	pause_run_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_run_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_run_stats_label.add_theme_font_size_override("font_size", 14)
	pause_content.add_child(pause_run_stats_label)

	pause_reset_meta_button = Button.new()
	pause_reset_meta_button.text = "重置殘響"
	pause_reset_meta_button.pressed.connect(_on_reset_meta_pressed)
	pause_content.add_child(pause_reset_meta_button)

	var achievement_title := Label.new()
	achievement_title.text = "成就"
	achievement_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	achievement_title.add_theme_font_size_override("font_size", 18)
	pause_content.add_child(achievement_title)

	pause_achievements_label = RichTextLabel.new()
	pause_achievements_label.bbcode_enabled = true
	pause_achievements_label.fit_content = true
	pause_achievements_label.scroll_active = false
	pause_achievements_label.custom_minimum_size = Vector2(260.0, 228.0)
	pause_achievements_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_content.add_child(pause_achievements_label)

	pause_resume_button = Button.new()
	pause_resume_button.text = "繼續"
	pause_resume_button.custom_minimum_size = Vector2(160.0, 42.0)
	pause_resume_button.pressed.connect(_on_resume_button_pressed)
	pause_content.add_child(pause_resume_button)
	_sync_audio_controls()
	_sync_settings_controls()
	_refresh_achievement_list()


func _build_virtual_joystick() -> void:
	virtual_joystick = VIRTUAL_JOYSTICK_SCENE.new()
	virtual_joystick.name = "VirtualJoystick"
	virtual_joystick.connect("direction_changed", Callable(self, "_on_virtual_joystick_changed"))
	root.add_child(virtual_joystick)


func _make_hud_icon(icon_name: String, texture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = icon_name
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(28.0, 28.0)
	return icon


func _apply_responsive_layout() -> void:
	# R93.2：暫停切換時會延後重排一次；那時這一局可能已經結束（換場景），不在場景樹裡就不排。
	if root == null or not is_inside_tree() or get_viewport() == null:
		return
	_reset_touch_input()
	# R93：記下這次排版用的尺寸簽章。R69 的版面監看器只在自己裡面記，HUD 建好後第一次
	# 檢查（約 0.15 秒）一定判定「變了」而重排一次，順手把玩家剛按住的搖桿、剛打開的陣形選單清掉。
	_last_hud_layout_sig = MOBILE_TUNING.layout_signature(get_viewport().get_visible_rect().size)

	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	viewport_size = MOBILE_TUNING.apply_web_canvas_scale(self, viewport_size, root)
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	var layout_tier := MOBILE_TUNING.layout_tier(viewport_size)
	var tablet := layout_tier == MOBILE_TUNING.LayoutTier.TABLET
	var show_touch_controls := _should_show_touch_controls()
	var margin := 16.0 if mobile else 14.0
	var touch_height := MOBILE_TUNING.touch_target(viewport_size)
	var safe_top := MOBILE_TUNING.safe_top_padding(viewport_size)
	var compact_landscape := mobile and not portrait
	_refresh_primary_stat_labels(compact_landscape)

	if hud_panel != null:
		hud_panel.position = Vector2(8.0, safe_top + 58.0) if mobile and portrait else Vector2(8.0, safe_top + 8.0 if mobile else 8.0)
		if mobile and portrait:
			hud_panel.size = Vector2(min(viewport_size.x - 16.0, 382.0), 126.0)
		elif compact_landscape:
			# R30 R1-01：844x390 的 HP／等級＋經驗／XP bar 各有獨立垂直節奏。
			hud_panel.size = Vector2(min(viewport_size.x * 0.38, 390.0), 118.0)
		else:
			hud_panel.size = Vector2(min(viewport_size.x * (0.72 if portrait else 0.38), 340.0), 108.0)
	if score_panel != null:
		if mobile and portrait:
			score_panel.anchor_left = 0.5
			score_panel.anchor_right = 0.5
			score_panel.position = Vector2.ZERO
			score_panel.offset_left = 2.0
			score_panel.offset_right = 72.0
			score_panel.offset_top = safe_top + 6.0
			score_panel.offset_bottom = score_panel.offset_top + 44.0
		else:
			score_panel.anchor_left = 1.0
			score_panel.anchor_right = 1.0
			score_panel.position = Vector2.ZERO
			score_panel.offset_left = -338.0 if compact_landscape else -358.0 if not portrait else -276.0
			score_panel.offset_right = -150.0 if mobile and not portrait else -margin
			score_panel.offset_top = safe_top + 76.0 if mobile and not portrait else 8.0 if not portrait else 48.0
			score_panel.offset_bottom = score_panel.offset_top + (52.0 if mobile else 46.0)
	if hp_icon != null:
		hp_icon.anchor_left = 0.0
		hp_icon.anchor_right = 0.0
		hp_icon.position = Vector2(margin + 2.0, safe_top + 72.0) if mobile and portrait else Vector2(margin + 2.0, safe_top + 14.0 if mobile else 14.0)
		hp_icon.size = Vector2(36.0, 36.0) if mobile and portrait else Vector2(32.0, 32.0) if mobile else Vector2(26.0, 26.0)
	if xp_icon != null:
		xp_icon.anchor_left = 0.0
		xp_icon.anchor_right = 0.0
		xp_icon.position = Vector2(margin + 2.0, safe_top + 114.0) if mobile and portrait else Vector2(margin + 2.0, safe_top + 52.0 if compact_landscape else 44.0)
		xp_icon.size = Vector2(34.0, 34.0) if mobile and portrait else Vector2(26.0, 26.0) if compact_landscape else Vector2(24.0, 24.0)
	if gold_icon != null:
		gold_icon.visible = not mobile
		if mobile and portrait:
			gold_icon.anchor_left = 0.0
			gold_icon.anchor_right = 0.0
			gold_icon.offset_left = margin + 2.0
			gold_icon.offset_right = gold_icon.offset_left + 30.0
			gold_icon.offset_top = safe_top + 188.0
			gold_icon.offset_bottom = gold_icon.offset_top + 30.0
		else:
			gold_icon.anchor_left = 1.0
			gold_icon.anchor_right = 1.0
			gold_icon.offset_left = -336.0 if not portrait else -258.0
			gold_icon.offset_right = gold_icon.offset_left + (30.0 if mobile else 26.0)
			gold_icon.offset_top = safe_top + 86.0 if mobile and not portrait else 20.0 if not portrait else 60.0
			gold_icon.offset_bottom = gold_icon.offset_top + (30.0 if mobile else 26.0)

	hp_label.position = Vector2(margin + 48.0, safe_top + 68.0) if mobile and portrait else Vector2(margin + 36.0, safe_top + 12.0 if compact_landscape else 10.0)
	hp_label.add_theme_font_size_override("font_size", (18 if portrait else 18) if mobile else (18 if portrait else 20))
	level_label.position = Vector2(margin + 48.0, safe_top + 110.0) if mobile and portrait else Vector2(margin + 36.0, safe_top + 50.0 if compact_landscape else 38.0)
	level_label.add_theme_font_size_override("font_size", (16 if portrait else 15) if mobile else (14 if portrait else 16))
	if xp_readout_label != null:
		xp_readout_label.visible = compact_landscape
		xp_readout_label.position = Vector2(margin + 36.0, safe_top + 80.0)
		xp_readout_label.size = Vector2(min(viewport_size.x * 0.28, 286.0), 24.0)
		xp_readout_label.add_theme_font_size_override("font_size", 16)
	xp_bar.position = Vector2(margin + 48.0, safe_top + 150.0) if mobile and portrait else Vector2(margin + 36.0, safe_top + 108.0 if compact_landscape else 66.0)
	xp_bar.size = Vector2(min(viewport_size.x - margin * 2.0 - 58.0, 306.0), 20.0) if mobile and portrait else Vector2(min(viewport_size.x * (0.5 if portrait else 0.28), 286.0 if mobile else 260.0), 14.0 if compact_landscape else 14.0)
	if theme_label != null:
		theme_label.visible = not mobile and theme_label.text != ""
		theme_label.position = Vector2(margin + 48.0, safe_top + 174.0) if mobile and portrait else Vector2(margin + 36.0, safe_top + 82.0 if mobile else 82.0)
		theme_label.size = Vector2(min(viewport_size.x - margin * 2.0 - 58.0, 306.0), 26.0) if mobile and portrait else Vector2(min(viewport_size.x * (0.55 if portrait else 0.3), 286.0 if mobile else 276.0), 26.0 if mobile else 22.0)
		theme_label.add_theme_font_size_override("font_size", (13 if portrait else 12) if mobile else (12 if portrait else 13))

	time_label.anchor_left = 0.0 if mobile and portrait else 0.5
	time_label.anchor_right = 0.0 if mobile and portrait else 0.5
	time_label.offset_left = margin if mobile and portrait else -92.0 if mobile else -78.0
	time_label.offset_right = margin + 150.0 if mobile and portrait else 92.0 if mobile else 78.0
	time_label.offset_top = safe_top if mobile else 10.0
	time_label.offset_bottom = time_label.offset_top + (46.0 if mobile else 32.0)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if mobile and portrait else HORIZONTAL_ALIGNMENT_CENTER
	time_label.add_theme_font_size_override("font_size", (22 if portrait else 23) if mobile else (22 if portrait else 24))

	score_label.anchor_left = 1.0
	score_label.anchor_right = 1.0
	if mobile and portrait:
		score_label.anchor_left = 0.5
		score_label.anchor_right = 0.5
		score_label.offset_left = 6.0
		score_label.offset_right = 68.0
		score_label.offset_top = safe_top + 8.0
		score_label.offset_bottom = score_label.offset_top + 38.0
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		score_label.offset_left = -330.0 if compact_landscape else -338.0 if not portrait else -258.0
		score_label.offset_right = -158.0 if compact_landscape else -104.0 if not portrait else -14.0
		score_label.offset_top = safe_top + 84.0 if mobile and not portrait else 17.0 if not portrait else 54.0
		score_label.offset_bottom = score_label.offset_top + (34.0 if mobile else 30.0)
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", (14 if portrait else 16) if mobile else (16 if portrait else 18))

	version_label_allowed = not mobile
	version_label.visible = version_label_allowed and pause_overlay != null and pause_overlay.visible
	version_label.anchor_left = 1.0
	version_label.anchor_right = 1.0
	version_label.anchor_top = 1.0
	version_label.anchor_bottom = 1.0
	version_label.offset_left = -290.0
	version_label.offset_right = -margin
	version_label.offset_top = -30.0
	version_label.offset_bottom = -8.0
	version_label.add_theme_font_size_override("font_size", 11 if portrait else 12)

	var insets := MOBILE_TUNING.safe_insets(viewport_size)
	var safe_l := float(insets.left)
	var safe_r := float(insets.right)
	var safe_t := maxf(safe_top, float(insets.top))
	var safe_b := maxf(MOBILE_TUNING.safe_bottom_padding(viewport_size), float(insets.bottom))

	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	var pause_width: float = max(touch_height, 84.0) if mobile and portrait else max(touch_height, 92.0) if mobile else 74.0
	pause_button.offset_left = -(pause_width + margin + safe_r) if mobile else -88.0
	pause_button.offset_right = -(margin + safe_r) if mobile else -margin
	pause_button.offset_top = safe_t if mobile else 10.0
	pause_button.offset_bottom = pause_button.offset_top + (touch_height if mobile else 40.0)
	pause_button.visible = not (pause_overlay != null and pause_overlay.visible)
	pause_button.disabled = pause_overlay != null and pause_overlay.visible

	if hud_village_button != null:
		hud_village_button.anchor_left = 1.0
		hud_village_button.anchor_right = 1.0
		var v_width: float = max(touch_height, 84.0) if mobile else 74.0
		hud_village_button.offset_right = pause_button.offset_left - 8.0
		hud_village_button.offset_left = hud_village_button.offset_right - v_width
		hud_village_button.offset_top = pause_button.offset_top
		hud_village_button.offset_bottom = pause_button.offset_bottom
		hud_village_button.visible = pause_button.visible
		hud_village_button.disabled = pause_button.disabled
		if MetaProgress != null and MetaProgress.has_method("get_village_badges"):
			var tot_b := int(MetaProgress.get_village_badges().get("total_claimable", 0))
			hud_village_button.text = "村莊(%d)" % tot_b if tot_b > 0 else "村莊"
	if hud_gacha_button != null and hud_village_button != null:
		hud_gacha_button.anchor_left = 1.0
		hud_gacha_button.anchor_right = 1.0
		var g_width: float = max(touch_height, 76.0) if mobile else 72.0
		hud_gacha_button.offset_right = hud_village_button.offset_left - 8.0
		hud_gacha_button.offset_left = hud_gacha_button.offset_right - g_width
		hud_gacha_button.offset_top = pause_button.offset_top
		hud_gacha_button.offset_bottom = pause_button.offset_bottom
		hud_gacha_button.visible = pause_button.visible
		hud_gacha_button.disabled = pause_button.disabled
		if hud_ad_button != null:
			hud_ad_button.anchor_left = 1.0
			hud_ad_button.anchor_right = 1.0
			var a_width: float = max(touch_height, 76.0) if mobile else 72.0
			hud_ad_button.offset_right = hud_gacha_button.offset_left - 8.0
			hud_ad_button.offset_left = hud_ad_button.offset_right - a_width
			hud_ad_button.offset_top = pause_button.offset_top
			hud_ad_button.offset_bottom = pause_button.offset_bottom
			hud_ad_button.visible = pause_button.visible
			hud_ad_button.disabled = pause_button.disabled
		_update_hud_gacha_glow(0.0)

	var overlay_width: float = (viewport_size.x - safe_l - safe_r - 24.0) if portrait else min(viewport_size.x - safe_l - safe_r - (20.0 if mobile else 48.0), 560.0 if mobile else 580.0)
	if not portrait and pause_active_tab == "run":
		overlay_width = minf(920.0, viewport_size.x - safe_l - safe_r - 28.0)
	var overlay_height: float = (viewport_size.y - safe_t - safe_b - 48.0) if portrait else min(viewport_size.y - safe_t - safe_b - (16.0 if mobile else 44.0), 740.0 if mobile else 640.0)
	if portrait and not mobile:
		# R93.3：平板直拿時暫停框原本撐滿整個畫面、下半大片空白；限制最大寬高，置中。
		overlay_width = minf(overlay_width, 620.0)
		overlay_height = minf(overlay_height, 820.0)
	var compact_land := mobile and not portrait and overlay_height < 420.0
	# R93.2：畫面變窄（轉方向、分割畫面、折疊機合起）時，上一次排版留下的最小寬度會把捲動區和按鈕撐住：
	# 捲動區寬度被最小寬度卡住，內容寬度又從捲動區寬度算，只增不減，內容超出框外、「繼續／撤退」疊在一起。
	# 每次排版先把這些最小寬度歸零，再照這次的框寬重排；超出的部分由框和捲動區裁掉。
	_reset_pause_minimum_widths()
	if pause_overlay != null:
		pause_overlay.clip_contents = true
		pause_overlay.anchor_left = 0.5
		pause_overlay.anchor_right = 0.5
		pause_overlay.anchor_top = 0.5
		pause_overlay.anchor_bottom = 0.5
		var cx_shift := (safe_l - safe_r) * 0.5
		var cy_shift := (safe_t - safe_b) * 0.5
		pause_overlay.offset_left = cx_shift - overlay_width * 0.5
		pause_overlay.offset_right = cx_shift + overlay_width * 0.5
		pause_overlay.offset_top = cy_shift - overlay_height * 0.5
		pause_overlay.offset_bottom = cy_shift + overlay_height * 0.5

		if pause_title_label != null:
			pause_title_label.position = Vector2(14.0, 6.0 if compact_land else 10.0)
			pause_title_label.size = Vector2(max(1.0, overlay_width - 28.0), 26.0 if compact_land else 34.0)
			pause_title_label.add_theme_font_size_override("font_size", 18 if compact_land else (22 if mobile else 24))
		if pause_tab_bar != null:
			var tab_y := 38.0 if compact_land else 54.0
			var tab_h := 40.0 if compact_land else (46.0 if mobile else 44.0)
			# R93：先把分頁的最小寬度歸零再設整排寬度。原本順序相反，第一次排版時四顆分頁
			# 還帶著建立時的 96px 最小寬，整排被撐到 402px，直向時第四顆超出畫面。
			for child in pause_tab_bar.get_children():
				if child is Button:
					var b := child as Button
					b.clip_text = true
					b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					b.custom_minimum_size = Vector2(0.0, tab_h)
			pause_tab_bar.position = Vector2(14.0, tab_y)
			pause_tab_bar.size = Vector2(max(1.0, overlay_width - 28.0), tab_h)
		if pause_resume_button != null:
			var resume_height: float = 42.0 if compact_land else (maxf(44.0, min(touch_height, 52.0)) if mobile else touch_height)
			var resume_width: float = (overlay_width - 38.0) * 0.5
			var bottom_pad := 10.0 if compact_land else 14.0
			_pause_button_height = resume_height
			_pause_button_bottom_pad = bottom_pad
			pause_resume_button.position = Vector2(14.0, overlay_height - resume_height - bottom_pad)
			pause_resume_button.size = Vector2(resume_width, resume_height)
			pause_resume_button.custom_minimum_size = Vector2(resume_width, resume_height)
			if is_instance_valid(pause_menu_button):
				pause_menu_button.position = Vector2(24.0 + resume_width, overlay_height - resume_height - bottom_pad)
				pause_menu_button.custom_minimum_size = Vector2(resume_width, resume_height)
				pause_menu_button.size = Vector2(resume_width, resume_height)

	var scroll_width := minf(viewport_size.x - 60.0, 420.0)
	if pause_scroll != null:
		var scroll_margin: float = 14.0 if mobile else 20.0
		var scroll_top: float = 84.0 if compact_land else (108.0 if mobile else 106.0)
		var scroll_bottom: float = 58.0 if compact_land else (74.0 if mobile else 68.0)
		scroll_width = maxf(1.0, overlay_width - scroll_margin * 2.0 - 4.0)
		_pause_scroll_width = scroll_width
		pause_scroll.clip_contents = true
		pause_scroll.position = Vector2(scroll_margin, scroll_top)
		pause_scroll.size = Vector2(scroll_width, max(1.0, overlay_height - scroll_top - scroll_bottom))

	if pause_content != null:
		# 內容寬度照這次要給捲動區的寬度算（不讀捲動區目前的寬度：它可能還被上一次的最小寬度撐著），
		# 再扣掉直向捲軸的寬度，捲軸出現時捲動區才不會被撐寬。
		var scrollbar_w: float = pause_scroll.get_v_scroll_bar().get_combined_minimum_size().x + 2.0 if pause_scroll != null else 0.0
		var minimum_content_width: float = minf(240.0 if mobile else 260.0, scroll_width - scrollbar_w)
		var content_width: float = max(minimum_content_width, scroll_width - scrollbar_w)
		pause_content.custom_minimum_size = Vector2(content_width, 0.0)
		if pause_settings_toggle_grid != null:
			pause_settings_toggle_grid.columns = 1 if mobile and content_width < 300.0 else 2
		_layout_pause_achievement_grid(content_width, mobile)

	if audio_prompt_button != null:
		audio_prompt_button.anchor_left = 0.5
		audio_prompt_button.anchor_right = 0.5
		audio_prompt_button.anchor_top = 1.0
		audio_prompt_button.anchor_bottom = 1.0
		audio_prompt_button.offset_left = -78.0
		audio_prompt_button.offset_right = 78.0
		audio_prompt_button.offset_top = -74.0
		audio_prompt_button.offset_bottom = -34.0

	if active_ability_button != null:
		var ability_size := MOBILE_TUNING.ability_button_size(viewport_size)
		var ability_position := MOBILE_TUNING.ability_button_position(viewport_size)
		active_ability_button.anchor_left = 0.0
		active_ability_button.anchor_right = 0.0
		active_ability_button.anchor_top = 0.0
		active_ability_button.anchor_bottom = 0.0
		active_ability_button.position = ability_position
		active_ability_button.size = Vector2(ability_size, ability_size)
		active_ability_button.custom_minimum_size = Vector2(ability_size, ability_size)
		active_ability_button.add_theme_font_size_override("font_size", (24 if portrait else 22) if mobile else 22 if portrait else 20)
		if not show_touch_controls:
			active_ability_button.visible = false
	if active_ability_cooldown_ring != null and active_ability_button != null:
		active_ability_cooldown_ring.position = active_ability_button.position
		active_ability_cooldown_ring.size = active_ability_button.size
		if active_ability_cooldown_ring.has_method("set_ring_width"):
			active_ability_cooldown_ring.call("set_ring_width", 7.0 if mobile else 5.0)
		if not show_touch_controls:
			active_ability_cooldown_ring.visible = false
	if active_ability_cooldown != null and active_ability_button != null:
		active_ability_cooldown.position = active_ability_button.position
		active_ability_cooldown.size = active_ability_button.size
		if not show_touch_controls:
			active_ability_cooldown.visible = false
	if active_ability_label != null and active_ability_button != null:
		active_ability_label.add_theme_font_size_override("font_size", 13)
		active_ability_label.position = active_ability_button.position + Vector2(-16, active_ability_button.size.y + 3)
		active_ability_label.size = Vector2(active_ability_button.size.x + 32, 18)
		active_ability_label.clip_text = true
		if not show_touch_controls:
			active_ability_label.visible = false

	if toast_panel != null:
		var toast_width: float = min(viewport_size.x - 32.0, 520.0)
		toast_panel.anchor_left = 0.5
		toast_panel.anchor_right = 0.5
		toast_panel.anchor_top = 0.0
		toast_panel.anchor_bottom = 0.0
		toast_panel.offset_left = -toast_width * 0.5
		toast_panel.offset_right = toast_width * 0.5
		toast_panel.offset_top = safe_top + 266.0 if mobile and portrait else safe_top + 132.0 if mobile else 124.0 if not portrait else 94.0
		toast_panel.offset_bottom = toast_panel.offset_top + (58.0 if mobile else 48.0)
		toast_label.add_theme_font_size_override("font_size", 14 if mobile else 16)

	if captain_hit_flash_rect != null:
		captain_hit_flash_rect.offset_left = 0.0
		captain_hit_flash_rect.offset_top = 0.0
		captain_hit_flash_rect.offset_right = 0.0
		captain_hit_flash_rect.offset_bottom = 0.0

	if combo_pulse_rect != null and not combo_pulse_rect.visible:
		var pulse_size: float = min(viewport_size.x, viewport_size.y) * 0.28
		combo_pulse_rect.position = viewport_size * 0.5 - Vector2.ONE * pulse_size * 0.5
		combo_pulse_rect.size = Vector2.ONE * pulse_size

	if boss_intro_rect != null:
		boss_intro_rect.offset_left = 0.0
		boss_intro_rect.offset_top = 0.0
		boss_intro_rect.offset_right = 0.0
		boss_intro_rect.offset_bottom = 0.0
	if boss_intro_label != null:
		boss_intro_label.position = Vector2(24.0, viewport_size.y * 0.31)
		boss_intro_label.size = Vector2(max(1.0, viewport_size.x - 48.0), 118.0 if mobile else 82.0)
		boss_intro_label.add_theme_font_size_override("font_size", (32 if portrait else 42) if mobile else (36 if portrait else 48))
	if milestone_label != null:
		milestone_label.position = Vector2(24.0, max(safe_top + 116.0, viewport_size.y * (0.29 if mobile and portrait else 0.22)))
		milestone_label.size = Vector2(max(1.0, viewport_size.x - 48.0), 108.0 if mobile else 78.0)
		milestone_label.add_theme_font_size_override("font_size", (25 if portrait else 32) if mobile else (28 if portrait else 36))
	if combo_break_label != null:
		combo_break_label.position = Vector2(24.0, viewport_size.y * (0.40 if mobile and portrait else 0.32))
		combo_break_label.size = Vector2(max(1.0, viewport_size.x - 48.0), 58.0 if mobile else 44.0)
		combo_break_label.add_theme_font_size_override("font_size", (16 if portrait else 20) if mobile else (18 if portrait else 22))

	if virtual_joystick != null:
		var joystick_size_index: int = int(PlayerSettings.get("joystick_size_index")) if PlayerSettings != null else 1
		var joystick_size: Vector2 = Vector2(188.0, 188.0)
		if virtual_joystick.has_method("configure_for_viewport"):
			joystick_size = virtual_joystick.configure_for_viewport(viewport_size, mobile, joystick_size_index, tablet)
		else:
			var fallback_size: float = 188.0 if mobile and portrait else 170.0 if mobile else 164.0 if portrait else 150.0
			joystick_size = Vector2(fallback_size, fallback_size)
		virtual_joystick.size = joystick_size
		var joystick_target := MOBILE_TUNING.joystick_rect(viewport_size, joystick_size)
		virtual_joystick.position = joystick_target.position
		virtual_joystick.visible = show_touch_controls
		if not virtual_joystick.visible:
			GameManager.set_touch_move_vector(Vector2.ZERO)
	MOBILE_TUNING.apply_control_tree(root, viewport_size)
	# R94：通用手機倍率把大字提示放大 1.96 倍（關卡名、頭目名、裂隙過熱超出畫面）；放大後重新量一次。
	_fit_banner_label()
	# R93.2：「戰報」鈕的字級與大小由 r4_battle_journal 自己排；通用手機倍率會把 12px 放大到約 23px，
	# 開局頭幾秒「戰報 N」變很大、壓到村莊鍵，要等下一則戰報進來才變回去。放大後馬上讓它照自己的版面重排。
	if is_instance_valid(battle_journal) and battle_journal.has_method("_layout"):
		battle_journal._layout()
	if compact_landscape:
		# 通用手機倍率會把 18px 放大到約 33px；橫向矮視口在此鎖回可讀且不互壓的 CSS 字級。
		hp_label.add_theme_font_size_override("font_size", 24)
		level_label.add_theme_font_size_override("font_size", 18)
		if xp_readout_label != null:
			xp_readout_label.add_theme_font_size_override("font_size", 16)
	_compact_pause_controls(mobile)
	if mobile:
		score_label.add_theme_font_size_override("font_size", 14)
		time_label.add_theme_font_size_override("font_size", 22 if portrait else 23)
	var compact_pause_landscape := mobile and not portrait
	if pause_settings_page != null:
		pause_settings_page.add_theme_constant_override("separation", 4 if compact_pause_landscape else 10)
	if pause_volume_label != null:
		pause_volume_label.visible = true
	if pause_volume_slider != null:
		pause_volume_slider.visible = true
	if pause_force_joystick_check != null:
		pause_force_joystick_check.visible = show_touch_controls and not compact_pause_landscape
	if pause_high_contrast_check != null:
		pause_high_contrast_check.visible = true
	if pause_ui_scale_label != null:
		pause_ui_scale_label.visible = true
	if pause_ui_scale_slider != null:
		pause_ui_scale_slider.visible = true
	if pause_joystick_size_label != null:
		pause_joystick_size_label.visible = show_touch_controls
	if pause_joystick_size_slider != null:
		pause_joystick_size_slider.visible = show_touch_controls
	if compact_pause_landscape and pause_settings_page != null:
		if pause_settings_toggle_grid != null:
			pause_settings_toggle_grid.add_theme_constant_override("h_separation", 8)
			pause_settings_toggle_grid.add_theme_constant_override("v_separation", 4)
	elif pause_settings_toggle_grid != null:
		pause_settings_toggle_grid.add_theme_constant_override("h_separation", 12)
		pause_settings_toggle_grid.add_theme_constant_override("v_separation", 8)
	_settle_pause_layout(mobile, portrait)
	if pause_settings_page != null:
		if compact_pause_landscape:
			for move_ctrl in [pause_volume_label, pause_volume_slider, pause_joystick_size_label, pause_joystick_size_slider]:
				if move_ctrl != null and move_ctrl.get_parent() == pause_settings_page:
					pause_settings_page.move_child(move_ctrl, -1)
		else:
			if pause_volume_label != null and pause_volume_label.get_parent() == pause_settings_page:
				pause_settings_page.move_child(pause_volume_label, 0)
			if pause_volume_slider != null and pause_volume_slider.get_parent() == pause_settings_page:
				pause_settings_page.move_child(pause_volume_slider, 1)
	_layout_quick_controls(viewport_size, mobile, portrait, margin, safe_top, touch_height, pause_width, show_touch_controls)
	_layout_equipment_panel()
	if toast_label != null:
		toast_label.add_theme_font_size_override("font_size", 14 if mobile else 16)
	_apply_accessibility_palette()
	_apply_r33_battle_layout(viewport_size, mobile)
	_apply_phone_battle_layout(viewport_size, mobile)
	_apply_content_r1_layout(viewport_size, mobile)
	ability_layout_signature.clear()
	call_deferred("_publish_reachability_probe", viewport_size)


func _apply_r33_battle_layout(size: Vector2, mobile: bool) -> void:
	var top := MOBILE_TUNING.safe_top_padding(size)
	var portrait := size.y > size.x
	var width := 184.0 if mobile and portrait else 242.0 if mobile else 270.0
	var style := StyleBoxFlat.new()
	# R44: near-opaque like the touch buttons (R32), so an enemy HP bar behind
	# the kill/gold box no longer shows through its numbers.
	# R45: fully opaque; at 93% seal markers and grass still showed through.
	style.bg_color = Color(0.045, 0.055, 0.105, 1.0)
	style.border_color = Color(0.6, 0.7, 1.0, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	hud_panel.position = Vector2(10, top + 8)
	hud_panel.size = Vector2(width, 58)
	hud_panel.add_theme_stylebox_override("panel", style)
	hp_icon.position = Vector2(18, top + 14)
	hp_icon.size = Vector2(20, 20)
	hp_label.position = Vector2(44, top + 12)
	hp_label.add_theme_font_size_override("font_size", 15 if mobile and portrait else 17 if mobile else 19)
	level_label.position = Vector2(width - 36, top + 13)
	level_label.add_theme_font_size_override("font_size", 13)
	xp_icon.visible = false
	xp_readout_label.visible = false
	xp_bar.position = Vector2(20, top + 47)
	xp_bar.size = Vector2(width - 20, 5)
	theme_label.visible = false
	gold_icon.visible = false
	var score_width := 118.0 if mobile and portrait else 188.0
	score_panel.offset_left = -score_width - 86.0
	score_panel.offset_right = -86.0
	score_panel.offset_top = top + 8.0
	score_panel.offset_bottom = top + 50.0
	score_panel.add_theme_stylebox_override("panel", style)
	score_label.anchor_left = 1.0
	score_label.anchor_right = 1.0
	score_label.offset_left = score_panel.offset_left + 8
	score_label.offset_right = -94
	score_label.offset_top = top + 16.0
	score_label.offset_bottom = top + 40.0
	score_label.add_theme_font_size_override("font_size", 12 if mobile else 15)
	time_label.anchor_left = 0.5
	time_label.anchor_right = 0.5
	time_label.offset_left = -50
	time_label.offset_right = 50
	time_label.offset_top = top + 10 if not portrait else top + 72
	time_label.offset_bottom = time_label.offset_top + 29
	time_label.add_theme_font_size_override("font_size", 20)
	# Tablet text + theme padding need 60px; a 48px slot grew off-screen.
	pause_button.offset_left = -74
	pause_button.offset_right = -10
	pause_button.offset_top = top + 8
	pause_button.offset_bottom = top + 52
	pause_button.custom_minimum_size = Vector2(44, 44)
	pause_button.add_theme_font_size_override("font_size", 13)
	quick_controls.visible = false
	if toast_panel != null:
		toast_panel.offset_top = size.y - (114.0 if mobile and not portrait else 116.0 if not mobile else 250.0)
		toast_panel.offset_bottom = toast_panel.offset_top + 44
	_refresh_r33_labels()


func _refresh_r33_labels() -> void:
	if theme_label != null:
		theme_label.visible = false
	if level_label != null:
		level_label.text = "Lv.%d" % last_level_value
	if score_label != null:
		# R94：數字大了改寫成「1.2萬」，344 寬的直拿畫面也放得下（原本金幣三位數就被切）。
		var room := score_label.size.x
		var font := score_label.get_theme_font("font")
		var font_size := score_label.get_theme_font_size("font_size")
		score_label.text = "%s\n%s" % [score_line("擊殺", GameManager.kills, font, font_size, room), score_line("金幣", GameManager.gold, font, font_size, room)]


# R94：大數字縮寫：9999 以下照寫，1 萬～10 萬寫一位小數（1.2萬），再大寫整數萬（12萬、1.2億）。
static func compact_count(value: int) -> String:
	var n := absi(value)
	var sign := "-" if value < 0 else ""
	if n < 10000:
		return sign + str(n)
	if n < 100000:
		return sign + ("%.1f萬" % (floorf(float(n) / 1000.0) / 10.0)).replace(".0萬", "萬")
	if n < 100000000:
		return sign + "%d萬" % (n / 10000)
	return sign + ("%.1f億" % (floorf(float(n) / 10000000.0) / 10.0)).replace(".0億", "億")


static func score_line(caption: String, value: int, font: Font, font_size: int, room: float) -> String:
	var number := compact_count(value)
	var line := "%s %s" % [caption, number]
	if font == null or room <= 0.0:
		return line
	# 放不下就先拿掉空格，再只留一個字（擊／金），字級不縮（不小於 12px）。
	for candidate in [line, "%s%s" % [caption, number], "%s%s" % [caption.left(1), number]]:
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room:
			return candidate
	return "%s%s" % [caption.left(1), number]


func _apply_content_r1_layout(view: Vector2, phone: bool) -> void:
	var zones := BATTLE_LAYOUT.regions(view, phone)
	BATTLE_LAYOUT.place(hud_panel, zones.stats)
	BATTLE_LAYOUT.place(score_panel, zones.score)
	BATTLE_LAYOUT.place(time_label, _time_zone(view, phone))
	BATTLE_LAYOUT.place(pause_button, zones.pause)
	pause_button.custom_minimum_size = Vector2(44, 44)
	pause_button.add_theme_font_size_override("font_size", 13)
	var stat: Rect2 = zones.stats
	BATTLE_LAYOUT.place(hp_icon, Rect2(stat.position + Vector2(8, 9), Vector2(20, 20)))
	BATTLE_LAYOUT.place(hp_label, Rect2(stat.position + Vector2(34, 7), Vector2(stat.size.x - 76, 28)))
	hp_label.add_theme_font_size_override("font_size", (13 if view.x <= 360 else 15) if phone else 19)
	hp_label.reset_size()
	BATTLE_LAYOUT.place(level_label, Rect2(stat.position + Vector2(stat.size.x - 42, 10), Vector2(38, 24)))
	level_label.add_theme_font_size_override("font_size", 12)
	level_label.reset_size()
	BATTLE_LAYOUT.place(xp_bar, Rect2(stat.position + Vector2(10, 38), Vector2(stat.size.x - 20, 16)))
	var exp_caption_fix := xp_bar.get_node_or_null("ExpCaption") as Label
	if exp_caption_fix != null:
		exp_caption_fix.clip_text = true
		exp_caption_fix.position = Vector2(6, 1)
		exp_caption_fix.size = Vector2(40, 14)
	# R45: the last digit keeps SCORE_RIGHT_INSET clear of the frame's corner diamond.
	BATTLE_LAYOUT.place(score_label, Rect2(zones.score.position + Vector2(4, 3), zones.score.size - Vector2(4 + SCORE_RIGHT_INSET, 6)))
	score_label.add_theme_font_size_override("font_size", 12 if phone else 15)
	score_label.size = zones.score.size - Vector2(4 + SCORE_RIGHT_INSET, 6)
	time_label.add_theme_font_size_override("font_size", 20)
	# R45: the timer sits on its own opaque plate, so units and seal rings never cross it.
	var time_plate := StyleBoxFlat.new()
	time_plate.bg_color = Color(0.045, 0.055, 0.105, 1.0)
	time_plate.border_color = Color(0.6, 0.7, 1.0, 0.45)
	time_plate.set_border_width_all(1)
	time_plate.set_corner_radius_all(8)
	time_label.add_theme_stylebox_override("normal", time_plate)
	time_label.add_theme_constant_override("line_spacing", 0)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# R51: measure the plate again at the final 20 px size and orientation.
	_time_layout_key = ""
	_set_time_text(time_label.text.replace(String.chr(10), " "))
	BATTLE_LAYOUT.place(tactical_hint, _mission_zone(view, phone))
	tactical_hint.add_theme_font_size_override("font_size", 13 if phone else 15)
	# Phones keep a narrower inset so the longest mission line still fits.
	var mission_style := tactical_hint.get_theme_stylebox("normal") as StyleBoxFlat
	if mission_style != null:
		mission_style.content_margin_left = 17.0 if phone else 20.0
		mission_style.content_margin_right = 17.0 if phone else 20.0
	BATTLE_LAYOUT.place(toast_panel, zones.notice)
	_fit_toast_panel()
	_layout_low_hp_edges(view)
	toast_label.add_theme_font_size_override("font_size", 18)
	# Persistent pages own their header and footer; battle information cannot
	# shine through them, even when the world keeps its own CanvasLayers.
	pause_overlay.modulate = Color.WHITE
	if is_instance_valid(pause_backdrop):
		BATTLE_LAYOUT.place(pause_backdrop, Rect2(Vector2.ZERO, view))
	for button in [pause_resume_button, pause_menu_button]:
		button.add_theme_font_size_override("font_size", 18)


func _layout_low_hp_edges(view: Vector2) -> void:
	if low_hp_edges.size() < 4:
		return
	var thickness := 16.0
	low_hp_edges[0].position = Vector2.ZERO
	low_hp_edges[0].size = Vector2(view.x, thickness)
	low_hp_edges[1].position = Vector2(0, view.y - thickness)
	low_hp_edges[1].size = Vector2(view.x, thickness)
	low_hp_edges[2].position = Vector2.ZERO
	low_hp_edges[2].size = Vector2(thickness, view.y)
	low_hp_edges[3].position = Vector2(view.x - thickness, 0)
	low_hp_edges[3].size = Vector2(thickness, view.y)
	_refresh_low_hp_warning()


# R93：戰鬥的快捷鈕（村莊／補給／抽卡）。R68～R89 把它們排在頂欄下一排（手機 top+66、桌機緊貼暫停鈕），
# 手機直向壓在任務列上、橫向壓到小地圖，桌機壓在分數與任務列上，「村莊(3)」字也被裁掉。
# 改照 R51 的右欄規劃：直向接在小地圖、「戰報」下面往下排，排到陣形鈕上方為止；
# 橫向排在「戰報」左邊同一列。寬度照字量。小螢幕（例如 320×568）右欄放不下三顆時，
# 依「村莊、補給、抽卡」的順序放得下幾顆就放幾顆，抽卡仍可從村莊面板進入。
func _layout_battle_shortcuts(view: Vector2) -> void:
	var buttons: Array[Button] = []
	for button in [hud_village_button, hud_ad_button, hud_gacha_button]:
		if button != null:
			buttons.append(button as Button)
	if buttons.is_empty():
		return
	if hud_village_button != null and not hud_village_button.has_meta("r93_compact_style"):
		# 村莊鈕用主題的大內距，窄鈕放不下「村莊(3)」；只把左右內距收窄，外觀不變。
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var base := hud_village_button.get_theme_stylebox(state)
			if base == null:
				continue
			var compact := base.duplicate() as StyleBox
			compact.content_margin_left = 6.0
			compact.content_margin_right = 6.0
			hud_village_button.add_theme_stylebox_override(state, compact)
		hud_village_button.set_meta("r93_compact_style", true)
	var width := 54.0
	for button in buttons:
		button.set_anchors_preset(Control.PRESET_TOP_LEFT)
		button.add_theme_font_size_override("font_size", 13)
		var font := button.get_theme_font("font")
		var style := button.get_theme_stylebox("normal")
		var pad := (style.get_minimum_size().x if style != null else 0.0) + 8.0
		# 抽卡／補給有次數時字前會多一顆★，先把較寬的寫法算進去。
		var samples: Array[String] = [button.text]
		if button != hud_village_button:
			samples.append("★" + button.text.trim_prefix("★"))
		for sample in samples:
			width = maxf(width, ceilf(font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + pad))
	var portrait := view.y > view.x
	var phone := MOBILE_TUNING.use_mobile_ui(view)
	var zones: Dictionary = BATTLE_LAYOUT.regions(view, phone)
	var minimap: Rect2 = zones.minimap
	var journal_button: Button = battle_journal.button if is_instance_valid(battle_journal) else null
	shortcuts_collapsed = phone and not portrait
	root.set_meta("menu_open", shortcuts_collapsed and shortcut_menu_open)
	if is_instance_valid(battle_journal):
		battle_journal.collapsed = shortcuts_collapsed and not shortcut_menu_open
	if shortcut_menu_button != null:
		shortcut_menu_button.visible = shortcuts_collapsed and GameManager.game_running and not hidden_by_pause()
	# Decision A1: Purify live combat HUD — remove mid-battle lobby jumps (Village/Gacha/Ad) to prevent run-aborting mistaps.
	for lobby_btn in [hud_village_button, hud_ad_button, hud_gacha_button]:
		if lobby_btn != null:
			(lobby_btn as Button).visible = false
	if shortcuts_collapsed:
		var all_buttons: Array[Button] = []
		if journal_button != null:
			all_buttons.append(journal_button)
		var spots := side_menu_spots(view, width, maxi(1, all_buttons.size()))
		var spot_index := 0
		for button in all_buttons:
			button.custom_minimum_size = Vector2(width, 44)
			button.size = Vector2(width, 44)
			button.position = spots[spot_index]
			spot_index += 1
			button.visible = shortcut_menu_open and GameManager.game_running and not hidden_by_pause()
			if button == journal_button:
				battle_journal.placement = Rect2(button.position, button.size)
			if not button.has_meta("r93_2_closes_menu"):
				button.set_meta("r93_2_closes_menu", true)
				button.pressed.connect(func():
					if shortcut_menu_open:
						shortcut_menu_open = false
						_layout_battle_shortcuts(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)))
		_update_hud_gacha_glow(0.0)
		return
	shortcut_menu_open = false
	var journal_width := 68.0 if portrait else 104.0
	var journal := Rect2(minimap.end.x - journal_width, minimap.end.y + 8.0, journal_width, 44.0)
	if is_instance_valid(battle_journal):
		battle_journal.placement = journal
		battle_journal._layout()
	_update_hud_gacha_glow(0.0)


# R94：手機橫拿「選單」展開的位置：畫面右側（橫向 62% 以右），從上往下、由右往左找空位，
# 讓開分數、暫停、任務列與右下陣形／衝刺／旋斬鈕。
const SIDE_MENU_MIN_X := 0.62
func side_menu_spots(view: Vector2, width: float, count: int) -> Array[Vector2]:
	var insets := MOBILE_TUNING.safe_insets(view)
	var right := view.x - float(insets.right) - 10.0
	var top := 10.0 + float(insets.top)
	var bottom := view.y - float(insets.bottom) - 8.0
	var min_x := view.x * SIDE_MENU_MIN_X
	# 展開時小地圖先收起（r36_minimap.gd 看 root 的 menu_open），其餘按鈕與資訊框都要讓開。
	var blockers: Array[Rect2] = []
	for control in [hud_panel, score_panel, pause_button, time_label, tactical_hint, virtual_joystick, summon_button, phone_equipment_button, shortcut_menu_button, dash_button, formation_button, active_ability_button]:
		if control != null and is_instance_valid(control) and (control as Control).visible:
			blockers.append((control as Control).get_global_rect().grow(4.0))
	var spots: Array[Vector2] = []
	var x := right - width
	while x >= min_x - 0.5 and spots.size() < count:
		var y := top
		while y + 44.0 <= bottom and spots.size() < count:
			var cell := Rect2(x, y, width, 44.0)
			var clear := true
			for blocker in blockers:
				if cell.intersects(blocker):
					clear = false
					y = blocker.end.y
					break
			if clear:
				spots.append(Vector2(x, y))
				y += 50.0
		x -= width + 6.0
	# 真的排不下（極窄畫面）：剩下的照舊疊在選單鍵上方。
	var anchor := shortcut_menu_button.position if shortcut_menu_button != null else Vector2(view.x * 0.5, view.y - 120.0)
	var fallback_y := anchor.y - 50.0
	while spots.size() < count:
		spots.append(Vector2(anchor.x, fallback_y))
		fallback_y -= 50.0
	return spots

func shortcut_menu_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var journal_button: Button = battle_journal.button if is_instance_valid(battle_journal) else null
	for button in [journal_button, hud_village_button, hud_ad_button, hud_gacha_button, shortcut_menu_button]:
		if button != null and is_instance_valid(button) and (button as Control).is_visible_in_tree():
			rects.append((button as Control).get_global_rect())
	return rects

func _close_shortcut_menu_on_field_tap(point: Vector2) -> void:
	if not shortcut_menu_open or not shortcuts_collapsed:
		return
	for rect in shortcut_menu_rects():
		if rect.grow(2.0).has_point(point):
			return
	shortcut_menu_open = false
	_layout_battle_shortcuts(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size))


func _apply_phone_battle_layout(view: Vector2, phone: bool) -> void:
	# Battle controls have their own CSS sizes, after the general menu scaling.
	_apply_active_ability_glass_style(phone)
	_layout_battle_shortcuts(view)
	phone_equipment_button.visible = phone and GameManager.game_running
	pause_auto_button.visible = true
	if not phone:
		summon_button.text = "局內星紋召喚"
		summon_button.remove_theme_stylebox_override("normal")
		return
	var insets := MOBILE_TUNING.safe_insets(view)
	var top := maxf(MOBILE_TUNING.safe_top_padding(view), float(insets.top))
	var safe_r := float(insets.right)
	var portrait := view.y > view.x
	var status_width := minf(190.0, view.x - 168.0)
	hud_panel.size = Vector2(status_width, 52)
	hp_label.add_theme_font_size_override("font_size", 13 if view.x <= 360 else 15)
	level_label.position = Vector2(status_width - 32, top + 13)
	xp_bar.size.x = status_width - 20
	score_panel.offset_left = -148 - safe_r
	score_panel.offset_right = -66 - safe_r
	score_label.offset_left = -144 - safe_r
	score_label.offset_right = -70 - safe_r
	score_label.add_theme_font_size_override("font_size", 11)
	pause_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pause_button.custom_minimum_size = Vector2(44,44)
	pause_button.add_theme_font_size_override("font_size", 13)
	pause_button.position = Vector2(view.x - 56 - safe_r, top + 8)
	pause_button.size = Vector2(44,44)
	active_ability_button.custom_minimum_size = Vector2.ONE * MOBILE_TUNING.ability_button_size(view)
	active_ability_button.add_theme_font_size_override("font_size", 24)
	# Reducing a font/minimum does not shrink a Control that already grew.
	active_ability_button.reset_size()
	active_ability_button.size = active_ability_button.custom_minimum_size
	for layer_control in [active_ability_cooldown, active_ability_cooldown_ring]:
		layer_control.position = active_ability_button.position
		layer_control.size = active_ability_button.size
	if active_ability_cooldown_ring.has_method("set_ring_width"):
		active_ability_cooldown_ring.set_ring_width(3.0)
	for button in [summon_button, phone_equipment_button, formation_button]:
		button.custom_minimum_size = Vector2(44,44)
		button.add_theme_font_size_override("font_size", 14)
		var panel := StyleBoxFlat.new()
		# R32: near-opaque in every state, so 圓陣 / 召喚 stay readable over a crowd.
		panel.bg_color = Color(0.025,0.06,0.10,0.90)
		panel.border_color = Color(0.5,0.8,1.0,0.7)
		panel.set_border_width_all(1)
		panel.set_corner_radius_all(8)
		panel.content_margin_left = 6
		panel.content_margin_right = 6
		button.add_theme_stylebox_override("normal",panel)
		for state in ["hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state,panel)
	pause_auto_button.custom_minimum_size = Vector2(0,44)
	pause_auto_button.add_theme_font_size_override("font_size",14)
	summon_button.text = "星紋"
	toast_panel.offset_left = -110
	toast_panel.offset_right = 110
	toast_panel.offset_top = top + (196 if portrait else 138)
	toast_panel.offset_bottom = toast_panel.offset_top + 44
	toast_label.add_theme_font_size_override("font_size",12)


# R33: screen positions of the active storm pylons, for the review bot.
func _storm_pylon_screen() -> Array:
	var out: Array = []
	for pair in get_tree().get_nodes_in_group("storm_pylons"):
		if not pair is Node2D or bool(pair.get("struck")):
			continue
		for offset in pair.pylon_offsets(pair.half):
			var at: Vector2 = get_viewport().get_canvas_transform() * (pair.global_position + offset)
			out.append([at.x, at.y])
	return out

# R38: screen position of the tomb glyph the captain must step on next, for the review bot.
func _glyph_next_screen() -> Array:
	for glyphs in get_tree().get_nodes_in_group("sand_glyphs"):
		if glyphs is Node2D and not bool(glyphs.get("done")):
			var at: Vector2 = get_viewport().get_canvas_transform() * ((glyphs as Node2D).global_position + glyphs.next_offset())
			return [at.x, at.y]
	return []

# R40: while a tide is up (and for its verdict), the second line is the tide's.
func _tide_or(line: String) -> String:
	for group in ["tide_sigils", "moon_blooms"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node2D and node.has_method("status_line"):
				return str(node.call("status_line"))
	# R47: the forge's gear core, the same way.
	for core in get_tree().get_nodes_in_group("forge_cores"):
		if core is Node2D and core.has_method("status_line"):
			return str(core.call("status_line"))
	return line

# R40: screen position of an open moon bloom ([] when none), for the review bot.
func _bloom_screen() -> Array:
	for bloom in get_tree().get_nodes_in_group("moon_blooms"):
		if bloom is Node2D and not bool(bloom.get("done")):
			var at: Vector2 = get_viewport().get_canvas_transform() * (bloom as Node2D).global_position
			return [at.x, at.y]
	return []

# R47: screen positions of a live gear core and its sockets ({} when none), for the review bot.
func _forge_screen() -> Dictionary:
	for core in get_tree().get_nodes_in_group("forge_cores"):
		if core is Node2D and not bool(core.get("done")):
			var xf := get_viewport().get_canvas_transform()
			var at: Vector2 = xf * core.core_global()
			var near: Vector2 = xf * core.socket_global("near")
			var far: Vector2 = xf * core.socket_global("far")
			return {"core": [at.x, at.y], "near": [near.x, near.y], "far": [far.x, far.y], "carried": bool(core.get("carried"))}
	return {}

# R48: the reserved HUD areas as [x, y, w, h] rows for the review probe.
func _hud_area_rows() -> Dictionary:
	var out := {}
	for id in reserved_hud_rects:
		var r: Rect2 = reserved_hud_rects[id]
		out[id] = [r.position.x, r.position.y, r.size.x, r.size.y]
	return out

# R48: where a gear core's marks sit on screen, in the probe's layout units
# ({} when none), so the review bot can check them against the HUD controls.
func _forge_marks() -> Dictionary:
	var view := get_viewport().get_visible_rect().size
	var unit := view.x / maxf(1.0, MOBILE_TUNING.ui_layout_size(view).x)
	for core in get_tree().get_nodes_in_group("forge_cores"):
		if core is Node2D and core.has_method("probe_marks"):
			return core.probe_marks(unit)
	return {}

# R39: the formation a rolling tide sigil asks for ("" when none), for the review bot.
func _tide_required() -> String:
	for tide in get_tree().get_nodes_in_group("tide_sigils"):
		if tide is Node2D and not bool(tide.get("done")):
			return str(tide.get("required"))
	return ""

# R37: screen position of the member a shadow lance is locked on, for the review bot.
func _veil_target_screen() -> Array:
	for lance in get_tree().get_nodes_in_group("veil_lances"):
		if lance is Node2D and not bool(lance.get("struck")) and is_instance_valid(lance.get("target")):
			var at: Vector2 = get_viewport().get_canvas_transform() * (lance.get("target") as Node2D).global_position
			return [at.x, at.y]
	return []

# R35: screen position of the active frost wall's opening, for the review bot.
func _frost_gap_screen() -> Array:
	for wall in get_tree().get_nodes_in_group("frost_walls"):
		if wall is Node2D and not bool(wall.get("done")):
			var at: Vector2 = get_viewport().get_canvas_transform() * wall.gap_center()
			return [at.x, at.y]
	return []

func _publish_reachability_probe(viewport_size: Vector2 = Vector2.ZERO) -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	WEB_REACHABILITY_PROBE.publish("hud", viewport_size, {
		"hud_panel": hud_panel,
		"hp_label": hp_label,
		"level_label": level_label,
		"xp_readout": xp_readout_label,
		"xp_bar": xp_bar,
		"pause": pause_button,
		"pause_overlay": pause_overlay,
		"pause_title": pause_title_label,
		"pause_scroll": pause_scroll,
		"pause_settings_tab": pause_settings_tab_button,
		"pause_achievements_tab": pause_achievements_tab_button,
		"pause_run_tab": pause_run_tab_button,
		"pause_resume": pause_resume_button,
		"pause_return": pause_menu_button,
		"quick_controls": quick_controls,
		"quick_mute": quick_mute_button,
		"quick_screen_shake": quick_screen_shake_button,
		"quick_joystick_size": quick_joystick_size_button,
		"pause_high_contrast": pause_high_contrast_check,
		"pause_ui_scale": pause_ui_scale_slider,
		"virtual_joystick": virtual_joystick,
		"active_ability": active_ability_button,
		"summon": summon_button,
		"auto_battle": auto_button,
		"shortcut_menu": shortcut_menu_button,
		"equipment_menu": phone_equipment_button,
		"formation": formation_button,
		"formation_wedge": formation_picker.buttons.get("wedge"),
		"formation_ring": formation_picker.buttons.get("ring"),
		"formation_scatter": formation_picker.buttons.get("scatter"),
		"formation_cancel": formation_picker.cancel_button,
		"tactical_hint": tactical_hint,
		"toast": toast_panel,
		"mission_text": tactical_hint,
		"time": time_label,
		"score": score_panel,
		"pause_auto_battle": pause_auto_button
	}, {
		"paused": pause_overlay != null and pause_overlay.visible,
		"ui_scale_index": int(PlayerSettings.get("ui_scale_index")) if PlayerSettings != null else 1,
		"formation_picker": formation_picker != null and formation_picker.visible,
		"formation_id": GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else "",
		"formation_cooldown": GameManager.squad_manager.get_formation_cooldown_remaining() if is_instance_valid(GameManager.squad_manager) else 0.0,
		"formation_ready": formation_button.is_visible_in_tree() and not formation_button.disabled,
		"auto_upgrade": GameManager.auto_upgrade_enabled,
		"auto_battle": GameManager.auto_battle_enabled,
		"storm_pylons": get_tree().get_nodes_in_group("storm_pylons").size(),
		"storm_pylon_screen": _storm_pylon_screen(),
		"storm_split_at": float(load("res://scripts/vfx/storm_pylons.gd").last_split_time),
		"frost_gap_screen": _frost_gap_screen(),
		"veil_target_screen": _veil_target_screen(),
		"glyph_next_screen": _glyph_next_screen(),
		"glyph_verdict_at": float(load("res://scripts/vfx/sand_glyphs.gd").last_verdict_time),
		"tide_required": _tide_required(),
		"tide_verdict_at": float(load("res://scripts/vfx/tide_sigil.gd").last_verdict_time),
		"bloom_screen": _bloom_screen(),
		"bloom_verdict_at": float(load("res://scripts/vfx/moon_bloom.gd").last_verdict_time),
		"forge_screen": _forge_screen(),
		"forge_marks": _forge_marks(),
		"mission_fit": mission_fit,
		"hud_areas": _hud_area_rows(),
		"forge_verdict_at": float(load("res://scripts/vfx/forge_core.gd").last_verdict_time),
		"veil_verdict_at": float(load("res://scripts/vfx/veil_lance.gd").last_verdict_time),
		"frost_verdict_at": float(load("res://scripts/vfx/frost_wall.gd").last_verdict_time),
		"hazard_mark_at": maxf(maxf(float(load("res://scripts/vfx/ember_ring.gd").last_mark_time), float(load("res://scripts/vfx/storm_pylons.gd").last_mark_time)), float(load("res://scripts/vfx/frost_wall.gd").last_mark_time)),
		"version": str(ProjectSettings.get_setting("application/config/version")),
		"seed": GameManager.current_run_seed,
		"mission_text": tactical_hint.text,
		"notice_text": toast_label.text,
		"ability_text": active_ability_button.text,
		"bond_text": GameManager.squad_manager.bond_reveal_text if is_instance_valid(GameManager.squad_manager) else "",
		"relay": GameManager.tactical_director.relay.probe() if is_instance_valid(GameManager.tactical_director) and is_instance_valid(GameManager.tactical_director.relay) else {},
		"elapsed": GameManager.elapsed_time,
		"seal_saved": bool(MetaProgress.formation_seals.get(GameManager.selected_stage_id, false)),
		"confirmed_touch": MOBILE_TUNING.has_confirmed_touch(),
		"touch_controls_visible": virtual_joystick != null and virtual_joystick.visible
	})


func _layout_quick_controls(viewport_size: Vector2, mobile: bool, portrait: bool, margin: float, safe_top: float, touch_height: float, pause_width: float, show_touch_controls: bool) -> void:
	if quick_controls == null:
		return
	var icon_size: float = maxf(46.0, touch_height) if mobile else 36.0
	var gap: float = 6.0
	var buttons: Array[Button] = [quick_mute_button, quick_screen_shake_button]
	if quick_joystick_size_button != null:
		quick_joystick_size_button.visible = show_touch_controls
		if show_touch_controls:
			buttons.append(quick_joystick_size_button)
	var vertical := mobile and portrait
	var button_count := buttons.size()
	var total_width: float = icon_size if vertical else icon_size * float(button_count) + gap * float(max(0, button_count - 1))
	var total_height: float = icon_size * float(button_count) + gap * float(max(0, button_count - 1)) if vertical else icon_size
	var x: float = viewport_size.x - margin - total_width
	var y: float = min(viewport_size.y - total_height - 132.0, safe_top + 190.0) if vertical else safe_top + (2.0 if mobile else 12.0)
	if not vertical:
		x = viewport_size.x - margin - pause_width - gap - total_width if mobile else viewport_size.x - margin - total_width
		y = safe_top + touch_height + 80.0 if mobile else safe_top + touch_height + 22.0 if show_touch_controls else safe_top + 58.0
	quick_controls.position = Vector2(max(margin, x), y)
	quick_controls.size = Vector2(total_width, total_height)
	quick_controls.visible = not mobile and not (pause_overlay != null and pause_overlay.visible)
	for index in range(buttons.size()):
		var button := buttons[index] as Button
		if button == null:
			continue
		button.position = Vector2(0.0, float(index) * (icon_size + gap)) if vertical else Vector2(float(index) * (icon_size + gap), 0.0)
		button.size = Vector2(icon_size, icon_size)
		button.custom_minimum_size = Vector2(icon_size, icon_size)
		button.add_theme_font_size_override("font_size", 14 if mobile else 13)


func _compact_pause_controls(mobile: bool) -> void:
	var ui_multiplier := _ui_scale_multiplier()
	var viewport_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var compact_landscape := mobile and viewport_size.x > viewport_size.y
	if pause_run_stats_label != null:
		pause_run_stats_label.add_theme_font_size_override("font_size", roundi(15.0 * ui_multiplier))
	if pause_run_page != null:
		pause_run_page.add_theme_constant_override("separation", 6 if compact_landscape else 10)
	var check_font_size: int = int(round(float(15 if compact_landscape else 20 if mobile else 15) * ui_multiplier))
	var check_height: float = 44.0 if compact_landscape else 54.0 if mobile else 44.0
	# R94.1：「手機震動」和其他勾選同字級、同高度（原本沒在清單裡，字被通用倍率放大，橫拿時一格 252 寬）。
	for control in [pause_mute_check, pause_music_check, pause_sfx_check, pause_damage_numbers_check, pause_screen_shake_check, pause_force_joystick_check, pause_high_contrast_check, pause_haptics_check]:
		var check := control as CheckBox
		if check == null:
			continue
		check.add_theme_font_size_override("font_size", check_font_size)
		check.custom_minimum_size = Vector2(0.0, check_height)
	if pause_ui_scale_label != null:
		pause_ui_scale_label.add_theme_font_size_override("font_size", int(round(float(14 if compact_landscape else 18 if mobile else 15) * ui_multiplier)))
	if pause_ui_scale_slider != null:
		# R93.2：最小寬度不超過暫停內容寬度，窄畫面不會把內容撐出框外。
		var slider_width := minf(240.0, pause_content.custom_minimum_size.x) if pause_content != null and pause_content.custom_minimum_size.x > 0.0 else 240.0
		pause_ui_scale_slider.custom_minimum_size = Vector2(slider_width, 44.0 if compact_landscape else 46.0 if mobile else 44.0)
	if pause_volume_label != null:
		pause_volume_label.add_theme_font_size_override("font_size", int(round(float(14 if compact_landscape else 18 if mobile else 15) * ui_multiplier)))
	if pause_volume_slider != null:
		var vslider_w := minf(240.0, pause_content.custom_minimum_size.x) if pause_content != null and pause_content.custom_minimum_size.x > 0.0 else 240.0
		pause_volume_slider.custom_minimum_size = Vector2(vslider_w, 44.0 if compact_landscape else 46.0 if mobile else 44.0)
	if pause_joystick_size_label != null:
		pause_joystick_size_label.add_theme_font_size_override("font_size", int(round(float(14 if compact_landscape else 18 if mobile else 15) * ui_multiplier)))
	if pause_joystick_size_slider != null:
		var jslider_w := minf(240.0, pause_content.custom_minimum_size.x) if pause_content != null and pause_content.custom_minimum_size.x > 0.0 else 240.0
		pause_joystick_size_slider.custom_minimum_size = Vector2(jslider_w, 44.0 if compact_landscape else 46.0 if mobile else 44.0)
	if pause_seed_button != null:
		pause_seed_button.add_theme_font_size_override("font_size", int(round(float(15 if compact_landscape else (19 if mobile else 15)) * ui_multiplier)))
		pause_seed_button.custom_minimum_size.y = 44.0
	if pause_guide_button != null:
		pause_guide_button.add_theme_font_size_override("font_size", int(round(float(15 if compact_landscape else (19 if mobile else 15)) * ui_multiplier)))
		pause_guide_button.custom_minimum_size.y = 44.0
	# R93：R68 加的「村莊」分頁沒進這份清單，字級被通用放大到 30px 以上，整排分頁變高變寬，
	# 直向時第四顆超出畫面、橫向時蓋住設定清單頂端。四顆分頁一律同字級、同高度。
	for control in [pause_settings_tab_button, pause_achievements_tab_button, pause_run_tab_button, pause_village_tab_button]:
		var tab := control as Button
		if tab == null:
			continue
		tab.add_theme_font_size_override("font_size", int(round(float(20 if mobile else 15) * ui_multiplier)))
		tab.custom_minimum_size.y = 50.0 if mobile else 44.0


# R93：觸控放大與上面的字級調整都在排版之後才套用，分頁列的實際高度可能比排版時的估計高。
# 這裡用量到的高度把捲動區往下推，避免分頁壓住設定清單；手機橫向寬度夠時設定勾選改三欄，
# 讓「介面大小」滑桿不必捲動就看得到。
func _settle_pause_layout(mobile: bool, portrait: bool) -> void:
	if pause_tab_bar == null or pause_scroll == null or pause_overlay == null:
		return
	# 標題「暫停」原本被通用放大到 33～43px，比排給它的 26～34px 高，下半被分頁壓住；字級固定回排版值，
	# 分頁列再放在標題實際下緣之下。
	if pause_title_label != null:
		var compact_land := mobile and not portrait and pause_overlay.size.y < 420.0
		pause_title_label.add_theme_font_size_override("font_size", 18 if compact_land else (22 if mobile else 24))
		var title_bottom := pause_title_label.position.y + pause_title_label.get_combined_minimum_size().y
		if pause_tab_bar.position.y < title_bottom + 2.0:
			pause_tab_bar.position.y = title_bottom + 2.0
	var tab_h := pause_tab_bar.get_combined_minimum_size().y
	if pause_tab_bar.size.y < tab_h:
		pause_tab_bar.size.y = tab_h
	var scroll_end := pause_scroll.position.y + pause_scroll.size.y
	var scroll_top := maxf(pause_scroll.position.y, pause_tab_bar.position.y + tab_h + 6.0)
	if scroll_top > pause_scroll.position.y:
		pause_scroll.position.y = scroll_top
		pause_scroll.size.y = maxf(1.0, scroll_end - scroll_top)
	# R93.2：「繼續／撤退」被通用倍率撐到 76px 高，超出暫停框下緣；鎖回排版高度並貼齊框底，
	# 捲動區的下緣留在按鈕上方。捲動區寬度也再設一次（前面的欄數調整後，最小寬度才縮得回來）。
	if pause_resume_button != null and pause_menu_button != null and _pause_button_height > 0.0:
		var button_h := _pause_button_height
		for button in [pause_resume_button, pause_menu_button]:
			# 字級也鎖回來：通用倍率把字放大到 35px，按鈕最小高度跟著變成 74px。
			(button as Control).add_theme_font_size_override("font_size", roundi((18.0 if mobile else 16.0) * _ui_scale_multiplier()))
			(button as Control).custom_minimum_size.y = _pause_button_height
			# 介面大小調到最大時字本身比排版高度高，照實際最小高度貼齊框底。
			button_h = maxf(button_h, (button as Control).get_combined_minimum_size().y)
		var button_y := pause_overlay.size.y - button_h - _pause_button_bottom_pad
		for button in [pause_resume_button, pause_menu_button]:
			(button as Control).size.y = button_h
			(button as Control).position.y = button_y
		var scroll_limit := button_y - 8.0
		if pause_scroll.position.y + pause_scroll.size.y > scroll_limit:
			pause_scroll.size.y = maxf(1.0, scroll_limit - pause_scroll.position.y)
	if _pause_scroll_width > 0.0:
		pause_scroll.size.x = _pause_scroll_width
	call_deferred("_fit_pause_texts")
	# R94：手機橫拿時「複製種子／重看教學」併進勾選格（原本在最後一排，被「繼續／撤退」切掉一半，截圖橫 003），
	# 少一整排，設定頁不用捲就看得到全部；直拿與桌機照舊排在最後一排。
	_place_pause_tools(mobile and not portrait)
	# R94.1：搬過「介面大小」那一列後，捲動區寬度再設一次（直拿也是）。
	if _pause_scroll_width > 0.0:
		pause_scroll.size.x = _pause_scroll_width
	if pause_settings_toggle_grid == null or not mobile or portrait:
		return
	var widest := 0.0
	var shown := 0
	for child in pause_settings_toggle_grid.get_children():
		if child is Control and (child as Control).visible:
			widest = maxf(widest, (child as Control).get_combined_minimum_size().x)
			shown += 1
	var gap := float(pause_settings_toggle_grid.get_theme_constant("h_separation"))
	var room := pause_content.custom_minimum_size.x if pause_content != null else pause_scroll.size.x
	if shown > 4 and widest * 3.0 + gap * 2.0 <= room:
		pause_settings_toggle_grid.columns = 3
		# R94：放得下就排四欄，少一排，設定頁不用捲就看得到全部按鈕。
		if shown > 6 and widest * 4.0 + gap * 3.0 <= room:
			pause_settings_toggle_grid.columns = 4
		if _pause_scroll_width > 0.0:
			pause_scroll.size.x = _pause_scroll_width
	# 勾選格排到第三排時（之後再加設定項），「介面大小」標題先收起，滑桿照樣在；直拿與桌機不變。
	if pause_ui_scale_label != null:
		var rows := ceili(float(shown) / float(maxi(1, pause_settings_toggle_grid.columns)))
		pause_ui_scale_label.visible = rows <= 2


# R94：手機橫拿時把「複製種子／重看教學」放進勾選格最後兩格；其他版面放回原本那一排。
# R94.1：橫拿時「介面大小」標題、滑桿、「手機震動」排成同一列（原本「手機震動」在設定頁最後一列，被「繼續／撤退」
# 切掉一半，截圖橫 033；放進勾選格會多一排，667×375 放不下）。其他版面放回原本的位置（標題、滑桿各一列，
# 「手機震動」在最後一列）。
func _place_pause_haptics(landscape: bool) -> void:
	if pause_haptics_check == null or not is_instance_valid(pause_haptics_check) or pause_settings_page == null or pause_ui_scale_slider == null or pause_ui_scale_label == null:
		return
	if pause_scale_row == null:
		pause_scale_row = HBoxContainer.new()
		pause_scale_row.name = "PauseScaleRow"
		pause_scale_row.add_theme_constant_override("separation", 12)
		pause_scale_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pause_settings_page.add_child(pause_scale_row)
		pause_settings_page.move_child(pause_scale_row, pause_ui_scale_label.get_index())
	# 先收起那一列再搬：搬的過程中那一列的最小寬度會把捲動區撐寬，之後也不會縮回來。
	if not landscape:
		pause_scale_row.visible = false
	for control in [pause_ui_scale_label, pause_ui_scale_slider]:
		var target: Node = pause_scale_row if landscape else pause_settings_page
		if (control as Node).get_parent() != target:
			(control as Node).get_parent().remove_child(control)
			target.add_child(control)
			if landscape:
				target.move_child(control, pause_scale_row.get_child_count() - 1)
			else:
				pause_settings_page.move_child(control, pause_scale_row.get_index())
	if landscape:
		pause_scale_row.move_child(pause_ui_scale_label, 0)
		pause_scale_row.move_child(pause_ui_scale_slider, 1)
		pause_ui_scale_slider.custom_minimum_size.x = minf(pause_ui_scale_slider.custom_minimum_size.x, 160.0)
	pause_ui_scale_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var check_parent: Node = pause_scale_row if landscape else pause_settings_page
	if pause_haptics_check.get_parent() != check_parent:
		pause_haptics_check.get_parent().remove_child(pause_haptics_check)
		check_parent.add_child(pause_haptics_check)
	check_parent.move_child(pause_haptics_check, check_parent.get_child_count() - 1)
	pause_haptics_check.size_flags_horizontal = Control.SIZE_SHRINK_END if landscape else Control.SIZE_FILL
	pause_scale_row.visible = landscape

func _place_pause_tools(in_grid: bool) -> void:
	if pause_tool_row == null or pause_settings_toggle_grid == null:
		return
	_place_pause_haptics(in_grid)
	for button in [pause_seed_button, pause_guide_button]:
		if button == null or not is_instance_valid(button):
			continue
		var target: Node = pause_settings_toggle_grid if in_grid else pause_tool_row
		if button.get_parent() != target:
			button.get_parent().remove_child(button)
			target.add_child(button)
		elif in_grid:
			target.move_child(button, target.get_child_count() - 1)
	pause_tool_row.visible = not in_grid
	if not in_grid and pause_ui_scale_label != null:
		pause_ui_scale_label.visible = true


## R93.2：暫停框排好後（容器在這一格結尾才排完），字級不小於 12px、放不下的字縮小或換行；
## 窄手機（360、344 寬）的四顆分頁原本只剩一個字。
func _fit_pause_texts() -> void:
	if pause_overlay == null or not pause_overlay.visible or not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree() and pause_overlay != null and pause_overlay.visible:
		TEXT_FIT.fit_tree(pause_overlay)


## R93.2：暫停框排版前，把會跟著上一次框寬變大的最小寬度歸零（高度保留）。
func _reset_pause_minimum_widths() -> void:
	if pause_content != null:
		pause_content.custom_minimum_size = Vector2.ZERO
	# 橫向時設定勾選可能排成三欄，先收成一欄，捲動區才縮得回去；之後照這次的寬度再決定欄數。
	if pause_settings_toggle_grid != null:
		pause_settings_toggle_grid.columns = 1
	for button in [pause_resume_button, pause_menu_button]:
		if button != null and is_instance_valid(button):
			(button as Control).custom_minimum_size.x = 0.0
	if pause_achievements_grid != null:
		for child in pause_achievements_grid.get_children():
			if child is Control:
				(child as Control).custom_minimum_size.x = 0.0
	if pause_ui_scale_slider != null:
		pause_ui_scale_slider.custom_minimum_size.x = 0.0
	if pause_joystick_size_slider != null:
		pause_joystick_size_slider.custom_minimum_size.x = 0.0


func _layout_pause_achievement_grid(content_width: float, mobile: bool) -> void:
	if pause_achievements_grid == null:
		return
	var columns: int = 4 if content_width >= 430.0 else 3 if content_width >= 310.0 else 2
	pause_achievements_grid.columns = columns
	var gap: float = 8.0
	var badge_width: float = max(86.0, floor((content_width - gap * float(columns - 1)) / float(columns)))
	var badge_height: float = 70.0 if mobile else 62.0
	for child in pause_achievements_grid.get_children():
		if child is Button:
			(child as Button).custom_minimum_size = Vector2(badge_width, badge_height)


func _apply_quick_button_style(button: Button, active: bool) -> void:
	if button == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.09, 0.12, 0.82) if active else Color(0.035, 0.055, 0.07, 0.76)
	normal.border_color = Color(0.48, 0.95, 1.0, 0.86) if active else Color(0.28, 0.39, 0.45, 0.78)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.07, 0.17, 0.21, 0.94)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.01, 0.045, 0.06, 0.96)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", Color(0.86, 0.98, 1.0, 1.0) if active else Color(0.56, 0.65, 0.7, 1.0))


func _ui_scale_multiplier() -> float:
	if PlayerSettings != null and PlayerSettings.has_method("get_ui_scale_multiplier"):
		return float(PlayerSettings.get_ui_scale_multiplier())
	return 1.0


func _apply_accessibility_palette() -> void:
	var high_contrast := PlayerSettings != null and bool(PlayerSettings.get("high_contrast_enabled"))
	var panel_alpha := 0.94 if high_contrast else 0.78
	for panel_control in [hud_panel, score_panel, pause_overlay, toast_panel]:
		var panel := panel_control as Panel
		if panel == null:
			continue
		panel.modulate = Color(1.0, 1.0, 1.0, panel_alpha)
	var labels: Array = [
		hp_label, level_label, theme_label, time_label, score_label,
		pause_title_label, pause_volume_label, pause_joystick_size_label,
		pause_ui_scale_label, pause_run_stats_label, toast_label
	]
	for control in labels:
		var label := control as Label
		if label == null:
			continue
		if high_contrast:
			label.add_theme_color_override("font_color", Color.WHITE)
			label.add_theme_color_override("font_outline_color", Color.BLACK)
			label.add_theme_constant_override("outline_size", 3)
		else:
			label.remove_theme_constant_override("outline_size")


func _make_achievement_badge(row: Dictionary) -> Button:
	var unlocked := bool(row.get("unlocked", false))
	var button := Button.new()
	button.text = "%s\n%s" % ["✓" if unlocked else "鎖", str(row.get("name", ""))]
	button.tooltip_text = str(row.get("description", ""))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(98.0, 62.0)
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
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color(0.9, 1.0, 0.92, 1.0) if unlocked else Color(0.5, 0.56, 0.62, 1.0))
	button.add_theme_font_size_override("font_size", 13)


func _on_achievement_badge_pressed(row: Dictionary) -> void:
	if pause_achievement_dialog == null:
		return
	var status := "已解鎖" if bool(row.get("unlocked", false)) else "未解鎖"
	pause_achievement_dialog.title = "%s  %s" % [status, str(row.get("name", ""))]
	pause_achievement_dialog.dialog_text = str(row.get("description", ""))
	var viewport_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var dialog_size := Vector2i(
		int(min(360.0, max(220.0, viewport_size.x - 24.0))),
		int(min(180.0, max(132.0, viewport_size.y - 24.0)))
	)
	pause_achievement_dialog.get_ok_button().custom_minimum_size.y = maxf(44.0, MOBILE_TUNING.touch_target(viewport_size))
	pause_achievement_dialog.popup_centered(dialog_size)


func _on_quick_joystick_size_pressed() -> void:
	if PlayerSettings == null:
		return
	var next_index := (int(PlayerSettings.get("joystick_size_index")) + 1) % 3
	_on_joystick_size_slider_changed(float(next_index))
	_sync_settings_controls()


func _refresh_quick_control_labels() -> void:
	if quick_mute_button != null and AudioManager != null:
		var muted := bool(AudioManager.get("muted"))
		quick_mute_button.text = "M!" if muted else "M"
		quick_mute_button.button_pressed = muted
		_apply_quick_button_style(quick_mute_button, not muted)
	if quick_screen_shake_button != null and PlayerSettings != null:
		var shake_enabled := bool(PlayerSettings.get("screen_shake_enabled"))
		quick_screen_shake_button.text = "S" if shake_enabled else "S!"
		quick_screen_shake_button.button_pressed = shake_enabled
		_apply_quick_button_style(quick_screen_shake_button, shake_enabled)
	if quick_joystick_size_button != null and PlayerSettings != null:
		quick_joystick_size_button.text = "J%d" % (int(PlayerSettings.get("joystick_size_index")) + 1)
		_apply_quick_button_style(quick_joystick_size_button, true)


func _should_show_touch_controls() -> bool:
	var forced := force_touch_controls_visible
	if PlayerSettings != null:
		forced = forced or bool(PlayerSettings.get("force_joystick_visible"))
	return MOBILE_TUNING.should_show_virtual_joystick(get_viewport().get_visible_rect().size, forced)


func set_touch_controls_forced_visible(value: bool) -> void:
	force_touch_controls_visible = value
	_apply_responsive_layout()


func _on_stats_changed(stats: Dictionary) -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	_publish_runtime_probe(stats)
	if is_instance_valid(equipment_panel):
		equipment_panel.update_from_stats(stats)
	var hp := int(ceil(float(stats.get("hp", 0.0))))
	var max_hp := int(ceil(float(stats.get("max_hp", 0.0))))
	var current_level := int(stats.get("level", 1))
	var xp := int(stats.get("xp", 0))
	var xp_required: int = max(1, int(stats.get("xp_required", 1)))

	hp_label.text = "HP %d/%d" % [hp, max_hp]
	if is_instance_valid(hp_bar):
		hp_bar.value = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	low_hp_ratio = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0) if max_hp > 0 else 1.0
	_refresh_low_hp_warning()
	last_level_value = current_level
	last_xp_value = xp
	last_xp_required_value = xp_required
	var layout_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	_refresh_primary_stat_labels(MOBILE_TUNING.use_mobile_ui(layout_size) and layout_size.x >= layout_size.y)
	xp_bar.value = clamp(float(xp) / float(xp_required), 0.0, 1.0)
	var theme_name := str(stats.get("run_theme_name", ""))
	var bond_names: PackedStringArray = stats.get("active_bond_names", PackedStringArray())
	if theme_label != null:
		var special_banner := GameManager.get_special_mode_banner_text() if GameManager != null and GameManager.has_method("get_special_mode_banner_text") else ""
		var bond_text := "　羈絆 %d/4　%s" % [bond_names.size(), " · ".join(bond_names)] if not bond_names.is_empty() else "　羈絆 0/4"
		var base_theme := ("【%s】" % special_banner) if special_banner != "" else ("地圖：%s" % theme_name if theme_name != "" else "")
		theme_label.text = base_theme + bond_text + _formation_status_text().replace("\n", "　")
		theme_label.visible = not MOBILE_TUNING.use_mobile_ui(get_viewport().get_visible_rect().size)
	var clock := GameManager.format_time(float(stats.get("elapsed_time", 0.0)))
	var time_text := ("波%d %s" % [int(stats.get("endless_wave", 1)), clock]) if str(stats.get("run_mode", "campaign")) == "endless" else clock
	if GameManager != null and str(GameManager.special_mode) == "dungeon":
		time_text = "地宮%dF %s" % [int(GameManager.dungeon_floor), clock]
	elif GameManager != null and str(GameManager.special_mode) == "bonus":
		time_text = "金庫 %s" % clock
	elif GameManager != null and str(GameManager.special_mode) == "world_boss":
		time_text = "世界王 %s" % clock
	elif GameManager != null and str(GameManager.special_mode) == "spire":
		time_text = "高塔%dF %s" % [int(GameManager.spire_floor), clock]
	elif GameManager != null and str(GameManager.special_mode) == "pvp":
		time_text = "PvP %s" % clock
	elif GameManager != null and str(GameManager.special_mode) == "story":
		var sch := preload("res://scripts/services/story_campaign_catalog.gd").chapter_by_id(str(GameManager.story_chapter_id))
		time_text = "主線 %d/%d" % [mini(int(stats.get("kills", 0)), int(sch.target_kills)), int(sch.target_kills)]
	elif GameManager != null and str(GameManager.special_mode) == "elemental":
		var edef := preload("res://scripts/services/elemental_stage_catalog.gd").stage_by_id(str(GameManager.elemental_stage_id))
		time_text = "試煉 %d/%d" % [mini(int(stats.get("kills", 0)), int(edef.target_kills)), int(edef.target_kills)]
	elif GameManager != null and str(GameManager.special_mode) == "boss_rush":
		var bdef := preload("res://scripts/services/boss_rush_catalog.gd").tier_by_id(str(GameManager.boss_rush_id))
		time_text = "連戰 %d/%d" % [mini(int(stats.get("kills", 0)), int(bdef.target_kills)), int(bdef.target_kills)]
	_set_time_text(time_text)
	var mobile := MOBILE_TUNING.use_mobile_ui(get_viewport().get_visible_rect().size)
	var kills := int(stats.get("kills", 0))
	var gold := int(stats.get("gold", 0))
	var echo_shards := int(stats.get("echo_shards", 0))
	var squad_count: int = GameManager.squad_manager.get_member_count() if is_instance_valid(GameManager.squad_manager) else 1
	score_label.text = ("K%d" % kills if layout_size.y > layout_size.x else "擊殺 %d　金 %d　隊 %d" % [kills, gold, squad_count]) if mobile else "擊殺 %d   金幣 %d   殘響 %d" % [
		kills,
		gold,
		echo_shards
	]
	if pause_run_stats_label != null:
		var pause_bond_text := "\n羈絆 %d/4：%s" % [bond_names.size(), " · ".join(bond_names)] if not bond_names.is_empty() else "\n羈絆 0/4"
		pause_run_stats_label.text = "本局：擊殺 %d   金幣 %d   殘響 %d%s%s" % [kills, gold, echo_shards, pause_bond_text, _formation_status_text()]
		if is_instance_valid(GameManager.tactical_director):
			pause_run_stats_label.text = GameManager.tactical_director.progress_text() + "\n\n" + pause_run_stats_label.text
		if is_instance_valid(phone_equipment_button):
			phone_equipment_button.text = "裝備+" if int(stats.get("equipment_pending", 0)) > 0 else "裝備"
	_on_pause_changed(bool(stats.get("manual_pause_visible", bool(stats.get("manual_paused", false)))))
	_refresh_r33_labels()


func _publish_runtime_probe(stats: Dictionary) -> void:
	WEB_REACHABILITY_PROBE.runtime(self, stats)


func _refresh_primary_stat_labels(compact_landscape: bool) -> void:
	if level_label != null:
		level_label.text = "等級 %d" % last_level_value if compact_landscape else "等級 %d   經驗 %d/%d" % [last_level_value, last_xp_value, last_xp_required_value]
	if xp_readout_label != null:
		xp_readout_label.text = "經驗 %d/%d" % [last_xp_value, last_xp_required_value]


func _on_pause_changed(is_paused: bool) -> void:
	if is_instance_valid(GameManager.tactical_director) and is_instance_valid(GameManager.tactical_director.relay.marker_label):
		if is_paused:
			GameManager.tactical_director.relay.marker_label.hide()
			if is_instance_valid(tactical_hint) and BATTLE_LAYOUT.compact_battle(get_viewport().get_visible_rect().size):
				tactical_hint.hide()
		else:
			_refresh_objective_marker()
	if get_tree().paused or is_paused:
		_reset_touch_input()
	if pause_overlay != null:
		pause_overlay.visible = is_paused
	if version_label != null:
		version_label.visible = version_label_allowed and is_paused
	if is_instance_valid(pause_backdrop):
		pause_backdrop.visible = is_paused
	for control in [hud_panel, score_panel, hp_icon, hp_label, level_label, xp_bar, time_label, score_label]:
		control.visible = not is_paused
	if is_instance_valid(hp_bar):
		hp_bar.visible = not is_paused
	if is_paused:
		toast_panel.visible = false
	if pause_button != null:
		pause_button.text = "繼續" if is_paused else "暫停"
		pause_button.visible = not is_paused
		pause_button.disabled = is_paused
	if quick_controls != null:
		quick_controls.visible = false
		quick_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_paused else Control.MOUSE_FILTER_PASS
	if is_paused:
		_sync_audio_controls()
		_sync_settings_controls()
		_refresh_achievement_list()
		_show_pause_tab(pause_active_tab)
		reset_meta_confirm_pending = false
		if pause_reset_meta_button != null:
			pause_reset_meta_button.text = "重置殘響"
	# R93.2：暫停中轉方向時，排版把右上三顆捷徑鍵跟著暫停鈕藏起來；按「繼續」後重排一次才會回來。
	# 打開暫停時也重排，讓暫停框照目前的畫面大小排。只在暫停狀態真的改變時排（這個通知會重複送來）。
	if is_paused != _pause_layout_state:
		_pause_layout_state = is_paused
		call_deferred("_apply_responsive_layout")
	call_deferred("_publish_reachability_probe")


func _on_pause_changed_legacy_unused(is_paused: bool) -> void:
	pause_overlay.visible = is_paused
	pause_button.text = "繼續" if is_paused else "暫停"
	if is_paused:
		_sync_audio_controls()
		_sync_settings_controls()
		_refresh_achievement_list()
		reset_meta_confirm_pending = false
		if pause_reset_meta_button != null:
			pause_reset_meta_button.text = "重置殘響"


func _on_pause_button_pressed() -> void:
	GameManager.toggle_pause()


func _on_resume_button_pressed() -> void:
	phone_equipment_open = false
	_layout_equipment_panel()
	retreat_confirm_armed = false
	if pause_menu_button != null:
		pause_menu_button.text = "撤退"
	GameManager.set_manual_pause(false)


func _on_pause_menu_pressed() -> void:
	if retreat_pending:
		return
	if not retreat_confirm_armed:
		# Retreat needs a second explicit press so a mis-tap never discards the run.
		retreat_confirm_armed = true
		if pause_menu_button != null:
			pause_menu_button.text = "再按一次確認撤退"
		return
	retreat_pending = true
	pause_menu_button.disabled = true
	_reset_touch_input()
	GameManager.clear_time_scale_owners()
	if is_instance_valid(GameManager.arena):
		GameManager.arena.call_deferred("_on_main_menu_requested")


func _on_virtual_joystick_changed(direction: Vector2) -> void:
	GameManager.set_touch_move_vector(direction)


func _on_audio_prompt_pressed() -> void:
	if AudioManager != null and AudioManager.has_method("unlock_audio"):
		AudioManager.unlock_audio()
	_refresh_audio_prompt()


func _on_active_ability_pressed() -> void:
	var active_player := GameManager.player
	if active_player != null and is_instance_valid(active_player) and active_player.has_method("try_cast_active_ability"):
		active_player.try_cast_active_ability()


func _apply_active_ability_glass_style(phone: bool = false) -> void:
	if active_ability_button == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.09, 0.14, 0.30 if phone else 0.72)
	normal.border_color = Color(0.42, 0.9, 1.0, 0.9)
	normal.set_border_width_all(2 if phone else 3)
	normal.set_corner_radius_all(46)
	normal.shadow_color = Color(0.12, 0.78, 1.0, 0.3)
	normal.shadow_size = 2 if phone else 9
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.06, 0.18, 0.24, 0.86)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.02, 0.055, 0.09, 0.94)
	pressed.border_color = Color(0.78, 1.0, 1.0, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.02, 0.045, 0.07, 0.54)
	disabled.border_color = Color(0.3, 0.55, 0.64, 0.55)
	active_ability_button.add_theme_stylebox_override("normal", normal)
	active_ability_button.add_theme_stylebox_override("hover", hover)
	active_ability_button.add_theme_stylebox_override("pressed", pressed)
	active_ability_button.add_theme_stylebox_override("disabled", disabled)
	active_ability_button.add_theme_color_override("font_color", Color(0.86, 0.98, 1.0))
	active_ability_button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _on_active_ability_button_down() -> void:
	if get_tree().paused or not GameManager.game_running:
		return
	var actor := GameManager.player
	if is_instance_valid(actor):
		if actor.has_method("set_active_ability_held"):
			actor.set_active_ability_held(true)
		actor.try_cast_active_ability()
	_animate_active_ability_press(Vector2.ONE * 0.9, 0.055)


func _on_active_ability_button_up() -> void:
	var actor := GameManager.player
	if is_instance_valid(actor) and actor.has_method("set_active_ability_held"):
		actor.set_active_ability_held(false)
	_animate_active_ability_press(Vector2.ONE, 0.1)


func _animate_active_ability_press(target_scale: Vector2, duration: float) -> void:
	for control in [active_ability_button, active_ability_cooldown, active_ability_cooldown_ring, active_ability_label]:
		if control == null:
			continue
		control.pivot_offset = control.size * 0.5
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(control, "scale", target_scale, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_active_ability_button() -> void:
	if active_ability_button == null or not is_inside_tree() or get_viewport() == null:
		return
	var active_player := GameManager.player
	var layout := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var touch := _should_show_touch_controls()
	var phone := MOBILE_TUNING.use_mobile_ui(layout)
	var blocked := get_tree().paused or not GameManager.game_running
	virtual_joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE if blocked else Control.MOUSE_FILTER_STOP
	# R94.3：第一次提示卡讓戰鬥暫停時按鈕照樣顯示（卡片講的搖桿、旋斬就在畫面上），只是點了不會動。
	var hidden := hidden_by_pause() or not GameManager.game_running
	var signature: Array = [layout, touch, GameManager.game_running, GameManager.auto_battle_enabled,
		virtual_joystick.position if virtual_joystick != null else Vector2.ZERO,
		equipment_panel.position if is_instance_valid(equipment_panel) else Vector2.ZERO,
		active_ability_button.position, active_ability_button.size, blocked, hidden]
	var update_layout := signature != ability_layout_signature
	if update_layout:
		ability_layout_signature = signature
		ability_layout_updates += 1
	if summon_button != null and update_layout:
		summon_button.visible = GameManager.game_running and not hidden
		summon_button.add_theme_font_size_override("font_size", 14)
		auto_button.visible = GameManager.game_running and not hidden and (not phone or not touch)
		auto_button.add_theme_font_size_override("font_size", 14)
		auto_button.text = "自動戰鬥：開" if GameManager.auto_battle_enabled else "自動戰鬥：關"
		var button_height := maxf(56.0, MOBILE_TUNING.touch_target(layout)) if touch else 40.0
		var row_y := layout.y - 122.0
		if touch and virtual_joystick != null:
			var reserved_top := virtual_joystick.position.y
			if layout.y > layout.x and is_instance_valid(equipment_panel):
				reserved_top = minf(reserved_top, equipment_panel.position.y)
			row_y = reserved_top - button_height - 12.0
		summon_button.position = Vector2(12.0 if touch else 20.0, row_y)
		summon_button.size = Vector2(136.0 if touch else 224.0, button_height)
		# A horizontal row clears both the actual joystick heat zone and the
		# minimum 56px touch height enforced by the general mobile UI pass.
		var auto_x := layout.x - 148.0 if layout.y > layout.x else 156.0
		if not touch:
			# Desktop: the auto button now shows in battle, so it sits right of the
			# wide summon button instead of on top of it.
			auto_x = summon_button.position.x + summon_button.size.x + 8.0
		auto_button.position = Vector2(auto_x, row_y)
		auto_button.size = Vector2(136.0, button_height)
		phone_equipment_button.visible = phone and GameManager.game_running and not hidden
		if phone:
			var bottom := MOBILE_TUNING.safe_bottom_padding(layout) + (24.0 if layout.y > layout.x else 18.0)
			var utilities_x := virtual_joystick.position.x + virtual_joystick.size.x + 8
			var utilities_y := layout.y - bottom - 44
			if utilities_x + 116 > active_ability_button.position.x - 8:
				utilities_x = layout.x - 128
				utilities_y = active_ability_button.position.y - 52
			summon_button.custom_minimum_size = Vector2(64,44)
			summon_button.size = Vector2(64,44)
			summon_button.position = Vector2(utilities_x,utilities_y)
			summon_button.add_theme_font_size_override("font_size",14)
			phone_equipment_button.size = Vector2(44,44)
			phone_equipment_button.position = Vector2(utilities_x + 72,utilities_y)
			if shortcut_menu_button != null:
				shortcut_menu_button.custom_minimum_size = Vector2(64, 44)
				shortcut_menu_button.size = Vector2(64, 44)
				shortcut_menu_button.add_theme_font_size_override("font_size", 14)
				shortcut_menu_button.position = Vector2(utilities_x + 124, utilities_y)
				_layout_battle_shortcuts(layout)
		_layout_formation_button(layout, touch, phone, hidden, row_y, button_height)
		pause_auto_button.text = auto_button.text
	_refresh_formation_button(phone)
	var channel: Dictionary = active_player.get_channel_debug_state() if is_instance_valid(active_player) and active_player.has_method("get_channel_debug_state") else {}
	if energy_panel != null:
		energy_panel.visible = not touch and not channel.is_empty() and GameManager.game_running and not GameManager.is_system_pause_active()
		if update_layout:
			energy_panel.position = Vector2(20, layout.y - 68)
			energy_panel.size = Vector2(224, 44)
		energy_bar.value = float(channel.get("energy_ratio", 1.0)) * 100.0
		energy_label.text = "放開空白鍵回能" if bool(channel.get("exhausted", false)) else "旋斬能量 %d／%d" % [roundi(float(channel.get("energy", 120.0))), roundi(float(channel.get("energy_max", 120.0)))]
	var visible_for_player := touch and active_player != null and is_instance_valid(active_player) and active_player.has_method("get_active_ability_cooldown_remaining")
	active_ability_button.visible = visible_for_player
	if dash_button != null:
		dash_button.visible = visible_for_player and GameManager.game_running and not hidden
		# R93.2：手機通用倍率（apply_control_tree）在別的版面更新時又把字放大，「衝刺」被裁成只剩「衝」。
		# 字級與大小每次都鎖回來，不只在重排版面那一次。
		if dash_button.get_theme_font_size("font_size") != DASH_FONT_SIZE:
			dash_button.add_theme_font_size_override("font_size", DASH_FONT_SIZE)
		if visible_for_player and dash_button.custom_minimum_size != DASH_BUTTON_SIZE:
			dash_button.custom_minimum_size = DASH_BUTTON_SIZE
			dash_button.size = DASH_BUTTON_SIZE
		if update_layout:
			# 其他按鈕（戰報、旋斬說明字等）可能在同一輪稍後才排好，接下來幾格再擺一次衝刺鈕。
			_dash_place_frames = 3
		if visible_for_player and _dash_place_frames > 0:
			_dash_place_frames -= 1
			# R93：R78 把衝刺鈕放在技能鈕正上方，剛好和陣形鈕同一格而互相壓住，觸控放大後還變成 76px 高、
			# 「衝刺」字放大到 27px 被裁。改放在陣形鈕左側同一列（沒有陣形鈕時放技能鈕左側），字級固定 16。
			dash_button.add_theme_font_size_override("font_size", DASH_FONT_SIZE)
			dash_button.custom_minimum_size = DASH_BUTTON_SIZE
			dash_button.size = DASH_BUTTON_SIZE
			_place_dash_button(layout, phone)
		if visible_for_player and active_player.has_method("get_dash_cooldown_remaining"):
			var dcd: float = float(active_player.get_dash_cooldown_remaining())
			dash_button.disabled = get_tree().paused or dcd > 0.05
			dash_button.text = "%.1f" % dcd if dcd > 0.05 else "衝刺"
	if active_ability_cooldown != null:
		active_ability_cooldown.visible = visible_for_player
	if active_ability_cooldown_ring != null:
		active_ability_cooldown_ring.visible = visible_for_player
	if active_ability_label != null:
		# Touch tree scaling targets buttons; this separate caption keeps its
		# measured size and fits below the circle instead of obscuring the skill.
		if update_layout:
			active_ability_label.add_theme_font_size_override("font_size", 13)
			active_ability_label.position = Vector2(clampf(active_ability_button.position.x - 16, 4.0, layout.x - 112.0), minf(active_ability_button.position.y + active_ability_button.size.y + 3.0, layout.y - 21.0))
			active_ability_label.size = Vector2(112, 18)
			active_ability_label.clip_text = true
		active_ability_label.visible = visible_for_player and (not phone or bool(channel.get("held", false)))
		if phone and update_layout:
			active_ability_label.position = active_ability_button.position + Vector2(0, active_ability_button.size.y - 17)
			active_ability_label.size = Vector2(active_ability_button.size.x,14)
			active_ability_label.add_theme_font_size_override("font_size",10)
	if not visible_for_player:
		return
	var remaining: float = float(active_player.get_active_ability_cooldown_remaining())
	var duration: float = max(0.001, float(active_player.get_active_ability_cooldown_duration()))
	var ratio: float = clamp(remaining / duration, 0.0, 1.0)
	var channel_available := not channel.is_empty()
	active_ability_button.disabled = get_tree().paused or not GameManager.game_running or (remaining > 0.01 and not channel_available)
	active_ability_button.text = "旋斬"
	if channel_available and (bool(channel.get("held", false)) or bool(channel.get("active", false))):
		ratio = 1.0 - float(channel.get("energy_ratio", 1.0))
	if active_ability_cooldown != null:
		active_ability_cooldown.value = ratio
		active_ability_cooldown.modulate = Color(1.0, 1.0, 1.0, 0.30 if ratio > 0.0 else 0.0)
	if active_ability_cooldown_ring != null and active_ability_cooldown_ring.has_method("set_cooldown_ratio"):
		active_ability_cooldown_ring.call("set_cooldown_ratio", ratio)
	if active_ability_label != null:
		active_ability_label.text = ("放開回能" if bool(channel.get("exhausted", false)) else "能量 %d%%" % roundi(float(channel.get("energy_ratio", 1.0)) * 100.0) if bool(channel.get("held", false)) else "按住旋斬") if channel_available else ("%.1f" % remaining if remaining > 0.05 else "")


func _open_summon_shop() -> void:
	_reset_touch_input()
	if GameManager.has_method("open_summon_shop"):
		GameManager.open_summon_shop()


func _formation_status_text() -> String:
	var squad: Node = GameManager.squad_manager
	if squad == null or not is_instance_valid(squad) or not squad.has_method("get_formation_definition"):
		return ""
	var text := "
陣形：%s（%s）" % [str(squad.get_formation_name()), str(squad.get_formation_definition().get("summary", ""))]
	var resonance: PackedStringArray = squad.get_active_resonance_texts()
	if not resonance.is_empty():
		text += "
共鳴：" + " · ".join(resonance)
	return text


func _cycle_formation() -> void:
	if formation_long_press:
		formation_long_press = false
		return
	if get_tree().paused or not GameManager.game_running:
		return
	var squad: Node = GameManager.squad_manager
	if squad == null or not is_instance_valid(squad) or not squad.has_method("cycle_formation"):
		return
	if squad.cycle_formation():
		formation_hint_shown = true


func _on_formation_down() -> void:
	formation_press_active = true
	formation_hold_time = 0.0
	formation_long_press = false


func _open_formation_picker() -> void:
	if not is_instance_valid(GameManager.squad_manager) or get_tree().paused:
		return
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	formation_picker.refresh(GameManager.squad_manager)
	formation_picker.reset_size()
	formation_picker.position = Vector2(maxf(8.0, view.x - formation_picker.size.x - 12.0), maxf(138.0 if view.y > view.x else 70.0, view.y - formation_picker.size.y - 8.0))
	toast_panel.visible = false
	formation_picker.show()
	root.move_child(formation_picker, root.get_child_count() - 1)


func _refresh_objective_marker() -> void:
	if is_instance_valid(GameManager.tactical_director) and is_instance_valid(GameManager.tactical_director.relay):
		GameManager.tactical_director.relay._update_label()
		if is_instance_valid(tactical_hint) and BATTLE_LAYOUT.compact_battle(get_viewport().get_visible_rect().size):
			if hidden_by_pause() or (is_instance_valid(formation_picker) and formation_picker.visible):
				tactical_hint.hide()
			elif not tactical_hint.visible:
				_update_tactical_hint()


func _close_formation_picker() -> void:
	formation_press_active = false
	if is_instance_valid(formation_picker):
		formation_picker.hide()


func _select_formation(id: String) -> void:
	if get_tree().paused or not GameManager.game_running:
		_close_formation_picker()
		return
	if is_instance_valid(GameManager.squad_manager) and GameManager.squad_manager.set_formation(id):
		formation_hint_shown = true
		_close_formation_picker()


func _update_tactical_hint() -> void:
	if not is_instance_valid(tactical_hint):
		return
	tactical_hint.visible = GameManager.game_running and not hidden_by_pause() and is_instance_valid(GameManager.tactical_director)
	seal_notice_in_bar = false
	if not tactical_hint.visible:
		_point_formation_button(false)
		return
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var compact := BATTLE_LAYOUT.compact_battle(view)
	if compact and is_instance_valid(formation_picker) and formation_picker.visible:
		tactical_hint.hide()
		return
	var squad: Node = GameManager.squad_manager
	var relay: Node = GameManager.tactical_director.relay
	var formation: String = squad.get_formation_definition().short if is_instance_valid(squad) else "楔形"
	if GameManager.run_mode == "endless":
		var rule := GameManager.endless_rule()
		var left := GameManager.ENDLESS_ROTATION.waves_left(GameManager.get_endless_wave())
		tactical_hint.text = GameManager.ENDLESS_ROTATION.top_line(rule, GameManager.endless_rule(1), left) + "\n" + _tide_or(GameManager.ENDLESS_ROTATION.how_line(rule))
	elif is_instance_valid(relay) and not relay.completed:
		# R39: the first line keeps only the long-lived state (formation, seals,
		# catch-up); the fast/slow seconds and heal moved onto the 楔快／圓慢 ground
		# tags beside the answer badges, so the top bar stops reading as a rule sheet.
		# R27: the squad catch-up names itself while it is lifting the members.
		var catch_up := float(GameManager.current_catch_up())
		# R52: says what it does (members' damage) instead of 隊員追擊.
		var catch_up_tag := ("｜隊員傷害 ×%.1f" % catch_up) if catch_up >= 1.05 else ""
		tactical_hint.text = "%s｜封隙 %d/3%s\n%s" % [formation, relay.step, catch_up_tag, _tide_or(relay.next_action())]
		# R94：第一行改成白話目標（最終頭目倒數＋封隙進度），陣形名稱只留在陣形鈕上。
		var objective := objective_line()
		if objective != "":
			# R94.1：直拿手機不接「｜隊員傷害 ×2.4」（接上去會折成第三行，三行目標加預警橫幅蓋住上方將近一半，
			# 體驗試玩手 062、068、096）。
			tactical_hint.text = "%s%s\n%s" % [objective, "" if BATTLE_LAYOUT.novice_hud() or portrait_phone_bar(view) else catch_up_tag, _tide_or(relay.next_action())]
	else:
		tactical_hint.text = "%s｜封隙 3/3\n%s" % [formation, _tide_or(GameManager.tactical_director.current_hint())]
		var done_objective := objective_line()
		if done_objective != "":
			tactical_hint.text = "%s\n%s" % [done_objective, _tide_or(GameManager.tactical_director.current_hint())]
	# R43: on a phone held sideways an urgent notice (預警, 反噬) takes the top
	# bar's first line instead of opening a second banner under it; the second
	# line keeps the stage instruction (潮紋, 花蕾) or next step, and the formation
	# stays on its button. The notice panel then hides as a duplicate of the bar.
	# A notice the bar already says (錯陣反噬 on the second line) is not repeated.
	if merges_urgent_notice(view, MOBILE_TUNING.use_mobile_ui(view), has_urgent_toast()) and not notices_duplicate(tactical_hint.text, toast_current_text):
		if GameManager.run_mode == "endless":
			tactical_hint.text = tactical_hint.text.get_slice("\n", 0) + "\n" + toast_current_text.strip_edges()
		else:
			tactical_hint.text = "%s\n%s" % [toast_current_text.strip_edges(), tactical_hint.text.get_slice("\n", 1)]
	if GameManager.run_mode == "campaign":
		var stage_instruction := _tide_or("")
		var seal_notice := is_seal_warning_text(toast_current_text)
		var progress_line := 0
		# R51: the first-seal lesson keeps the first line for its whole window. A
		# stage action (潮紋, 花蕾, 齒核) or an urgent notice merged into the phone
		# bar takes the second line instead of replacing the lesson.
		var lesson: String = relay.first_seal_lesson() if is_instance_valid(relay) and not relay.completed else ""
		_point_formation_button(lesson != "")
		# R94：第一次封隙的帶領步驟：第一行白話說明，第二行還要站幾秒。
		var guided: bool = is_instance_valid(relay) and not relay.completed and relay.has_method("guide_active") and relay.guide_active()
		if guided:
			tactical_hint.text = "%s\n%s｜封隙 %d/3" % [relay.GUIDE_LINE, relay.guide_second_line(), relay.step]
			progress_line = 1
		elif lesson != "":
			# R53: the lesson's second line says who stands on the seal and how
			# long is left (the 人數牌's numbers), not the wave status: the guard
			# panel and the red frame carry the attack, and the bar did not hold both.
			var second: String = relay.lesson_seal_line()
			if stage_instruction != "":
				second = stage_instruction
			elif has_urgent_toast() and not seal_notice and merges_urgent_notice(view, MOBILE_TUNING.use_mobile_ui(view), true):
				second = toast_current_text.strip_edges()
			seal_notice_in_bar = seal_notice
			# R52: the seal count stays on the bar through the lesson (R51 hid
			# it); the people count is on the seal itself for these 6 s.
			tactical_hint.text = "%s\n%s｜封隙 %d/3" % [lesson, second, relay.step]
			progress_line = 1
		elif stage_instruction != "":
			# The time-limited stage action wins over the seal formations. Keep the
			# ordinary warning in the journal and let its display timer expire.
			if seal_notice:
				seal_notice_in_bar = true
				tactical_hint.text = "%s｜封隙 %d/3\n%s" % [formation, relay.step if is_instance_valid(relay) else 3, stage_instruction]
		elif is_instance_valid(relay) and not relay.completed and (not has_urgent_toast() or seal_notice):
			# R51 (B): on a desktop the seal warning folds into the bar's second line.
			# The first-seal lesson (C) is handled above and keeps the first line.
			if not compact and seal_notice and _merge_seal_warning(relay):
				pass
			elif compact:
				var comparison: String = relay.compare_line()
				if comparison != "":
					seal_notice_in_bar = seal_notice
					var heading: String = relay.pressure.status_text() if relay.pressure.phase == "warning" else "%s｜封隙 %d/3" % [formation, relay.step]
					tactical_hint.text = "%s\n%s" % [heading, comparison]
		# The compact HUD replaces the world marker. Keep its seal number and
		# settled/required count alongside the current task, clear of the field.
		# R52: not during the 6 s lesson: its second line already ends with
		# 封隙 x/3 and the count is on the seal; both did not fit at 12 px.
		if compact and is_instance_valid(relay) and not relay.completed and lesson == "" and not guided:
			var lines := tactical_hint.text.split("\n")
			if lesson == "" and has_urgent_toast() and not seal_notice:
				progress_line = lines.size() - 1 # Keep every line of the notice intact.
			lines[progress_line] += "｜" + str(relay.marker_text())
			tactical_hint.text = "\n".join(lines)
	var mission_rect: Rect2 = _mission_zone(view, MOBILE_TUNING.use_mobile_ui(view))
	BATTLE_LAYOUT.place(tactical_hint, mission_rect)
	# R16: long seal lines shrink to the mission box instead of running under
	# the kill/gold panel beside it.
	var phone_ui := MOBILE_TUNING.use_mobile_ui(view)
	var hint_room := mission_rect.size.x - (34.0 if phone_ui else 40.0)
	# R51 (integration): on a portrait phone the top bar is the narrow row
	# beside the timer (320 wide: 176 px of room). A line that does not fit
	# even at the 10 px floor (the first-seal lesson, 237 px; a warning line
	# with its answers, 247 px) breaks at its last 「，」「・」「｜」 that fits,
	# and the size stays low enough for the bar to end above the 連斬 box.
	var portrait_bar := phone_ui and view.y > view.x
	# R94.2（橫 034：任務列「…封隙上 0 人・需／3」數字單獨掉到下一行）：手機橫拿也照「，・｜」換行，
	# 不交給引擎照字切。
	if phone_ui:
		tactical_hint.text = wrap_bar_text(tactical_hint.text, tactical_hint.get_theme_font("font"), hint_room)
	var hint_size := fitted_hint_size(tactical_hint.text, tactical_hint.get_theme_font("font"), hint_room, 13 if phone_ui else 15)
	if portrait_bar:
		var bar_bottom: float = (BATTLE_LAYOUT.regions(view, true).combo as Rect2).position.y - PORTRAIT_BAR_GAP
		var style := tactical_hint.get_theme_stylebox("normal")
		var room_height := bar_bottom - mission_rect.position.y - (style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM) if style != null else 0.0)
		hint_size = mini(hint_size, bar_size_for_height(tactical_hint.text, tactical_hint.get_theme_font("font"), float(tactical_hint.get_theme_constant("line_spacing")), room_height))
	elif phone_ui:
		var land_style := tactical_hint.get_theme_stylebox("normal")
		var land_height := mission_rect.size.y - (land_style.get_margin(SIDE_TOP) + land_style.get_margin(SIDE_BOTTOM) if land_style != null else 0.0)
		hint_size = mini(hint_size, bar_size_for_height(tactical_hint.text, tactical_hint.get_theme_font("font"), float(tactical_hint.get_theme_constant("line_spacing")), land_height))
	tactical_hint.add_theme_font_size_override("font_size", hint_size)
	# R48: the widest line at the fitted size, for the review probe.
	var widest := 0.0
	for line in tactical_hint.text.split("\n"):
		widest = maxf(widest, tactical_hint.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x)
	mission_fit = {"size": hint_size, "widest": widest, "room": hint_room}


# R94：戰鬥上方的一行白話目標（主線關卡：最終頭目倒數、封隙進度）。
func objective_line() -> String:
	if GameManager.run_mode != "campaign" or not GameManager.has_method("objective_line"):
		return ""
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	# R94.3：很矮的直拿手機也用短的目標（「最終頭目 7:14 後・封隙 1/3」一行），任務列少一行。
	return str(GameManager.objective_line(BATTLE_LAYOUT.compact_battle(view) or BATTLE_LAYOUT.short_portrait(view)))


# R52: while the first-seal lesson is up, a pulsing gold frame sits on the
# formation button the lesson line names (點右下陣形鈕換陣), wherever the
# layout puts it. It never takes input and is gone when the lesson ends.
var lesson_pointer: Panel
var lesson_pointer_time := 0.0

func _point_formation_button(active: bool) -> void:
	var show := active and is_instance_valid(formation_button) and formation_button.is_visible_in_tree() and not get_tree().paused
	if not show:
		if is_instance_valid(lesson_pointer):
			lesson_pointer.visible = false
		return
	if not is_instance_valid(lesson_pointer):
		lesson_pointer = Panel.new()
		lesson_pointer.name = "LessonFormationPointer"
		lesson_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color(1.0, 0.85, 0.42, 0.10)
		frame.border_color = Color("ffd98a")
		frame.set_border_width_all(3)
		frame.set_corner_radius_all(8)
		lesson_pointer.add_theme_stylebox_override("panel", frame)
		root.add_child(lesson_pointer)
	lesson_pointer_time += get_process_delta_time()
	# Both are children of the HUD root, so the button's own rect is in the same space.
	var rect := formation_button.get_rect().grow(6.0)
	lesson_pointer.position = rect.position
	lesson_pointer.size = rect.size
	lesson_pointer.modulate.a = 0.55 + 0.45 * absf(sin(lesson_pointer_time * 4.0))
	lesson_pointer.visible = true
	root.move_child(lesson_pointer, root.get_child_count() - 1)

func lesson_pointer_probe() -> Dictionary:
	if not is_instance_valid(lesson_pointer) or not lesson_pointer.visible:
		return {"visible": false}
	return {"visible": true, "rect": lesson_pointer.get_global_rect(), "button": formation_button.get_global_rect()}


# R44: every visible HUD button and panel is reserved as a label area each
# frame (owner: the HUD root), so ground plates, answer tags and the 第N道
# marker step off them instead of sliding under 楔形 or the 連斬 box.
const FORMATION_RELAY_SCRIPT := preload("res://scripts/services/formation_relay.gd")
const PLATE_BLOCKING_PANELS := ["HUDPanel", "ScorePanel", "CombatReadout", "TacticalHint", "LoopMinimap", "ToastPanel", "TimeLabel"]
const SCORE_RIGHT_INSET := 18.0
var _plate_blocking_buttons: Array[Control] = []
# R48: the top bar's fitted font size and widest line, and the HUD areas the
# ground marks must step off (layout units, by node name), for the review probe.
var mission_fit := {}
var reserved_hud_rects := {}

func _reserve_hud_areas() -> void:
	if not is_instance_valid(root):
		return
	Enemy.hud_owner_id = root.get_instance_id()
	Enemy.clear_label_areas(root)
	reserved_hud_rects.clear()
	if not GameManager.game_running or get_tree().paused:
		return
	if _plate_blocking_buttons.is_empty():
		for node in root.find_children("*", "Button", true, false):
			_plate_blocking_buttons.append(node as Control)
	for button in _plate_blocking_buttons:
		if is_instance_valid(button) and button.is_visible_in_tree():
			Enemy.reserve_label_area(button.get_global_rect(), root)
			var key := str(button.name)
			while reserved_hud_rects.has(key):
				key += "+"
			reserved_hud_rects[key] = button.get_global_rect()
	# R53: the joystick ring is a HUD control too: verdicts, plates and the
	# 人數牌 keep off it (R52 review 23: 楔形正確・無人中招 sat on the ring).
	if is_instance_valid(virtual_joystick) and virtual_joystick.is_visible_in_tree():
		Enemy.reserve_label_area(virtual_joystick.get_global_rect(), root)
		reserved_hud_rects["VirtualJoystick"] = virtual_joystick.get_global_rect()
		CLARITY.keep_clear_begin(virtual_joystick)
		CLARITY.keep_clear(virtual_joystick, virtual_joystick.get_canvas_transform() * virtual_joystick.get_global_rect(), "joystick")
	for panel_name in PLATE_BLOCKING_PANELS:
		var panel := root.find_child(panel_name, true, false) as Control
		if panel != null and panel.is_visible_in_tree():
			var rect := panel.get_global_rect()
			# CombatReadout fills the screen; its 連斬 box is the inner panel.
			var inner = panel.get("panel")
			if inner is Control:
				rect = (inner as Control).get_global_rect()
			# The stage name is drawn under the minimap and runs left of it.
			if panel_name == "LoopMinimap":
				rect = FORMATION_RELAY_SCRIPT.minimap_column(rect)
			Enemy.reserve_label_area(rect, root)
			reserved_hud_rects[panel_name] = rect


# R51: on a desktop the seal warning banner 「重盾正面推進｜預警・快封楔形／慢封圓陣」
# repeated the top bar's second line 「重盾正面推進・預警 2.0 秒・…」 and sat on
# the middle of the field (it hid half of 「刺中 30」). The bar's second line
# takes the two answers instead and the banner stays closed; its display time
# still runs (seal_notice_in_bar), so the line returns to the wave status after.
func seal_warning_folds(text: String, view: Vector2) -> bool:
	if CLARITY.r50_layout or GameManager.run_mode != "campaign" or BATTLE_LAYOUT.compact_battle(view):
		return false
	if not is_seal_warning_text(text) or _tide_or("") != "":
		return false
	var director: Node = GameManager.tactical_director
	return is_instance_valid(director) and is_instance_valid(director.relay) and not director.relay.completed

# 封隙預警的提示：「兩翼包抄｜預警・圓陣最快／散兵也行」（R94.1 白話；舊寫法「快封圓陣／慢封散兵」也認）。
static func is_seal_warning_text(text: String) -> bool:
	return text.contains("｜預警・") and (text.contains("最快") or text.contains("快封"))

func _merge_seal_warning(relay: Node) -> bool:
	if not seal_warning_folds(toast_current_text, MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)):
		return false
	# Only while the second line names this wave ("…・預警 N 秒", also after
	# 「下一道 」 or with the answers for a wrong formation): it then reads
	# status + both answers. Otherwise (a backlash line, a seal not open yet)
	# the banner opens as before, so the warning is never lost.
	var lines := tactical_hint.text.split("\n")
	var attack := toast_current_text.get_slice("｜", 0)
	# R94.1：直拿手機一律收進任務列最後一行（就算那一行是反噬提示：預警本身就寫了哪個陣形最快），
	# 不再另外開一條大橫幅蓋在連斬框下面（體驗試玩手 068、096）。
	var portrait := portrait_phone_bar(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size))
	if lines.size() < 2 or (not lines[1].contains(attack) and not portrait):
		return false
	lines[lines.size() - 1 if portrait else 1] = "%s・%s" % [relay.pressure.status_text(), toast_current_text.get_slice("｜預警・", 1)]
	tactical_hint.text = "\n".join(lines)
	seal_notice_in_bar = true
	return true

# R94.1：直拿手機的任務列（在計時旁邊那一窄條）。
static func portrait_phone_bar(view: Vector2) -> bool:
	return MOBILE_TUNING.use_mobile_ui(view) and view.y > view.x

static func merges_urgent_notice(view: Vector2, phone: bool, urgent: bool) -> bool:
	return phone and view.x > view.y and urgent


# R51: the timer plate follows its text. 「波10 12:34」 keeps TIME_SIDE_PAD
# clear on each side: on a landscape or desktop HUD the plate widens and the
# top bar beside it starts after it; on a portrait phone, where the top bar
# has no width to spare, the wave sits above the clock on a two-line plate as
# tall as the top bar row (the 20 px clock size is kept).
const TIME_SIDE_PAD := 10.0
var _time_layout_key := ""

func _set_time_text(text: String) -> void:
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var stacked := view.y > view.x and text.contains(" ")
	time_label.text = text.replace(" ", "\n") if stacked else text
	var key := "%s|%d|%s" % [view, time_label.text.length(), stacked]
	if key == _time_layout_key or not is_instance_valid(tactical_hint):
		return
	_time_layout_key = key
	var phone := MOBILE_TUNING.use_mobile_ui(view)
	BATTLE_LAYOUT.place(time_label, _time_zone(view, phone))
	BATTLE_LAYOUT.place(tactical_hint, _mission_zone(view, phone))

func _time_zone(view: Vector2, phone: bool) -> Rect2:
	var zones: Dictionary = BATTLE_LAYOUT.regions(view, phone)
	var zone: Rect2 = zones.time
	var font := time_label.get_theme_font("font")
	var font_size := time_label.get_theme_font_size("font_size")
	var widest := 0.0
	var lines := time_label.text.split("\n")
	for line in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var frame := 2.0
	zone.size.x = maxf(zone.size.x, ceilf(widest + TIME_SIDE_PAD * 2.0 + frame))
	if lines.size() > 1:
		var row: Rect2 = zones.mission
		zone.position.y = row.position.y
		zone.size.y = maxf(row.size.y, ceilf(font.get_height(font_size) * lines.size() + frame))
	return zone

func _mission_zone(view: Vector2, phone: bool) -> Rect2:
	var zones: Dictionary = BATTLE_LAYOUT.regions(view, phone)
	var mission: Rect2 = zones.mission
	if view.y > view.x:
		return mission
	# R93.2：窄的橫拿畫面任務列在計時下方第二排，不必跟著計時變寬而右移。
	if mission.position.y > (zones.time as Rect2).end.y:
		return mission
	var grow := _time_zone(view, phone).size.x - (zones.time as Rect2).size.x
	mission.position.x += grow
	mission.size.x -= grow
	return mission


# R93.2：任務列字級下限從 10 提高到 12（全遊戲字級不小於 12px）；放不下就照「，・｜」換行。
const BAR_FLOOR_SIZE := 12
const BAR_BREAKS := ["，", "・", "｜"]
# R94.2：任務列最後一行比這個比例還短時，往前一個分隔號斷（不讓「需 3」單獨一行）。
const BAR_SHORT_TAIL := 0.25
const PORTRAIT_BAR_GAP := 4.0

# Lines wider than `room` at the floor size break after their last separator
# whose part fits; the separator itself is dropped at the break.
static func wrap_bar_text(text: String, font: Font, room: float) -> String:
	if font == null:
		return text
	var out := PackedStringArray()
	for line in text.split("\n"):
		var rest := line
		while font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_FLOOR_SIZE).x > room:
			var cut := -1
			for i in range(rest.length() - 1, 0, -1):
				if rest[i] in BAR_BREAKS and font.get_string_size(rest.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_FLOOR_SIZE).x <= room:
					# R94.2：斷完剩下的最後一段太短（「需 3」）就往前一個分隔號斷，前面那行至少半行寬。
					if cut < 0 and font.get_string_size(rest.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_FLOOR_SIZE).x < room * BAR_SHORT_TAIL:
						cut = i
						continue
					if cut >= 0 and font.get_string_size(rest.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_FLOOR_SIZE).x < room * 0.5:
						break
					cut = i
					break
			if cut <= 0:
				break
			out.append(rest.substr(0, cut))
			rest = rest.substr(cut + 1)
		out.append(rest)
	return "\n".join(out)

# The largest size (down to the floor) whose lines fit `height`.
static func bar_size_for_height(text: String, font: Font, spacing: float, height: float) -> int:
	var lines := text.split("\n").size()
	var size := 15
	while size > BAR_FLOOR_SIZE and font != null and font.get_height(size) * lines + spacing * (lines - 1) > height:
		size -= 1
	return size

static func fitted_hint_size(text: String, font: Font, width: float, base_size: int) -> int:
	var size := base_size
	if font == null:
		return size
	while size > BAR_FLOOR_SIZE:
		var fits := true
		for line in text.split("\n"):
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				fits = false
				break
		if fits:
			break
		size -= 1
	return size


## R93.2：衝刺鈕的位置。手機的陣形鈕在旋斬鈕正上方，衝刺鈕放在陣形鈕左側；平板的陣形鈕在畫面左側
## （x=12），照手機規則衝刺鈕會被擠到 x=8、整顆被陣形鈕蓋住。改成依序試「陣形鈕左側（只限手機）→
## 旋斬鈕左側 → 旋斬鈕上方 → 旋斬鈕左上」，取第一個在畫面內、不壓到其他按鈕的位置。
func _place_dash_button(layout: Vector2, phone: bool) -> void:
	var size := DASH_BUTTON_SIZE
	var slash := active_ability_button
	var candidates: Array[Vector2] = []
	if phone and is_instance_valid(formation_button) and formation_button.visible:
		candidates.append(Vector2(formation_button.position.x - 8.0 - size.x, formation_button.position.y + (formation_button.size.y - size.y) * 0.5))
	candidates.append(Vector2(slash.position.x - 10.0 - size.x, slash.position.y + (slash.size.y - size.y) * 0.5))
	candidates.append(Vector2(slash.position.x + (slash.size.x - size.x) * 0.5, slash.position.y - 10.0 - size.y))
	candidates.append(Vector2(slash.position.x - 10.0 - size.x, slash.position.y - 10.0 - size.y))
	var insets := MOBILE_TUNING.safe_insets(layout)
	var bounds := Rect2(Vector2(8.0 + float(insets.left), 8.0 + float(insets.top)), layout - Vector2(16.0 + float(insets.left) + float(insets.right), 16.0 + float(insets.top) + float(insets.bottom)))
	var blockers := dash_blocker_rects()
	for spot in candidates:
		var rect := Rect2(spot, size)
		if not bounds.encloses(rect):
			continue
		var clear := true
		for other in blockers:
			if rect.intersects(other.grow(4.0)):
				clear = false
				break
		if clear:
			dash_button.position = spot
			return
	dash_button.position = Vector2(clampf(candidates[0].x, bounds.position.x, bounds.end.x - size.x), clampf(candidates[0].y, bounds.position.y, bounds.end.y - size.y))


## 衝刺鈕不能壓到的區塊：戰鬥中看得到的其他按鈕、搖桿、裝備列、旋斬說明字。
func dash_blocker_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		for child in node.get_children():
			if child is Control and (child as Control).visible:
				pending.append(child)
		if node == dash_button or not (node is Control) or not (node as Control).is_visible_in_tree():
			continue
		if node is BaseButton:
			rects.append((node as Control).get_global_rect())
	for extra in [virtual_joystick, equipment_panel, active_ability_label, energy_panel]:
		if extra != null and is_instance_valid(extra) and (extra as Control).is_visible_in_tree():
			rects.append((extra as Control).get_global_rect())
	return rects


func _layout_formation_button(layout: Vector2, touch: bool, phone: bool, blocked: bool, row_y: float, button_height: float) -> void:
	if formation_button == null:
		return
	formation_button.visible = GameManager.game_running and not blocked
	formation_button.add_theme_font_size_override("font_size", 14)
	if phone:
		# Right thumb zone: directly above the slash button, never over the joystick.
		var size := Vector2(64, 44)
		var x := active_ability_button.position.x + (active_ability_button.size.x - size.x) * 0.5
		var y := active_ability_button.position.y - size.y - 10.0
		if absf(y - summon_button.position.y) < size.y and summon_button.position.x + 116.0 > x:
			x = summon_button.position.x - size.x - 8.0
			y = summon_button.position.y
		formation_button.custom_minimum_size = size
		formation_button.size = size
		formation_button.position = Vector2(clampf(x, 8.0, layout.x - size.x - 8.0), maxf(8.0, y))
		return
	formation_button.custom_minimum_size = Vector2(0, 0)
	# Stack above the summon button: the centred toast and equipment bar own
	# the bottom middle of the screen on desktop and tablet.
	var width := 224.0 if not touch else 136.0
	formation_button.size = Vector2(width, button_height)
	formation_button.position = Vector2(summon_button.position.x, row_y - button_height - 8.0)


func _refresh_formation_button(phone: bool) -> void:
	if formation_button == null:
		return
	var squad: Node = GameManager.squad_manager
	if squad == null or not is_instance_valid(squad) or not squad.has_method("get_formation_definition"):
		formation_button.visible = false
		return
	var definition: Dictionary = squad.get_formation_definition()
	var remaining: float = float(squad.get_formation_cooldown_remaining())
	var short_name := str(definition.get("short", "陣形"))
	if phone:
		formation_button.text = short_name if remaining <= 0.05 else "%s %d" % [short_name, ceili(remaining)]
	else:
		# R93.2：「（Q）」是鍵盤快捷鍵，觸控裝置（平板）不顯示。
		var key_hint := "" if MOBILE_TUNING.has_confirmed_touch() else "（Q）"
		formation_button.text = ("陣形：%s%s" % [short_name, key_hint]) if remaining <= 0.05 else "陣形：%s　%.1f 秒" % [short_name, remaining]
	formation_button.disabled = remaining > 0.05 or get_tree().paused or not GameManager.game_running
	formation_button.tooltip_text = "點按切換小隊陣形；長按直選" if MOBILE_TUNING.has_confirmed_touch() else "切換小隊陣形（Q）：楔形突擊 / 圓陣護衛 / 散兵游擊"
	var color: Color = definition.get("color", Color.WHITE)
	formation_button.add_theme_color_override("font_color", color.lightened(0.25))
	formation_button.add_theme_color_override("font_disabled_color", Color(color.r, color.g, color.b, 0.85))
	if not formation_hint_shown and GameManager.game_running and float(GameManager.elapsed_time) >= 6.0 and int(squad.get("formation_switch_count")) == 0:
		formation_hint_shown = true
		_on_toast_requested("點按「%s」換陣；長按直選\n圓陣護衛・楔形反擊・散兵回收" % ("陣形" if MOBILE_TUNING.has_confirmed_touch() else "Q／陣形"))


func _open_phone_equipment() -> void:
	_reset_touch_input()
	# Phone: float the compact equipment bar over the pause instead of a text-only page.
	phone_equipment_open = true
	if is_instance_valid(equipment_panel):
		equipment_panel.set_battle_hidden(false)
		equipment_panel.set_compact(true)
		root.move_child(equipment_panel, root.get_child_count() - 1)
		_layout_equipment_panel()
	GameManager.set_manual_pause(true)
	_show_pause_tab("run")
	if is_instance_valid(run_gear):
		run_gear.call("refresh", true)
		pause_scroll.scroll_vertical = 0


func _toggle_auto_battle() -> void:
	# R94：自動戰鬥只管移動（走去封隙）與旋斬，不再替玩家選升級卡；選擇記住，下一局照用。
	GameManager.set_auto_battle(not GameManager.auto_battle_enabled)


func _on_level_flash_requested() -> void:
	if level_flash_rect == null:
		return
	if level_flash_tween != null and level_flash_tween.is_valid():
		level_flash_tween.kill()
	level_flash_rect.color = Color(1.0, 1.0, 1.0, 0.22)
	level_flash_tween = create_tween()
	level_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	level_flash_tween.tween_property(level_flash_rect, "color", Color(1.0, 1.0, 1.0, 0.0), 0.24)


func _on_captain_ability_hit_flash_requested() -> void:
	if captain_hit_flash_rect == null:
		return
	if captain_hit_flash_tween != null and captain_hit_flash_tween.is_valid():
		captain_hit_flash_tween.kill()
	captain_hit_flash_rect.visible = true
	captain_hit_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.58)
	captain_hit_flash_tween = create_tween()
	captain_hit_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	captain_hit_flash_tween.tween_property(captain_hit_flash_rect, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.05)


func _on_combo_pulse_requested(combo_count: int) -> void:
	if combo_pulse_rect == null:
		return
	if combo_pulse_tween != null and combo_pulse_tween.is_valid():
		combo_pulse_tween.kill()
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	var start_size: float = min(viewport_size.x, viewport_size.y) * 0.24
	var end_size: float = max(viewport_size.x, viewport_size.y) * 1.65
	var center := viewport_size * 0.5
	var pulse_color := Color(0.55, 1.0, 0.86, 0.44)
	if combo_count >= 30:
		pulse_color = Color(1.0, 0.78, 0.36, 0.46)
	combo_pulse_rect.visible = true
	combo_pulse_rect.modulate = pulse_color
	combo_pulse_rect.position = center - Vector2.ONE * start_size * 0.5
	combo_pulse_rect.size = Vector2.ONE * start_size
	combo_pulse_tween = create_tween()
	combo_pulse_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	combo_pulse_tween.set_parallel(true)
	combo_pulse_tween.tween_property(combo_pulse_rect, "position", center - Vector2.ONE * end_size * 0.5, 0.34)
	combo_pulse_tween.tween_property(combo_pulse_rect, "size", Vector2.ONE * end_size, 0.34)
	combo_pulse_tween.tween_property(combo_pulse_rect, "modulate", Color(pulse_color.r, pulse_color.g, pulse_color.b, 0.0), 0.34)
	combo_pulse_tween.chain().tween_callback(func() -> void:
		if combo_pulse_rect != null:
			combo_pulse_rect.visible = false
	)


func _on_combo_milestone_requested(combo_count: int) -> void:
	if milestone_label == null:
		return
	if milestone_tween != null and milestone_tween.is_valid():
		milestone_tween.kill()
	if combo_pulse_tween != null and combo_pulse_tween.is_valid():
		combo_pulse_tween.kill()
	var viewport_size := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	milestone_label.text = "%d 連斬　火力爆發 +10%%" % combo_count
	milestone_label.add_theme_font_size_override("font_size", 28)
	# The phone's persistent readout already shows the milestone and buff timer.
	# Keep the battlefield clear during the burst rather than adding a second
	# full-width message over its smaller canvas.
	milestone_label.visible = false
	milestone_label.modulate = Color(1.0, 0.78, 0.24, 0.0)
	milestone_label.scale = Vector2.ONE * 0.82
	if combo_pulse_rect != null:
		var start_size: float = min(viewport_size.x, viewport_size.y) * 0.34
		var end_size: float = max(viewport_size.x, viewport_size.y) * 1.95
		var center := viewport_size * 0.5
		var pulse_color := Color(1.0, 0.74, 0.18, 0.12)
		combo_pulse_rect.visible = true
		combo_pulse_rect.modulate = pulse_color
		combo_pulse_rect.position = center - Vector2.ONE * start_size * 0.5
		combo_pulse_rect.size = Vector2.ONE * start_size
		combo_pulse_tween = create_tween()
		combo_pulse_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		combo_pulse_tween.set_parallel(true)
		combo_pulse_tween.tween_property(combo_pulse_rect, "position", center - Vector2.ONE * end_size * 0.5, 0.46)
		combo_pulse_tween.tween_property(combo_pulse_rect, "size", Vector2.ONE * end_size, 0.46)
		combo_pulse_tween.tween_property(combo_pulse_rect, "modulate", Color(pulse_color.r, pulse_color.g, pulse_color.b, 0.0), 0.46)
		combo_pulse_tween.chain().tween_callback(func() -> void:
			if combo_pulse_rect != null:
				combo_pulse_rect.visible = false
		)
	milestone_tween = create_tween()
	milestone_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	milestone_tween.set_parallel(true)
	milestone_tween.tween_property(milestone_label, "modulate", Color(1.0, 0.78, 0.24, 1.0), 0.08)
	milestone_tween.tween_property(milestone_label, "scale", Vector2.ONE, 0.12)
	milestone_tween.chain().tween_interval(0.76)
	milestone_tween.chain().tween_property(milestone_label, "modulate", Color(1.0, 0.78, 0.24, 0.0), 0.32)
	milestone_tween.chain().tween_callback(func() -> void:
		if milestone_label != null:
			milestone_label.visible = false
			milestone_label.scale = Vector2.ONE
	)


func _on_combo_break_requested(combo_count: int) -> void:
	if combo_break_label == null or combo_count < 3:
		return
	if combo_break_tween != null and combo_break_tween.is_valid():
		combo_break_tween.kill()
	combo_break_label.text = "連斬中斷 %d" % combo_count
	combo_break_label.add_theme_font_size_override("font_size", 20)
	combo_break_label.visible = true
	combo_break_label.modulate = Color(0.86, 0.92, 0.96, 0.88)
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var phone := MOBILE_TUNING.use_mobile_ui(view)
	var rest_position := Vector2(24.0,view.y * (0.40 if phone and view.y > view.x else 0.32))
	combo_break_label.position = rest_position + Vector2(0,4)
	combo_break_tween = create_tween()
	combo_break_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	combo_break_tween.set_parallel(true)
	combo_break_tween.tween_property(combo_break_label, "modulate", Color(0.86, 0.92, 0.96, 0.0), 0.72)
	combo_break_tween.tween_property(combo_break_label, "position:y", combo_break_label.position.y - 14.0, 0.72)
	combo_break_tween.chain().tween_callback(func() -> void:
		if combo_break_label != null:
			combo_break_label.visible = false
			# A cosmetic fade must not reset input or dismiss the formation menu.
			combo_break_label.position = rest_position
	)


# R25: entering a campaign stage names it in the centre of the screen once,
# so a second stage reads as a new stage before the minimap is noticed.
# R94：大字提示（關卡名、頭目名、裂隙過熱）照畫面寬度縮字，放在上方資訊列與任務列下面，不蓋住目標。
const BANNER_MIN_SIZE := 16
const BANNER_SIDE := 16.0
func banner_base_size(view: Vector2) -> int:
	var portrait := view.y > view.x
	if MOBILE_TUNING.use_mobile_ui(view):
		return 30 if portrait else 34
	return 36 if portrait else 46

func banner_top(view: Vector2) -> float:
	var top := view.y * 0.31
	for control in [hud_panel, score_panel, time_label, tactical_hint]:
		if control != null and is_instance_valid(control) and (control as Control).is_visible_in_tree():
			top = maxf(top, (control as Control).get_global_rect().end.y + 12.0)
	if is_instance_valid(_combat_readout) and _combat_readout.visible and _combat_readout.get("panel") is Control:
		top = maxf(top, (_combat_readout.panel as Control).get_global_rect().end.y + 10.0)
	return top

func _fit_banner_label() -> void:
	if boss_intro_label == null or not is_inside_tree():
		return
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	var font := boss_intro_label.get_theme_font("font")
	var width := maxf(1.0, view.x - BANNER_SIDE * 2.0)
	var font_size := banner_base_size(view)
	if font != null:
		while font_size > BANNER_MIN_SIZE and font.get_string_size(boss_intro_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width - 12.0:
			font_size -= 1
	boss_intro_label.add_theme_font_size_override("font_size", font_size)
	boss_intro_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	boss_intro_label.clip_text = false
	var height := (font.get_height(font_size) if font != null else float(font_size) * 1.4) + 16.0
	boss_intro_label.position = Vector2(BANNER_SIDE, minf(banner_top(view), view.y - height - 140.0))
	boss_intro_label.size = Vector2(width, height)
	boss_intro_label.pivot_offset = boss_intro_label.size * 0.5

func banner_probe() -> Dictionary:
	if boss_intro_label == null:
		return {}
	var font := boss_intro_label.get_theme_font("font")
	var font_size := boss_intro_label.get_theme_font_size("font_size")
	return {"text": boss_intro_label.text, "rect": boss_intro_label.get_global_rect(), "font_size": font_size, "text_width": font.get_string_size(boss_intro_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0, "bar": tactical_hint.get_global_rect() if is_instance_valid(tactical_hint) else Rect2()}


func _maybe_show_stage_title() -> void:
	if not GameManager.game_running or float(GameManager.elapsed_time) > 3.0 or float(GameManager.elapsed_time) < 0.3:
		return
	var title: String = MINIMAP.stage_label_for(str(GameManager.run_mode), str(GameManager.selected_stage_id))
	if title == "" or stage_title_shown == title:
		return
	stage_title_shown = title
	_play_stage_title(title)

func _play_stage_title(message: String) -> void:
	if boss_intro_rect == null or boss_intro_label == null:
		return
	if boss_intro_tween != null and boss_intro_tween.is_valid():
		boss_intro_tween.kill()
	boss_intro_label.text = message
	_fit_banner_label()
	boss_intro_label.visible = true
	var label_color := Color(0.62, 0.94, 1.0, 0.0)
	boss_intro_label.modulate = label_color
	boss_intro_label.scale = Vector2.ONE * 0.92
	boss_intro_tween = create_tween()
	boss_intro_tween.set_parallel(true)
	boss_intro_tween.tween_property(boss_intro_rect, "color", Color(0.0, 0.0, 0.0, 0.22), 0.18)
	boss_intro_tween.tween_property(boss_intro_label, "modulate", Color(label_color.r, label_color.g, label_color.b, 1.0), 0.18)
	boss_intro_tween.tween_property(boss_intro_label, "scale", Vector2.ONE, 0.2)
	boss_intro_tween.chain().tween_interval(1.2)
	boss_intro_tween.chain().tween_property(boss_intro_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.32)
	boss_intro_tween.parallel().tween_property(boss_intro_label, "modulate", Color(label_color.r, label_color.g, label_color.b, 0.0), 0.32)
	boss_intro_tween.chain().tween_callback(func() -> void:
		if boss_intro_label != null:
			boss_intro_label.visible = false
	)

func _on_boss_intro_requested(boss_name: String) -> void:
	_play_boss_banner(boss_name, false)


func _on_boss_phase_transition_requested() -> void:
	_play_boss_banner("頭目變強了・第二階段", true)


func _play_boss_banner(message: String, phase_two: bool) -> void:
	if boss_intro_rect == null or boss_intro_label == null:
		return
	if boss_intro_tween != null and boss_intro_tween.is_valid():
		boss_intro_tween.kill()
	boss_intro_label.text = message
	_fit_banner_label()
	boss_intro_label.visible = true
	boss_intro_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	var label_color := Color(1.0, 0.28, 0.36, 0.0) if phase_two else Color(1.0, 0.72, 0.34, 0.0)
	var dim_color := Color(0.24, 0.0, 0.045, 0.34) if phase_two else Color(0.0, 0.0, 0.0, 0.44)
	boss_intro_label.modulate = label_color
	boss_intro_label.scale = Vector2.ONE * 0.9
	boss_intro_tween = create_tween()
	boss_intro_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	boss_intro_tween.set_parallel(true)
	boss_intro_tween.tween_property(boss_intro_rect, "color", dim_color, 0.16)
	boss_intro_tween.tween_property(boss_intro_label, "modulate", Color(label_color.r, label_color.g, label_color.b, 1.0), 0.16)
	boss_intro_tween.tween_property(boss_intro_label, "scale", Vector2.ONE, 0.18)
	boss_intro_tween.chain().tween_interval(0.78 if phase_two else 0.56)
	boss_intro_tween.chain().tween_property(boss_intro_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.28)
	boss_intro_tween.parallel().tween_property(boss_intro_label, "modulate", Color(label_color.r, label_color.g, label_color.b, 0.0), 0.28)
	boss_intro_tween.chain().tween_callback(func() -> void:
		if boss_intro_label != null:
			boss_intro_label.visible = false
	)


func set_screenshot_beauty_mode(enabled: bool) -> void:
	if enabled and not OS.is_debug_build():
		return
	screenshot_beauty_active = enabled
	GameManager.screenshot_beauty_mode = enabled
	if root != null:
		root.visible = not enabled
	print("SCREENSHOT_BEAUTY_%s hud_hidden=%s vfx_layers=%s" % [
		"ON" if enabled else "OFF",
		str(enabled),
		"4" if enabled else "adaptive"
	])


func _refresh_audio_prompt() -> void:
	if audio_prompt_button == null:
		return
	audio_prompt_button.visible = OS.has_feature("web") and AudioManager != null and not AudioManager.is_audio_unlocked()


func _sync_audio_controls() -> void:
	if AudioManager == null:
		return
	syncing_audio_controls = true
	if pause_volume_slider != null:
		pause_volume_slider.value = float(AudioManager.get("master_volume"))
	if pause_mute_check != null:
		pause_mute_check.button_pressed = bool(AudioManager.get("muted"))
	if pause_music_check != null:
		pause_music_check.button_pressed = bool(AudioManager.get("music_enabled"))
	if pause_sfx_check != null:
		pause_sfx_check.button_pressed = bool(AudioManager.get("sfx_enabled"))
	_refresh_quick_control_labels()
	syncing_audio_controls = false


func _sync_audio_controls_legacy_unused() -> void:
	if pause_volume_slider == null or pause_mute_check == null or AudioManager == null:
		return
	syncing_audio_controls = true
	pause_volume_slider.value = float(AudioManager.get("master_volume"))
	pause_mute_check.button_pressed = bool(AudioManager.get("muted"))
	syncing_audio_controls = false


func _on_volume_slider_changed(value: float) -> void:
	if syncing_audio_controls or AudioManager == null:
		return
	AudioManager.set_master_volume(float(value))


func _on_mute_toggled(value: bool) -> void:
	if syncing_audio_controls or AudioManager == null:
		return
	AudioManager.set_muted(value)


func _on_music_toggled(value: bool) -> void:
	if syncing_audio_controls or AudioManager == null:
		return
	AudioManager.set_music_enabled(value)


func _on_sfx_toggled(value: bool) -> void:
	if syncing_audio_controls or AudioManager == null:
		return
	AudioManager.set_sfx_enabled(value)


func _sync_settings_controls() -> void:
	if PlayerSettings == null:
		return
	syncing_settings_controls = true
	# R94 A2（A2 線加的最小一段）：手機震動開關同步。
	if pause_haptics_check != null:
		pause_haptics_check.button_pressed = bool(PlayerSettings.get("haptics_enabled"))
	if pause_damage_numbers_check != null:
		pause_damage_numbers_check.button_pressed = bool(PlayerSettings.get("damage_numbers_enabled"))
	if pause_screen_shake_check != null:
		pause_screen_shake_check.button_pressed = bool(PlayerSettings.get("screen_shake_enabled"))
	if pause_force_joystick_check != null:
		pause_force_joystick_check.button_pressed = bool(PlayerSettings.get("force_joystick_visible"))
	if pause_joystick_size_slider != null:
		pause_joystick_size_slider.value = float(PlayerSettings.get("joystick_size_index"))
	if pause_joystick_size_label != null:
		pause_joystick_size_label.text = "搖桿大小：%s" % _joystick_size_label(int(PlayerSettings.get("joystick_size_index")))
	# R93.2：介面大小與高對比漏了同步，主選單改過設定後，暫停頁的滑桿和勾選仍停在舊值。
	if pause_ui_scale_slider != null:
		pause_ui_scale_slider.value = float(PlayerSettings.get("ui_scale_index"))
	if pause_ui_scale_label != null:
		pause_ui_scale_label.text = "介面大小：%s" % _ui_scale_label(int(PlayerSettings.get("ui_scale_index")))
	if pause_high_contrast_check != null:
		pause_high_contrast_check.button_pressed = bool(PlayerSettings.get("high_contrast_enabled"))
	_refresh_quick_control_labels()
	syncing_settings_controls = false


func _sync_settings_controls_legacy_unused() -> void:
	if PlayerSettings == null:
		return
	syncing_settings_controls = true
	if pause_damage_numbers_check != null:
		pause_damage_numbers_check.button_pressed = bool(PlayerSettings.get("damage_numbers_enabled"))
	if pause_screen_shake_check != null:
		pause_screen_shake_check.button_pressed = bool(PlayerSettings.get("screen_shake_enabled"))
	if pause_force_joystick_check != null:
		pause_force_joystick_check.button_pressed = bool(PlayerSettings.get("force_joystick_visible"))
	if pause_high_contrast_check != null:
		pause_high_contrast_check.button_pressed = bool(PlayerSettings.get("high_contrast_enabled"))
	if pause_ui_scale_slider != null:
		pause_ui_scale_slider.value = float(PlayerSettings.get("ui_scale_index"))
	if pause_ui_scale_label != null:
		pause_ui_scale_label.text = "介面大小：%s" % _ui_scale_label(int(PlayerSettings.get("ui_scale_index")))
	if pause_joystick_size_slider != null:
		pause_joystick_size_slider.value = float(PlayerSettings.get("joystick_size_index"))
	if pause_joystick_size_label != null:
		pause_joystick_size_label.text = "搖桿大小：%s" % _joystick_size_label(int(PlayerSettings.get("joystick_size_index")))
	syncing_settings_controls = false
	_apply_accessibility_palette()


func _on_damage_numbers_toggled(value: bool) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_damage_numbers_enabled(value)


func _on_screen_shake_toggled(value: bool) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_screen_shake_enabled(value)


func _on_force_joystick_toggled(value: bool) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_force_joystick_visible(value)
	_apply_responsive_layout()


func _on_high_contrast_toggled(value: bool) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_high_contrast_enabled(value)
	_apply_responsive_layout()


func _on_ui_scale_slider_changed(value: float) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	var index := int(round(value))
	PlayerSettings.set_ui_scale_index(index)
	if pause_ui_scale_label != null:
		pause_ui_scale_label.text = "介面大小：%s" % _ui_scale_label(index)
	_apply_responsive_layout()


func _on_joystick_size_slider_changed(value: float) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_joystick_size_index(int(round(value)))
	if pause_joystick_size_label != null:
		pause_joystick_size_label.text = "搖桿大小：%s" % _joystick_size_label(int(round(value)))
	_refresh_quick_control_labels()
	_apply_responsive_layout()


func _on_joystick_size_slider_changed_legacy_unused(value: float) -> void:
	if syncing_settings_controls or PlayerSettings == null:
		return
	PlayerSettings.set_joystick_size_index(int(round(value)))
	if pause_joystick_size_label != null:
		pause_joystick_size_label.text = "搖桿大小：%s" % _joystick_size_label(int(round(value)))
	_apply_responsive_layout()


func _joystick_size_label(index: int) -> String:
	match clamp(index, 0, 2):
		0:
			return "小"
		2:
			return "大"
		_:
			return "中"


func _ui_scale_label(index: int) -> String:
	match clamp(index, 0, 2):
		0:
			return "精簡"
		2:
			return "大"
		_:
			return "標準"


func _joystick_size_label_legacy_unused(index: int) -> String:
	match clamp(index, 0, 2):
		0:
			return "小"
		2:
			return "大"
		_:
			return "中"


func _on_rewatch_guide_pressed() -> void:
	GameManager.request_guide_replay()


func _on_reset_meta_pressed() -> void:
	if MetaProgress == null or not MetaProgress.has_method("reset_progress"):
		return
	if not reset_meta_confirm_pending:
		reset_meta_confirm_pending = true
		if pause_reset_meta_button != null:
			pause_reset_meta_button.text = "再按一次確認重置"
		GameManager.show_toast("再按一次會清空殘響進度")
		return
	reset_meta_confirm_pending = false
	MetaProgress.reset_progress()
	FIRST_RUN_FLAGS.reset()
	if GameManager.has_method("apply_current_meta_progress_to_squad"):
		GameManager.apply_current_meta_progress_to_squad()
	if pause_reset_meta_button != null:
		pause_reset_meta_button.text = "重置殘響"
	GameManager.show_toast("殘響進度已重置")
	GameManager.emit_stats()


func _on_reset_meta_pressed_legacy_unused() -> void:
	if MetaProgress == null or not MetaProgress.has_method("reset_progress"):
		return
	if not reset_meta_confirm_pending:
		reset_meta_confirm_pending = true
		if pause_reset_meta_button != null:
			pause_reset_meta_button.text = "再次按下確認重置"
		GameManager.show_toast("再次按下以重置殘響進度。")
		return
	reset_meta_confirm_pending = false
	MetaProgress.reset_progress()
	FIRST_RUN_FLAGS.reset()
	if GameManager.has_method("apply_current_meta_progress_to_squad"):
		GameManager.apply_current_meta_progress_to_squad()
	if pause_reset_meta_button != null:
		pause_reset_meta_button.text = "重置殘響"
	GameManager.show_toast("殘響進度已重置。")
	GameManager.emit_stats()


func _on_achievement_unlocked(_achievement: Dictionary) -> void:
	_refresh_achievement_list()


func _refresh_achievement_list() -> void:
	if pause_achievements_grid == null or AchievementProgress == null or not AchievementProgress.has_method("get_display_rows"):
		return
	for child in pause_achievements_grid.get_children():
		pause_achievements_grid.remove_child(child)
		child.queue_free()
	for row in AchievementProgress.get_display_rows():
		pause_achievements_grid.add_child(_make_achievement_badge(row))
	if pause_content != null:
		_layout_pause_achievement_grid(pause_content.custom_minimum_size.x, MOBILE_TUNING.use_mobile_ui(get_viewport().get_visible_rect().size))


func _refresh_achievement_list_legacy_unused() -> void:
	if pause_achievements_label == null or AchievementProgress == null or not AchievementProgress.has_method("get_display_rows"):
		return
	var lines: Array[String] = []
	for row in AchievementProgress.get_display_rows():
		var unlocked := bool(row.get("unlocked", false))
		var color := "#f1f5f0" if unlocked else "#777f86"
		var mark := "已" if unlocked else "未"
		lines.append("[color=%s]%s %s[/color]" % [color, mark, str(row.get("name", ""))])
	pause_achievements_label.text = "\n".join(lines)


func _drain_pending_toasts() -> void:
	if GameManager == null or not GameManager.has_method("consume_pending_toasts"):
		return
	var messages: Array[String] = GameManager.consume_pending_toasts()
	for message in messages:
		battle_journal.record(message,"pending")

func _dangerous_battle() -> bool:
	var director: Node=GameManager.tactical_director
	return is_instance_valid(director) and is_instance_valid(director.relay) and is_instance_valid(director.relay.pressure) and director.relay.pressure.enabled and director.relay.pressure.phase in ["warning","active"]

const LOW_HP_EDGE_THICKNESS := 16.0
const LOW_HP_EDGE_ALPHA := 0.78
const HURT_MARKER_LENGTH := 48.0
# R94.2：pad 是上下留白；為了放進上方 30% 縮字時用比較小的留白（TIGHT_NOTICE_PAD）。
const TIGHT_NOTICE_PAD := 10.0
static func toast_size_for_text(text: String, view_width: float, font: Font, font_size: int, lane_width: float = -1.0, pad: float = 24.0) -> Vector2:
	var widest := 0.0
	var line_count := 0
	for line in text.split("\n"):
		line_count += 1
		if font != null:
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	# R17: wide screens allow a longer single-line notice (the seal choice line).
	var max_width := minf(560.0 if view_width < 1200.0 else 680.0, maxf(220.0, view_width - 32.0))
	# R51 (integration): a portrait phone's notice lane caps the width; the
	# text wraps to more rows instead.
	if lane_width > 0.0:
		max_width = minf(max_width, maxf(220.0, lane_width))
	var width := clampf(widest + 56.0, 220.0, max_width)
	var rows := 0
	var line_height := font.get_height(font_size) if font != null else 26.0
	for line in text.split("\n"):
		var line_width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0
		rows += maxi(1, int(ceilf(line_width / maxf(1.0, width - 40.0))))
	return Vector2(width, clampf(float(rows) * line_height + pad, 52.0 if pad >= 24.0 else 30.0, 140.0))
func _fit_toast_panel() -> void:
	if toast_panel == null or toast_label == null:
		return
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2(1280, 720)
	var font: Font = toast_label.get_theme_font("font")
	var font_size: int = toast_label.get_theme_font_size("font_size")
	# R93.5：上次是讓開任務列才縮的字，從縮之前的字級重新排。
	if _toast_font_applied > 0 and font_size == _toast_font_applied:
		font_size = _toast_font_base
	_toast_font_applied = 0
	toast_label.add_theme_font_size_override("font_size", font_size)
	_toast_fit_key = _toast_layout_key()
	var lane := _portrait_notice_lane()
	var fitted := toast_size_for_text(toast_label.text, view.x, font, font_size, lane.size.x if lane.has_area() else -1.0)
	notice_in_combo_slot = false
	if lane.has_area():
		# R94.2：放在連斬框下面會超過上方 30% 時，提示借用連斬框的位置，連斬框先讓開（輪流顯示）；
		# 還是放不下就把字縮小（最小 12px）。
		var limit := top_hint_limit(view)
		var base_y := lane.position.y
		if _readout_wanted_rect().has_area() and base_y + fitted.y > limit:
			base_y = (BATTLE_LAYOUT.regions(view, true).combo as Rect2).position.y
			notice_in_combo_slot = true
		_toast_base_y = base_y
		toast_panel.size = fitted
		toast_panel.position = Vector2(lane.position.x + maxf(0.0, (lane.size.x - fitted.x) * 0.5), base_y)
		_keep_notice_below_bar(view, font, font_size, lane.size.x)
		# 任務列很高（窄手機第一道封隙的教學，四行以上）時縮到 12px 還是會超過一點：提示照樣顯示（不排隊等，
		# 提示不能看不到），緊貼任務列下面、連斬框讓開。
		_keep_notice_in_top_share(view, font, lane.size.x, limit)
		return
	_toast_base_y = -1.0
	# R94.2（橫 017：連動大橫幅出現在戰場正中央、隊長正上方）：手機橫拿、任務列在最上面一排時（915×412、844×390 這類），
	# 提示放在左上、借用連斬框的位置（連斬框先讓開，和直拿一樣輪流顯示），寬度到畫面 40%，字小一號
	# （LANDSCAPE_NOTICE_SIZE）。任務列在第二排的窄橫拿（667 寬）照 R93.2 原本的位置（任務列下面）。
	var compact_regions: Dictionary = BATTLE_LAYOUT.regions(view, true)
	if BATTLE_LAYOUT.compact_battle(view) and (compact_regions.mission as Rect2).position.y < (compact_regions.combo as Rect2).position.y - 1.0:
		var combo: Rect2 = compact_regions.combo
		var side_size := mini(font_size, LANDSCAPE_NOTICE_SIZE)
		if side_size != font_size:
			_toast_font_base = font_size
			_toast_font_applied = side_size
			toast_label.add_theme_font_size_override("font_size", side_size)
		var cap := maxf(combo.size.x, minf(560.0, view.x * 0.40 - combo.position.x))
		notice_in_combo_slot = _readout_wanted_rect().has_area()
		var side_fitted := toast_size_for_text(toast_label.text, view.x, font, side_size, cap)
		toast_panel.size = side_fitted
		toast_panel.position = Vector2(combo.position.x, combo.position.y)
		return
	var center_x := toast_panel.position.x + toast_panel.size.x * 0.5 if toast_panel.size.x > 0.0 else view.x * 0.5
	toast_panel.size = fitted
	# R15: a widened toast grows to the right of the status/boss column, not
	# under it, so the start of a long warning is never covered.
	var left_limit := 8.0
	var notice_left: float = BATTLE_LAYOUT.regions(view, MOBILE_TUNING.use_mobile_ui(view)).notice.position.x
	if fitted.x <= view.x - notice_left - 8.0:
		left_limit = notice_left
	toast_panel.position.x = clampf(center_x - fitted.x * 0.5, left_limit, maxf(left_limit, view.x - fitted.x - 8.0))
	toast_panel.position.y = _toast_layout_key().x
	_keep_notice_below_bar(view, font, font_size, -1.0)


## R93.5：提示框不蓋住任務列。首次封隙教學時任務列比排給它的位置高：R93.2 把任務列字級下限從 10 提高到 12，
## 直拿 320 寬時教學有六行，任務列長到 y=225，超過提示框的起點 y=216；手機橫拿時教學三行，
## 也比提示框的起點低 8～10px。提示框原本照固定的起點排，會蓋住任務列下半。
## 任務列擋到時，提示框從任務列實際下緣再空 6px 開始，下緣不超過原本的位置（下面是封隙標籤
## 讓開提示框後的位置，再往下就換提示框蓋住封隙標籤），放不下就把字縮小，最小 12px。
func _keep_notice_below_bar(view: Vector2, font: Font, font_size: int, lane_width: float) -> void:
	var box := Rect2(toast_panel.position, toast_panel.size)
	var top := _notice_top_below_bar(box)
	if top <= box.position.y + 0.5:
		return
	var room := box.end.y - top
	var size := font_size
	var fitted := box.size
	while size > TEXT_FIT.MIN_FONT and fitted.y > room:
		size -= 1
		fitted = toast_size_for_text(toast_label.text, view.x, font, size, lane_width)
	if size != font_size:
		_toast_font_base = font_size
		_toast_font_applied = size
		toast_label.add_theme_font_size_override("font_size", size)
	toast_panel.size = fitted
	toast_panel.position = Vector2(box.get_center().x - fitted.x * 0.5, top)


## R94.2：提示框下緣不超過 limit（直拿手機上方 30%）；超過就把字縮小（最小 12px）。12px 還放不下回傳 false。
func _keep_notice_in_top_share(view: Vector2, font: Font, lane_width: float, limit: float) -> bool:
	var box := Rect2(toast_panel.position, toast_panel.size)
	if box.end.y <= limit + 0.5:
		return true
	var current: int = toast_label.get_theme_font_size("font_size")
	var size := current
	var fitted := box.size
	var room := limit - box.position.y
	fitted = toast_size_for_text(toast_label.text, view.x, font, size, lane_width, TIGHT_NOTICE_PAD)
	while size > TEXT_FIT.MIN_FONT and fitted.y > room:
		size -= 1
		fitted = toast_size_for_text(toast_label.text, view.x, font, size, lane_width, TIGHT_NOTICE_PAD)
	if size != current:
		if _toast_font_applied == 0:
			_toast_font_base = current
		_toast_font_applied = size
		toast_label.add_theme_font_size_override("font_size", size)
	toast_panel.size = fitted
	toast_panel.position.x = box.get_center().x - fitted.x * 0.5
	return toast_panel.position.y + fitted.y <= limit + 0.5


## 任務列看得到、而且左右和提示框重疊時，提示框最高能放到任務列實際下緣再空 6px；否則照原本的上緣。
func _notice_top_below_bar(box: Rect2) -> float:
	var bar := _bar_needed_rect()
	if not bar.has_area() or bar.position.x >= box.end.x or bar.end.x <= box.position.x:
		return box.position.y
	return maxf(box.position.y, bar.end.y + PORTRAIT_NOTICE_GAP)


## 任務列照它實際需要的高度（字剛換過時，任務列的大小下一格才跟上）。看不到時是空的。
func _bar_needed_rect() -> Rect2:
	if not is_instance_valid(tactical_hint) or not tactical_hint.is_visible_in_tree():
		return Rect2()
	var bar := tactical_hint.get_global_rect()
	bar.size.y = maxf(bar.size.y, tactical_hint.get_combined_minimum_size().y)
	return bar


## 要不要重排提示框：直拿時提示框不在提示列的起點（或讓開任務列後的位置），或提示框的依據變了。
func _toast_needs_refit() -> bool:
	var lane := _portrait_notice_lane()
	var base_y := _toast_base_y if _toast_base_y >= 0.0 else lane.position.y
	if lane.has_area() and not is_equal_approx(toast_panel.position.y, _notice_top_below_bar(Rect2(Vector2(toast_panel.position.x, base_y), toast_panel.size))):
		return true
	return not _toast_layout_key().is_equal_approx(_toast_fit_key)


## 提示框原本的上緣（直拿時是提示列的起點，其他版面是排版給它的位置）與任務列下緣；任一個變了就重排。
func _toast_layout_key() -> Vector2:
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2(1280, 720)
	var lane := _portrait_notice_lane()
	var base_y: float = lane.position.y if lane.has_area() else (BATTLE_LAYOUT.regions(view, MOBILE_TUNING.use_mobile_ui(view)).notice as Rect2).position.y
	# R94.2：橫拿手機（任務列在最上面一排）的提示借用連斬框的位置，連斬框出現或收起時也要重排（只用來比較，不當位置）。
	var key_regions: Dictionary = BATTLE_LAYOUT.regions(view, true)
	if not lane.has_area() and BATTLE_LAYOUT.compact_battle(view) and (key_regions.mission as Rect2).position.y < (key_regions.combo as Rect2).position.y - 1.0 and _readout_wanted_rect().has_area():
		base_y += 10000.0
	var bar := _bar_needed_rect()
	return Vector2(base_y, bar.end.y if bar.has_area() else -1.0)
# R51 (integration): on a portrait phone the notice lane starts under the 連斬
# box as drawn now (in endless it grows to three lines, past the notice row)
# and ends left of the right column (minimap, its stage name and the 戰報
# button, r4_battle_journal.gd), so a long notice such as the first-run 換陣
# tip wraps instead of running under the 連斬 box or the 戰報 button.
# Empty on every other layout (landscape and desktop keep R15's placement).
const PORTRAIT_RIGHT_COLUMN := 86.0
const PORTRAIT_NOTICE_GAP := 6.0

func _portrait_notice_lane() -> Rect2:
	if not is_inside_tree():
		return Rect2()
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	if view.y <= view.x or not MOBILE_TUNING.use_mobile_ui(view):
		return Rect2()
	var lane: Rect2 = BATTLE_LAYOUT.regions(view, true).notice
	lane.size.x = view.x - PORTRAIT_RIGHT_COLUMN - lane.position.x
	# R94.2：沒有連斬框時，提示從連斬框的位置開始（原本空著連斬框那一格，從更下面開始）。
	lane.position.y = (BATTLE_LAYOUT.regions(view, true).combo as Rect2).position.y
	var readout_box := _readout_wanted_rect()
	if readout_box.has_area():
		lane.position.y = maxf(lane.position.y, readout_box.end.y + PORTRAIT_NOTICE_GAP)
	return lane


## 連斬框想顯示時（就算正在讓位給提示）它在畫面上的位置；不顯示時是空的。
func _readout_wanted_rect() -> Rect2:
	if not is_instance_valid(_combat_readout) or not bool(_combat_readout.get("wants_visible")):
		return Rect2()
	var box = _combat_readout.get("panel")
	return (box as Control).get_global_rect() if box is Control else Rect2()


## R94.3：遊戲暫停時要不要把戰鬥按鈕、任務列收起來。只有第一次提示卡讓戰鬥暫停時不收（first_run_guide.gd 的
## COACH_PAUSE_OWNER），玩家看得到卡片講的搖桿、旋斬和上方的目標；升級卡、商亭、暫停選單這些照舊收起來。
func hidden_by_pause() -> bool:
	if not is_inside_tree() or not get_tree().paused:
		return false
	var owners: Dictionary = GameManager.system_pause_owners
	return bool(GameManager.get("manual_paused")) or owners.size() != 1 or not owners.has("first_coach")


## R94.2（第三次體驗試玩手 008、022、029、099：任務列、精英進度框、連動或封隙獎勵橫幅三層，蓋到畫面上方 36～39%）：
## 直拿手機時，上方所有提示合計不超過畫面高度 TOP_HINT_SHARE。
const TOP_HINT_SHARE := 0.30
const LANDSCAPE_NOTICE_SIZE := 16
func top_hint_limit(view: Vector2) -> float:
	return view.y * TOP_HINT_SHARE

# R94.1：反噬改寫成白話「陣形不對，扣血了」，三種寫法都算錯陣提示。
static func is_wrong_formation_text(text: String) -> bool:
	return text.contains("錯陣") or text.contains("反噬") or text.contains("陣形不對")

func clear_wrong_formation_notice() -> void:
	var cleared := false
	if toast_showing and is_wrong_formation_text(toast_current_text):
		toast_current_text = ""
		toast_showing = false
		toast_remaining = 0.0
		cleared = true
	toast_queue = toast_queue.filter(func(m: String) -> bool: return not is_wrong_formation_text(m))
	if is_instance_valid(toast_panel) and cleared:
		toast_panel.visible = false
	if is_instance_valid(tactical_hint) and is_wrong_formation_text(tactical_hint.text):
		_update_tactical_hint()
		# R51: the backlash line gave way to the wave; a seal warning shown as a
		# banner during the backlash now folds into the bar this same frame.
		if seal_notice_in_bar and is_instance_valid(toast_panel):
			toast_panel.visible = false
# R42: the HP bar spans from the heart to the Lv label, between the HP text's
# top and the XP bar, in every HUD layout.
static func hp_bar_rect(icon: Rect2, text: Rect2, level: Rect2, xp: Rect2) -> Rect2:
	var left := icon.position.x - 4.0
	var right := level.position.x - 6.0 if level.position.x > text.position.x else text.end.x + 6.0
	var top := text.position.y + 2.0
	var bottom := minf(text.end.y, xp.position.y - 3.0) if xp.position.y > text.position.y else text.end.y
	return Rect2(left, top, maxf(0.0, right - left), maxf(0.0, bottom - top))

func _sync_hp_bar() -> void:
	if not is_instance_valid(hp_bar) or hp_label == null or hp_icon == null or level_label == null or xp_bar == null:
		return
	var rect := hp_bar_rect(hp_icon.get_rect(), hp_label.get_rect(), level_label.get_rect(), xp_bar.get_rect())
	if hp_bar.position != rect.position or hp_bar.size != rect.size:
		hp_bar.position = rect.position
		hp_bar.size = rect.size
	hp_bar.visible = hp_label.visible and rect.size.x > 24.0 and rect.size.y > 6.0

var _exp_caption_bar_size := Vector2(-1, -1)
func _sync_exp_caption() -> void:
	if xp_bar == null or xp_bar.size == _exp_caption_bar_size:
		return
	_exp_caption_bar_size = xp_bar.size
	var caption := xp_bar.get_node_or_null("ExpCaption") as Label
	if caption == null:
		return
	var room := xp_bar.size.y - 2.0
	caption.clip_text = true
	caption.position = Vector2(6, 1)
	caption.size = Vector2(minf(40.0, maxf(1.0, xp_bar.size.x - 8.0)), maxf(1.0, room))
	# Max UI scale overflows even a 14px bar; Lv beside the bar names it.
	caption.visible = false
func exp_caption_rect_in_bar() -> bool:
	if xp_bar == null:
		return false
	var caption := xp_bar.get_node_or_null("ExpCaption") as Control
	if caption == null:
		return false
	return Rect2(Vector2.ZERO, xp_bar.size).encloses(Rect2(caption.position, caption.size))
static func low_hp_warning_active(ratio: float) -> bool:
	return ratio < 0.30


static func _notice_key(text: String) -> String:
	var key := text.strip_edges()
	for mark in ["：", "・", "，", ":", " ", "　"]:
		key = key.replace(mark, "")
	return key


static func notices_duplicate(mission_text: String, notice_text: String) -> bool:
	var mission := mission_text.strip_edges()
	var notice := notice_text.strip_edges()
	if _notice_key(notice) != "" and _notice_key(mission).contains(_notice_key(notice)):
		return true
	if mission == "" or notice == "":
		return false
	if mission == notice:
		return true
	for line in mission.split("\n"):
		if line.strip_edges() == notice:
			return true
	return notice.length() >= 4 and mission.contains(notice)


func is_low_hp_warning_shown() -> bool:
	return low_hp_warning_active(low_hp_ratio)


func _drop_ground_marks() -> void:
	if is_instance_valid(captain_hurt_marker) and captain_hurt_marker.get_parent() != root:
		captain_hurt_marker.queue_free()

func show_captain_hurt(from_direction: Vector2, hp_ratio: float) -> void:
	captain_hurt_direction = from_direction.normalized() if from_direction.length_squared() > 0.001 else Vector2.RIGHT
	low_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
	captain_hurt_timer = 1.2
	_refresh_low_hp_warning()
	if is_instance_valid(captain_hurt_marker):
		_place_captain_hurt_marker()
		captain_hurt_marker.visible = true

# R53: the red arrow that shows where the captain was hit from lies on the
# ground at the captain's feet, under every body, pointing toward the attacker.
# Until R52 it floated on the HUD 92 px from the screen centre, where it sat on
# a member (review 16 and 17: an unexplained red triangle on a member's body).
# Without a captain in the world (a bare HUD in tests) it stays on the HUD.
const HURT_MARKER_REACH := 46.0
const HURT_MARKER_SCALE := 0.8
func _place_captain_hurt_marker() -> void:
	var captain: Node2D = GameManager.player as Node2D if is_instance_valid(GameManager.player) else null
	if captain != null and captain.is_inside_tree():
		if captain_hurt_marker.get_parent() != captain:
			if captain_hurt_marker.get_parent() != null:
				captain_hurt_marker.get_parent().remove_child(captain_hurt_marker)
			captain.add_child(captain_hurt_marker)
			captain_hurt_marker.z_as_relative = false
			captain_hurt_marker.z_index = CLARITY.GROUND_Z
		# on the ground: the foot ring's edge, flattened like the floor
		captain_hurt_marker.position = Vector2(0, 14) + Vector2(captain_hurt_direction.x, captain_hurt_direction.y * 0.5) * HURT_MARKER_REACH
		captain_hurt_marker.rotation = captain_hurt_direction.angle() + PI * 0.5
		captain_hurt_marker.scale = Vector2.ONE * HURT_MARKER_SCALE
		return
	if captain_hurt_marker.get_parent() != root and is_instance_valid(root):
		if captain_hurt_marker.get_parent() != null:
			captain_hurt_marker.get_parent().remove_child(captain_hurt_marker)
		root.add_child(captain_hurt_marker)
		captain_hurt_marker.z_as_relative = true
		captain_hurt_marker.z_index = 40
		captain_hurt_marker.scale = Vector2.ONE
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2(1280, 720)
	captain_hurt_marker.position = view * 0.5 + captain_hurt_direction * 92.0
	captain_hurt_marker.rotation = captain_hurt_direction.angle() + PI * 0.5

func captain_hurt_probe() -> Dictionary:
	if not is_instance_valid(captain_hurt_marker):
		return {}
	return {"visible": captain_hurt_marker.is_visible_in_tree(), "on_captain": is_instance_valid(GameManager.player) and captain_hurt_marker.get_parent() == GameManager.player, "z": CLARITY.absolute_z(captain_hurt_marker)}


func _refresh_low_hp_warning() -> void:
	var active := is_low_hp_warning_shown() and GameManager.game_running and not (get_tree().paused if is_inside_tree() and get_tree() != null else false)
	for edge in low_hp_edges:
		if is_instance_valid(edge):
			edge.visible = active


func _on_battle_notice(message: String,kind: String,urgent: bool) -> void:
	battle_journal.record(message,kind,urgent)
	if urgent:
		# The battle log keeps the counter window. The warning names the two
		# formations without a second duration that could be mistaken for seal time.
		# R94.3：後半截改成白話「・較慢陣形・反擊 N 秒」，照新字切（舊字也照樣切掉）。
		_on_toast_requested(message.get_slice("・較慢陣形", 0).get_slice("・慢封反擊", 0))


func is_urgent_toast(message: String) -> bool:
	return message.contains("預警") or message.contains("反噬") or message.contains("封隙") or message.contains("護衛") or message.contains("陣形不對")


func has_urgent_toast() -> bool:
	return toast_showing and is_urgent_toast(toast_current_text)


func _on_toast_requested(message: String) -> void:
	if toast_panel == null or toast_label == null:
		return
	if message == "":
		return
	var urgent := is_urgent_toast(message)
	if urgent:
		var insertion := 0
		while insertion < toast_queue.size() and is_urgent_toast(toast_queue[insertion]):
			insertion += 1
		toast_queue.insert(insertion, message)
		if not has_urgent_toast():
			_play_toast_queue()
	else:
		toast_queue.append(message)
	# Loot bursts should not leave old notices playing for half a minute.
	if toast_queue.size() > 4:
		for index in range(toast_queue.size() - 1, -1, -1):
			if not is_urgent_toast(toast_queue[index]):
				toast_queue.remove_at(index)
				break
	if not toast_showing:
		_play_toast_queue()


func _play_toast_queue() -> void:
	toast_showing = not toast_queue.is_empty()
	if not toast_showing:
		toast_panel.visible = false
		return
	toast_token += 1
	toast_current_text = toast_queue.pop_front()
	toast_remaining = 1.5
	toast_label.text = toast_current_text
	var mobile := MOBILE_TUNING.use_mobile_ui(MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size))
	toast_label.add_theme_font_size_override("font_size", 18)
	var view := MOBILE_TUNING.ui_layout_size(get_viewport().get_visible_rect().size)
	BATTLE_LAYOUT.place(toast_panel, BATTLE_LAYOUT.regions(view, mobile).notice)
	# R93.5：一出現就照字和任務列排好位置，第一格就不會蓋住任務列。
	_fit_toast_panel()
	# R51 (integration): place() reset the size; refit even a repeated text.
	_fitted_toast_text = ""
	# R43: an urgent notice headed for the phone top bar never opens the banner,
	# not even for the frame before the bar picks it up.
	var into_bar := is_instance_valid(tactical_hint) and tactical_hint.visible and merges_urgent_notice(view, mobile, is_urgent_toast(toast_current_text))
	# R51: a desktop seal warning folds into the bar when the bar names its wave.
	if not into_bar and is_instance_valid(tactical_hint) and seal_warning_folds(toast_current_text, view):
		_update_tactical_hint()
		into_bar = seal_notice_in_bar
	toast_panel.visible = not get_tree().paused and not formation_picker.visible and not into_bar
	if into_bar:
		_update_tactical_hint()


func _build_version_text() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", "dev"))
	var build_date := str(ProjectSettings.get_setting("application/config/build_date", "local"))
	return "v%s  %s" % [version, build_date]
