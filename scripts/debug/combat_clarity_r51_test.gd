extends SceneTree

# R51 B line gate: the battle centre does not cover the squad and targets stay
# in the safe area. Real arenas with natural spawns, elites, seals and stage
# hazards; the bot plays only through inputs a player has (desktop: WASD and
# Q through Input, 1 into the level-up screen; phone: the touch stick vector
# the joystick sets and screen touches pushed into the viewport on the
# formation button). HP, damage and time are never written.
#
# Run (isolated save required):
#   CV_QA_PROFILE=combat_clarity_r51 godot --headless --fixed-fps 60 --path . \
#     --script res://scripts/debug/combat_clarity_r51_test.gd [-- phone|short] [compare] [out=<json>] [only=<id>]
# `phone` = 844x390 with touch device hints, `short` = the 1366x600 short
# desktop of review shots 18/20, otherwise 1280x720 desktop.
# `compare` first plays the same seeds with CombatClarity.r50_layout (the R50
# drawing order and placement) and prints both sets of numbers; the gate is
# applied to the R51 layout only. `only=` plays one scenario (no gate).
# Covering is measured on the members' body boxes (CombatClarity.body_local)
# against the opaque shapes every overlay drawn over the units records while
# CombatClarity.recording is on; ground decals under the units cover nothing.
# Game scripts are loaded after the autoloads exist (a preload here would
# compile them before GameManager is registered).
var CLARITY: GDScript
var EDGE: GDScript
var ENEMY: GDScript
var FONT: Font
# bot "seal": walks onto each open seal and holds the formation it asks for;
# "wander": a wide loop that leaves the seal behind (edge pointer, 第N道 line,
# lances on the far member, blooms left to open); "forge": carries each gear
# core to the far socket, otherwise plays the seal.
const SCENARIOS := [
	{"id": "seal", "stage": "moon", "seconds": 96.0, "seed": 51001, "bot": "seal"},
	{"id": "veil", "stage": "veil", "seconds": 46.0, "seed": 51006, "bot": "wander"},
	{"id": "bloom", "stage": "bloom", "seconds": 50.0, "seed": 51009, "bot": "wander"},
	{"id": "forge", "stage": "forge", "seconds": 60.0, "seed": 51010, "bot": "forge"},
]
const VISIBLE_FLOOR := 0.70
# Everything drawn over the squad counted together (the captain's gold marks,
# verdict lines, name plates, R49 high-threat cues): a regression floor, not
# the plan's 70 % rule, which applies to the three centre layers. On a phone
# the squad crowds and members stand under one another's marks.
const ALL_LAYERS_SHARE := 0.95
var gm: Node
var meta: Node
var phone := false
# `short`: the 1366x600 short desktop of the R51 review shots 18 and 20.
var short_desktop := false
var failures: Array[String] = []
var checks := 0
var view: SubViewport
var arena: Node
var hud: Node
var keys_down: Dictionary = {}
var formation_cooldown := 0
var metrics: Dictionary = {}
# `only=<scenario id>`: one scenario (local diagnosis; the gate needs all four).
var only := ""

func _view_name() -> String:
	return "phone" if phone else ("short" if short_desktop else "desktop")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("COMBAT_CLARITY_R51 FAIL: " + label)

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	CLARITY = load("res://scripts/vfx/combat_clarity.gd")
	EDGE = load("res://scripts/ui/hud_edge_hints.gd")
	ENEMY = load("res://scripts/enemies/enemy.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	var profile := OS.get_environment("CV_QA_PROFILE")
	if profile.is_empty() or not "qa_" in str(meta.save_path):
		printerr("COMBAT_CLARITY_R51 refused: isolated QA profile required")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	phone = args.has("phone")
	short_desktop = args.has("short") and not phone
	var out := ""
	for arg in args:
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
		if arg.begins_with("only="):
			only = arg.trim_prefix("only=")
	root.get_node("AudioManager").set_muted(true)
	var tuning: GDScript = load("res://scripts/services/mobile_tuning.gd")
	if phone:
		tuning.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "mouse_available": false})
	else:
		tuning.set_device_hints_override_for_tests({"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true})
	var layouts: Array = [true, false] if args.has("compare") else [false]
	var report := {"view": "phone 844x390" if phone else ("short desktop 1366x600" if short_desktop else "desktop 1280x720"), "version": str(ProjectSettings.get_setting("application/config/version")), "layouts": {}}
	for r50 in layouts:
		CLARITY.r50_layout = r50
		var name := "r50" if r50 else "r51"
		report.layouts[name] = {}
		for scenario in SCENARIOS:
			if only != "" and scenario.id != only:
				continue
			metrics = _empty_metrics()
			await _play(scenario)
			report.layouts[name][scenario.id] = _summary()
			print("R51_CLARITY %s %s %s %s" % [_view_name(), name, scenario.id, JSON.stringify(report.layouts[name][scenario.id])])
		if not r50 and only == "":
			_gate(report.layouts[name])
	CLARITY.r50_layout = false
	CLARITY.recording = false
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
	print("COMBAT_CLARITY_R51 status=%s view=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", _view_name(), checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---- one natural run ----------------------------------------------------------

func _play(scenario: Dictionary) -> void:
	meta.reset_progress()
	CLARITY.reset_for_tests()
	CLARITY.recording = true
	gm.selected_stage_id = scenario.stage
	gm.forced_run_seed = int(scenario.seed)
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	gm.pending_starting_formal = false
	view = SubViewport.new()
	view.size = Vector2i(844, 390) if phone else (Vector2i(1366, 600) if short_desktop else Vector2i(1280, 720))
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	arena = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(4):
		await process_frame
	hud = arena.get_node("HUD")
	if OS.get_cmdline_user_args().has("trace_banner"):
		hud.toast_panel.visibility_changed.connect(func() -> void:
			if hud.toast_panel.visible and "｜預警・" in hud.toast_label.text:
				print("R51_VIS t=%.2f text=%s in_bar=%s folds=%s bar=%s" % [gm.elapsed_time, hud.toast_label.text, hud.get("seal_notice_in_bar"), hud.seal_warning_folds(hud.toast_current_text, hud.root.size), str(hud.tactical_hint.text).replace("
", " / ")]))
	# Game time, not frames: level-up cards and the shop pause the clock.
	var frames := int(float(scenario.seconds) * 60.0 * 1.6)
	var process_ms: Array[float] = []
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or gm.stage_victory_pending or float(gm.elapsed_time) >= float(scenario.seconds):
			break
		_drive(scenario)
		await process_frame
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if frame % 2 == 0:
			_measure(scenario)
	_release_all()
	metrics.game_seconds = snappedf(float(gm.elapsed_time), 0.1)
	# headless process time per frame (game scripts and this probe together)
	process_ms.sort()
	if not process_ms.is_empty():
		var total := 0.0
		for value in process_ms:
			total += value
		metrics.process_ms_mean = total / float(process_ms.size())
		metrics.process_ms_p95 = process_ms[int(float(process_ms.size() - 1) * 0.95)]
	gm.game_running = false
	gm.set_touch_move_vector(Vector2.ZERO)
	CLARITY.recording = false
	view.queue_free()
	for i in range(3):
		await process_frame

# ---- the bot --------------------------------------------------------------------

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

func _tap_formation() -> void:
	if not phone:
		_key(KEY_Q, true)
		await process_frame
		_key(KEY_Q, false)
		return
	var button: Control = hud.get("formation_button")
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return
	var at: Vector2 = hud.root.get_canvas_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = at
		touch.pressed = pressed
		view.push_input(touch, true)
		await process_frame

func _press_level_up() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_1
		event.physical_keycode = KEY_1
		event.pressed = pressed
		view.push_input(event, true)

func _drive(scenario: Dictionary) -> void:
	var captain: Node2D = gm.player
	if not is_instance_valid(captain):
		return
	if paused:
		_steer(Vector2.ZERO)
		if not phone and gm.get("waiting_for_upgrade") == true:
			_press_level_up()
		return
	var relay: Node = gm.tactical_director.relay if is_instance_valid(gm.tactical_director) else null
	if str(scenario.bot) == "wander" or (str(scenario.bot) == "forge" and _live_core() == null):
		var angle := float(gm.elapsed_time) * 0.45
		_steer(Vector2(cos(angle), sin(angle)))
		return
	var goal := captain.global_position
	var core := _live_core()
	if core != null:
		goal = core.socket_global("far") if bool(core.get("carried")) else core.core_global()
	elif relay != null and not relay.completed:
		goal = relay.anchor
	var to_goal := goal - captain.global_position
	_steer(to_goal / 60.0 if to_goal.length() > 18.0 else Vector2.ZERO)
	formation_cooldown -= 1
	if relay != null and not relay.completed and relay.is_open() and core == null and formation_cooldown <= 0:
		var accepted: Array = relay.accepted_formations()
		if not accepted.is_empty() and not accepted.has(gm.squad_manager.get_formation_id()):
			formation_cooldown = 24
			_tap_formation()

func _live_core() -> Node2D:
	for core in get_nodes_in_group("forge_cores"):
		if not bool(core.get("done")):
			return core
	return null

# ---- measurement ------------------------------------------------------------------

func _empty_metrics() -> Dictionary:
	return {"samples": 0, "centre_samples": 0, "member_samples": 0, "worst_visible": 1.0, "below_floor": 0, "below_floor_by_layer": {}, "below_floor_by_source": {}, "named_below_sources": {}, "worst_visible_named": 1.0,
		"three_layers_frames": 0, "three_layers_full_strength": 0, "max_full_layers": 0,
		"banner_duplicate_frames": 0, "banner_frames": 0,
		"stamp_frames": 0, "stamp_banner_area_max": 0.0, "stamp_hud_area_max": 0.0,
		"pointer_label_frames": 0, "pointer_label_hud_area_max": 0.0, "pointer_badge_hud_area_max": 0.0,
		"plate_frames": 0, "plate_body_area_max": 0.0, "plate_body_frames": 0,
		"bloom_verdict_frames": 0, "bloom_verdict_gap_min": INF,
		"plate_pairs_frames": 0, "plate_overlap_area_max": 0.0, "plate_overlap_frames": 0, "plate_overlap_pairs": {},
		"link_frames": 0, "link_cross_frames": 0,
		"sockets_spawned": 0, "socket_spawn_hud_area_max": 0.0, "socket_spawn_off_screen_max": 0.0, "far_carry_frames": 0, "far_carry_hud_frames": 0,
		"danger_hidden_frames": 0, "danger_hidden_hinted": 0, "game_seconds": 0.0, "process_ms_mean": 0.0, "process_ms_p95": 0.0}

func _hud_px(control: Control) -> Rect2:
	return control.get_canvas_transform() * control.get_global_rect()

func _xf(item: CanvasItem) -> Transform2D:
	return item.get_viewport().get_canvas_transform() * item.get_global_transform()

func _measure(scenario: Dictionary) -> void:
	if paused or not gm.game_running:
		return
	metrics.samples += 1
	var bodies: Array[Rect2] = CLARITY.body_screen_rects(arena)
	var shapes: Array = CLARITY.recorded_shapes()
	var relay: Node = gm.tactical_director.relay if is_instance_valid(gm.tactical_director) else null
	var hud_areas: Array[Rect2] = ENEMY.hud_areas()
	# centre: members' visible share while two or more centre layers meet
	var layers: Array = CLARITY.active_center_layers()
	if layers.size() >= 2:
		metrics.centre_samples += 1
		for body in bodies:
			metrics.member_samples += 1
			var share: float = CLARITY.visible_share(body, shapes)
			var named: float = CLARITY.visible_share(body, shapes, ["seal", "guide", "attack"])
			metrics.worst_visible = minf(metrics.worst_visible, share)
			metrics.worst_visible_named = minf(metrics.worst_visible_named, named)
			if named < VISIBLE_FLOOR:
				var named_sources := {}
				for shape in shapes:
					if shape.layer in ["seal", "guide", "attack"]:
						named_sources[str(shape.get("source", "")) + ":" + str(shape.get("kind", ""))] = true
				metrics.named_below_sources[",".join(PackedStringArray(named_sources.keys()))] = int(metrics.named_below_sources.get(",".join(PackedStringArray(named_sources.keys())), 0)) + 1
			if share < VISIBLE_FLOOR:
				metrics.below_floor += 1
				# which layer took the most of that body (diagnosis only)
				var worst_layer := ""
				var worst_cover := 0.0
				for layer in ["seal", "guide", "attack", "plate", "text", "identity"]:
					var cover: float = 1.0 - float(CLARITY.visible_share(body, shapes, [layer]))
					if cover > worst_cover:
						worst_cover = cover
						worst_layer = layer
				metrics.below_floor_by_layer[worst_layer] = int(metrics.below_floor_by_layer.get(worst_layer, 0)) + 1
				var by_source := {}
				for shape in shapes:
					by_source[str(shape.get("source", "")) + ":" + str(shape.layer)] = true
				var worst_source := ""
				var worst_source_cover := 0.0
				for source in by_source.keys():
					var picked: Array = shapes.filter(func(x): return str(x.get("source", "")) + ":" + str(x.layer) == source)
					var cover2: float = 1.0 - float(CLARITY.visible_share(body, picked))
					if cover2 > worst_source_cover:
						worst_source_cover = cover2
						worst_source = source
				metrics.below_floor_by_source[worst_source] = int(metrics.below_floor_by_source.get(worst_source, 0)) + 1
		var full := 0
		for layer in layers:
			if CLARITY.layer_strength(layer) >= 1.0:
				full += 1
		metrics.max_full_layers = maxi(metrics.max_full_layers, full)
		if layers.size() >= 3:
			metrics.three_layers_frames += 1
			if full >= 3:
				metrics.three_layers_full_strength += 1
	# warning banner repeating the top bar's second line
	if hud.toast_panel.is_visible_in_tree():
		metrics.banner_frames += 1
		var text: String = hud.toast_label.text
		var lines: PackedStringArray = str(hud.tactical_hint.text).split("\n")
		if text.contains("｜預警・") and lines.size() >= 2 and lines[1].begins_with(text.get_slice("｜", 0)):
			metrics.banner_duplicate_frames += 1
			if metrics.banner_duplicate_frames <= 3:
				print("R51_DUP t=%.2f notice=%s bar=%s in_bar=%s remaining=%.2f folds=%s hint_visible=%s paused=%s token=%d" % [gm.elapsed_time, text, lines[1], hud.get("seal_notice_in_bar"), float(hud.get("toast_remaining")), hud.seal_warning_folds(text, hud.root.size), hud.tactical_hint.visible, paused, int(hud.get("toast_token"))])
	# the lance stamp against the banner and the HUD
	for lance in get_nodes_in_group("veil_lances"):
		var rect: Rect2 = lance.get("stamp_rect")
		if rect.has_area():
			metrics.stamp_frames += 1
			var screen: Rect2 = _xf(lance) * rect
			if hud.toast_panel.is_visible_in_tree():
				metrics.stamp_banner_area_max = maxf(metrics.stamp_banner_area_max, screen.intersection(_hud_px(hud.toast_panel)).get_area())
			for area in hud_areas:
				var hidden := screen.intersection(area).get_area()
				metrics.stamp_hud_area_max = maxf(metrics.stamp_hud_area_max, hidden)
				if hidden > 0.5 and not metrics.has("stamp_debug"):
					metrics.stamp_debug = "stamp=%s hud=%s view=%s" % [screen, area, view.size]
	var texts: Array = []  # [owner, rect px]
	if relay != null and not relay.completed:
		var marks: Dictionary = relay.get("pointer_marks")
		if not marks.is_empty():
			var badge: Rect2 = _xf(relay) * Rect2(Vector2(marks.point) - Vector2.ONE * 28.0, Vector2.ONE * 56.0)
			for area in hud_areas:
				metrics.pointer_badge_hud_area_max = maxf(metrics.pointer_badge_hud_area_max, badge.intersection(area).get_area())
			if str(marks.label) != "":
				metrics.pointer_label_frames += 1
				var w: float = FONT.get_string_size(str(marks.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				var at: Vector2 = marks.label_at
				var x := at.x + 50.0 - w * 0.5 if int(marks.align) == HORIZONTAL_ALIGNMENT_CENTER else (at.x if int(marks.align) == HORIZONTAL_ALIGNMENT_LEFT else at.x + 100.0 - w)
				var label_px: Rect2 = _xf(relay) * Rect2(Vector2(x, at.y - 15.0), Vector2(w, 19.0))
				texts.append(["pointer", label_px])
				for area in hud_areas:
					metrics.pointer_label_hud_area_max = maxf(metrics.pointer_label_hud_area_max, label_px.intersection(area).get_area())
		var marker: Label = relay.get("marker_label")
		if is_instance_valid(marker) and marker.is_visible_in_tree():
			texts.append(["marker", _hud_px(marker)])
			var link: PackedVector2Array = relay.get("marker_link")
			if link.size() == 2:
				metrics.link_frames += 1
				var crosses := false
				for shape in shapes:
					if shape.kind == "rect" and shape.layer in ["text", "plate"] and relay.segment_hits_rect(link[0], link[1].move_toward(link[0], 40.0), (shape.rect as Rect2).grow(-1.0)):
						crosses = true
				if relay.get("pointer_marks").get("label", "") != "":
					var plabel: Rect2 = texts[0][1] if texts[0][0] == "pointer" else Rect2()
					if plabel.has_area() and relay.segment_hits_rect(link[0], link[1].move_toward(link[0], 40.0), plabel):
						crosses = true
				if crosses:
					metrics.link_cross_frames += 1
	# name plates against the members' bodies; text plates against each other
	for shape in shapes:
		if shape.kind != "rect":
			continue
		if shape.layer == "plate":
			metrics.plate_frames += 1
			var worst := 0.0
			for body in bodies:
				worst = maxf(worst, (shape.rect as Rect2).intersection(body).get_area())
			metrics.plate_body_area_max = maxf(metrics.plate_body_area_max, worst)
			if worst > 0.5:
				metrics.plate_body_frames += 1
		if shape.layer in ["text", "plate"]:
			texts.append([str(shape.get("source", "")) + ":" + str(shape.get("layer")), shape.rect])
	if texts.size() >= 2:
		metrics.plate_pairs_frames += 1
		var overlap := 0.0
		for i in range(texts.size()):
			for j in range(i + 1, texts.size()):
				var common := (texts[i][1] as Rect2).intersection(texts[j][1]).get_area()
				if common > overlap:
					overlap = common
					if common > 0.5:
						metrics.plate_overlap_pairs["%s|%s" % [texts[i][0], texts[j][0]]] = int(metrics.plate_overlap_pairs.get("%s|%s" % [texts[i][0], texts[j][0]], 0)) + 1
		metrics.plate_overlap_area_max = maxf(metrics.plate_overlap_area_max, overlap)
		if overlap > 0.5:
			metrics.plate_overlap_frames += 1
	# the seal verdict against a bloom's rings
	if relay != null and (relay.get("verdict_bounds") as Rect2).has_area():
		for bloom in get_nodes_in_group("moon_blooms"):
			if bool(bloom.get("done")):
				continue
			metrics.bloom_verdict_frames += 1
			var xf: Transform2D = bloom.get_viewport().get_canvas_transform()
			var center: Vector2 = xf * (bloom as Node2D).global_position
			var outer: float = (96.0 + 12.0 + 3.5) * xf.get_scale().x
			var box: Rect2 = relay.get("verdict_bounds")
			var nearest := Vector2(clampf(center.x, box.position.x, box.end.x), clampf(center.y, box.position.y, box.end.y))
			metrics.bloom_verdict_gap_min = minf(metrics.bloom_verdict_gap_min, nearest.distance_to(center) - outer)
	# the forge sockets: whole on screen and off the HUD at the drop; the far
	# one (where the bot carries) off the HUD while it is carried there
	var core := _live_core()
	if core != null:
		var spawn: Dictionary = core.get("spawn_screen")
		if not bool(core.get_meta("r51_counted", false)) and not spawn.is_empty():
			core.set_meta("r51_counted", true)
			metrics.sockets_spawned += 1
			for id in ["near", "far"]:
				var half: float = float(core.SOCKET_ART_HALF) * _xf(core).get_scale().x
				var art := Rect2(Vector2(spawn[id]) - Vector2.ONE * half, Vector2.ONE * half * 2.0)
				var room := Rect2(Vector2.ZERO, Vector2(view.size))
				metrics.socket_spawn_off_screen_max = maxf(metrics.socket_spawn_off_screen_max, art.get_area() - art.intersection(room).get_area())
				for area in hud_areas:
					metrics.socket_spawn_hud_area_max = maxf(metrics.socket_spawn_hud_area_max, art.intersection(area).get_area())
					if art.intersection(area).get_area() > 0.5:
						print("R51_SOCKET %s art=%s hud=%s band=%s core=%s captain=%s" % [id, art, area, spawn.band, spawn.core, spawn.captain])
		if bool(core.get("carried")):
			metrics.far_carry_frames += 1
			var half2: float = float(core.SOCKET_ART_HALF) * _xf(core).get_scale().x
			var far_px: Vector2 = core.get_viewport().get_canvas_transform() * core.socket_global("far")
			var far_art := Rect2(far_px - Vector2.ONE * half2, Vector2.ONE * half2 * 2.0)
			var hit := false
			for area in hud_areas:
				if far_art.intersection(area).get_area() > 0.5:
					hit = true
			if hit:
				metrics.far_carry_hud_frames += 1
	# high-threat areas hidden under the HUD and their edge hints
	var hints: Node = hud.root.find_child("EdgeHints", true, false)
	if hints != null:
		hints._process(0.0)
	var blockers: Array[Rect2] = []
	for rect in (hud.get("reserved_hud_rects") as Dictionary).values():
		blockers.append(rect)
	var layout_view := Rect2(Vector2.ZERO, hud.root.size)
	var to_layout: Transform2D = hud.root.get_canvas_transform().affine_inverse() * view.get_canvas_transform()
	for cue in get_nodes_in_group("attack_telegraphs"):
		if cue.get("active") != true or cue.get("feature") != true or not (cue as Node2D).is_visible_in_tree():
			continue
		var area: Dictionary = EDGE.danger_circle(cue)
		var center_l: Vector2 = to_layout * Vector2(area.center)
		var radius_l: float = float(area.radius) * to_layout.get_scale().x
		if not layout_view.grow(radius_l * EDGE.REACH_IN).has_point(center_l):
			continue
		if EDGE.hidden_share(center_l, radius_l, layout_view, blockers) >= EDGE.HIDDEN_SHARE:
			metrics.danger_hidden_frames += 1
			if hints != null and not (hints.get("hints") as Array).is_empty():
				metrics.danger_hidden_hinted += 1

func _summary() -> Dictionary:
	var result := metrics.duplicate()
	for key in result.keys():
		if result[key] is float:
			result[key] = snappedf(result[key], 0.01) if is_finite(result[key]) else -1.0
	return result

# ---- gates (R51 layout) ------------------------------------------------------------

func _gate(all: Dictionary) -> void:
	for id in all.keys():
		var m: Dictionary = all[id]
		var tag := "%s/%s" % [_view_name(), id]
		_check(int(m.samples) > 600, "%s: the run lasted (samples %d)" % [tag, int(m.samples)])
		if int(m.member_samples) > 0:
			# The three centre layers never take more than 30 % of a body; with
			# every overlay counted, ALL_LAYERS_SHARE of member samples still
			# keep 70 % visible.
			_check(float(m.worst_visible_named) >= VISIBLE_FLOOR, "%s: seal, guide and attack layers leave every member %.0f%% visible (worst %.2f)" % [tag, VISIBLE_FLOOR * 100.0, float(m.worst_visible_named)])
			var ok_share := 1.0 - float(m.below_floor) / float(m.member_samples)
			_check(ok_share >= ALL_LAYERS_SHARE, "%s: %.1f%% of member samples keep %.0f%% visible under every overlay (need %.0f%%)" % [tag, ok_share * 100.0, VISIBLE_FLOOR * 100.0, ALL_LAYERS_SHARE * 100.0])
		_check(int(m.three_layers_full_strength) == 0, "%s: with seal, guide and attack lanes together one layer yields (%d frames all full)" % [tag, int(m.three_layers_full_strength)])
		_check(int(m.banner_duplicate_frames) == 0, "%s: no warning banner repeating the top bar (%d frames)" % [tag, int(m.banner_duplicate_frames)])
		_check(float(m.stamp_banner_area_max) <= 0.5 and float(m.stamp_hud_area_max) <= 0.5, "%s: 刺中／擋下 clear of the banner and the HUD (%.0f / %.0f px²)" % [tag, float(m.stamp_banner_area_max), float(m.stamp_hud_area_max)])
		_check(float(m.pointer_label_hud_area_max) <= 0.5, "%s: the pointer's 第N道 clear of HUD buttons (%.0f px²)" % [tag, float(m.pointer_label_hud_area_max)])
		_check(int(m.plate_body_frames) == 0, "%s: no enemy name plate on a member's body (%d frames, max %.0f px²)" % [tag, int(m.plate_body_frames), float(m.plate_body_area_max)])
		_check(int(m.link_cross_frames) == 0, "%s: the marker's line never runs through words (%d frames)" % [tag, int(m.link_cross_frames)])
		if int(m.bloom_verdict_frames) > 0:
			_check(float(m.bloom_verdict_gap_min) >= 6.0, "%s: seal verdict keeps a gap from the bloom ring (min %.1f px)" % [tag, float(m.bloom_verdict_gap_min)])
		if int(m.sockets_spawned) > 0:
			_check(float(m.socket_spawn_hud_area_max) <= 0.5 and float(m.socket_spawn_off_screen_max) <= 0.5, "%s: both sockets start whole on screen and off the HUD (%.0f / %.0f px²)" % [tag, float(m.socket_spawn_hud_area_max), float(m.socket_spawn_off_screen_max)])
		if int(m.danger_hidden_frames) > 0:
			_check(int(m.danger_hidden_hinted) >= int(m.danger_hidden_frames) - 2, "%s: a danger area hidden under the HUD gets an edge hint (%d of %d frames)" % [tag, int(m.danger_hidden_hinted), int(m.danger_hidden_frames)])
	# the scenarios must actually have met the situations they are for
	_check(int(all.seal.three_layers_frames) > 0 or int(all.seal.centre_samples) > 0, "seal scenario reached a busy centre")
	_check(int(all.veil.stamp_frames) > 0, "veil scenario reached a lance strike")
	_check(int(all.forge.sockets_spawned) > 0, "forge scenario dropped a gear core")
