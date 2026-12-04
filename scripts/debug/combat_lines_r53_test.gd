extends SceneTree

# R53 B line gate: three kinds of lines, one walk-to hint, targets that look
# like nothing else.
#   1. Colours and shapes (unit): our formation's three ground colours stay
#      out of the enemy's red family; every enemy cue is in it; the wedge's V
#      is small with the captain at its point; the squad's own ground marks
#      take the template colours and draw no second V or member chevrons.
#   2. Wedge on screen (moon stage, walking in eight directions): the drawn
#      V's widest extent stays within a fifth of the screen height, its tip
#      at the captain and ahead along the walk.
#   3. One walk-to hint (月華靈森): while a bud is up the seal's edge pointer,
#      marker line and captain arrow wait and the wedge fades; the bud's own
#      hint is the only one (at most one per frame); with no bud they return.
#   4. Spirit flowers: every sprout of an open bloom carries its beacon (light
#      pillar and moon badge) while it lives, no other enemy has one, and the
#      four badges are on screen, apart and readable within a second.
#   5. 時輪工坊 sockets: every frame a core is up, each socket is either whole
#      on screen and off the HUD, or has an edge hint (icon, arrow and
#      「近座・走N秒」) whole on screen and off the HUD, with no plate or
#      tether drawn toward it.
#   6. The build string shows only on the pause page.
# Real arenas, natural spawns; the bots use a player's inputs only (desktop:
# WASD and Space; phone: the touch stick vector and taps). HP, damage and
# time are never written.
#
# Run (isolated save required):
#   CV_QA_PROFILE=combat_lines_r53 godot --headless --fixed-fps 60 --path . \
#     --script res://scripts/debug/combat_lines_r53_test.gd [-- phone|phone3] [out=<json>] [only=<section>]
# Sections: unit, wedge, bloom, forge, version (only= runs one; the gate needs all).
var LINES: GDScript
var CLARITY: GDScript
var EDGE: GDScript
var TEMPLATE: GDScript
var SQUAD: GDScript
var TELEGRAPH: GDScript
var CORE: GDScript
var BLOOM: GDScript
var BEACON: GDScript
var FONT: Font
var gm: Node
var meta: Node
var phone := false
var phone3 := false
var view: SubViewport
var arena: Node
var hud: Node
var keys_down: Dictionary = {}
var spin_down := false
var failures: Array[String] = []
var checks := 0
var report: Dictionary = {}

const LOCK_RED := Color("ff586f")
const LANE_ACTIVE := Color("ff637c")
const LANE_WARNING := Color("f2a6b0")
# R52 wedge, for the before/after size in the report.
const R52_TIP := 250.0
const R52_BACK := -40.0
const R52_SPREAD := 200.0
const R52_DART := 66.0
const R52_SHADOW := 44.0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("COMBAT_LINES_R53 FAIL: " + label)

func _view_name() -> String:
	return "phone3" if phone3 else ("phone" if phone else "desktop")

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	LINES = load("res://scripts/vfx/combat_lines.gd")
	CLARITY = load("res://scripts/vfx/combat_clarity.gd")
	EDGE = load("res://scripts/ui/hud_edge_hints.gd")
	TEMPLATE = load("res://scripts/heroes/formation_ground_template.gd")
	SQUAD = load("res://scripts/heroes/squad_manager.gd")
	TELEGRAPH = load("res://scripts/vfx/monster_attack_telegraph.gd")
	CORE = load("res://scripts/vfx/forge_core.gd")
	BLOOM = load("res://scripts/vfx/moon_bloom.gd")
	BEACON = load("res://scripts/vfx/bloom_sprout_beacon.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	var profile := OS.get_environment("CV_QA_PROFILE")
	if profile.is_empty() or not "qa_" in str(meta.save_path):
		printerr("COMBAT_LINES_R53 refused: isolated QA profile required")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	phone3 = args.has("phone3")
	phone = args.has("phone") or phone3
	var out := ""
	var only := ""
	for arg in args:
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
		if arg.begins_with("only="):
			only = arg.trim_prefix("only=")
	root.get_node("AudioManager").set_muted(true)
	var tuning: GDScript = load("res://scripts/services/mobile_tuning.gd")
	if phone3:
		tuning.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone", "native_ui_size": Vector2(844, 390)})
	elif phone:
		tuning.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "mouse_available": false})
	else:
		tuning.set_device_hints_override_for_tests({"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true})
	report = {"view": "phone3 2532x1170 (844x390 layout)" if phone3 else ("phone 844x390" if phone else "desktop 1280x720"), "version": str(ProjectSettings.get_setting("application/config/version"))}
	var started := Time.get_ticks_msec()
	if only in ["", "unit"]:
		_unit_checks()
	if only in ["", "wedge"]:
		await _wedge_section()
	if only in ["", "bloom"]:
		await _bloom_section()
	if only in ["", "forge"]:
		await _forge_section()
	if only in ["", "version"]:
		await _version_section()
	report["seconds"] = snappedf(float(Time.get_ticks_msec() - started) / 1000.0, 0.1)
	tuning.set_device_hints_override_for_tests({})
	if out != "":
		var path := out if out.is_absolute_path() or out.begins_with("res://") else "res://" + out
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			report["checks"] = checks
			report["failures"] = failures
			file.store_string(JSON.stringify(report, "\t"))
	var directory := DirAccess.open(OS.get_user_data_dir())
	if directory != null:
		for filename in directory.get_files():
			if filename.begins_with("qa_%s_" % profile):
				DirAccess.remove_absolute(OS.get_user_data_dir().path_join(filename))
	print("COMBAT_LINES_R53 status=%s view=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", _view_name(), checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- 1. unit

func _fonts_cover(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c > 0x7f and not FONT.has_char(c):
			return false
	return true

# The drawn wedge in the template frame: arm points (band) and the dart.
static func _wedge_drawn(tip: float, back: float, spread: float, dart: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(back, -spread), Vector2(tip, 0.0), Vector2(back, spread), Vector2(tip + dart * 0.6, 0.0)])

# Largest distance between two points (the shape's widest extent).
static func _diameter(points: PackedVector2Array) -> float:
	var widest := 0.0
	for a in points:
		for b in points:
			widest = maxf(widest, a.distance_to(b))
	return widest

func _unit_checks() -> void:
	var unit := {}
	# --- our formation never in the enemy's red family; every enemy cue in it
	var ally := {}
	for id in ["wedge", "ring", "scatter"]:
		var colour: Color = TEMPLATE.COLORS[id]
		ally[id] = {"hex": colour.to_html(false), "hue": snappedf(colour.h * 360.0, 0.1), "from_red": snappedf(LINES.hue_from_red(colour), 0.1)}
		_check(LINES.hue_from_red(colour) >= LINES.ALLY_HUE_GAP and not LINES.in_enemy_family(colour), "%s ground colour %s stays %.0f° from red (need %.0f°)" % [id, colour.to_html(false), LINES.hue_from_red(colour), LINES.ALLY_HUE_GAP])
	unit["ally_colours"] = ally
	var enemy := {"danger": TELEGRAPH.DANGER, "ordinary": TELEGRAPH.ORDINARY, "edge_danger": EDGE.DANGER, "lane_active": LANE_ACTIVE, "lane_warning": LANE_WARNING, "lock_on": LOCK_RED}
	var enemy_rows := {}
	for name in enemy:
		var colour: Color = enemy[name]
		enemy_rows[name] = {"hex": colour.to_html(false), "from_red": snappedf(LINES.hue_from_red(colour), 0.1), "s": snappedf(colour.s, 0.01)}
		_check(LINES.in_enemy_family(colour), "enemy cue %s %s is in the red family (%.0f° from red)" % [name, colour.to_html(false), LINES.hue_from_red(colour)])
	unit["enemy_colours"] = enemy_rows
	var psrc := FileAccess.get_file_as_string("res://scripts/services/encounter_pressure.gd")
	_check(psrc.contains("var color := Color(\"ff637c\") if phase == \"active\" else Color(\"f2a6b0\")") and not psrc.contains("Color(\"edbc8d\")"), "the seal attack lanes warn in pale rose, not the sand of the seal's guide marks")
	var tsrc := FileAccess.get_file_as_string("res://scripts/vfx/monster_attack_telegraph.gd")
	_check(tsrc.contains("tint = DANGER if feature else ORDINARY") and not tsrc.contains("Color(\"e59468\")"), "ordinary attack cues use the rose ORDINARY, not the R49 salmon")
	# --- the squad's own ground marks
	var ssrc := FileAccess.get_file_as_string("res://scripts/heroes/squad_manager.gd")
	# R93：R68 照使用者要求拿掉腳下圈、切陣記號等地面標記，已經沒有要配色的地面標記；
	# 規則改成「隊伍自己完全不在地上畫圈」，這樣也一定不會和敵方紅色系提示搞混。
	var squad_draw := ssrc.get_slice("func _draw() -> void:\n", 1).get_slice("\nfunc ", 0)
	_check(not squad_draw.contains("draw_arc(") and not squad_draw.contains("draw_circle(") and not squad_draw.contains("_draw_formation_switch("), "the squad draws no foot rings or switch marks on the ground (R68), so none can share the enemy cues' red family")
	_check(not ssrc.contains("var tip := origin + forward * 135") and not ssrc.contains("var tip := point + forward * 36"), "no second wedge V (captain at its open end) and no member chevrons")
	# --- the wedge's V: small, the captain at its point
	var points: PackedVector2Array = TEMPLATE.shape_points("wedge")
	var tip := -INF
	for point in points:
		tip = maxf(tip, point.x)
	_check(tip > 0.0 and tip <= 30.0, "the wedge's tip is just ahead of the captain (%.0f px)" % tip)
	_check(points[0].x < 0.0 and points[TEMPLATE.POINTS - 1].x < 0.0 and absf(points[0].y + points[TEMPLATE.POINTS - 1].y) < 0.01, "both arms trail behind the captain, mirrored")
	var drawn := _wedge_drawn(TEMPLATE.TIP_AHEAD, TEMPLATE.ARM_BACK, TEMPLATE.ARM_SPREAD, TEMPLATE.DART_LENGTH)
	var extent: float = _diameter(drawn) + TEMPLATE.WEDGE_SHADOW_WIDTH
	var r52_extent: float = _diameter(_wedge_drawn(R52_TIP, R52_BACK, R52_SPREAD, R52_DART)) + R52_SHADOW
	unit["wedge_extent_world"] = {"r53": snappedf(extent, 0.1), "r52": snappedf(r52_extent, 0.1)}
	# the phone view is the tightest: the 1.22 camera zoom on the 720 canvas
	# units of height a landscape screen shows (390 px on an 844×390 phone)
	var phone_px := extent * 1.22 * 390.0 / 720.0
	_check(phone_px <= 390.0 * LINES.WEDGE_SCREEN_SHARE, "the wedge's widest extent is %.0f px on a 844×390 phone, at most a fifth of 390 (R52: %.0f px)" % [phone_px, r52_extent * 1.22 * 390.0 / 720.0])
	var pointing := rad_to_deg(atan2(TEMPLATE.ARM_SPREAD, TEMPLATE.TIP_AHEAD - TEMPLATE.ARM_BACK))
	_check(pointing <= 40.0, "the V's half angle stays narrow (%.0f°)" % pointing)
	# --- the walk-to hints
	for text in [EDGE.socket_label("near", 2), EDGE.socket_label("far", 12), "走3秒"]:
		_check(_fonts_cover(text), "the subset font covers %s" % text)
	_check(EDGE.socket_label("near", 2) == "近座・走2秒" and EDGE.socket_label("far", 4) == "遠座・走4秒", "socket hints read 近座・走N秒 / 遠座・走N秒")
	var rsrc := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(rsrc.contains("guides_wait = LINES.walk_target_up(self)") and rsrc.contains("if pointer_marks.is_empty() or guides_wait:") and rsrc.contains("not marker_label.visible or guides_wait:") and rsrc.contains("> CAPTAIN_RADIUS and not guides_wait:"), "the seal's pointer, marker line and captain arrow wait while a walk target is up")
	var csrc := FileAccess.get_file_as_string("res://scripts/vfx/forge_core.gd")
	_check(csrc.contains("if from.distance_to(to) > SOCKET_RADIUS + 30.0 and not socket_hidden(id):") and (csrc.contains("if not socket_hidden(id):\n\t\t\t\t_draw_socket_plate(id, at, xf)") or csrc.contains("if not socket_hidden(id):\r\n\t\t\t\t_draw_socket_plate(id, at, xf)")), "a socket out of sight has no route, plate or tether drawn")
	var hsrc := FileAccess.get_file_as_string("res://scripts/ui/hud.gd")
	_check(hsrc.contains("version_label.visible = version_label_allowed and is_paused") and not hsrc.contains("version_label.visible = not mobile\n") and not hsrc.contains("version_label.visible = not mobile\r\n"), "the build string follows the pause page")
	var bsrc := FileAccess.get_file_as_string("res://scripts/vfx/moon_bloom.gd")
	_check(bsrc.contains("SPROUT_BEACON.attach(get_parent(), sprout)"), "every sprout of an open bloom gets its beacon")
	# beacon: its badge and pillar are not any other enemy look
	_check(BEACON.MOON_WHITE == BLOOM.MOON_WHITE and BEACON.MOON_VIOLET == BLOOM.MOON_VIOLET, "the beacon wears the bloom's own white and violet")
	report["unit"] = unit

# ---------------------------------------------------------------- arena + inputs

func _open(stage: String, seed: int) -> void:
	meta.reset_progress()
	CLARITY.reset_for_tests()
	gm.selected_stage_id = stage
	gm.forced_run_seed = seed
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	gm.pending_starting_formal = false
	view = SubViewport.new()
	view.size = Vector2i(2532, 1170) if phone3 else (Vector2i(844, 390) if phone else Vector2i(1280, 720))
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	arena = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(4):
		await process_frame
	hud = arena.get_node("HUD")

func _close() -> void:
	_release_all()
	gm.game_running = false
	view.queue_free()
	for i in range(3):
		await process_frame

func _key(physical: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.pressed = pressed
	Input.parse_input_event(event)

func _release_all() -> void:
	for key in keys_down.keys():
		_key(key, false)
	keys_down.clear()
	_spin(false)
	gm.set_touch_move_vector(Vector2.ZERO)

func _steer(direction: Vector2) -> void:
	if phone:
		gm.set_touch_move_vector(direction.limit_length(1.0))
		return
	var want := {}
	if direction.length() > 0.2:
		var d := direction.normalized()
		if d.x > 0.38: want[KEY_D] = true
		if d.x < -0.38: want[KEY_A] = true
		if d.y > 0.38: want[KEY_S] = true
		if d.y < -0.38: want[KEY_W] = true
	for key in keys_down.keys():
		if not want.has(key):
			_key(key, false)
			keys_down.erase(key)
	for key in want.keys():
		if not keys_down.has(key):
			_key(key, true)
			keys_down[key] = true

func _spin(pressed: bool) -> void:
	if pressed == spin_down:
		return
	spin_down = pressed
	if not phone:
		_key(KEY_SPACE, pressed)
		return
	var button: Control = hud.get("active_ability_button") if is_instance_valid(hud) else null
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return
	var at: Vector2 = hud.root.get_canvas_transform() * button.get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = at
	touch.pressed = pressed
	view.push_input(touch, true)

func _press_level_up() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_1
		event.physical_keycode = KEY_1
		event.pressed = pressed
		view.push_input(event, true)

func _handle_pause() -> bool:
	if not paused:
		return false
	_steer(Vector2.ZERO)
	_spin(false)
	if gm.get("waiting_for_upgrade") == true:
		_press_level_up()
	return true

func _hints() -> Node:
	return hud.root.find_child("EdgeHints", true, false) if is_instance_valid(hud) else null

func _hud_blockers() -> Array[Rect2]:
	var blockers: Array[Rect2] = []
	for rect in (hud.get("reserved_hud_rects") as Dictionary).values():
		blockers.append(rect)
	var joystick = hud.get("virtual_joystick")
	if joystick is Control and (joystick as Control).is_visible_in_tree():
		blockers.append((joystick as Control).get_global_rect())
	return blockers

func _live(group: String) -> Node2D:
	for node in get_nodes_in_group(group):
		if not bool(node.get("done")):
			return node
	return null

func _relay() -> Node:
	return gm.tactical_director.relay if is_instance_valid(gm.tactical_director) else null

func _layout_unit() -> float:
	return float(view.size.x) / maxf(1.0, MobileTuning.ui_layout_size(Vector2(view.size)).x)

# ---------------------------------------------------------------- 2. wedge on screen

func _wedge_section() -> void:
	await _open("moon", 53201)
	var squad: Node = gm.squad_manager
	var template: Node2D = squad.get("ground_template")
	var directions: Array[Vector2] = []
	for k in range(8):
		directions.append(Vector2.RIGHT.rotated(TAU * float(k) / 8.0 + 0.3))
	var m := {"samples": 0, "widest_px": 0.0, "widest_world": 0.0, "zoom": 0.0, "widest_share": 0.0, "over_frames": 0, "tip_far_frames": 0, "tip_behind_frames": 0, "screen_h": float(view.size.y)}
	var last_pos := Vector2.INF
	var frames := int(24.0 * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= 24.0:
			break
		if _handle_pause():
			last_pos = Vector2.INF
			await process_frame
			continue
		_steer(directions[int(float(gm.elapsed_time) / 1.7) % directions.size()])
		await process_frame
		var captain: Node2D = gm.player
		if not is_instance_valid(captain) or not is_instance_valid(template) or not template.visible or squad.get_formation_id() != "wedge" or template.morph_progress() < 1.0:
			last_pos = Vector2.INF
			continue
		var xf: Transform2D = view.get_canvas_transform() * template.get_global_transform()
		var scale: float = xf.get_scale().x
		var shown := PackedVector2Array()
		for point in _wedge_drawn(TEMPLATE.TIP_AHEAD, TEMPLATE.ARM_BACK, TEMPLATE.ARM_SPREAD, TEMPLATE.DART_LENGTH):
			shown.append(xf * point)
		var widest: float = _diameter(shown) + TEMPLATE.WEDGE_SHADOW_WIDTH * scale
		# The share of the screen height as a player sees it: the game window
		# stretches a 1280×720 canvas (canvas_items, expand), so a landscape
		# screen always shows 720 canvas units of height, and the camera zoom
		# turns world units into canvas units. (This test's SubViewport has no
		# stretch, so its own pixels overstate the phone: 844×390 px at the
		# phone zoom shows half the world a real phone shows.)
		var camera: Camera2D = captain.get("camera")
		var zoom: float = camera.zoom.x if is_instance_valid(camera) else 1.0
		var shown_h := _visible_canvas_height(Vector2(view.size))
		var share: float = (widest / scale) * zoom / shown_h
		m.samples += 1
		m.widest_px = maxf(m.widest_px, widest)
		m.widest_world = maxf(float(m.widest_world), widest / scale)
		m.zoom = zoom
		m.widest_share = maxf(m.widest_share, share)
		if share > LINES.WEDGE_SCREEN_SHARE:
			m.over_frames += 1
		# the captain stands at the point: the tip within TIP_AHEAD of the captain
		var at: Vector2 = view.get_canvas_transform() * captain.global_position
		var tip: Vector2 = xf * Vector2(TEMPLATE.TIP_AHEAD, 0.0)
		if tip.distance_to(at) > (TEMPLATE.TIP_AHEAD + 1.0) * scale:
			m.tip_far_frames += 1
		if last_pos.is_finite():
			var velocity := (captain.global_position - last_pos) * 60.0
			if velocity.length() >= float(captain.get("move_speed")) * 0.5 and float(gm.elapsed_time) - floorf(float(gm.elapsed_time) / 1.7) * 1.7 >= 0.35:
				if (template.get_global_transform() * Vector2(TEMPLATE.TIP_AHEAD, 0.0) - captain.global_position).dot(velocity.normalized()) <= 0.0:
					m.tip_behind_frames += 1
		last_pos = captain.global_position
	await _close()
	m.widest_px = snappedf(m.widest_px, 0.1)
	m.widest_share = snappedf(m.widest_share, 0.001)
	report["wedge"] = m
	print("R53_WEDGE %s %s" % [_view_name(), JSON.stringify(m)])
	_check(int(m.samples) > 600, "%s: the wedge was measured while walking (%d frames)" % [_view_name(), int(m.samples)])
	_check(int(m.over_frames) == 0, "%s: the wedge's widest extent stays within a fifth of the screen height (worst %.0f world units at zoom %.2f, %.1f%% of the height)" % [_view_name(), float(m.widest_world), float(m.zoom), float(m.widest_share) * 100.0])
	_check(int(m.tip_far_frames) == 0 and int(m.tip_behind_frames) == 0, "%s: the tip stays at the captain and ahead along the walk (%d far, %d behind)" % [_view_name(), int(m.tip_far_frames), int(m.tip_behind_frames)])

# Canvas units of height a player's screen shows (project stretch: 1280×720
# base, canvas_items, expand), from the layout size of this view.
static func _visible_canvas_height(size: Vector2) -> float:
	var layout := MobileTuning.ui_layout_size(size)
	if layout.x / maxf(1.0, layout.y) >= 1280.0 / 720.0:
		return 720.0
	return 1280.0 * layout.y / maxf(1.0, layout.x)

# ---------------------------------------------------------------- 3 + 4. bloom

func _bloom_section() -> void:
	var runs: Array = []
	var totals := {"bud_frames": 0, "multi_hint_frames": 0, "seal_guides_shown": 0, "wedge_not_yielded": 0, "hinted_frames": 0, "free_frames": 0, "free_waiting": 0, "openings": 0, "beacon_rows": []}
	# "stay": the captain keeps near the bud and never spins (the bud opens on
	# screen); "away": the captain walks away first, so the bud's edge hint
	# shows; "watch": a short walk away, then the captain stands and watches.
	var specs := [{"seed": 53901, "bot": "stay"}, {"seed": 53911, "bot": "away"}, {"seed": 53921, "bot": "watch"}]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("bloom_seed="):
			specs = [{"seed": int(arg.get_slice("=", 1).get_slice(":", 0)), "bot": arg.get_slice("=", 1).get_slice(":", 1)}]
	for spec in specs:
		var row: Dictionary = await _bloom_run(int(spec.seed), str(spec.bot))
		runs.append(row)
		print("R53_BLOOM %s %s" % [_view_name(), JSON.stringify(row)])
		for key in ["bud_frames", "multi_hint_frames", "seal_guides_shown", "wedge_not_yielded", "hinted_frames", "free_frames", "free_waiting", "openings"]:
			totals[key] = int(totals[key]) + int(row[key])
		(totals.beacon_rows as Array).append_array(row.beacons)
	report["bloom"] = {"runs": runs, "totals": totals}
	_check(int(totals.bud_frames) > 200, "%s: buds were up (%d frames)" % [_view_name(), int(totals.bud_frames)])
	_check(int(totals.hinted_frames) > 0, "%s: a bud went out of sight and showed its edge hint (%d frames)" % [_view_name(), int(totals.hinted_frames)])
	_check(int(totals.multi_hint_frames) == 0, "%s: at most one walk-to hint per frame while a bud is up (%d frames with more)" % [_view_name(), int(totals.multi_hint_frames)])
	_check(int(totals.seal_guides_shown) == 0, "%s: the seal's pointer, marker line and captain arrow wait while a bud is up (%d frames shown)" % [_view_name(), int(totals.seal_guides_shown)])
	_check(int(totals.wedge_not_yielded) == 0, "%s: the wedge fades while a bud is up (%d frames not faded)" % [_view_name(), int(totals.wedge_not_yielded)])
	_check(int(totals.free_frames) > 200 and int(totals.free_waiting) == 0, "%s: with no bud the seal's guides are back (%d of %d frames waiting)" % [_view_name(), int(totals.free_waiting), int(totals.free_frames)])
	_check(int(totals.openings) >= 2, "%s: buds opened into spirit flowers (%d)" % [_view_name(), int(totals.openings)])
	var eligible := 0
	for b in totals.beacon_rows:
		eligible += int(b.eligible)
		_check(int(b.sprouts) == BLOOM.SPROUTS and int(b.beacons) == int(b.live_sprouts) and int(b.foreign) == 0, "%s: an open bloom at %.1f s: %d sprouts, %d beacons for %d live sprouts, %d on other enemies" % [_view_name(), float(b.t), int(b.sprouts), int(b.beacons), int(b.live_sprouts), int(b.foreign)])
		_check(int(b.badges_clear) == int(b.eligible) and (not bool(b.early) or int(b.badge_overlaps) == 0) and (int(b.beacons) == 0 or float(b.badge_px_min) >= 24.0), "%s: at %.1f s every sprout on screen shows its badge whole and off the HUD (%d of %d), apart (%d overlaps), %.0f layout px wide" % [_view_name(), float(b.t), int(b.badges_clear), int(b.eligible), int(b.badge_overlaps), float(b.badge_px_min)])
	_check(eligible >= 2, "%s: sprouts were seen on screen with their badges (%d sightings)" % [_view_name(), eligible])

func _bloom_run(seed: int, bot: String) -> Dictionary:
	await _open("bloom", seed)
	var row := {"seed": seed, "bot": bot, "bud_frames": 0, "multi_hint_frames": 0, "seal_guides_shown": 0, "wedge_not_yielded": 0, "hinted_frames": 0, "free_frames": 0, "free_waiting": 0, "openings": 0, "beacons": []}
	var seen := {}
	var opened := {}
	var seen_at := -1.0
	var frames := int(60.0 * 60.0 * 1.6)
	var template: Node2D = gm.squad_manager.get("ground_template")
	var was_walk := false
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= 60.0:
			break
		if _handle_pause():
			await process_frame
			continue
		var captain: Node2D = gm.player
		var bloom := _live("moon_blooms")
		_spin(false)
		if bloom != null and is_instance_valid(captain):
			if seen_at < 0.0:
				seen_at = float(gm.elapsed_time)
			var to_bud: Vector2 = bloom.global_position - captain.global_position
			if (bot == "away" and float(gm.elapsed_time) - seen_at < 2.2) or (bot == "watch" and float(gm.elapsed_time) - seen_at < 1.0):
				_steer(-to_bud.normalized())
			elif bot == "stay" and to_bud.length() > BLOOM.CUT_RADIUS * 2.0:
				_steer(to_bud / 80.0)
			else:
				_steer(Vector2.ZERO)
		else:
			seen_at = -1.0
			var angle := float(gm.elapsed_time) * 0.45
			_steer(Vector2(cos(angle), sin(angle)) * 0.7)
		await process_frame
		var relay := _relay()
		var hints := _hints()
		if hints != null:
			hints._process(0.0)
		bloom = _live("moon_blooms")
		var walk: bool = LINES.walk_target_up(arena)
		if relay != null and not relay.completed:
			# the relay's flag is set in its _draw; this frame's draw has run
			var shown := not bool(relay.get("guides_wait"))
			if walk:
				row.bud_frames += 1
				var list: Array = hints.get("target_hints") if hints != null else []
				if list.size() > 1:
					row.multi_hint_frames += 1
				if not list.is_empty():
					row.hinted_frames += 1
				if shown:
					row.seal_guides_shown += 1
				# (the template reads the state in its own _process, which may run
				# before the bud's first frame; from the second frame on)
				if was_walk and is_instance_valid(template) and template.visible and not (bool(template.get("walk_yield")) and template.self_modulate.a <= LINES.WALK_YIELD + 0.001):
					row.wedge_not_yielded += 1
			else:
				row.free_frames += 1
				if not shown:
					row.free_waiting += 1
		was_walk = walk
		# open blooms: their sprouts and beacons, 0.3 s and 1.0 s after opening
		for node in get_nodes_in_group("moon_blooms"):
			if not bool(node.get("done")) or bool(node.get("solved")):
				continue
			var key := node.get_instance_id()
			var age := float(node.get("done_age"))
			if not opened.has(key):
				# each sprout's spawn token: a pooled enemy that died and came
				# back as another enemy is no longer this sprout
				var tokens := {}
				for sprout in node.get("sprouts"):
					if is_instance_valid(sprout):
						tokens[sprout.get_instance_id()] = int(sprout.get("spawn_token"))
				opened[key] = tokens
				row.openings += 1
			for mark in [0.3, 0.6, 1.0]:
				var tag := "%d@%.1f" % [key, mark]
				if age >= mark and not seen.has(tag):
					seen[tag] = true
					(row.beacons as Array).append(_beacon_row(node, opened[key], mark < 0.5))
	await _close()
	return row

func _beacon_row(bloom: Node, tokens: Dictionary, early: bool) -> Dictionary:
	var sprouts: Array = bloom.get("sprouts")
	var live: Array = []
	for sprout in sprouts:
		if is_instance_valid(sprout) and sprout.get("is_active") == true and sprout.get("is_dying") != true and int(sprout.get("spawn_token")) == int(tokens.get(sprout.get_instance_id(), -1)):
			live.append(sprout)
	var beacons: Array = []
	var foreign := 0
	var group_total := 0
	for beacon in get_nodes_in_group("bloom_sprout_beacons"):
		group_total += 1
		if not is_instance_valid(beacon) or not bool(beacon.tracking()):
			continue
		if live.has(beacon.get("target")):
			beacons.append(beacon)
		else:
			foreign += 1
	var room := Rect2(Vector2.ZERO, Vector2(view.size))
	var hud_px: Array[Rect2] = load("res://scripts/enemies/enemy.gd").hud_areas()
	var unit := _layout_unit()
	# a sprout whose body is on screen and off the HUD must show its badge
	# whole on screen and off the HUD (above its head, or under its feet)
	var eligible := 0
	var clear := 0
	var overlaps := 0
	var smallest := INF
	var tallest := 0.0
	var rects: Array[Rect2] = []
	for beacon in beacons:
		var p: Dictionary = beacon.probe()
		var badge: Rect2 = p.badge
		smallest = minf(smallest, badge.size.x / unit)
		tallest = maxf(tallest, (p.pillar as Rect2).size.y / unit)
		var at: Vector2 = p.at
		var seen := room.grow(-4.0 * unit).has_point(at)
		for area in hud_px:
			if area.has_point(at):
				seen = false
		if not seen:
			continue
		eligible += 1
		var ok := room.encloses(badge)
		for area in hud_px:
			if badge.intersects(area):
				ok = false
		if ok:
			clear += 1
		for other in rects:
			if other.intersects(badge):
				overlaps += 1
		rects.append(badge)
	return {"t": snappedf(float(gm.elapsed_time), 0.1), "early": early, "sprouts": sprouts.size(), "live_sprouts": live.size(), "beacons": beacons.size(), "foreign": foreign, "group_total": group_total, "eligible": eligible, "badges_clear": clear, "badge_overlaps": overlaps, "badge_px_min": snappedf(smallest if smallest < INF else 0.0, 0.1), "pillar_px": snappedf(tallest, 0.1)}

# ---------------------------------------------------------------- 5. forge sockets

func _forge_section() -> void:
	var rows: Array = []
	var totals := {"core_frames": 0, "hidden_frames": {"near": 0, "far": 0}, "under_top_bar_frames": 0, "unshown_frames": 0, "plate_on_hidden": 0, "plate_off_frames": 0, "hint_off_frames": 0, "hint_overlap_frames": 0, "both_hidden_frames": 0, "cores": 0}
	for spec in [{"seed": 51010, "walk": "away"}, {"seed": 53110, "walk": "down"}]:
		var row: Dictionary = await _forge_run(int(spec.seed), str(spec.walk))
		rows.append(row)
		print("R53_FORGE %s %s" % [_view_name(), JSON.stringify(row)])
		totals.core_frames += int(row.core_frames)
		totals.hidden_frames.near += int(row.hidden_frames.near)
		totals.hidden_frames.far += int(row.hidden_frames.far)
		for key in ["under_top_bar_frames", "unshown_frames", "plate_on_hidden", "plate_off_frames", "hint_off_frames", "hint_overlap_frames", "both_hidden_frames", "cores"]:
			totals[key] = int(totals[key]) + int(row[key])
	report["forge"] = {"runs": rows, "totals": totals}
	_check(int(totals.cores) >= 2 and int(totals.core_frames) > 300, "%s: gear cores were up (%d cores, %d frames)" % [_view_name(), int(totals.cores), int(totals.core_frames)])
	_check(int(totals.hidden_frames.near) > 0, "%s: the near socket went out of sight while a core was up (%d frames)" % [_view_name(), int(totals.hidden_frames.near)])
	_check(int(totals.unshown_frames) == 0, "%s: every frame each socket is whole on screen or its edge hint is (%d frames neither)" % [_view_name(), int(totals.unshown_frames)])
	_check(int(totals.hint_off_frames) == 0, "%s: a socket's edge hint (icon, arrow, 近座・走N秒) is whole on screen and off the HUD (%d frames not)" % [_view_name(), int(totals.hint_off_frames)])
	_check(int(totals.plate_on_hidden) == 0, "%s: no plate or tether is drawn toward a socket out of sight (%d frames)" % [_view_name(), int(totals.plate_on_hidden)])
	_check(int(totals.hint_overlap_frames) == 0, "%s: two socket hints never cover each other (%d frames; both sockets out of sight in %d)" % [_view_name(), int(totals.hint_overlap_frames), int(totals.both_hidden_frames)])
	_check(int(totals.plate_off_frames) == 0, "%s: a socket plate that is drawn is whole on screen and off the HUD (%d frames not)" % [_view_name(), int(totals.plate_off_frames)])

func _forge_run(seed: int, walk: String) -> Dictionary:
	await _open("forge", seed)
	var row := {"seed": seed, "walk": walk, "core_frames": 0, "hidden_frames": {"near": 0, "far": 0}, "under_top_bar_frames": 0, "unshown_frames": 0, "plate_on_hidden": 0, "plate_off_frames": 0, "hint_off_frames": 0, "hint_overlap_frames": 0, "both_hidden_frames": 0, "cores": 0, "labels": {}}
	var picked_at := -1.0
	var counted := {}
	var frames := int(75.0 * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= 75.0:
			break
		if _handle_pause():
			await process_frame
			continue
		var captain: Node2D = gm.player
		var core := _live("forge_cores")
		if core != null and is_instance_valid(captain):
			if not counted.has(core.get_instance_id()):
				counted[core.get_instance_id()] = true
				row.cores += 1
				picked_at = -1.0
			if bool(core.get("carried")):
				if picked_at < 0.0:
					picked_at = float(gm.elapsed_time)
				# walk away from the near socket (or straight down) first, so it
				# slides off the screen or under the top bar, then to the far one
				if float(gm.elapsed_time) - picked_at < 2.4:
					var away: Vector2 = captain.global_position - core.socket_global("near")
					_steer(Vector2.DOWN if walk == "down" else away.normalized())
				else:
					_steer((core.socket_global("far") - captain.global_position) / 60.0)
			else:
				_steer((core.core_global() - captain.global_position) / 60.0)
		else:
			var angle := float(gm.elapsed_time) * 0.45
			_steer(Vector2(cos(angle), sin(angle)) * 0.7)
		await process_frame
		# A level-up pause starts during this frame, after the check at the top
		# of the loop. Hints are hidden while paused; the next pass dismisses it.
		if paused:
			continue
		var hints := _hints()
		if hints != null:
			hints._process(0.0)
		core = _live("forge_cores")
		if core == null or hints == null:
			continue
		row.core_frames += 1
		var layout_view := Rect2(Vector2.ZERO, hud.root.size)
		var blockers := _hud_blockers()
		var list: Array = hints.get("target_hints")
		var marks: Dictionary = core.get("top_marks")
		var top_bar: Control = hud.root.find_child("TacticalHint", true, false) as Control
		# two hints (near and far out of sight on one side) never cover each other
		var hint_rects: Array = []
		for entry in list:
			var icon_rect := Rect2(Vector2(entry.at) - Vector2.ONE * (EDGE.TARGET_ICON + 3.0), Vector2.ONE * (EDGE.TARGET_ICON + 3.0) * 2.0)
			hint_rects.append([icon_rect, entry.label_box])
		for i in range(hint_rects.size()):
			for j in range(i + 1, hint_rects.size()):
				var a: Array = hint_rects[i]
				var c: Array = hint_rects[j]
				if (a[0] as Rect2).intersects(c[0]) or (a[0] as Rect2).intersects(c[1]) or (a[1] as Rect2).intersects(c[0]) or (a[1] as Rect2).intersects(c[1]):
					row.hint_overlap_frames += 1
		if bool(core.socket_hidden("near")) and bool(core.socket_hidden("far")):
			row.both_hidden_frames += 1
		for id in ["near", "far"]:
			# the last draw: a socket it treated as out of sight got no plate
			# (nor the tether drawn with it)
			if marks.has("tag_" + id) and bool((core.get("marks_hidden") as Dictionary).get(id, false)):
				row.plate_on_hidden += 1
			# a plate that is drawn (its socket in sight) is whole on screen and
			# off the HUD, so its tether never runs under a bar
			if marks.has("tag_" + id):
				var plate: Rect2 = marks["tag_" + id]
				var plate_ok := Rect2(Vector2.ZERO, Vector2(view.size)).grow(0.5).encloses(plate)
				for area in load("res://scripts/enemies/enemy.gd").hud_areas():
					if plate.intersection(area).get_area() > 0.5:
						plate_ok = false
				if not plate_ok:
					row.plate_off_frames += 1
			var hidden: bool = core.socket_hidden(id)
			if not hidden:
				continue
			row.hidden_frames[id] = int(row.hidden_frames[id]) + 1
			if id == "near" and is_instance_valid(top_bar) and top_bar.is_visible_in_tree():
				var at: Vector2 = hud.root.get_canvas_transform().affine_inverse() * view.get_canvas_transform() * core.socket_global(id)
				if top_bar.get_global_rect().has_point(at):
					row.under_top_bar_frames += 1
			var hint: Dictionary = {}
			for entry in list:
				if str(entry.kind) == "socket_" + id:
					hint = entry
			if hint.is_empty():
				row.unshown_frames += 1
				continue
			(row.labels as Dictionary)[str(hint.label)] = true
			var icon := Rect2(Vector2(hint.at) - Vector2.ONE * (EDGE.TARGET_ICON + 3.0), Vector2.ONE * (EDGE.TARGET_ICON + 3.0) * 2.0)
			var direction: Vector2 = Vector2(hint.at).direction_to(hint.center)
			var tip: Vector2 = Vector2(hint.at) + direction * (EDGE.TARGET_ICON + 17.0)
			var whole := icon.expand(tip + direction * 3.0).expand(tip - direction * 14.0 + direction.orthogonal() * 12.0).expand(tip - direction * 14.0 - direction.orthogonal() * 12.0)
			var box: Rect2 = hint.label_box
			var ok := layout_view.encloses(whole) and layout_view.encloses(box)
			for rect in blockers:
				if rect.intersects(icon) or rect.intersects(box):
					ok = false
			if not ok:
				row.hint_off_frames += 1
				if int(row.hint_off_frames) <= 3:
					print("R53_HINT_OFF %s t=%.2f %s icon=%s box=%s" % [id, float(gm.elapsed_time), str(hint.label), str(icon), str(box)])
	await _close()
	return row

# ---------------------------------------------------------------- 6. version

func _version_section() -> void:
	await _open("moon", 53301)
	for i in range(30):
		await process_frame
	var label: Label = hud.get("version_label")
	var during := label.visible
	gm.set_manual_pause(true)
	await process_frame
	await process_frame
	var on_pause := label.visible
	gm.set_manual_pause(false)
	await process_frame
	await process_frame
	var after := label.visible
	report["version"] = {"during_play": during, "on_pause": on_pause, "after_resume": after, "text": label.text}
	_check(not during and not after, "%s: no build string over the battlefield (%s / %s)" % [_view_name(), str(during), str(after)])
	if phone:
		_check(not on_pause, "%s: the phone keeps the build string off the pause page too" % _view_name())
	else:
		_check(on_pause, "%s: the build string shows on the pause page" % _view_name())
	await _close()
