extends SceneTree

## R94 A1：封隙標記看得到。
## 1. 第一關第一道封隙在直拿手機上一開局就在看得到戰場的地方：上方資訊列下緣以下、下方按鈕區上緣以上，
##    也不壓在任何按鈕下（舊寫法放在出生點右邊 +140，壓到右側「補給」那一排）。
## 2. 封隙被搖桿、衝刺鈕蓋住（截圖手 030、036），或貼在下方按鈕區時，畫面安全範圍內要有方向箭頭與距離（公尺）；
##    箭頭本身不落在上方資訊列或下方按鈕區。舊寫法：搖桿與衝刺鈕不算擋住，邊距只看 110 個畫面像素，
##    而且直拿 390 寬時箭頭的擺放範圍寬度是負的，箭頭根本畫不出來。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const PORTRAITS: Array[Vector2i] = [Vector2i(390, 844), Vector2i(320, 568), Vector2i(360, 780), Vector2i(430, 932)]
const TOP_PANELS := ["HUDPanel", "ScorePanel", "TimeLabel", "TacticalHint", "PauseButton"]
const BOTTOM_CONTROLS := ["VirtualJoystick", "SummonButton", "PhoneEquipmentButton", "DashButton", "FormationButton", "ActiveAbilityButton"]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	meta.debug_use_save_path("user://r94_seal_marker_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_seal_marker_campaign_%d.cfg" % Time.get_ticks_usec()
	# 這支量標記本身：用看過帶領的存檔（帶領只改第一道封隙的完成條件，不改位置與箭頭）。
	meta.seal_lesson_seen = true
	for size in PORTRAITS:
		await _first_seal_spot(size)
	for size in [Vector2i(390, 844), Vector2i(360, 780)]:
		await _covered_seal(size, "VirtualJoystick")
		await _covered_seal(size, "DashButton")
		await _covered_seal(size, "bottom_gap")
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	_finish()


# 手機實機的比例：畫布寬 1280（canvas_items 縮放後），介面照 CSS 尺寸排（native_ui_size），
# 世界座標換到畫面上的大小才和網頁版、實機一樣（SubViewport 不會套用專案的 stretch）。
func _open(size: Vector2i) -> Dictionary:
	var hints := PHONE.duplicate()
	hints["mobile_os"] = true
	hints["native_form_factor"] = "phone"
	hints["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(hints)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94101
	gm.system_pause_owners.clear()
	var view := SubViewport.new()
	view.size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x)))
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(4)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	_clear_enemies()
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "size": size}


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


func _rect(hud: Node, control_name: String) -> Rect2:
	var control := hud.root.find_child(control_name, true, false) as Control
	return control.get_global_rect() if control != null and control.is_visible_in_tree() else Rect2()


# 版面單位：上方資訊列下緣、下方按鈕區上緣（這支自己量，不用遊戲裡的函式）。
func _bands(hud: Node, size: Vector2) -> Vector2:
	var top := 0.0
	var bottom := size.y
	for control_name in TOP_PANELS:
		var rect := _rect(hud, control_name)
		if rect.has_area():
			top = maxf(top, rect.end.y)
	for control_name in BOTTOM_CONTROLS:
		var rect := _rect(hud, control_name)
		if rect.has_area() and rect.position.y > size.y * 0.5:
			bottom = minf(bottom, rect.position.y)
	return Vector2(top, bottom)


# 畫面像素換成介面版面單位（HUD 按鈕的座標）。
func _px(relay: Node) -> float:
	return relay.get_viewport().get_visible_rect().size.x / TUNING.ui_layout_size(relay.get_viewport().get_visible_rect().size).x


func _screen(relay: Node, world: Vector2) -> Vector2:
	return (relay.get_viewport().get_canvas_transform() * world) / _px(relay)


func _world_scale(relay: Node) -> float:
	return relay.get_viewport().get_canvas_transform().x.length() / _px(relay)


func _seal_rect(relay: Node) -> Rect2:
	var half: float = float(relay.CAPTAIN_RADIUS) * _world_scale(relay)
	return Rect2(_screen(relay, relay.anchor) - Vector2.ONE * half, Vector2.ONE * half * 2.0)


func _first_seal_spot(size: Vector2i) -> void:
	var ctx := await _open(size)
	var hud: Node = ctx.hud
	var relay: Node = ctx.relay
	await _frames(6)
	var label := "first seal %dx%d" % [size.x, size.y]
	var bands := _bands(hud, Vector2(size))
	var seal := _seal_rect(relay)
	check(seal.position.y >= bands.x and seal.end.y <= bands.y, "%s: the seal %s sits between the top bar (%.0f) and the bottom controls (%.0f)" % [label, str(seal), bands.x, bands.y])
	check(Rect2(Vector2.ZERO, Vector2(size)).encloses(seal), "%s: the seal %s is on screen" % [label, str(seal)])
	for control in hud.root.find_children("*", "Button", true, false):
		if (control as Control).is_visible_in_tree():
			check(not seal.intersects((control as Control).get_global_rect()), "%s: the seal %s is not under the button %s %s" % [label, str(seal), control.name, str((control as Control).get_global_rect())])
	check(not seal.intersects(_rect(hud, "LoopMinimap")), "%s: the seal is not under the minimap" % label)
	await _close(ctx)


func _covered_seal(size: Vector2i, cover: String) -> void:
	var ctx := await _open(size)
	var hud: Node = ctx.hud
	var relay: Node = ctx.relay
	var label := "seal under %s %dx%d" % [cover, size.x, size.y]
	gm.elapsed_time = float(relay.OPEN_TIMES[0]) + 1.0
	await _frames(4)
	var target := Vector2.ZERO
	if cover == "bottom_gap":
		var bands := _bands(hud, Vector2(size))
		target = Vector2(size.x * 0.5, bands.y + (size.y - bands.y) * 0.45)
	else:
		var rect := _rect(hud, cover)
		target = rect.get_center()
		check(rect.has_area(), "%s: the control is on screen" % label)
	# 把隊長移到讓封隙中心正好落在 target 的位置。
	for attempt in range(3):
		var xf: Transform2D = relay.get_viewport().get_canvas_transform()
		var world_target: Vector2 = xf.affine_inverse() * (target * _px(relay))
		gm.player.global_position += relay.anchor - world_target
		var camera := gm.player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			camera.reset_smoothing()
			camera.force_update_scroll()
		await _frames(3)
	for member in gm.squad_manager.get_members():
		if member != gm.player:
			member.global_position = gm.player.global_position + Vector2(30, 0)
	await _frames(6)
	var seal_at := _screen(relay, relay.anchor)
	check(seal_at.distance_to(target) <= 24.0, "%s: the fixture put the seal at %s (wanted %s)" % [label, str(seal_at), str(target)])
	check(bool(relay.pointer_needed()), "%s: a seal under %s counts as hidden" % [label, cover])
	var marks: Dictionary = relay.get("pointer_marks")
	check(not marks.is_empty(), "%s: the edge pointer is drawn" % label)
	if marks.is_empty():
		await _close(ctx)
		return
	var badge_center: Vector2 = (relay.get_viewport().get_canvas_transform() * relay.get_global_transform() * Vector2(marks.point)) / _px(relay)
	var badge_half := 28.0 * _world_scale(relay)
	var badge := Rect2(badge_center - Vector2.ONE * badge_half, Vector2.ONE * badge_half * 2.0)
	var bands2 := _bands(hud, Vector2(size))
	check(badge.position.y >= bands2.x - 0.5 and badge.end.y <= bands2.y + 0.5, "%s: the pointer %s sits between the top bar (%.0f) and the bottom controls (%.0f)" % [label, str(badge), bands2.x, bands2.y])
	for control_name in BOTTOM_CONTROLS + TOP_PANELS:
		var rect := _rect(hud, control_name)
		if rect.has_area():
			check(not badge.intersects(rect), "%s: the pointer %s keeps off %s %s" % [label, str(badge), control_name, str(rect)])
	var distance := str(marks.get("distance", ""))
	check(distance.ends_with("公尺") and distance.to_int() >= 1, "%s: the pointer shows the distance (%s)" % [label, distance])
	# 距離字在手機畫面上至少 12px（世界座標在手機上縮小約 0.67 倍）
	var text_px := 0.0
	if relay.has_method("pointer_text_scale"):
		text_px = float(maxi(int(relay.POINTER_LABEL_SIZE), ceili(13.0 * float(relay.pointer_text_scale())))) * _world_scale(relay)
	check(text_px >= 12.0, "%s: the distance text is at least 12 px on screen (%.1f)" % [label, text_px])
	var expected: int = maxi(1, roundi(gm.player.global_position.distance_to(relay.anchor) / 40.0))
	check(absi(distance.to_int() - expected) <= 1, "%s: the distance matches the walk to the seal (%s, expected %d 公尺)" % [label, distance, expected])
	# 箭頭朝向封隙
	var direction: Vector2 = marks.direction
	var to_seal: Vector2 = (seal_at - badge_center).normalized()
	check(direction.dot(to_seal) > 0.3 or badge_center.distance_to(seal_at) < 40.0, "%s: the arrow points at the seal" % label)
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_SEAL_MARKER_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_SEAL_MARKER_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
