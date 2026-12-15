extends CanvasLayer

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const WEB_REACHABILITY_PROBE := preload("res://scripts/services/qa_bridge.gd")

const SAVE_PATH := "user://crackveil_guide.cfg"
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")
const BATTLE_LAYOUT := preload("res://scripts/ui/battle_layout.gd")
# R94.1：提示卡內文自己量寬度斷行（網頁版引擎斷出「約 8／分鐘」「打一圈／。」，體驗試玩手 003、橫 002）。
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")

var root: Control
var backdrop: ColorRect
var panel: Panel
var title_label: Label
var body_label: Label
var actions_box: VBoxContainer
var navigation_box: HBoxContainer
var dont_show_check: CheckBox
var previous_button: Button
var start_button: Button
var page_index: int = 0
# R94：第一次開遊戲的兩張情境提示卡：1 怎麼移動、2 怎麼過關。
# R94.3（第三次體驗試玩 P2-2：提示卡出現時計時照跑、怪物照打）：這兩張卡出現時暫停戰鬥，按「知道了」才繼續
# （第二張也按完才恢復）。之後的提示（封隙帶領、陣形教學）照舊不暫停。暫停被別的畫面收掉時，照原本的規則自己換下一張。
const COACH_PAUSE_OWNER := "first_coach"
# 自動測試（設了 QA 設定檔的無頭回歸）沒有人按「知道了」，暫停會讓幾十支開戰場的舊測試停住：
# 測試環境照 R94 不暫停，要驗暫停的測試把 pause_in_tests 打開（content_r94_3_coach_pause_test、content_r94_first_run_test）。
# 玩家的遊戲（網頁、手機、桌機）一律暫停。
static var pause_in_tests := false
# 開局後先跑 COACH_PAUSE_DELAY 秒再暫停：戰場、按鈕與任務列先排好、怪物先出來，停住的畫面才完整。
const COACH_PAUSE_DELAY := 0.35
var coach_pause_pending := false
var coach_pausing := false
var coach_dim: ColorRect
var coach_root: Control
var coach_panel: PanelContainer
var coach_title: Label
var coach_body: Label
var coach_button: Button
var coach_step := -1
var coach_started_at := -1.0
var coach_card_started_at := -1.0
var coach_start_position := Vector2.INF
var coach_history: Array[String] = []
# 提示卡內文原文（畫面上的字是照卡片寬度斷好行的版本）。
var coach_body_source := ""
const COACH_CARD_SECONDS := 7.0
const COACH_MOVE_DISTANCE := 100.0

# R94：教學從 6 頁減成 3 頁（操作＋兩頁），用白話寫：怎麼過關、隊伍與升級。
const DECISION_PAGES: Array[Dictionary] = [
	{
		"title": "怎麼過關",
		"body": "撐到最終頭目出現，打倒它就過關。地上發光的圈是封隙：隊長走進去站好，可以回血、拿金幣，還會削弱最終頭目。三道封隙都完成，最終頭目會提早出現。"
	},
	{
		"title": "隊伍與升級",
		"body": "升級時選一張卡強化隊伍，也可能招募新隊員。隊長倒下就撤退，記得保護隊長。敵人要出招時，點陣形鈕換陣，守得住也打得快。"
	}
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 45
	_build_ui()
	if not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)
	# R33 starts with a playable encounter; the full guide remains available
	# through the pause menu instead of blocking the first slash with six pages.
	root.visible = false


func start_coach() -> void:
	if coach_root == null:
		_build_coach()
	coach_step = 0
	coach_started_at = GameManager.elapsed_time
	coach_pause_pending = coach_pauses_game()
	_show_coach_card()


static func coach_pauses_game() -> bool:
	return pause_in_tests or not WEB_REACHABILITY_PROBE.qa_active()


func _hold_coach_pause() -> void:
	coach_pausing = true
	if GameManager.has_method("_request_system_pause"):
		GameManager._request_system_pause(COACH_PAUSE_OWNER)


func _release_coach_pause() -> void:
	coach_pause_pending = false
	if not coach_pausing:
		return
	coach_pausing = false
	if GameManager.system_pause_owners.has(COACH_PAUSE_OWNER):
		GameManager._release_system_pause(COACH_PAUSE_OWNER)


## 提示卡正在讓戰鬥暫停（給測試與版面看）。
func coach_holds_pause() -> bool:
	return coach_pausing and GameManager.system_pause_owners.has(COACH_PAUSE_OWNER)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if coach_root != null and coach_root.visible:
			get_viewport().set_input_as_handled()
			_finish_coach()
		elif root != null and root.visible:
			get_viewport().set_input_as_handled()
			_dismiss_guide()


func _exit_tree() -> void:
	_release_coach_pause()


func coach_active() -> bool:
	return coach_step >= 0


func _build_coach() -> void:
	coach_root = Control.new()
	coach_root.name = "FirstRunCoach"
	coach_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(coach_root)
	# 暫停時戰場稍微變暗，看得出遊戲停了；不擋點擊（卡片上的「知道了」才是繼續）。
	coach_dim = ColorRect.new()
	coach_dim.name = "CoachDim"
	coach_dim.color = Color(0.0, 0.02, 0.05, 0.32)
	coach_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	coach_dim.visible = false
	coach_root.add_child(coach_dim)
	coach_panel = PanelContainer.new()
	coach_panel.name = "CoachCard"
	coach_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.10, 0.92)
	style.border_color = Color("ffd98a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	coach_panel.add_theme_stylebox_override("panel", style)
	coach_root.add_child(coach_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	coach_panel.add_child(column)
	# 標題與「知道了」同一排，卡片矮一點，橫拿也放得進下方中間的空位。
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	coach_title = Label.new()
	coach_title.add_theme_font_size_override("font_size", 18)
	coach_title.add_theme_color_override("font_color", Color("ffd98a"))
	coach_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(coach_title)
	coach_body = Label.new()
	coach_body.autowrap_mode = TextServer.AUTOWRAP_OFF
	coach_body.add_theme_font_size_override("font_size", 16)
	coach_body.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	column.add_child(coach_body)
	coach_button = Button.new()
	coach_button.name = "CoachOkButton"
	coach_button.text = "知道了"
	coach_button.focus_mode = Control.FOCUS_NONE
	coach_button.custom_minimum_size = Vector2(112, 44)
	coach_button.add_theme_font_size_override("font_size", 16)
	coach_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_button.pressed.connect(_next_coach_card)
	header.add_child(coach_button)
	coach_root.visible = false


static func coach_card_text(step_index: int, touch: bool, minutes: int) -> Dictionary:
	if step_index == 0:
		return {"title": "怎麼操作 1/2", "body": ("拖左下搖桿移動，隊友會跟著你。按住「旋斬」打一圈。" if touch else "用 WASD 移動，隊友會跟著你。按住空白鍵旋斬。")}
	return {"title": "怎麼過關 2/2", "body": "撐到最終頭目出現（約 %d 分鐘），打倒它就過關。發光的圈能回血、拿金幣。" % maxi(1, minutes)}


func _show_coach_card() -> void:
	if coach_root == null or coach_step < 0:
		return
	var limit := float(GameManager.stage_time_limit()) if GameManager.has_method("stage_time_limit") else 480.0
	var card := coach_card_text(coach_step, MOBILE_TUNING.has_confirmed_touch(), roundi(maxf(60.0, limit) / 60.0))
	coach_title.text = str(card.title)
	coach_body_source = str(card.body)
	coach_body.text = coach_body_source
	coach_history.append(str(card.title))
	coach_card_started_at = GameManager.elapsed_time
	if is_instance_valid(GameManager.player):
		coach_start_position = (GameManager.player as Node2D).global_position
	coach_root.visible = true
	_layout_coach()
	call_deferred("_publish_coach_probe")


# 網頁 QA 版（網址加測試參數）讓自動測試找得到「知道了」（tools/test_r33_web_smoke.mjs）。
func _publish_coach_probe() -> void:
	if coach_panel == null or not is_inside_tree():
		return
	WEB_REACHABILITY_PROBE.publish("coach", get_viewport().get_visible_rect().size, {"ok": coach_button}, {"visible": coach_root.visible and coach_panel.visible and coach_step >= 0, "step": coach_step, "paused": coach_holds_pause()})


func _next_coach_card() -> void:
	if coach_step < 0:
		return
	coach_step += 1
	if coach_step >= 2:
		_finish_coach()
		return
	_show_coach_card()


func _finish_coach() -> void:
	coach_step = -1
	if coach_root != null:
		coach_root.visible = false
	_release_coach_pause()
	FIRST_RUN_FLAGS.mark_done(FIRST_RUN_FLAGS.COACH_CARDS)
	call_deferred("_publish_coach_probe")


func _process(_delta: float) -> void:
	if coach_step < 0 or coach_root == null:
		return
	var result_showing := false
	var cur_tree := get_tree()
	if cur_tree != null and cur_tree.root != null:
		for screen_name in ["StageVictoryScreen", "GameOverScreen"]:
			var scr := cur_tree.root.find_child(screen_name, true, false)
			if scr != null:
				var scr_root: Variant = scr.get("root")
				if scr_root is Control and (scr_root as Control).visible:
					result_showing = true
					break
	if GameManager.is_game_over or result_showing:
		_finish_coach()
		return
	# R94.3：只有提示卡自己讓戰鬥暫停時照樣顯示；暫停選單、升級卡這類別的畫面打開時先收起來。
	var holding := coach_holds_pause()
	var others: bool = bool(GameManager.get("manual_paused")) or GameManager.system_pause_owners.size() > (1 if holding else 0)
	var blocked := (get_tree().paused and (not holding or others)) or not GameManager.game_running or (root != null and root.visible)
	coach_panel.visible = not blocked
	if coach_dim != null:
		coach_dim.visible = holding and not blocked
	if blocked:
		return
	_layout_coach()
	if coach_pause_pending and GameManager.elapsed_time >= coach_started_at + COACH_PAUSE_DELAY:
		coach_pause_pending = false
		_hold_coach_pause()
		call_deferred("_publish_coach_probe")
		return
	if holding or coach_pause_pending:
		# 暫停中只等「知道了」，不照時間或移動自己換下一張。
		return
	var relay: Node = GameManager.tactical_director.get("relay") if is_instance_valid(GameManager.tactical_director) else null
	# 第一道封隙的帶領步驟開始時，提示卡讓位給地上的箭頭。
	if is_instance_valid(relay) and relay.has_method("guide_active") and bool(relay.guide_active()):
		_finish_coach()
		return
	var shown := GameManager.elapsed_time - coach_card_started_at
	if coach_step == 0 and is_instance_valid(GameManager.player) and coach_start_position != Vector2.INF and (GameManager.player as Node2D).global_position.distance_to(coach_start_position) >= COACH_MOVE_DISTANCE and shown >= 1.5:
		_next_coach_card()
	elif shown >= COACH_CARD_SECONDS:
		_next_coach_card()


# 卡片放在戰場空的地方，不壓任何 HUD 按鈕與資訊框：
# 直拿先試隊長下方、搖桿上方，放不下就放上方任務列下面（讓開右側按鈕列）；
# 橫拿先試下方左右兩群按鈕中間，再試上方任務列下面、左側。位置照 HUD 實際的按鈕算（同一套版面單位）。
const COACH_BLOCKERS := ["HUDPanel", "ScorePanel", "PauseButton", "TimeLabel", "TacticalHint", "VirtualJoystick", "SummonButton", "PhoneEquipmentButton", "HudMenuButton", "DashButton", "FormationButton", "ActiveAbilityButton", "HudVillageButton", "HudAdButton", "HudGachaButton", "LoopMinimap", "EquipmentPanel", "AutoBattleButton", "CaptainEnergyReadout"]
const COACH_SIDE := 12.0
const COACH_GAP := 8.0

func _hud_root() -> Control:
	var hud: Node = GameManager.arena.get_node_or_null("HUD") if is_instance_valid(GameManager.arena) else null
	var hud_root: Variant = hud.get("root") if hud != null else null
	return hud_root as Control if hud_root is Control else null


func _hud_rect(control_name: String) -> Rect2:
	var hud_root := _hud_root()
	if hud_root == null:
		return Rect2()
	var control := hud_root.find_child(control_name, true, false) as Control
	return control.get_global_rect() if control != null and control.is_visible_in_tree() else Rect2()


func _coach_blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var hud_root := _hud_root()
	if hud_root == null:
		return out
	for control_name in COACH_BLOCKERS:
		var rect := _hud_rect(control_name)
		if rect.has_area():
			out.append(rect)
	for button in hud_root.find_children("*", "Button", true, false):
		if (button as Control).is_visible_in_tree():
			out.append((button as Control).get_global_rect())
	var readout := hud_root.find_child("CombatReadout", true, false) as Control
	if readout != null and readout.is_visible_in_tree() and readout.get("panel") is Control:
		out.append((readout.get("panel") as Control).get_global_rect())
	return out


# 這個寬度下卡片要多高（標題列 44、內文照字型量行數）。
func coach_height(width: float, body_size: int) -> float:
	var font := coach_body.get_theme_font("font") if coach_body != null else null
	var body_h := float(body_size) * 1.45 * 2.0
	if font != null and coach_body != null:
		body_h = font.get_multiline_string_size(coach_body_lines(width - 24.0, body_size), HORIZONTAL_ALIGNMENT_LEFT, -1, body_size).y
	return 8.0 + 44.0 + 4.0 + ceilf(body_h) + 8.0 + 10.0


# 標題列（標題＋「知道了」）最少要多寬。
func coach_min_width(narrow: bool) -> float:
	var font := coach_title.get_theme_font("font") if coach_title != null else null
	var title_w := 110.0
	if font != null:
		title_w = font.get_string_size(coach_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16 if narrow else 18).x
	return title_w + (88.0 if narrow else 112.0) + 8.0 + 24.0


func _band_clear(rect: Rect2, blockers: Array[Rect2]) -> bool:
	for blocker in blockers:
		if rect.intersects(blocker.grow(-0.5)):
			return false
	return true


# 候選位置：{rect: 可用範圍, from_bottom: 卡片貼下緣}
func coach_candidates(view: Vector2) -> Array[Dictionary]:
	var insets := MOBILE_TUNING.safe_insets(view)
	var stick := _hud_rect("VirtualJoystick")
	if not stick.has_area():
		stick = MOBILE_TUNING.joystick_rect(view, Vector2(188, 188))
	var top_band := 0.0
	for control_name in ["HUDPanel", "ScorePanel", "PauseButton", "TimeLabel", "TacticalHint"]:
		var rect := _hud_rect(control_name)
		if rect.has_area():
			top_band = maxf(top_band, rect.end.y)
	var hud_root := _hud_root()
	if hud_root != null:
		var readout := hud_root.find_child("CombatReadout", true, false) as Control
		if readout != null and readout.is_visible_in_tree() and readout.get("panel") is Control:
			top_band = maxf(top_band, (readout.get("panel") as Control).get_global_rect().end.y)
	var left_edge := COACH_SIDE + float(insets.left)
	var right_edge := view.x - COACH_SIDE - float(insets.right)
	var bottom_edge := view.y - COACH_GAP - float(insets.bottom)
	var out: Array[Dictionary] = []
	if view.y > view.x:
		var width := minf(right_edge - left_edge, 380.0)
		var bottom := stick.position.y - COACH_GAP
		for control_name in ["DashButton", "FormationButton", "SummonButton", "PhoneEquipmentButton", "ActiveAbilityButton"]:
			var rect := _hud_rect(control_name)
			if rect.has_area() and rect.position.y > view.y * 0.5:
				bottom = minf(bottom, rect.position.y - COACH_GAP)
		var top := view.y * 0.5 + 70.0
		out.append({"rect": Rect2((view.x - width) * 0.5, top, width, bottom - top), "from_bottom": false})
		# 上方：任務列下面，右側讓開戰報／村莊那一排
		var right := right_edge
		for control_name in ["HudVillageButton", "HudAdButton", "HudGachaButton", "LoopMinimap"]:
			var rect := _hud_rect(control_name)
			if rect.has_area():
				right = minf(right, rect.position.x - COACH_GAP)
		if hud_root != null:
			for button in hud_root.find_children("*", "Button", true, false):
				var rect := (button as Control).get_global_rect()
				if (button as Control).is_visible_in_tree() and rect.position.x > view.x * 0.6 and rect.end.y > top_band and rect.position.y < view.y * 0.6:
					right = minf(right, rect.position.x - COACH_GAP)
		out.append({"rect": Rect2(left_edge, top_band + COACH_GAP, right - left_edge, view.y * 0.6 - top_band), "from_bottom": false})
		return out
	# 橫拿：下方兩群按鈕中間
	var left := stick.end.x + COACH_GAP
	var right_l := right_edge
	for control_name in ["SummonButton", "PhoneEquipmentButton", "HudMenuButton"]:
		var rect := _hud_rect(control_name)
		if rect.has_area() and rect.get_center().x < view.x * 0.5:
			left = maxf(left, rect.end.x + COACH_GAP)
	for control_name in ["DashButton", "FormationButton", "ActiveAbilityButton", "EquipmentPanel"]:
		var rect := _hud_rect(control_name)
		if rect.has_area() and rect.get_center().x > view.x * 0.5:
			right_l = minf(right_l, rect.position.x - COACH_GAP)
	out.append({"rect": Rect2(left, top_band + COACH_GAP, right_l - left, bottom_edge - top_band - COACH_GAP), "from_bottom": true})
	# 左下按鈕列上方（窄的橫拿畫面下方中間不夠寬時）
	var row_top := bottom_edge
	for control_name in ["SummonButton", "PhoneEquipmentButton", "HudMenuButton"]:
		var rect := _hud_rect(control_name)
		if rect.has_area() and rect.get_center().x < view.x * 0.5:
			row_top = minf(row_top, rect.position.y - COACH_GAP)
	out.append({"rect": Rect2(stick.end.x + COACH_GAP, top_band + COACH_GAP, right_l - stick.end.x - COACH_GAP, row_top - top_band - COACH_GAP), "from_bottom": true})
	# 上方任務列下面的中間
	out.append({"rect": Rect2(view.x * 0.28, top_band + COACH_GAP, view.x * 0.44, view.y * 0.5 - top_band), "from_bottom": false})
	# 左側：資訊框下面、搖桿上面
	out.append({"rect": Rect2(left_edge, top_band + COACH_GAP, minf(view.x * 0.4, 340.0), stick.position.y - COACH_GAP - top_band - COACH_GAP), "from_bottom": false})
	return out


# 選第一個放得下又不壓 HUD 的位置；都不行就選可用高度最大的那個。
func coach_rect(view: Vector2) -> Rect2:
	var blockers := _coach_blockers()
	var best := Rect2()
	var best_room := -INF
	for body_size in [16, 14]:
		for candidate in coach_candidates(view):
			var area: Rect2 = candidate.rect
			if area.size.x < coach_min_width(area.size.x < 280.0):
				continue
			var width := minf(area.size.x, 420.0)
			var x := area.position.x + (area.size.x - width) * 0.5
			var height := coach_height(width, body_size)
			var y := area.end.y - height if bool(candidate.from_bottom) else area.position.y
			var card := Rect2(x, y, width, height)
			if height <= area.size.y and _band_clear(card, blockers):
				_coach_body_size = body_size
				_coach_from_bottom = bool(candidate.from_bottom)
				return card
			if area.size.y - height > best_room:
				best_room = area.size.y - height
				best = card
	_coach_body_size = 14
	_coach_from_bottom = false
	return best


var _coach_body_size := 16
var _coach_from_bottom := false

# 內文照寬度自己斷行：數字和量詞不拆、句號逗號不放行首（text_fit.gd）。
func coach_body_lines(room: float, body_size: int) -> String:
	var font := coach_body.get_theme_font("font") if coach_body != null else null
	return TEXT_FIT.wrap_text(font, body_size, coach_body_source, room - 1.0) if font != null else coach_body_source

func _layout_coach() -> void:
	if coach_panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	var view := MOBILE_TUNING.apply_web_canvas_scale(self, viewport_size, root)
	# 每格重排（只在開局這幾秒）：自動換行的內文要等容器排過一次寬度，高度才量得準。
	var card := coach_rect(view)
	# 窄卡片：標題 16px、「知道了」88 寬（仍 ≥44 高）。內文寬度固定，換行後的高度才量得準。
	var narrow := card.size.x < 280.0
	coach_title.add_theme_font_size_override("font_size", 16 if narrow else 18)
	coach_button.custom_minimum_size = Vector2(88.0 if narrow else 112.0, 44.0)
	coach_body.add_theme_font_size_override("font_size", _coach_body_size)
	coach_body.custom_minimum_size = Vector2(maxf(40.0, card.size.x - 24.0), 0.0)
	coach_body.text = coach_body_lines(maxf(40.0, card.size.x - 24.0), _coach_body_size)
	coach_panel.custom_minimum_size = Vector2(card.size.x, 0.0)
	coach_panel.position = card.position
	coach_panel.reset_size()
	coach_panel.size.x = card.size.x
	# 貼下緣的卡片照實際高度往上排。
	if _coach_from_bottom:
		coach_panel.position.y = card.end.y - coach_panel.size.y


func coach_probe() -> Dictionary:
	return {"active": coach_active(), "step": coach_step, "visible": coach_root != null and coach_root.visible and coach_panel.visible, "rect": coach_panel.get_global_rect() if coach_panel != null else Rect2(), "history": coach_history.duplicate(), "title": coach_title.text if coach_title != null else "", "body": coach_body_source, "body_lines": coach_body.text if coach_body != null else "", "button": coach_button.get_global_rect() if coach_button != null else Rect2()}


func _build_ui() -> void:
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	backdrop = ColorRect.new()
	backdrop.name = "OpaqueBackdrop"
	# R30 R1-03：簡報是最高層 modal；不透出先建立的契約標題、HUD 或戰場。
	backdrop.color = Color(0.004, 0.008, 0.02, 1.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)

	panel = Panel.new()
	panel.name = "Panel"
	root.add_child(panel)

	title_label = Label.new()
	title_label.text = "裂隙先鋒簡報"
	title_label.anchor_left = 0.0
	title_label.anchor_right = 1.0
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", Color(0.74, 0.97, 1.0, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.36, 0.55, 0.85))
	title_label.add_theme_constant_override("outline_size", 2)
	panel.add_child(title_label)

	body_label = Label.new()
	body_label.text = _controls_page_text()
	body_label.anchor_left = 0.0
	body_label.anchor_right = 1.0
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_font_size_override("font_size", 20)
	panel.add_child(body_label)

	actions_box = VBoxContainer.new()
	actions_box.name = "GuideActions"
	actions_box.add_theme_constant_override("separation", 14)
	panel.add_child(actions_box)

	dont_show_check = CheckBox.new()
	dont_show_check.text = "不再顯示"
	dont_show_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_box.add_child(dont_show_check)
	navigation_box = HBoxContainer.new()
	navigation_box.add_theme_constant_override("separation", 12)
	actions_box.add_child(navigation_box)

	previous_button = Button.new()
	previous_button.text = "上一頁"
	previous_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	previous_button.pressed.connect(_on_previous_pressed)
	navigation_box.add_child(previous_button)

	start_button = Button.new()
	start_button.text = "開始行動"
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.pressed.connect(_on_start_pressed)
	navigation_box.add_child(start_button)
	_refresh_page()
	_apply_responsive_layout()


func _on_start_pressed() -> void:
	if page_index < DECISION_PAGES.size():
		page_index += 1
		_refresh_page()
		_apply_responsive_layout()
		return
	_dismiss_guide()


func _dismiss_guide() -> void:
	if AudioManager != null and AudioManager.has_method("unlock_audio"):
		AudioManager.unlock_audio()
	if dont_show_check.button_pressed:
		_save_disabled()
		FIRST_RUN_FLAGS.mark_done(FIRST_RUN_FLAGS.COACH_CARDS)
	root.visible = false
	_publish_reachability_probe(get_viewport().get_visible_rect().size)


func _on_previous_pressed() -> void:
	if page_index == 0:
		_dismiss_guide()
		return
	page_index = max(0, page_index - 1)
	_refresh_page()
	_apply_responsive_layout()


func force_show() -> void:
	if root == null:
		return
	page_index = 0
	if dont_show_check != null:
		dont_show_check.button_pressed = false
	_refresh_page()
	root.visible = true


func _refresh_page() -> void:
	if title_label == null or body_label == null or start_button == null:
		return
	if page_index <= 0:
		title_label.text = "裂隙先鋒簡報 1/%d" % (DECISION_PAGES.size() + 1)
		body_label.text = _controls_page_text()
	else:
		var page := DECISION_PAGES[page_index - 1]
		title_label.text = "%s %d/%d" % [str(page.get("title", "")), page_index + 1, DECISION_PAGES.size() + 1]
		body_label.text = str(page.get("body", ""))
	start_button.text = "開始行動" if page_index >= DECISION_PAGES.size() else "下一頁"
	if previous_button != null:
		previous_button.visible = true
		previous_button.text = "直接出擊" if page_index == 0 else "上一頁"


func _controls_page_text() -> String:
	if MOBILE_TUNING.has_confirmed_touch():
		return "拖左下搖桿移動，隊友會跟上\n按住右下「旋斬」，放開回能\n點陣形鈕換陣，長按直選\n走進地上發光的圈完成封隙"
	return "WASD／方向鍵移動，隊友會跟上\n按住空白鍵旋斬，放開回能\nQ 換陣；長按陣形按鈕直選\n走進地上發光的圈完成封隙"


func _is_disabled() -> bool:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return false
	return bool(config.get_value("guide", "disabled", false))


func _save_disabled() -> void:
	var config := ConfigFile.new()
	config.set_value("guide", "disabled", true)
	var error := config.save(SAVE_PATH)
	if error != OK:
		printerr("GUIDE_SETTINGS_SAVE_FAIL: %s" % error)
		if GameManager != null and GameManager.has_method("queue_toast"):
			GameManager.queue_toast("教學偏好無法保存，請檢查瀏覽器儲存權限。")


func _apply_responsive_layout() -> void:
	if panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1280.0, 720.0)
	viewport_size = MOBILE_TUNING.apply_web_canvas_scale(self, viewport_size, root)
	var portrait := viewport_size.y > viewport_size.x
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	var touch_height := MOBILE_TUNING.touch_target(viewport_size)
	_refresh_page()
	var panel_width: float = min(viewport_size.x - (24.0 if mobile else 32.0), 600.0 if not portrait else 430.0)
	var panel_height: float = 360.0 if not portrait else 440.0
	if mobile:
		panel_height = min(viewport_size.y - 24.0, 560.0 if portrait else 384.0)

	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_width * 0.5
	panel.offset_right = panel_width * 0.5
	panel.offset_top = -panel_height * 0.5
	panel.offset_bottom = panel_height * 0.5

	for control in [title_label, body_label, actions_box]:
		control.anchor_top = 0.0
		control.anchor_bottom = 0.0

	title_label.offset_top = 20.0 if mobile and portrait else 14.0 if mobile else 22.0
	title_label.offset_bottom = title_label.offset_top + (52.0 if mobile and portrait else 38.0 if mobile else 40.0)
	title_label.add_theme_font_size_override("font_size", (24 if portrait else 20) if mobile else (26 if portrait else 28))

	body_label.offset_left = 22.0 if mobile else 30.0
	body_label.offset_right = -body_label.offset_left
	body_label.offset_top = title_label.offset_bottom + (12.0 if mobile else 14.0)
	var control_height := touch_height
	var action_gap := 16.0 if mobile else 12.0
	var action_rows := 2.0
	var action_height := control_height * action_rows + action_gap * (action_rows - 1.0)
	var action_width: float = min(panel_width - (48.0 if mobile else 72.0), 360.0)
	var action_bottom_margin := 18.0 if mobile else 20.0
	var actions_top := panel_height - action_height - action_bottom_margin
	actions_box.add_theme_constant_override("separation", int(action_gap))
	actions_box.anchor_left = 0.5
	actions_box.anchor_right = 0.5
	actions_box.offset_left = -action_width * 0.5
	actions_box.offset_right = action_width * 0.5
	actions_box.offset_top = actions_top
	actions_box.offset_bottom = actions_top + action_height
	dont_show_check.custom_minimum_size = Vector2(action_width, control_height)
	if previous_button != null:
		previous_button.custom_minimum_size = Vector2((action_width - 12.0) * 0.5, control_height)
	start_button.custom_minimum_size = Vector2((action_width - 12.0) * 0.5, control_height)
	body_label.offset_bottom = actions_top - (14.0 if mobile else 16.0)
	var ui_multiplier := _ui_scale_multiplier()
	body_label.add_theme_font_size_override("font_size", int(round(float(16 if mobile else (18 if portrait else 20)) * ui_multiplier)))
	MOBILE_TUNING.apply_control_tree(root, viewport_size)
	if mobile:
		title_label.add_theme_font_size_override("font_size", 24 if portrait else 20)
		body_label.add_theme_font_size_override("font_size", int(round(20.0 * ui_multiplier)))
		dont_show_check.add_theme_font_size_override("font_size", int(round(float(16 if portrait else 15) * ui_multiplier)))
		if previous_button != null:
			previous_button.add_theme_font_size_override("font_size", int(round(float(17 if portrait else 15) * ui_multiplier)))
		start_button.add_theme_font_size_override("font_size", int(round(float(18 if portrait else 16) * ui_multiplier)))
	_apply_accessibility_palette()
	call_deferred("_publish_reachability_probe", viewport_size)


func _publish_reachability_probe(viewport_size: Vector2) -> void:
	WEB_REACHABILITY_PROBE.publish("guide", viewport_size, {
		"start": start_button,
		"dont_show": dont_show_check,
		"previous": previous_button,
		"skip": previous_button if page_index == 0 else null
	}, {
		"visible": root != null and root.visible
	})


func _ui_scale_multiplier() -> float:
	if PlayerSettings != null and PlayerSettings.has_method("get_ui_scale_multiplier"):
		return float(PlayerSettings.get_ui_scale_multiplier())
	return 1.0


func _apply_accessibility_palette() -> void:
	var high_contrast := PlayerSettings != null and bool(PlayerSettings.get("high_contrast_enabled"))
	panel.modulate = Color(1.0, 1.0, 1.0, 0.98 if high_contrast else 0.96)
	for label in [title_label, body_label]:
		if label == null:
			continue
		if high_contrast:
			label.add_theme_color_override("font_color", Color.WHITE)
			label.add_theme_color_override("font_outline_color", Color.BLACK)
			label.add_theme_constant_override("outline_size", 3)
		else:
			label.remove_theme_constant_override("outline_size")
