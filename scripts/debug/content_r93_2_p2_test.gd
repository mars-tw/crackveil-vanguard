extends SceneTree

## R93.2 稽核小問題的回歸測試：
## 1. 開局「戰報 N」鈕被手機通用倍率放大、壓到村莊鍵（直 095、橫 045）。
## 2. 衝刺鈕只剩一個「衝」字（橫 114、116）。
## 3. 廣告倒數結束後標題還寫「倒數中」（直 012、橫 043）。
## 4. 勝利結算領完 2 倍殘響，「現有」殘響沒更新（橫 044）。
## 5. 橫向十連抽第 10 張卡被切掉、不能捲動，「收下全部」跑到畫面外（橫 101、102）。
## 6. 網頁版補給頁寫著開發說明「原生 AdMob 版改為選看激勵廣告」。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const AD_OVERLAY := preload("res://scripts/ui/ad_watch_overlay.gd")
const PHONE_HINTS := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const VIEWS := [Vector2i(390, 844), Vector2i(844, 390)]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_2_p2_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE_HINTS)
	for size in VIEWS:
		await _check_hud(size)
		await _check_gacha(size)
	await _check_ad_title()
	await _check_double_claim()
	await _check_card_swipe()
	_check(not AD_REWARDS.has_native_ad_sdk(), "the test runs without the native ad SDK (web wording)")
	var label := AD_REWARDS.runtime_mode_label()
	_check(not label.contains("AdMob") and not label.contains("原生"), "the web supply page has no developer wording (%s)" % label)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


func _rect(control: Control) -> Rect2:
	var xf := control.get_global_transform_with_canvas()
	return Rect2(xf.origin, control.size * xf.get_scale())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


# ---------- 1、2：戰報鈕與衝刺鈕 ----------

func _check_hud(size: Vector2i) -> void:
	var name := "portrait" if size.y > size.x else "landscape"
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93204
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := _view(size)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(8)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	# 開局：HUD 重排（含手機通用倍率）之後，還沒有任何戰報進來
	hud._apply_responsive_layout()
	await _frames(2)
	var journal_button: Button = hud.battle_journal.button
	var expected := roundi(12 * root.get_node("PlayerSettings").get_ui_scale_multiplier())
	_check(journal_button.get_theme_font_size("font_size") == expected, "%s: right after the HUD layout 戰報 keeps its %d px font (%d)" % [name, expected, journal_button.get_theme_font_size("font_size")])
	var village: Button = hud.hud_village_button
	if village != null and village.is_visible_in_tree() and journal_button.is_visible_in_tree():
		_check(not _rect(journal_button).intersects(_rect(village)), "%s: 戰報 %s does not cover the village button %s" % [name, str(_rect(journal_button)), str(_rect(village))])
	# 衝刺鈕：另一次手機通用倍率套用之後（沒有重排版面），字級與大小也要回到 16 px、56×48
	var dash: Button = hud.dash_button
	_check(dash != null and dash.is_visible_in_tree(), "%s: the dash button shows on a phone" % name)
	if dash != null:
		MOBILE_TUNING.apply_control_tree(hud.root, Vector2(size))
		await _frames(2)
		_check(dash.get_theme_font_size("font_size") == 16, "%s: the dash font stays 16 px after the phone scaling pass (%d)" % [name, dash.get_theme_font_size("font_size")])
		_check(dash.size.is_equal_approx(Vector2(56, 48)), "%s: the dash button stays 56×48 (%s)" % [name, str(dash.size)])
		# 按過之後按鈕會停在 hover／pressed 等狀態；每個狀態的外框內距都要放得下「衝刺」兩個字
		var font := dash.get_theme_font("font")
		var text_w := font.get_string_size("衝刺", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style := dash.get_theme_stylebox(state)
			var room := dash.size.x - (style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT) if style != null else 0.0)
			_check(text_w <= room, "%s: 衝刺 fits the dash button in the %s state (%.1f / %.1f px)" % [name, state, text_w, room])
		_check(dash.focus_mode == Control.FOCUS_NONE, "%s: the dash button keeps no focus after a tap" % name)
	gm.game_running = false
	view.queue_free()
	await _frames(2)


# ---------- 5：十連抽 ----------

func _check_gacha(size: Vector2i) -> void:
	var name := "portrait" if size.y > size.x else "landscape"
	var view := _view(size)
	var results := []
	for i in range(10):
		results.append({"rarity": ["N", "R", "SR", "SSR"][i % 4], "category_label": "小廢物寵物", "name": "第 %d 張" % (i + 1), "is_new": true, "category": "relic", "id": "r93_2_card_%d" % i})
	var overlay: CanvasLayer = load("res://scripts/ui/gacha_reveal_overlay.gd").new()
	overlay.set("_results", results)
	overlay.set("_note", "10 連抽")
	view.add_child(overlay)
	await _frames(3)
	overlay._finish_reveal()
	await _frames(3)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var action: Button = overlay._action_btn
	_check(screen.encloses(_rect(action)), "%s: 收下全部 stays on screen %s" % [name, str(_rect(action))])
	var scroll: ScrollContainer = overlay._cards_scroll
	var scroll_rect := _rect(scroll)
	_check(screen.encloses(scroll_rect), "%s: the card area stays on screen %s" % [name, str(scroll_rect)])
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(2)
	var last: Control = overlay._card_nodes[overlay._card_nodes.size() - 1]
	var last_rect := _rect(last)
	_check(scroll_rect.grow(1.0).encloses(last_rect), "%s: scrolling to the end shows the 10th card %s inside %s" % [name, str(last_rect), str(scroll_rect)])
	view.queue_free()
	await _frames(2)


# ---------- 3：廣告倒數標題 ----------

func _check_ad_title() -> void:
	var earned := [0]
	var overlay: CanvasLayer = AD_OVERLAY.present(self, "victory_2x_loot", func(_id: String) -> void: earned[0] += 1)
	await _frames(2)
	var title: Label = overlay.find_child("AdWatchTitle", true, false) if overlay != null else null
	_check(title != null and title.text.contains("倒數中"), "the ad title counts down first (%s)" % (title.text if title != null else "missing"))
	if overlay != null:
		overlay.advance_time_for_test(AD_OVERLAY.WATCH_DURATION_SEC + 0.5)
		_check(title != null and not title.text.contains("倒數中") and title.text.contains("完成"), "after the countdown the title no longer says 倒數中 (%s)" % (title.text if title != null else "missing"))
		var claim := overlay.find_child("AdClaimBtn", true, false) as Button
		if claim != null:
			claim.pressed.emit()
	await _frames(3)
	_check(earned[0] == 1, "the countdown reward is still granted once")


# ---------- 4：2 倍殘響後的「現有」 ----------

func _check_double_claim() -> void:
	var view := _view(Vector2i(844, 390))
	var screen: Node = load("res://scenes/ui/StageVictoryScreen.tscn").instantiate()
	view.add_child(screen)
	await _frames(2)
	meta.shards = 1000
	var summary := {"stage_name": "測試關", "kills": 10, "elapsed_time": 60.0, "squad_alive": 3, "squad_total": 3, "echo_shards_earned": 120, "echo_progress": meta.get_progress_summary()}
	screen.show_summary(summary)
	await _frames(2)
	_check(screen.summary_label.text.contains("現有 1000"), "the victory shows 現有 1000 before claiming")
	var button: Button = screen.ad_promo_button
	_check(button != null and button.is_visible_in_tree(), "the victory offers 2x echoes")
	if button != null:
		screen._on_ad_promo_pressed()
		await _frames(2)
		var overlay := root.get_node_or_null("AdWatchOverlay")
		if overlay != null:
			overlay.advance_time_for_test(AD_OVERLAY.WATCH_DURATION_SEC + 0.5)
			var claim := overlay.find_child("AdClaimBtn", true, false) as Button
			if claim != null:
				claim.pressed.emit()
		await _frames(3)
		_check(int(meta.shards) == 1120, "claiming 2x adds the bonus (%d)" % int(meta.shards))
		_check(screen.summary_label.text.contains("現有 1120"), "the result's 現有 echoes update right after the claim")
	view.queue_free()
	await _frames(2)


# ---------- 7：滑動卡片清單不會選走卡片（設備稽核 D2 第 3 項） ----------

func _check_card_swipe() -> void:
	var view := _view(Vector2i(390, 844))
	var screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	view.add_child(screen)
	await _frames(2)
	var picked := [0]
	screen.upgrade_selected.connect(func(_upgrade: Dictionary) -> void: picked[0] += 1)
	screen.show_options([{"id": "a", "name": "測試甲", "description": "x"}, {"id": "b", "name": "測試乙", "description": "y"}, {"id": "c", "name": "測試丙", "description": "z"}])
	await _frames(4)
	# R94.1：等升級卡的防誤觸（0.5 秒）結束，這裡測的是滑動與點擊本身。
	var guard_wait := 0
	while screen.has_method("is_tap_guard_active") and bool(screen.call("is_tap_guard_active")) and guard_wait < 600:
		guard_wait += 1
		await process_frame
		OS.delay_msec(5)
	var card: Button = screen.option_buttons[1]
	_check(card.mouse_filter == Control.MOUSE_FILTER_PASS, "level-up cards pass the swipe to the scroll list")
	var spot := _rect(card).get_center()
	_mouse(view, spot, true)
	for step in range(1, 5):
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = spot + Vector2(0, -10.0 * step)
		motion.global_position = motion.position
		motion.relative = Vector2(0, -10)
		view.push_input(motion, true)
	_mouse(view, spot + Vector2(0, -40), true, false)
	await _frames(2)
	_check(picked[0] == 0 and screen.root.visible, "a swipe that starts on a card does not pick it")
	# R94.1：升級卡出現後 0.5 秒內不接受點擊（防誤觸），等它結束再點。
	var guard := 0
	while screen.has_method("is_tap_guard_active") and bool(screen.call("is_tap_guard_active")) and guard < 600:
		guard += 1
		await process_frame
		OS.delay_msec(5)
	_mouse(view, spot, true)
	_mouse(view, spot, true, false)
	await _frames(2)
	_check(picked[0] == 1, "a plain tap on a card still picks it (%d)" % picked[0])
	view.queue_free()
	await _frames(2)


func _mouse(view: SubViewport, spot: Vector2, _left: bool, down: bool = true) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	click.position = spot
	click.global_position = spot
	view.push_input(click, true)


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_P2_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_P2_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
