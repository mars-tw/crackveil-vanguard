extends SceneTree

## R94 A2：實機手感的震動提示（Haptics.pulse）。用替身攔截震動呼叫來驗證：
## 1. 只在手機原生版震：這台（桌機、無頭）照實際平台判斷不是原生手機；強制當成網頁／桌機時不震、不呼叫替身。
## 2. 開關：PlayerSettings.haptics_enabled 預設開、可存檔讀回；關掉時不震。
## 3. 兩個設定畫面都有「手機震動」開關（暫停設定、主選單設定），和設定同步，按下去會改設定。
## 4. 時機都有呼叫：選到升級卡、隊長倒下、看廣告復活；封隙完成由 A1 在 formation_relay.gd 呼叫 pulse("seal")
##    （該檔還沒有呼叫時列為「待 A1 接上」，有呼叫時檢查）。
## 5. 安卓兩個匯出設定都開了震動權限（permissions/vibrate=true）。

var gm: Node
var settings: Node
var haptics: Script
var checks := 0
var failures: Array[String] = []
var calls: Array = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(180.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _sink(kind: String, ms: int, amplitude: float) -> void:
	calls.append({"kind": kind, "ms": ms, "amplitude": amplitude})


func _kinds() -> Array:
	return calls.map(func(c: Dictionary) -> String: return str(c.kind))


func _hooks(native: int) -> void:
	calls.clear()
	if haptics != null:
		haptics.call("set_test_hooks", native, Callable(self, "_sink"))


func _pulse(kind: String) -> bool:
	return bool(haptics.call("pulse", kind)) if haptics != null else false


func _run() -> void:
	gm = root.get_node("GameManager")
	settings = root.get_node("PlayerSettings")
	var meta: Node = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94a2_haptics_meta_%d.cfg" % Time.get_ticks_usec(), true)
	var settings_path := "user://r94a2_haptics_settings_%d.cfg" % Time.get_ticks_usec()
	settings.debug_use_save_path(settings_path, true)
	haptics = load("res://scripts/services/haptics.gd") if ResourceLoader.exists("res://scripts/services/haptics.gd") else null
	_check(haptics != null, "scripts/services/haptics.gd exists")

	# 1. 平台
	if haptics != null:
		haptics.call("clear_test_hooks")
		_check(not bool(haptics.call("is_native_mobile")), "this desktop/headless run is not treated as a native phone")
	_hooks(0)
	_check(not _pulse("upgrade") and calls.is_empty(), "web / desktop: no vibration and the stub is never called")
	_hooks(1)
	_check(_pulse("upgrade") and _kinds() == ["upgrade"], "native phone: one vibration reaches the stub (%s)" % str(calls))
	_check(not calls.is_empty() and int(calls[0].ms) > 0 and int(calls[0].ms) <= 150, "the upgrade pulse is short (%s ms)" % str(calls[0].ms if not calls.is_empty() else -1))

	# 2. 開關與存檔
	_check(settings.get("haptics_enabled") == true, "haptics are on by default")
	if settings.has_method("set_haptics_enabled"):
		settings.set_haptics_enabled(false)
	_hooks(1)
	_check(not _pulse("upgrade") and calls.is_empty(), "with the setting off nothing vibrates")
	settings.load_settings()
	_check(settings.get("haptics_enabled") == false, "the off setting is saved and loaded back")
	if settings.has_method("set_haptics_enabled"):
		settings.set_haptics_enabled(true)
	_hooks(1)
	_check(_pulse("seal") and _kinds() == ["seal"], "with the setting back on the seal pulse fires")

	# 3. 主選單設定的開關
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	# 主選單的「設定」按鈕打開設定面板
	(menu.get("settings_button") as Button).pressed.emit()
	await _frames(3)
	var menu_check := menu.find_child("MenuHapticsCheck", true, false) as CheckBox
	_check(menu_check != null, "the main menu settings have a 手機震動 toggle")
	if menu_check != null:
		_check(menu_check.text == "手機震動" and menu_check.button_pressed, "the main menu toggle reads 手機震動 and shows ON")
		menu_check.button_pressed = false
		await _frames(1)
		_check(settings.get("haptics_enabled") == false, "switching the main menu toggle off turns haptics off")
		settings.set_haptics_enabled(true)
		await _frames(1)
		_check(menu_check.button_pressed, "the main menu toggle follows a change made elsewhere")
	menu.queue_free()
	await _frames(2)

	# 3b. 暫停設定的開關＋4. 時機：實際戰鬥
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94206
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(844, 390)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	arena.get_node("EnemySpawner").set_process(false)
	var hud: Node = arena.get_node("HUD")
	var pause_check := hud.find_child("PauseHapticsCheck", true, false) as CheckBox
	_check(pause_check != null, "the pause settings page has a 手機震動 toggle")
	if pause_check != null:
		_check(pause_check.text == "手機震動" and pause_check.button_pressed, "the pause toggle reads 手機震動 and shows ON")
		pause_check.button_pressed = false
		await _frames(1)
		_check(settings.get("haptics_enabled") == false, "switching the pause toggle off turns haptics off")
		settings.set_haptics_enabled(true)
		await _frames(1)
		_check(pause_check.button_pressed, "the pause toggle follows a change made in the main menu")

	# 4a. 選到升級卡（實際的升級畫面按鈕）
	var level_screen: CanvasLayer = load("res://scripts/ui/level_up_screen.gd").new()
	root.add_child(level_screen)
	await _frames(2)
	level_screen.show_options([{"id": "r94a2_a", "name": "測試卡 A", "description": "a"}, {"id": "r94a2_b", "name": "測試卡 B", "description": "b"}])
	await _frames(3)
	_hooks(1)
	(level_screen.option_buttons[0] as Button).pressed.emit()
	await _frames(1)
	_check(_kinds() == ["upgrade"], "picking a level-up card pulses once (%s)" % str(_kinds()))
	level_screen.queue_free()

	# 4b. 隊長倒下（正式的死亡流程）
	var leader: Node = gm.player
	_hooks(1)
	leader.current_hp = 0.0
	leader._die()
	var waited := 0
	while not gm.is_game_over and waited < 300:
		await process_frame
		waited += 1
	_check(gm.is_game_over, "the captain's death ends the run")
	_check(_kinds().count("captain_down") == 1, "the captain going down pulses once (%s)" % str(_kinds()))
	var down: Array = calls.filter(func(c: Dictionary) -> bool: return str(c.kind) == "captain_down")
	var card_ms: int = int((haptics.get("PATTERNS") as Dictionary).upgrade.ms) if haptics != null else 0
	_check(not down.is_empty() and int(down[0].ms) > card_ms, "the captain-down pulse is longer than the card pulse")

	# 4c. 看廣告原地復活
	_hooks(1)
	_check(bool(gm.revive_leader_in_place()), "the captain can be revived once")
	await _frames(2)
	_check(_kinds() == ["revive"], "reviving pulses once (%s)" % str(_kinds()))

	# 4d. 封隙完成（A1 的檔）
	var relay_source := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	if relay_source.contains("pulse(\"seal\")"):
		_check(true, "formation_relay.gd calls Haptics.pulse(\"seal\")")
		print("R94A2_HAPTICS_SEAL hooked=true")
	else:
		print("R94A2_HAPTICS_SEAL hooked=false pending=A1 (formation_relay.gd has no pulse(\"seal\") yet; Haptics.pulse(\"seal\") itself is checked above)")

	# 5. 安卓震動權限
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	var android := 0
	for section in presets.get_sections():
		if section.ends_with(".options") or not section.begins_with("preset."):
			continue
		if str(presets.get_value(section, "platform", "")) != "Android":
			continue
		android += 1
		_check(bool(presets.get_value(section + ".options", "permissions/vibrate", false)), "%s (%s) has permissions/vibrate=true" % [section, str(presets.get_value(section, "name", ""))])
	_check(android == 2, "both Android presets were checked (%d)" % android)

	if haptics != null:
		haptics.call("clear_test_hooks")
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_HAPTICS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_HAPTICS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
