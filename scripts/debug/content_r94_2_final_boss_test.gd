extends SceneTree

## R94.2 P1-B：最終頭目出現後找不到、也不靠近（第三次體驗試玩手 112、125、132、136、165：iPhone 8:01 出現，
## 只看得到畫面邊上的小「最終」標籤，往兩個方向走了約 1 分鐘都沒看到本體，13:31 才倒）。
## 舊寫法（ded164b）：最終頭目出生在畫面外隨機一邊（_get_spawn_position），速度 49（隊長 220），玩家往反方向走就永遠追不上。
## 新寫法：
## 1. 出生在畫面裡、離隊長一段距離（畫面短邊 × 0.34，150～340）：上方 32%（任務列、上方提示）、下方 24%（按鈕列）、
##    左右 12% 不放。
## 2. 離隊長超過 260 就往隊長走；超過 300 時速度至少 250、也至少隊長移速的 1.15 倍（不吃緩速、不被打到硬直、不放招）。
## 3. 血量校正照舊從第一次打中才開始算：走過來、找頭目的時間不算進去，也不會因此把血調多。
## 4. 實際打（第 1 關打到 3 分鐘的隊伍；頭目出現後機器人先往反方向走 6 秒、再照常繞圈，不去找頭目；
##    頭目走到 300 以內才照 R94.1 的打法靠近打）：從出現到打倒 45～90 秒（含走過去的時間）。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const FINALE := preload("res://scripts/services/stage_finale.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}

var gm: Node
var meta: Node
var SPAWNER: GDScript
var ENEMY: GDScript
var checks := 0
var failures: Array[String] = []
var evidence := {}


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(1500.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	SPAWNER = load("res://scripts/enemies/enemy_spawner.gd")
	ENEMY = load("res://scripts/enemies/enemy.gd")
	root.get_node("AudioManager").set_muted(true)
	_spot_rule()
	for size in [Vector2i(390, 844), Vector2i(915, 412)]:
		await _spawn_in_view(size)
	await _chases_leader()
	await _recal_from_first_hit()
	await _played_fight()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_2_FINAL_BOSS_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


# 1. 出生點規則（純函式）
func _spot_rule() -> void:
	check(SPAWNER.has_method("final_boss_spot"), "the spawner places the final boss inside the view (final_boss_spot)")
	if not SPAWNER.has_method("final_boss_spot"):
		return
	var all_inside := true
	var all_reach := true
	for view in [Rect2(-360, -780, 720, 1560), Rect2(-700, -320, 1400, 640), Rect2(-500, -660, 1000, 1320)]:
		for i in range(24):
			var leader: Vector2 = view.get_center() + Vector2(0, view.size.y * 0.04)
			var spot: Vector2 = SPAWNER.final_boss_spot(view, leader, TAU * float(i) / 24.0)
			var safe := Rect2(view.position + Vector2(view.size.x * 0.12, view.size.y * 0.32), Vector2(view.size.x * 0.76, view.size.y * 0.44))
			all_inside = all_inside and safe.grow(0.5).has_point(spot)
			var reach := clampf(minf(view.size.x, view.size.y) * 0.34, 150.0, 340.0)
			all_reach = all_reach and spot.distance_to(leader) <= reach + 0.5 and spot.distance_to(leader) >= 120.0
	check(all_inside, "every spawn spot is inside the view, clear of the top 32%, the bottom 24% and the sides")
	check(all_reach, "every spawn spot keeps a fair distance from the captain (120-340)")


func _new_save() -> void:
	meta.debug_use_save_path("user://r94_2_boss_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_boss_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_clears.clear()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true


func _open(size: Vector2i, seed_value: int) -> Dictionary:
	var hints := PHONE.duplicate()
	hints["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed_value
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x)))
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(4)
	gm.auto_upgrade_enabled = true
	return {"view": view, "arena": arena, "spawner": arena.get_node("EnemySpawner")}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.auto_upgrade_enabled = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(3)


func _call_final_boss(spawner: Node) -> Node:
	gm.boss_spawned = true
	gm.boss_killed = true
	gm.boss_active = false
	spawner.set("boss_spawned", true)
	return spawner.call("_spawn_final_boss")


func _screen_point(node: Node2D) -> Vector2:
	return node.get_viewport().get_canvas_transform() * node.global_position


func _unpause() -> void:
	if gm.waiting_for_upgrade or paused:
		gm.waiting_for_upgrade = false
		gm.system_pause_owners.clear()
		paused = false


# 1b. 真的叫出來：在畫面裡（直拿、橫拿）
func _spawn_in_view(size: Vector2i) -> void:
	_new_save()
	var label := "%dx%d" % [size.x, size.y]
	var ctx := await _open(size, 94221)
	var spawner: Node = ctx.spawner
	spawner.set_process(false)
	gm.elapsed_time = 480.0
	var in_view := 0
	var tries := 6
	var rows := []
	for i in range(tries):
		var boss: Node = await _call_final_boss(spawner)
		if boss == null:
			continue
		await physics_frame
		var screen := _screen_point(boss as Node2D)
		var view_size: Vector2 = (ctx.view as SubViewport).get_visible_rect().size
		var inside := screen.x > view_size.x * 0.08 and screen.x < view_size.x * 0.92 and screen.y > view_size.y * 0.28 and screen.y < view_size.y * 0.8
		if inside:
			in_view += 1
		rows.append({"x": snappedf(screen.x / view_size.x, 0.01), "y": snappedf(screen.y / view_size.y, 0.01), "distance": roundi((boss as Node2D).global_position.distance_to(gm.player.global_position))})
		root.get_node("EntityFactory").release_enemy(boss)
		gm.final_boss_spawned = false
		await physics_frame
	evidence["spawn " + label] = rows
	check(in_view == tries, "%s: the final boss appears inside the view, below the top HUD and above the buttons (%d of %d: %s)" % [label, in_view, tries, str(rows)])
	await _close(ctx)


# 2. 往隊長走、追得上
func _chases_leader() -> void:
	check(ENEMY.has_method("final_boss_speed"), "the final boss has a catch-up speed (final_boss_speed)")
	if ENEMY.has_method("final_boss_speed"):
		check(is_equal_approx(float(ENEMY.final_boss_speed(49.0, 200.0, 220.0)), 49.0), "near the captain it keeps its own pace (49)")
		check(float(ENEMY.final_boss_speed(49.0, 800.0, 220.0)) >= 250.0, "far from the captain it moves at least 250")
		check(float(ENEMY.final_boss_speed(49.0, 800.0, 300.0)) > 300.0, "it outruns a captain with move-speed upgrades (300)")
	_new_save()
	var ctx := await _open(Vector2i(390, 844), 94222)
	var spawner: Node = ctx.spawner
	spawner.set_process(false)
	gm.elapsed_time = 480.0
	var boss: Node2D = await _call_final_boss(spawner) as Node2D
	check(boss != null, "the final boss spawns")
	if boss == null:
		await _close(ctx)
		return
	# 不讓隊伍打它（只看它怎麼走）
	boss.set("max_hp", 1.0e9)
	boss.set("hp", 1.0e9)
	var start_distance := boss.global_position.distance_to(gm.player.global_position)
	# 隊長往遠離頭目的方向一直走 12 秒（像試玩時往反方向找）
	var away: Vector2 = (gm.player.global_position - boss.global_position).normalized()
	var start := float(gm.elapsed_time)
	var max_distance := start_distance
	while float(gm.elapsed_time) < start + 12.0 and gm.game_running:
		gm.set_touch_move_vector(away)
		await process_frame
		_unpause()
		max_distance = maxf(max_distance, boss.global_position.distance_to(gm.player.global_position))
	var fleeing_end := boss.global_position.distance_to(gm.player.global_position)
	# 再停下來：頭目要走到隊長身邊
	gm.set_touch_move_vector(Vector2.ZERO)
	var arrive := -1.0
	var stop_at := float(gm.elapsed_time)
	while float(gm.elapsed_time) < stop_at + 15.0 and gm.game_running:
		await process_frame
		_unpause()
		if boss.global_position.distance_to(gm.player.global_position) <= 200.0:
			arrive = float(gm.elapsed_time) - stop_at
			break
	evidence["chase"] = {"start": roundi(start_distance), "max_while_fleeing": roundi(max_distance), "after_12s_fleeing": roundi(fleeing_end), "arrive_after_stop": snappedf(arrive, 0.1)}
	check(max_distance <= 600.0, "while the captain walks away for 12 s the final boss stays within 600 (max %.0f; it starts at %.0f)" % [max_distance, start_distance])
	check(arrive >= 0.0 and arrive <= 8.0, "once the captain stops, the final boss reaches the squad within 8 s (%.1f s)" % arrive)
	await _close(ctx)


# 3. 血量校正從第一次打中才算
func _recal_from_first_hit() -> void:
	_new_save()
	var ctx := await _open(Vector2i(390, 844), 94223)
	var spawner: Node = ctx.spawner
	spawner.set_process(false)
	gm.elapsed_time = 480.0
	var boss: Node = await _call_final_boss(spawner)
	check(boss != null, "the final boss spawns for the HP check")
	if boss == null:
		await _close(ctx)
		return
	var full := float(boss.get("max_hp"))
	# 60 秒都沒打到（在找頭目）：不校正、不改血量
	for i in range(60):
		gm.elapsed_time = 480.0 + float(i + 1)
		gm._tick_final_boss_recal()
	check(is_equal_approx(float(boss.get("max_hp")), full) and int(gm.final_boss_recal_index) == 0, "60 s without a hit changes nothing (HP %.0f / %.0f, recal %d)" % [float(boss.get("max_hp")), full, int(gm.final_boss_recal_index)])
	# 第 60 秒第一次打中，之後每秒打 full/80
	var dps := full / 80.0
	var hit_at := float(gm.elapsed_time)
	boss.set("hp", full - dps)
	gm._tick_final_boss_recal()
	for i in range(15):
		gm.elapsed_time = hit_at + float(i + 1)
		boss.set("hp", maxf(1.0, float(boss.get("hp")) - dps))
		gm._tick_final_boss_recal()
	var factor := float(gm.final_boss_recal_factor)
	# 照「開打 15 秒」算的倍率（不是「出現 75 秒」）
	var expected := float(FINALE.final_boss_recal_factor(dps * 16.0, 15.0, 15.0, full - dps * 16.0, 0))
	var if_from_spawn := float(FINALE.final_boss_recal_factor(dps * 16.0, 75.0, 75.0, full - dps * 16.0, 0))
	evidence["recal"] = {"factor": snappedf(factor, 0.001), "expected_from_first_hit": snappedf(expected, 0.001), "if_counted_from_spawn": snappedf(if_from_spawn, 0.001)}
	check(absf(factor - expected) < 0.02, "the HP check counts from the first hit, not from the spawn (%.3f, expected %.3f; from the spawn it would be %.3f)" % [factor, expected, if_from_spawn])
	check(factor <= 1.0 + 0.001, "a slower fight than planned never makes the boss tougher (%.3f)" % factor)
	await _close(ctx)


# 4. 真的打：3 分鐘的隊伍，出現後先往反方向走 12 秒，之後照常繞圈，不去找頭目
func _played_fight() -> void:
	_new_save()
	var ctx := await _open(Vector2i(390, 844), 94303)
	var arena: Node = ctx.arena
	var spawner: Node = ctx.spawner
	gm.set_auto_battle(true, false)
	var guard := 0
	while gm.elapsed_time < 185.0 and guard < 40000 and gm.game_running:
		guard += 1
		gm.set_touch_move_vector(Vector2.RIGHT.rotated(float(gm.elapsed_time) * 0.35) * 0.8)
		await process_frame
		if gm.waiting_for_shop:
			arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		_unpause()
	var boss: Node2D = await _call_final_boss(spawner) as Node2D
	check(boss != null, "the final boss can be called for the played fight")
	if boss == null:
		await _close(ctx)
		return
	var start := float(gm.elapsed_time)
	var away: Vector2 = (gm.player.global_position - boss.global_position).normalized()
	var first_close := -1.0
	guard = 0
	while guard < 40000 and gm.game_running and is_instance_valid(boss) and boss.get("is_active") == true and float(boss.get("hp")) > 0.0 and gm.elapsed_time < start + 150.0:
		guard += 1
		var t := float(gm.elapsed_time) - start
		# 還沒看到頭目：先往反方向走 6 秒，再照常繞圈（不知道頭目在哪）；頭目走到 300 以內（畫面裡）之後才照 R94.1 的打法靠近打。
		if first_close < 0.0:
			gm.set_touch_move_vector(away * 0.8 if t < 6.0 else Vector2.RIGHT.rotated(float(gm.elapsed_time) * 0.35) * 0.8)
		else:
			var offset: Vector2 = boss.global_position - gm.player.global_position
			gm.set_touch_move_vector(offset.normalized() * 0.8 if offset.length() > 170.0 else offset.normalized().orthogonal() * 0.6)
		await process_frame
		if gm.waiting_for_shop:
			arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		_unpause()
		if first_close < 0.0 and is_instance_valid(boss) and boss.global_position.distance_to(gm.player.global_position) <= 300.0:
			first_close = float(gm.elapsed_time) - start
	var seconds := float(gm.elapsed_time) - start
	var killed: bool = bool(gm.get("final_boss_killed")) or gm.stage_victory_pending or not is_instance_valid(boss) or float(boss.get("hp")) <= 0.0
	evidence["fight"] = {"seconds": snappedf(seconds, 0.1), "killed": killed, "first_within_300": snappedf(first_close, 0.1), "level": int(gm.level), "members": gm.squad_manager.get_members().size(), "recal": snappedf(float(gm.final_boss_recal_factor), 0.001)}
	check(killed and seconds >= 45.0 and seconds <= 90.0, "the 3-minute team beats the final boss 45-90 s after it appears, walking included (%.1f s, killed %s)" % [seconds, str(killed)])
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_FINAL_BOSS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_FINAL_BOSS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
