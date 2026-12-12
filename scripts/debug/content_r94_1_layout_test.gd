extends SceneTree

## R94.1 P2：這輪新弄壞的版面。
## 1. 手機橫拿暫停→設定：新加的「手機震動」那一列被「繼續／撤退」切掉一半（體驗試玩橫 033）。
##    要求：915×412、844×390、667×375、932×430 不捲動就整列看得到、不壓「繼續／撤退」、高度 ≥ 44px。
## 2. 封隙圈在衝刺鈕或右側「補給／抽卡」下面、或剛出畫面右緣時，邊緣箭頭的徽章、方向箭頭和旁邊的字
##    （距離，或「第 N 道・N 公尺」）都不能躲在任何按鈕或資訊框後面（體驗試玩手 009、024、063），而且整個在畫面內、
##    字在畫面上至少 12px。
## 舊寫法（679ee30）：「手機震動」在設定頁最後一列；距離字固定畫在徽章正下方、只量「第 N 道」幾個字的寬度。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const LANDSCAPES: Array[Vector2i] = [Vector2i(915, 412), Vector2i(844, 390), Vector2i(667, 375), Vector2i(932, 430)]
const PANELS := ["HUDPanel", "ScorePanel", "TimeLabel", "TacticalHint", "LoopMinimap", "VirtualJoystick"]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	meta.debug_use_save_path("user://r94_1_layout_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_1_layout_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	for size in LANDSCAPES:
		await _landscape_pause(size, false)
		await _landscape_pause(size, true)
	for size in [Vector2i(390, 844), Vector2i(360, 780), Vector2i(320, 568)]:
		for cover in ["HudAdButton", "HudGachaButton", "DashButton", "right_edge"]:
			await _covered_pointer(size, cover)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_1_LAYOUT_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _open(size: Vector2i, real_scale: bool, seed_value: int) -> Dictionary:
	var hints := PHONE.duplicate()
	var view_size := size
	if real_scale:
		hints["mobile_os"] = true
		hints["native_form_factor"] = "phone"
		hints["native_ui_size"] = Vector2(size)
		view_size = Vector2i(1280, roundi(1280.0 * float(size.y) / float(size.x))) if size.y > size.x else Vector2i(roundi(720.0 * float(size.x) / float(size.y)), 720)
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
	view.size = view_size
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


# 1. 橫拿暫停設定的「手機震動」
func _landscape_pause(size: Vector2i, real_scale: bool) -> void:
	var ctx := await _open(size, real_scale, 94141)
	var hud: Node = ctx.hud
	var label := "landscape %dx%d%s" % [size.x, size.y, " (device scale)" if real_scale else ""]
	gm.set_manual_pause(true)
	await _frames(3)
	hud._show_pause_tab("settings")
	await _frames(6)
	var scroll: ScrollContainer = hud.pause_scroll
	scroll.scroll_vertical = 0
	await _frames(2)
	var area := scroll.get_global_rect()
	var haptics := hud.root.find_child("PauseHapticsCheck", true, false) as Control
	if haptics == null:
		haptics = hud.find_child("PauseHapticsCheck", true, false) as Control
	check(haptics != null and haptics.is_visible_in_tree(), "%s: 手機震動 is on the settings page" % label)
	if haptics != null:
		var rect := haptics.get_global_rect()
		evidence[label] = {"haptics": [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)], "page": [snappedf(area.position.y, 0.1), snappedf(area.end.y, 0.1)]}
		check(area.grow(0.5).encloses(rect), "%s: 手機震動 %s is fully shown without scrolling (page area %s)" % [label, str(rect), str(area)])
		for bottom in [hud.pause_resume_button, hud.pause_menu_button]:
			check(not rect.intersects((bottom as Control).get_global_rect()), "%s: 手機震動 is not cut by 「%s」" % [label, (bottom as Button).text])
		check(rect.size.y >= 44.0, "%s: 手機震動 is at least 44 px tall (%.0f)" % [label, rect.size.y])
	for button in [hud.pause_seed_button, hud.pause_guide_button]:
		var brect: Rect2 = (button as Control).get_global_rect()
		check((button as Control).is_visible_in_tree() and area.grow(0.5).encloses(brect), "%s: 「%s」 still shows without scrolling" % [label, (button as Button).text])
	gm.set_manual_pause(false)
	await _close(ctx)


func _px(relay: Node) -> float:
	return relay.get_viewport().get_visible_rect().size.x / TUNING.ui_layout_size(relay.get_viewport().get_visible_rect().size).x


func _to_layout(relay: Node, local_rect: Rect2) -> Rect2:
	var xf: Transform2D = relay.get_viewport().get_canvas_transform() * relay.get_global_transform()
	var screen: Rect2 = xf * local_rect
	return Rect2(screen.position / _px(relay), screen.size / _px(relay))


func _hud_rects(hud: Node) -> Dictionary:
	var out := {}
	for control in hud.root.find_children("*", "Button", true, false):
		if (control as Control).is_visible_in_tree():
			out[str(control.name)] = (control as Control).get_global_rect()
	for control_name in PANELS:
		var control := hud.root.find_child(control_name, true, false) as Control
		if control != null and control.is_visible_in_tree():
			out[control_name] = control.get_global_rect()
	return out


# 2. 封隙在按鈕下面或剛出畫面右緣：邊緣箭頭與字不躲在按鈕後面
func _covered_pointer(size: Vector2i, cover: String) -> void:
	var ctx := await _open(size, true, 94142)
	var hud: Node = ctx.hud
	var relay: Node = ctx.relay
	var label := "%s %dx%d" % [cover, size.x, size.y]
	relay.step = 1
	relay.pressure.configure(relay.anchor, 1)
	gm.elapsed_time = float(relay.OPEN_TIMES[1]) + 1.0
	await _frames(4)
	var target := Vector2.ZERO
	if cover == "right_edge":
		target = Vector2(float(size.x) + 40.0, float(size.y) * 0.48)
	else:
		var control := hud.root.find_child(cover, true, false) as Control
		if control == null or not control.is_visible_in_tree():
			# 這個尺寸沒有這顆鈕（320×568 的右側按鈕列較短），記下來就好。
			evidence[label] = "not shown on this layout"
			await _close(ctx)
			return
		target = control.get_global_rect().get_center()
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
	_clear_enemies()
	await _frames(6)
	var marks: Dictionary = relay.get("pointer_marks")
	check(bool(relay.pointer_needed()) and not marks.is_empty(), "%s: the edge pointer is drawn" % label)
	if marks.is_empty():
		await _close(ctx)
		return
	var badge := _to_layout(relay, Rect2(Vector2(marks.point) - Vector2.ONE * 28.0, Vector2.ONE * 56.0))
	var drawn_text := str(marks.get("text", marks.get("distance", "")))
	var text_size := int(marks.get("text_size", relay.POINTER_LABEL_SIZE))
	var text_box: Rect2
	if marks.has("text_box"):
		text_box = _to_layout(relay, marks.text_box)
	else:
		# 舊寫法：距離固定畫在徽章下方 120 寬置中；有標籤時畫在 label_at、寬 100。
		var w: float = relay.FONT.get_string_size(drawn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var at: Vector2 = marks.label_at if str(marks.get("label", "")) != "" else Vector2(marks.point) + Vector2(-60, 30 + float(text_size) * 1.1)
		var box_w := 100.0 if str(marks.get("label", "")) != "" else 120.0
		var x := at.x + (box_w - w) * 0.5 if int(marks.get("align", 1)) == HORIZONTAL_ALIGNMENT_CENTER or str(marks.get("label", "")) == "" else at.x
		text_box = _to_layout(relay, Rect2(Vector2(x, at.y - float(text_size)), Vector2(w, float(text_size) * 1.3)))
	var tip := _to_layout(relay, Rect2(Vector2(marks.tip) - Vector2.ONE * 6.0, Vector2.ONE * 12.0))
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var hits: Array = []
	for name in _hud_rects(hud):
		var rect: Rect2 = _hud_rects(hud)[name]
		for part in [["badge", badge], ["text", text_box], ["arrow", tip]]:
			if (part[1] as Rect2).intersects(rect.grow(2.0)):
				hits.append("%s under %s" % [part[0], name])
	evidence[label] = {"badge": [snappedf(badge.position.x, 0.1), snappedf(badge.position.y, 0.1)], "text": drawn_text, "text_box": [snappedf(text_box.position.x, 0.1), snappedf(text_box.position.y, 0.1), snappedf(text_box.size.x, 0.1), snappedf(text_box.size.y, 0.1)], "hits": hits}
	check(hits.is_empty(), "%s: the pointer badge, arrow and its words (%s) keep off every button and panel (%s)" % [label, drawn_text, ", ".join(PackedStringArray(hits))])
	check(screen.encloses(badge) and screen.encloses(text_box), "%s: the pointer and its words are on screen (badge %s, text %s)" % [label, str(badge), str(text_box)])
	check(drawn_text.contains("公尺"), "%s: the pointer says how far (%s)" % [label, drawn_text])
	var world_scale: float = relay.get_viewport().get_canvas_transform().x.length() / _px(relay)
	check(float(text_size) * world_scale >= 12.0, "%s: the pointer words are at least 12 px on screen (%.1f)" % [label, float(text_size) * world_scale])
	await _close(ctx)


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_LAYOUT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_LAYOUT_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
