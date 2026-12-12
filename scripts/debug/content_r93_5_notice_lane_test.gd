extends SceneTree

## R93.5：戰鬥中的提示框（ToastPanel）不能蓋住上方任務列（TacticalHint）。
## CI 的 content_r51_text_test 在 320×568 失敗：首次封隙教學時任務列有六行，R93.2 把任務列字級下限
## 從 10 提高到 12 之後，直拿 320 寬的任務列長到 y=225，超過提示框固定的起點 y=216，「換陣」提示框
## 蓋住任務列。本機有時過有時不過，是因為教學看過一次就記在存檔裡（tutorial/seal_trade），
## 之後同一份存檔不再顯示教學；CI 每次都是全新存檔，所以每次都失敗。
## 這支不靠時間、也不靠存檔狀態：每個尺寸都用全新存檔、確認教學真的顯示在任務列上，
## 再直接送出提示（「換陣」提示與一則三行的一般提示），之後每一格都量：
## 1. 提示看得到（提示框，或手機橫拿時併進任務列），提示框整個在畫面內；
## 2. 提示框和任務列（照任務列實際需要的高度）不重疊；
## 3. 提示框讓開任務列時只往下縮、不往下長：下緣不超過原本排給它的位置（再往下是封隙標籤等東西
##    讓開提示框後的位置，往下長就換成蓋住它們），字縮小也不小於 12px；
## 教學看過（存檔記下）之後再量一次一般任務列。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(320, 568), Vector2i(360, 640), Vector2i(375, 667), Vector2i(390, 844), Vector2i(430, 932),
	Vector2i(844, 390), Vector2i(667, 375), Vector2i(1366, 600),
]
const FORMATION_TIP := "點按「陣形」換陣；長按直選\n圓陣護衛・楔形反擊・散兵回收"
const LONG_NOTICE := "戰術追獵：星盾重衛\n全隊回復 8 點生命\n陣形正確・隊員增傷 +80%"
const FRAMES := 8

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
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	# R94：新存檔的第一道封隙先走帶領步驟（content_r94_first_run_test 測），陣形教學改在帶領之後出現。
	# 這支測的是陣形教學本身，所以從「帶領已完成」的存檔開始。
	preload("res://scripts/services/first_run_flags.gd").mark_done("seal_guide")
	root.get_node("AudioManager").set_muted(true)
	var save_path := "user://r93_5_notice_lane_%d.cfg" % Time.get_ticks_usec()
	var campaign_path := "user://r93_5_notice_lane_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_save_path = campaign_path
	for size in SIZES:
		var phone := size.x < 900
		TUNING.set_device_hints_override_for_tests({"ua_phone": phone, "ua_mobile": phone, "touch_available": phone, "primary_coarse": phone, "mouse_available": not phone})
		for lesson in [true, false]:
			for notice in [FORMATION_TIP, LONG_NOTICE]:
				# 每一局都用全新存檔：首次封隙教學還沒看過（教學一顯示就會記進存檔）
				meta.debug_use_save_path(save_path, true)
				meta.seal_lesson_seen = not lesson
				await _check_notice(size, lesson, notice)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	for path in [save_path, campaign_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_finish()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _check_notice(size: Vector2i, lesson: bool, notice: String) -> void:
	var name := "%dx%d %s %s" % [size.x, size.y, "lesson" if lesson else "bar", notice.get_slice("\n", 0)]
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 51007
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(4)
	arena.get_node("EnemySpawner").set_process(false)
	for member in gm.squad_manager.get_members():
		member.set_process(false)
		member.set_physics_process(false)
	var hud: Node = arena.get_node("HUD")
	# 第一道封隙的預警中（和 content_r51_text_test 同一個時間點）
	gm.elapsed_time = 474.0
	gm.emit_stats()
	await _frames(3)
	var hint: Label = hud.tactical_hint
	_check(hint.is_visible_in_tree(), "%s: the top bar is shown" % name)
	# R94.1：教學改成白話帶領（「陣形對了：…」或「這道要換成…」）。
	_check((hint.text.contains("陣形對了：") or hint.text.contains("這道要換成")) == lesson, "%s: the first-seal lesson is %s on the top bar (%s)" % [name, "shown" if lesson else "not shown", hint.text.replace("\n", "/")])
	# 直接送出提示，不等遊戲時間
	hud.toast_queue.clear()
	hud.toast_showing = false
	hud._on_toast_requested(notice)
	var viewport_rect := Rect2(Vector2.ZERO, Vector2(size))
	for frame in range(FRAMES):
		await process_frame
		var label := "%s frame %d" % [name, frame + 1]
		var panel: Control = hud.toast_panel
		var in_bar := hint.is_visible_in_tree() and hint.text.contains(notice.get_slice("\n", 0))
		_check((panel.is_visible_in_tree() and hud.toast_current_text == notice) or in_bar, "%s: the notice is shown (as the notice box or on the top bar)" % label)
		if not panel.is_visible_in_tree():
			continue
		var box := panel.get_global_rect()
		_check(viewport_rect.grow(0.5).encloses(box), "%s: the notice %s stays on screen" % [label, str(box)])
		var bar := hint.get_global_rect()
		bar.size.y = maxf(bar.size.y, hint.get_combined_minimum_size().y)
		_check(not box.intersects(bar), "%s: the notice %s does not cover the top bar %s" % [label, str(box), str(bar)])
		var font_size: int = hud.toast_label.get_theme_font_size("font_size")
		_check(font_size >= 12, "%s: the notice text is at least 12 px (%d)" % [label, font_size])
		# 提示框只往下縮、不往下長：下緣不超過上次排提示框時的起點（直拿是提示列的起點，跟著連斬框變；
		# 其他版面是排版的位置）加上 18px 字的高度。
		var fit_key = hud.get("_toast_fit_key")
		if fit_key is Vector2:
			var lane: Rect2 = hud._portrait_notice_lane()
			var natural: Vector2 = hud.toast_size_for_text(notice, float(size.x), hud.toast_label.get_theme_font("font"), 18, lane.size.x if lane.has_area() else -1.0)
			_check(box.end.y <= (fit_key as Vector2).x + natural.y + 0.5, "%s: the notice %s does not reach below its own place (limit %.0f)" % [label, str(box), (fit_key as Vector2).x + natural.y])
	gm.game_running = false
	view.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R93_5_NOTICE_LANE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_5_NOTICE_LANE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
