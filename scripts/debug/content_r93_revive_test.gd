extends SceneTree

## R93 P0：戰敗 → 看廣告「滿血原地復活」→ 回到戰場。
## 稽核員兩次重現：回到戰場 HP 0/0、隊長和隊員不見、搖桿無效，只能撤退。
## 這支照玩家實際按的路徑走一遍（結算畫面的廣告鈕 → 看完倒數 → 領取），然後檢查：
## （另外檢查結算剛出現 1.2 秒內點到頁尾按鈕不會跳過結算，稽核員連按技能鍵時被帶走過）
## 隊長與原本存活的隊員都在、HP 上限沿用本局建構、有無敵時間、3 秒後 HP 仍大於 0、搖桿推得動。

var gm: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(120.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	var save_path := "user://r93_revive_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93001
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(844, 390)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(6):
		await process_frame
	arena.get_node("EnemySpawner").set_process(false)
	var leader: Node = gm.player
	_check(leader != null and is_instance_valid(leader), "the run starts with a captain")
	if leader == null:
		_finish()
		return
	var survivors: Array[Node] = []
	for member in gm.squad_manager.get_members():
		if member != leader and is_instance_valid(member) and bool(member.get("is_alive")):
			survivors.append(member)
	# 模擬本局建構：局內升級把隊長 HP 上限加高，復活後要沿用這個上限，不回到初始值。
	leader.max_hp = float(leader.max_hp) + 40.0
	var built_max_hp := float(leader.max_hp)

	# 隊長倒下（走正式的死亡流程：倒地動畫播完才結算）
	leader.current_hp = 0.0
	leader._die()
	var waited := 0
	while not gm.is_game_over and waited < 300:
		await process_frame
		waited += 1
	_check(gm.is_game_over and paused, "the captain's death ends the run and pauses the battle")
	var screen: Node = arena.get_node("GameOverScreen")
	for i in range(3):
		await process_frame
	var ad_button: Button = screen.ad_promo_button
	_check(ad_button != null and ad_button.is_visible_in_tree() and ad_button.text.contains("復活"), "the defeat result offers the revive ad")
	if ad_button == null:
		_finish()
		return

	# P1：結算剛出現時，落在「免費整備／再來一局」上的點擊（手指還在連按技能鍵）不能跳過結算
	_check(screen.is_tap_guard_active(), "the result ignores taps for the first 1.2 s")
	var primary: Button = screen.controls.primary
	var spot := primary.get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = spot
		click.global_position = spot
		view.push_input(click, true)
	await process_frame
	_check(gm.is_game_over and screen.root.visible, "a tap on the footer button right away does not skip the result or the revive offer")
	# 防誤觸用真實時間計算；無頭測試一格可能不到 1 毫秒，所以照時鐘等，不照格數。
	var guard_deadline := Time.get_ticks_msec() + 3000
	while screen.is_tap_guard_active() and Time.get_ticks_msec() < guard_deadline:
		OS.delay_msec(10)
		await process_frame
	_check(not screen.is_tap_guard_active(), "the result accepts taps once the guard ends")

	# 看廣告復活（網頁／桌機是倒數視窗；原生版是真廣告，回呼同一條路）
	ad_button.pressed.emit()
	await process_frame
	var overlay: Node = root.get_node_or_null("AdWatchOverlay")
	_check(overlay != null, "pressing revive opens the ad")
	if overlay != null:
		overlay.advance_time_for_test(5.2)
		var claim := overlay.find_child("AdClaimBtn", true, false) as Button
		_check(claim != null and not claim.disabled, "the reward can be claimed after the countdown")
		if claim != null:
			claim.pressed.emit()
	for i in range(3):
		await process_frame

	_check(not gm.is_game_over and gm.game_running and not paused, "the battle resumes after reviving")
	_check(gm.player == leader and is_instance_valid(leader) and bool(leader.is_alive), "the same captain is back in charge")
	_check(is_equal_approx(float(leader.max_hp), built_max_hp) and is_equal_approx(float(leader.current_hp), built_max_hp), "HP is refilled to this run's built maximum (%.0f / %.0f)" % [float(leader.current_hp), float(leader.max_hp)])
	_check(float(leader.invulnerability_timer) > 2.5, "the captain gets about 3 seconds of invulnerability")
	_check(leader.is_in_group("heroes") and leader.is_in_group("players"), "the captain rejoins the hero groups")
	_check(leader.collision_shape == null or not leader.collision_shape.disabled, "the captain's collision is back on")
	_check(leader.is_physics_processing() and leader.is_processing(), "the captain processes and moves again")
	var visual: Node = leader.get("visual")
	_check(visual == null or (visual.visible and str(visual.get("current_animation_name")) != "death"), "the captain stands up (not stuck in the death pose)")
	_check(not screen.root.visible, "the defeat result closes after reviving")
	var alive_after := 0
	for member in survivors:
		if is_instance_valid(member) and bool(member.get("is_alive")) and member.is_inside_tree():
			alive_after += 1
	_check(alive_after == survivors.size(), "every member alive at the defeat is still with the squad (%d/%d)" % [alive_after, survivors.size()])
	var stats: Dictionary = gm.get_stats()
	_check(float(stats.get("max_hp", 0.0)) > 0.0 and float(stats.get("hp", 0.0)) > 0.0, "the HUD stats no longer read HP 0/0")

	# 3 秒後
	for i in range(180):
		await process_frame
	stats = gm.get_stats()
	_check(float(stats.get("hp", 0.0)) > 0.0 and bool(leader.is_alive) and gm.game_running, "3 seconds later the captain is alive with HP %.0f" % float(stats.get("hp", 0.0)))
	var start: Vector2 = (leader as Node2D).global_position
	gm.set_touch_move_vector(Vector2.RIGHT)
	for i in range(30):
		await physics_frame
	gm.set_touch_move_vector(Vector2.ZERO)
	var moved: float = (leader as Node2D).global_position.distance_to(start)
	_check(moved > 20.0, "the joystick moves the revived captain (%.1f px)" % moved)
	_check(not gm.revive_leader_in_place(), "a run can only be revived once")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R93_REVIVE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_REVIVE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
