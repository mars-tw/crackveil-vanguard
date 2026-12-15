extends SceneTree

## R94 A1：戰鬥上方資訊減量與白話、節奏、B 線轉來的版面問題。
## 1. 新手期（第一次過關前）不顯示單純的連斬框與小地圖；頭目、護衛出現時照常顯示頭目血量。過關後恢復。
## 2. 連斬框說明小字不小於 12px（舊寫法寫死 10px）。術語白話：攻擊空檔、發光的圈。
## 3. 兩次商亭至少隔 60 秒（舊寫法第 1 關 115 秒、150 秒連開，只隔 35 秒）。
## 4. 新存檔前 60 秒的選卡不超過 4 次（舊寫法 24 秒就 7 次）。
## 5. 大字提示（關卡名、頭目名、第二階段）不超出畫面、不蓋住上方任務列（舊寫法被手機倍率放大 1.96 倍）。
## 6. 擊殺／金幣大數字放得下（344×882 金幣三位數被切；改成 1.2萬）。
## 7. 手機橫拿：暫停→設定的「複製種子／重看教學」不再被「繼續／撤退」切掉；「選單」展開移到右側、點戰場就收起。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS_PATH := "res://scripts/services/first_run_flags.gd"
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DESKTOP := {"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true}

var gm: Node
var meta: Node
var flags: Script
var checks := 0
var failures: Array[String] = []
var level_times: Array[float] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1200.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	flags = load(FLAGS_PATH) if ResourceLoader.exists(FLAGS_PATH) else null
	gm.level_flash_requested.connect(func() -> void: level_times.append(float(gm.elapsed_time)))
	meta.debug_use_save_path("user://r94_hud_pacing_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_hud_pacing_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	if flags != null:
		flags.call("reset")
	await _novice_hud()
	_plain_words()
	await _shop_gap()
	await _early_level_ups()
	await _banners()
	await _score_numbers()
	await _landscape_pause()
	await _landscape_menu()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	_finish()


func _open(size: Vector2i, hints: Dictionary, seed_value: int, real_scale: bool = false) -> Dictionary:
	var device := hints.duplicate()
	var view_size := size
	if real_scale:
		device["mobile_os"] = true
		device["native_form_factor"] = "phone"
		device["native_ui_size"] = Vector2(size)
		view_size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x))) if size.y > size.x else Vector2i(roundi(720.0 * float(size.x) / float(size.y)), 720)
	TUNING.set_device_hints_override_for_tests(device)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = view_size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	gm.auto_upgrade_enabled = true
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "spawner": arena.get_node("EnemySpawner"), "size": size}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _clear_enemies() -> void:
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") != false:
			(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)


func _novice_hud() -> void:
	var ctx := await _open(Vector2i(390, 844), PHONE, 94301)
	ctx.spawner.set_process(false)
	_clear_enemies()
	var hud: Node = ctx.hud
	var readout: Node = hud.root.find_child("CombatReadout", true, false)
	var minimap: Control = hud.root.find_child("LoopMinimap", true, false)
	gm.combo_count = 30
	gm.combo_last_kill_time = gm.elapsed_time
	await _frames(10)
	gm.combo_last_kill_time = gm.elapsed_time
	readout.call("_refresh")
	check(not readout.visible, "novice HUD: a plain combo count does not open the 連斬 box before the first clear")
	check(not minimap.visible, "novice HUD: the minimap waits for the first clear")
	check(hud.hp_label.is_visible_in_tree() and hud.time_label.is_visible_in_tree() and hud.tactical_hint.is_visible_in_tree(), "novice HUD: HP, time and the objective line stay")
	gm.boss_active = true
	readout.call("_refresh")
	check(readout.visible, "novice HUD: the boss bar still shows when a boss is up")
	gm.boss_active = false
	if flags != null:
		flags.call("mark_done", "novice_hud")
	gm.combo_count = 30
	gm.combo_last_kill_time = gm.elapsed_time
	await _frames(8)
	gm.combo_last_kill_time = gm.elapsed_time
	readout.call("_refresh")
	check(readout.visible and minimap.visible, "after the first clear the 連斬 box and the minimap come back")
	var detail: Label = readout.get("detail")
	check(int(detail.get_theme_font_size("font_size")) >= 12, "the 連斬 note is at least 12 px (%d; was 10)" % int(detail.get_theme_font_size("font_size")))
	var panel: Control = readout.get("panel")
	await _frames(2)
	var detail_rect := detail.get_global_rect()
	var panel_rect := panel.get_global_rect()
	check(panel_rect.grow(0.5).encloses(detail_rect), "the 12 px note fits inside the 連斬 box (%s in %s)" % [str(detail_rect), str(panel_rect)])
	var font := detail.get_theme_font("font")
	check(font.get_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, detail.get_theme_font_size("font_size")).x <= panel_rect.size.x - 20.0, "the note 「%s」 is not cut" % detail.text)
	gm.combo_count = 0
	await _close(ctx)


func _plain_words() -> void:
	var pressure: Node2D = load("res://scripts/services/encounter_pressure.gd").new()
	pressure.kind = "front"
	pressure.started = true
	pressure.phase = "recovery"
	var gap_text := str(pressure.status_text())
	pressure.phase = "active"
	var hit_text := str(pressure.status_text())
	pressure.free()
	check(gap_text.ends_with("攻擊空檔") and not gap_text.contains("攻勢"), "the gap between attacks reads 攻擊空檔 (%s)" % gap_text)
	check(hit_text.ends_with("攻擊中") and not hit_text.contains("攻勢"), "the strike reads 攻擊中 (%s)" % hit_text)
	var relay_src := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	check(not relay_src.contains("\"%s隊長走進封隙中心"), "the seal task says 走進發光的圈, not 封隙中心")


func _shop_gap() -> void:
	if flags != null:
		flags.call("mark_all_done")
	var ctx := await _open(Vector2i(1280, 720), DESKTOP, 94302)
	ctx.spawner.set_process(false)
	var opened: Array[float] = []
	var t := 60.0
	while t < 420.0:
		_clear_enemies()
		gm.gold = 99999
		gm.boss_active = false
		gm.elapsed_time = t
		await process_frame
		if gm.waiting_for_shop:
			opened.append(t)
			ctx.arena.get_node("RiftShopScreen").skip_button.pressed.emit()
			await _frames(2)
		if gm.waiting_for_upgrade or paused:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
		t += 0.5
	check(opened.size() >= 4, "shops keep opening on stage 1 (%s)" % str(opened))
	for i in range(1, opened.size()):
		check(opened[i] - opened[i - 1] >= 59.9, "shops %d and %d are at least 60 s apart (%.1f → %.1f)" % [i, i + 1, opened[i - 1], opened[i]])
	print("R94_SHOP_TIMES %s" % str(opened))
	await _close(ctx)


func _early_level_ups() -> void:
	# 新存檔（等級 1），手機直拿實機比例，真的打 60 秒（自動挑卡只為了不停下來數次數）。
	meta.debug_use_save_path("user://r94_hud_pacing_levels_%d.cfg" % Time.get_ticks_usec(), true)
	meta.seal_lesson_seen = true
	if flags != null:
		flags.call("mark_all_done")
	var ctx := await _open(Vector2i(390, 844), PHONE, 94303, true)
	check(int(gm.level) == 1, "a new save starts at level 1")
	level_times.clear()
	var guard := 0
	while gm.elapsed_time < 60.0 and guard < 9000:
		guard += 1
		await process_frame
		if gm.waiting_for_shop:
			ctx.arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		if paused and not gm.waiting_for_shop:
			gm.waiting_for_upgrade = false
			gm.system_pause_owners.clear()
			paused = false
	var picks := 0
	var first_seven := -1.0
	for i in range(level_times.size()):
		if level_times[i] <= 60.0:
			picks += 1
		if i == 6:
			first_seven = level_times[i]
	print("R94_LEVEL_UPS first60=%d times=%s kills=%d" % [picks, str(level_times), int(gm.kills)])
	check(gm.elapsed_time >= 60.0, "the run reached 60 s")
	check(picks <= 4, "at most 4 level-up choices in the first 60 s (%d at %s)" % [picks, str(level_times)])
	check(picks >= 2, "levelling still happens early (%d in the first 60 s)" % picks)
	await _close(ctx)


func _banners() -> void:
	var cases := [[Vector2i(390, 844), PHONE], [Vector2i(320, 568), PHONE], [Vector2i(915, 412), PHONE], [Vector2i(844, 390), PHONE], [Vector2i(1024, 1366), {"ua_phone": false, "ua_mobile": true, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}], [Vector2i(1280, 720), DESKTOP]]
	for row in cases:
		var size: Vector2i = row[0]
		var ctx := await _open(size, row[1], 94304)
		ctx.spawner.set_process(false)
		var hud: Node = ctx.hud
		gm.elapsed_time = 20.0
		await _frames(3)
		for message in ["第1關・蒼月空庭", "最終頭目・蒼月石鬼", "蒼月石鬼・無盡第 12 波", "phase"]:
			if message == "phase":
				hud._on_boss_phase_transition_requested()
			elif message.begins_with("第"):
				hud._play_stage_title(message)
			else:
				hud._on_boss_intro_requested(message)
			# 等放大動畫（0.9→1 倍）跑完再量
			await _frames(16)
			var label: Label = hud.boss_intro_label
			var name := "%s %dx%d" % [label.text, size.x, size.y]
			var rect := label.get_global_rect()
			var font := label.get_theme_font("font")
			var font_size := label.get_theme_font_size("font_size")
			var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			check(rect.position.x >= 0.0 and rect.end.x <= float(size.x) + 0.5 and rect.position.y >= 0.0 and rect.end.y <= float(size.y), "%s: the banner box %s is on screen" % [name, str(rect)])
			check(width <= rect.size.x + 0.5, "%s: the words (%.0f px at %d) fit the banner (%.0f px)" % [name, width, font_size, rect.size.x])
			check(font_size >= 16, "%s: the banner is at least 16 px (%d)" % [name, font_size])
			var bar: Rect2 = hud.tactical_hint.get_global_rect()
			bar.size.y = maxf(bar.size.y, hud.tactical_hint.get_combined_minimum_size().y)
			check(not rect.intersects(bar), "%s: the banner %s does not cover the objective bar %s" % [name, str(rect), str(bar)])
		await _close(ctx)


func _score_numbers() -> void:
	var sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(344, 882), Vector2i(360, 780), Vector2i(390, 844), Vector2i(430, 932), Vector2i(844, 390), Vector2i(915, 412), Vector2i(1280, 720)]
	for size in sizes:
		var phone := size.x < 1000
		var ctx := await _open(size, PHONE if phone else DESKTOP, 94305)
		ctx.spawner.set_process(false)
		var hud: Node = ctx.hud
		await _frames(2)
		for value in [0, 112, 999, 9999, 12345, 98765, 123456, 12345678]:
			gm.kills = value
			gm.gold = value
			hud._refresh_r33_labels()
			var label: Label = hud.score_label
			var font := label.get_theme_font("font")
			var font_size := label.get_theme_font_size("font_size")
			var name := "score %dx%d value %d (%s)" % [size.x, size.y, value, label.text.replace("\n", "/")]
			for line in label.text.split("\n"):
				check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= label.size.x + 0.5, "%s: 「%s」 fits the %.0f px box" % [name, line, label.size.x])
			check(font_size >= 12, "%s: at least 12 px" % name)
			check(hud.score_panel.get_global_rect().grow(0.5).encloses(label.get_global_rect()), "%s: the numbers stay in their frame" % name)
		check(not hud.score_panel.get_global_rect().intersects(hud.hud_panel.get_global_rect()) and not hud.score_panel.get_global_rect().intersects(hud.pause_button.get_global_rect()), "score %dx%d: the kill/gold frame keeps off HP and pause" % [size.x, size.y])
		await _close(ctx)


func _landscape_pause() -> void:
	for size in [Vector2i(915, 412), Vector2i(844, 390), Vector2i(667, 375), Vector2i(932, 430)]:
		var ctx := await _open(size, PHONE, 94306)
		ctx.spawner.set_process(false)
		var hud: Node = ctx.hud
		gm.set_manual_pause(true)
		await _frames(3)
		hud._show_pause_tab("settings")
		await _frames(6)
		var scroll: ScrollContainer = hud.pause_scroll
		scroll.scroll_vertical = 0
		await _frames(2)
		var area := scroll.get_global_rect()
		for button in [hud.pause_seed_button, hud.pause_guide_button]:
			var rect: Rect2 = (button as Control).get_global_rect()
			check((button as Control).is_visible_in_tree() and area.grow(0.5).encloses(rect), "landscape %dx%d: 「%s」 %s is fully shown without scrolling (page area %s)" % [size.x, size.y, (button as Button).text, str(rect), str(area)])
			for bottom in [hud.pause_resume_button, hud.pause_menu_button]:
				check(not rect.intersects((bottom as Control).get_global_rect()), "landscape %dx%d: 「%s」 is not cut by 「%s」" % [size.x, size.y, (button as Button).text, (bottom as Button).text])
			check((button as Control).size.y >= 44.0, "landscape %dx%d: 「%s」 is at least 44 px tall" % [size.x, size.y, (button as Button).text])
		gm.set_manual_pause(false)
		await _close(ctx)


func _landscape_menu() -> void:
	for size in [Vector2i(915, 412), Vector2i(844, 390), Vector2i(667, 375)]:
		var ctx := await _open(size, PHONE, 94307)
		ctx.spawner.set_process(false)
		var hud: Node = ctx.hud
		await _frames(4)
		var menu: Button = hud.shortcut_menu_button
		check(menu.is_visible_in_tree(), "landscape %dx%d: the 選單 button is there" % [size.x, size.y])
		menu.pressed.emit()
		await _frames(3)
		var items: Array[Control] = []
		var journal: Button = hud.battle_journal.button if is_instance_valid(hud.battle_journal) else null
		if journal != null and journal.is_visible_in_tree():
			items.append(journal)
		check(items.size() >= 1, "landscape %dx%d: the menu opens battle journal (%d buttons)" % [size.x, size.y, items.size()])
		check(not hud.hud_village_button.is_visible_in_tree() and not hud.hud_gacha_button.is_visible_in_tree() and not hud.hud_ad_button.is_visible_in_tree(), "landscape %dx%d: purified HUD hides lobby shortcuts in combat" % [size.x, size.y])
		var view := Rect2(Vector2.ZERO, Vector2(size))
		var middle := Rect2(Vector2(size.x * 0.28, size.y * 0.22), Vector2(size.x * 0.40, size.y * 0.56))
		var others: Array[Rect2] = []
		for control_name in ["ActiveAbilityButton", "FormationButton", "DashButton", "LoopMinimap", "VirtualJoystick", "SummonButton", "PhoneEquipmentButton", "HudMenuButton", "PauseButton", "ScorePanel"]:
			var control := hud.root.find_child(control_name, true, false) as Control
			if control != null and control.is_visible_in_tree():
				others.append(control.get_global_rect())
		for i in range(items.size()):
			var rect := items[i].get_global_rect()
			var name := "landscape %dx%d menu item %s %s" % [size.x, size.y, items[i].name, str(rect)]
			check(view.encloses(rect), "%s: on screen" % name)
			check(rect.get_center().x >= size.x * 0.6, "%s: sits on the right side, not over the middle of the field" % name)
			check(not rect.intersects(middle), "%s: keeps off the middle of the battlefield %s" % [name, str(middle)])
			for other in others:
				check(not rect.intersects(other), "%s: keeps off the control %s" % [name, str(other)])
			for j in range(i + 1, items.size()):
				check(not rect.intersects(items[j].get_global_rect()), "%s: does not overlap %s" % [name, items[j].name])
		# 點戰場中間就收起
		var tap := InputEventScreenTouch.new()
		tap.index = 0
		tap.pressed = true
		tap.position = Vector2(size) * 0.5
		hud._input(tap)
		await _frames(2)
		var still_open := 0
		for item in items:
			if item.is_visible_in_tree():
				still_open += 1
		check(not bool(hud.shortcut_menu_open) and still_open == 0, "landscape %dx%d: tapping the battlefield closes the menu (%d still shown)" % [size.x, size.y, still_open])
		await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_HUD_PACING_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_HUD_PACING_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
