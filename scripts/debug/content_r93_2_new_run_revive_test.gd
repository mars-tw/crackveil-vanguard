extends SceneTree

## R93.2：用過一次廣告復活後，之後開的新局都不再出現復活鍵。
## 原因是 run_revive_used 只在地圖關卡入口歸零；主選單「開始遊戲」與出擊整備「依此出擊」都沒歸零。
## 這支照玩家路徑走：第 1 局用掉復活 → 回主選單 → 開始遊戲 → 倒下時要有復活鍵；
## 再用掉一次 → 回主選單 → 出擊整備「依此出擊」（真的點按鈕）→ 倒下時也要有復活鍵。

const MENU_SCENE := "res://scenes/ui/MainMenu.tscn"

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
	create_timer(180.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_2_new_run_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 第 1 局：主選單「開始遊戲」
	change_scene_to_file(MENU_SCENE)
	var menu: Node = await _wait_scene("MainMenu")
	_check(menu != null, "the main menu opens")
	if menu == null:
		_finish()
		return
	menu._on_start_pressed()
	var arena: Node = await _enter_arena(menu)
	_check(arena != null, "開始遊戲 starts a run")
	if arena == null:
		_finish()
		return
	var screen: Node = await _defeat(arena)
	_check(_revive_offered(screen), "the first run offers the revive ad")
	_check(gm.revive_leader_in_place(), "the first run can revive once")
	await _frames(3)
	screen = await _defeat(arena)
	_check(not _revive_offered(screen), "a second defeat in the same run offers no revive")

	# 第 2 局：結算回主選單 → 開始遊戲（稽核員重現的路徑）
	menu = await _back_to_menu(screen)
	_check(menu != null, "the result returns to the main menu")
	if menu == null:
		_finish()
		return
	_close_preparation(menu)
	menu._on_start_pressed()
	arena = await _enter_arena(menu)
	_check(arena != null, "開始遊戲 starts the second run")
	if arena == null:
		_finish()
		return
	_check(not gm.run_revive_used, "a new run from 開始遊戲 resets the used revive")
	screen = await _defeat(arena)
	_check(_revive_offered(screen), "after reviving last run, the new run from the main menu offers the revive again")
	_check(gm.revive_leader_in_place(), "the second run can revive once")
	await _frames(3)
	screen = await _defeat(arena)
	_check(not _revive_offered(screen), "the second run's revive is used up")

	# 第 3 局：結算回主選單 → 出擊整備 → 真的點「依此出擊」
	menu = await _back_to_menu(screen)
	_check(menu != null, "the result returns to the main menu again")
	if menu == null:
		_finish()
		return
	menu._open_build_preparation()
	await _frames(3)
	var preparation: Node = menu.get_node_or_null("BuildPreparation")
	_check(preparation != null and preparation.root.visible, "the build preparation page opens")
	if preparation == null:
		_finish()
		return
	# 整備頁剛打開有 1.2 秒防誤觸，等它結束再點（照時鐘等）
	await _wait_guard(preparation.tap_guard)
	_check(not preparation.tap_guard.is_active(), "the preparation tap guard ends")
	_click(root, _center(preparation.controls.launch))
	arena = await _enter_arena(menu)
	_check(arena != null, "依此出擊 starts the third run")
	if arena == null:
		_finish()
		return
	_check(not gm.run_revive_used, "a run launched from the preparation page resets the used revive")
	screen = await _defeat(arena)
	_check(_revive_offered(screen), "after reviving last run, the run launched from 依此出擊 offers the revive again")

	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _wait_scene(scene_name: String) -> Node:
	for i in range(240):
		await process_frame
		if current_scene != null and current_scene.name == scene_name and current_scene.is_node_ready():
			await _frames(4)
			return current_scene
	return null


## 從主選單開局：如果主選單先把整備頁打開（有新的免費解鎖），就照玩家一樣點「依此出擊」。
func _enter_arena(menu: Node) -> Node:
	for i in range(300):
		await process_frame
		if current_scene != null and current_scene != menu and current_scene.name == "Arena" and current_scene.is_node_ready():
			await _frames(6)
			return current_scene
		var preparation: Node = menu.get_node_or_null("BuildPreparation") if is_instance_valid(menu) else null
		if preparation != null and preparation.root.visible:
			await _wait_guard(preparation.tap_guard)
			_click(root, _center(preparation.controls.launch))
	return null


func _defeat(arena: Node) -> Node:
	var spawner := arena.get_node_or_null("EnemySpawner")
	if spawner != null:
		spawner.set_process(false)
	var leader: Node = gm.player
	if leader == null or not is_instance_valid(leader):
		return null
	leader.current_hp = 0.0
	leader._die()
	var waited := 0
	while not gm.is_game_over and waited < 400:
		await process_frame
		waited += 1
	await _frames(3)
	return arena.get_node("GameOverScreen")


## 防誤觸用真實時間計算；無頭測試一格可能不到 1 毫秒，所以照時鐘等（每格停 10 毫秒，免得空轉太多格）。
func _wait_guard(guard: Node) -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while guard.is_active() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
		await process_frame


func _revive_offered(screen: Node) -> bool:
	if screen == null or not gm.is_game_over:
		return false
	var button: Button = screen.ad_promo_button
	return button != null and button.is_visible_in_tree() and not button.disabled and button.text.contains("復活")


func _back_to_menu(screen: Node) -> Node:
	await _wait_guard(screen.tap_guard)
	screen.main_menu_button.pressed.emit()
	return await _wait_scene("MainMenu")


func _close_preparation(menu: Node) -> void:
	var preparation: Node = menu.get_node_or_null("BuildPreparation")
	if preparation != null and preparation.root.visible:
		preparation._close()


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _click(target: Viewport, spot: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.position = spot
		click.global_position = spot
		target.push_input(click, true)


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_NEW_RUN_REVIVE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_NEW_RUN_REVIVE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
