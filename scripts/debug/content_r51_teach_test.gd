extends SceneTree

# R51 C line: teaching and the result say it clearly; the formation shows on
# the ground.
#   1. First-seal lesson: shown from the first warning, at least 4 s without a
#      break, with at least 3 s of warning left; a tide takes the second line,
#      never the lesson's; plain words with the build's real heals; the first
#      strike lands when it always did.
#   2. Endless result: wave reached, kills split into 關卡段／無盡段, the seal
#      line labelled 關卡段 and counted like the endless rules, and the world
#      map record showing the same number with the same label; old saves load.
#   3. Formation ground template: V / circle / spread dots from the real slots,
#      a 0.3 s morph, drawn under every hero layer, no redraw while idle.
#   4. Ground verdicts: plates stay at least 1.5 s, and every verdict (seal
#      wave and stage rule) is in the battle report without a toast.
# Run (isolated save; the first two runs start from a new save):
#   CV_QA_PROFILE=content_r51_teach <godot> --headless --fixed-fps 60 --path . --script res://scripts/debug/content_r51_teach_test.gd
# Loaded after the autoloads exist (a --script tree compiles its preloads first).
var RELAY: GDScript
var PRESSURE: GDScript
var CATALOG: GDScript
var RESULT: GDScript
var ROTATION: GDScript
var TEMPLATE: GDScript
var SQUAD: GDScript
var TIDE: GDScript
var TUNING: GDScript
var LAYOUT: GDScript
var FONT: Font
const OUT := "res://docs/content/r51/c/teach-test.json"

var checks := 0
var failures: Array[String] = []
var evidence := {}
var gm: Node
var meta: Node

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	# R94：新存檔的第一道封隙先走帶領步驟（content_r94_first_run_test 測），陣形教學改在帶領之後出現。
	# 這支測的是陣形教學本身，所以從「帶領已完成」的存檔開始。
	preload("res://scripts/services/first_run_flags.gd").mark_done("seal_guide")
	if not str(meta.save_path).get_file().begins_with("qa_"):
		printerr("R51 teach test requires CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	RELAY = load("res://scripts/services/formation_relay.gd")
	PRESSURE = load("res://scripts/services/encounter_pressure.gd")
	CATALOG = load("res://scripts/services/starting_build_catalog.gd")
	RESULT = load("res://scripts/ui/r4_result_screen.gd")
	ROTATION = load("res://scripts/services/endless_rotation.gd")
	TEMPLATE = load("res://scripts/heroes/formation_ground_template.gd")
	SQUAD = load("res://scripts/heroes/squad_manager.gd")
	TIDE = load("res://scripts/vfx/tide_sigil.gd")
	TUNING = load("res://scripts/services/mobile_tuning.gd")
	LAYOUT = load("res://scripts/ui/battle_layout.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	_static_checks()
	evidence["lesson_phone"] = await _lesson_run(Vector2i(844, 390), true)
	evidence["lesson_desktop"] = await _lesson_run(Vector2i(1280, 720), false)
	evidence["endless"] = await _endless_run()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "status": "PASS" if failures.is_empty() else "FAIL", "checks": checks, "failures": failures, "evidence": evidence}, "\t") + "\n")
		file.close()
	print("CONTENT_R51_TEACH status=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- static

func _static_checks() -> void:
	var lesson: String = RELAY.lesson_text("front", "")
	# R52: 「選錯扣血重來」 is gone (it read as if one answer was wrong); the bar
	# line ends with where to switch (lesson_switch_words).
	check(lesson == "楔形封得快回8血，圓陣封得慢回16血", "default lesson wording: " + lesson)
	for jargon in ["快封", "慢封", "補", "反噬", "歸零"]:
		check(not lesson.contains(jargon), "lesson avoids the jargon " + jargon)
	var texts: Array[String] = []
	for kind in PRESSURE.KINDS:
		for build in ["", "spec_prepare", "spec_escort", "spec_collect"]:
			# R52: measured as the phone bar shows it, with the switch words.
			var text: String = RELAY.lesson_text(kind, build, "點右下陣形鈕換陣")
			texts.append(text)
			var fast := str(CATALOG.PRIMARY[kind])
			var slow := str(CATALOG.SECONDARY[kind])
			for id in [fast, slow]:
				var heal: int = CATALOG.applied_seal_heal(build, kind, id)
				var words := ("回%d血" % heal) if heal > 0 else "不回血"
				check(text.contains(RELAY.NAMES[RELAY.ORDER.find(id)] + ("封得快" if id == fast else "封得慢") + words), "%s/%s lesson states the real heal of %s" % [kind, build, id])
	# The lesson line must not shrink the phone top bar below 12 px.
	var view := Vector2(844, 390)
	var mission: Rect2 = LAYOUT.regions(view, true).mission
	for text in texts:
		check(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= mission.size.x - 34.0, "lesson fits the phone bar at 12 px: " + text)
	# Every new player string is in the CJK subset.
	var strings: Array[String] = texts.duplicate()
	strings.append_array([
		RESULT.endless_reach_lines({"kills": 18181, "endless_kills": 15748, "endless_wave": 17}, 1, 11),
		RESULT.endless_reach_lines({"kills": 900, "endless_kills": 900, "endless_rotation": {"final_wave": 5}}, 3, 3),
		RESULT.campaign_segment_line({"waves": 9, "waves_ok": 8, "wrong": 1}),
		ROTATION.summary_lines({"rules": [{}], "handled": 0, "cast": 16, "tip": ""}),
		"本局紀錄\n擊殺 18181（無盡段 15748）", "無盡最高 17 波／15748 擊殺（無盡段）", "第 1 道攻勢：楔形正確・無人中招"])
	var missing := ""
	for text in strings:
		for character in text:
			if character.unicode_at(0) > 127 and not FONT.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
	check(missing == "", "new strings are covered by the CJK subset (missing: %s)" % missing)
	# Endless result helpers, including summaries without the R51 fields.
	check(RESULT.endless_reach_lines({"kills": 18181, "endless_kills": 15748, "endless_wave": 17}, 1, 11) == "到達第 17 波・存活 1/11\n擊殺 18181：關卡段 2433・無盡段 15748", "reach and split kill lines")
	check(RESULT.endless_reach_lines({"kills": 900, "endless_kills": 900, "endless_rotation": {"final_wave": 5}}, 3, 3) == "到達第 5 波・存活 3/3\n擊殺 900（無盡段）", "a direct endless run says all kills are endless")
	check(RESULT.endless_reach_lines({"kills": 500, "endless_rotation": {"final_wave": 4}}, 2, 3).begins_with("到達第 4 波"), "a summary without endless_wave falls back to the rotation's final wave")
	# R94.3B：「錯陣 N 次」→「陣形不對 N 次」；「處理成功」和無盡段同一說法，照留。
	check(RESULT.campaign_segment_line({"waves": 9, "waves_ok": 8, "wrong": 1}) == "關卡段：封隙攻勢處理成功 8/9 次・陣形不對 1 次", "campaign seal line, counted like the endless rules")
	check(RESULT.campaign_segment_line({"waves": 0, "pressure_seconds": 40.0, "matched_seconds": 40.0}) == "", "a run whose seal waves never landed shows no campaign line")
	check(RESULT.campaign_segment_line({"pressure_seconds": 40.0, "matched_seconds": 40.0, "wrong": 0}) == "關卡段：來襲時陣形對 100%・陣形不對扣血 0 次", "a summary without wave counts keeps the labelled time share")
	check(ROTATION.summary_lines({"rules": [{}, {}], "handled": 0, "cast": 16, "tip": "下次"}).begins_with("無盡段：遇到 2 種規則・處理成功 0/16 次"), "endless rule line is labelled 無盡段")
	# Template shapes come from the real slots.
	var wedge: PackedVector2Array = TEMPLATE.shape_points("wedge")
	var ring: PackedVector2Array = TEMPLATE.shape_points("ring")
	var spread: PackedVector2Array = TEMPLATE.shape_points("scatter")
	check(wedge.size() == TEMPLATE.POINTS and ring.size() == TEMPLATE.POINTS and spread.size() == TEMPLATE.POINTS, "every shape has the same point count for the morph")
	var tip := -INF
	var lateral := 0.0
	for point in wedge:
		tip = maxf(tip, point.x)
		lateral += point.y
	# R53 (B1) rule change: the wedge V is small with the captain at its point
	# (R51 traced the slots: tip > 150, arms past ±180); still a forward V
	# from back-left to back-right.
	check(tip > 0.0 and absf(lateral) < 1.0 and wedge[0].x < 0.0 and wedge[0].y < 0.0 and wedge[TEMPLATE.POINTS - 1].y > 0.0, "wedge is a forward V from back-left to back-right (tip %.0f)" % tip)
	for point in ring:
		check(absf(point.length() - SQUAD.RING_INNER_RADIUS) < 0.5, "ring point on the inner ring")
	var slots: Array = TEMPLATE.scatter_slots()
	check(slots.size() == 8, "eight scatter slots")
	for slot in slots:
		check(slot.length() >= SQUAD.SCATTER_RADIUS * 0.77, "scatter slot spread out")
	for i in range(TEMPLATE.POINTS):
		check(spread[i].distance_to(slots[i / 3]) <= 8.0, "scatter point %d belongs to its slot" % i)
	# Ground verdicts stay readable for at least 1.5 s after the event.
	check(TIDE.RESULT_SECONDS >= 1.5 and load("res://scripts/vfx/moon_bloom.gd").RESULT_SECONDS >= 1.5 and load("res://scripts/vfx/sand_glyphs.gd").RESULT_SECONDS >= 1.5 and load("res://scripts/vfx/forge_core.gd").RESULT_SECONDS >= 1.5, "tide, bloom, glyph and core verdicts stay at least 1.5 s")
	check(load("res://scripts/vfx/frost_wall.gd").MARK_SECONDS >= 1.5 and load("res://scripts/vfx/veil_lance.gd").MARK_SECONDS >= 1.5, "frost wall and veil lance verdicts stay at least 1.5 s")
	evidence["lesson_text"] = lesson
	evidence["lesson_texts"] = texts

# ---------------------------------------------------------------- lesson + template + verdicts

func _abs_z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z

func _min_hero_z(hero: Node) -> int:
	var lowest := 1 << 20
	for child in hero.find_children("*", "CanvasItem", true, false):
		if (child as CanvasItem).visible:
			lowest = mini(lowest, _abs_z(child as CanvasItem))
	return lowest

func _lesson_run(size: Vector2i, phone: bool) -> Dictionary:
	var label := "phone" if phone else "desktop"
	meta.reset_progress()
	gm.selected_stage_id = "tide"
	gm.run_mode = "campaign"
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 51008
	gm.system_pause_owners.clear()
	paused = false
	TUNING.set_device_hints_override_for_tests({"ua_phone": phone, "ua_mobile": phone, "touch_available": phone, "mouse_available": not phone})
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await process_frame
	gm.auto_upgrade_enabled = true
	var hud: Node = arena.get_node("HUD")
	var relay: Node = gm.tactical_director.relay
	var squad: Node = gm.squad_manager
	check(not meta.seal_lesson_seen, "%s starts from a new save" % label)
	var row := {"view": [size.x, size.y]}
	var lesson := ""
	var shown_from := -1.0
	var shown_until := -1.0
	var broken := false
	var tide_injected := false
	var tide_line_seen := false
	var tide_replaced := false
	var frames := 0
	var open_time: float = relay.OPEN_TIMES[0]
	# The warning notice reaches the HUD inside pressure.begin(); refreshing the
	# bar right then must already show the lesson, not the notice.
	var at_notice := {}
	var on_notice := func(message: String) -> void:
		if at_notice.is_empty() and message.contains("｜預警・"):
			hud._update_tactical_hint()
			at_notice["line1"] = str(hud.tactical_hint.text).get_slice("\n", 0)
			at_notice["lesson"] = relay.lesson_line()
	gm.toast_requested.connect(on_notice)
	while frames < 3000 and gm.elapsed_time < open_time + 6.5:
		await process_frame
		frames += 1
		if gm.waiting_for_shop:
			arena.get_node("RiftShopScreen").skip_button.pressed.emit()
		if paused or not gm.game_running:
			continue
		var text := str(hud.tactical_hint.text) if hud.tactical_hint.visible else ""
		var first := text.get_slice("\n", 0)
		if lesson == "" and relay.pressure.started:
			lesson = relay.lesson_line()
		var showing: bool = lesson != "" and first == lesson
		if showing and shown_from < 0.0:
			shown_from = gm.elapsed_time
			row["warning_left_at_first_frame"] = snappedf(relay.pressure.warning_seconds - relay.pressure.clock, 0.01)
			row["phase_at_first_frame"] = relay.pressure.phase
			row["bar_at_first_frame"] = text
			row["pressure_started_at"] = snappedf(relay.lesson_started_at, 0.01)
			row["bar_font_at_first_frame"] = hud.mission_fit.get("size", 0)
		if showing:
			shown_until = gm.elapsed_time
		elif shown_from >= 0.0 and relay.lesson_active():
			broken = true
			if not row.has("broken_by"):
				row["broken_by"] = text
				row["broken_at"] = snappedf(gm.elapsed_time, 0.01)
				row["broken_visible"] = hud.tactical_hint.visible
		if not row.has("guards_spawned_at") and not relay.pressure.enemies.is_empty():
			row["guards_spawned_at"] = snappedf(gm.elapsed_time, 0.01)
		# A tide during the lesson takes the second line, never the first.
		if showing and not tide_injected and gm.elapsed_time >= shown_from + 1.0:
			var tide: Node2D = TIDE.new()
			var accepted: Array = Array(relay.accepted_formations())
			tide.required = TIDE.pick_required(str(squad.get_formation_id()), accepted, 0.5)
			if tide.required == "":
				tide.required = "ring"
			tide.add_to_group("tide_sigils")
			arena.add_child(tide)
			tide_injected = true
			row["tide_injected_at"] = snappedf(gm.elapsed_time, 0.01)
		if tide_injected and relay.lesson_active() and not get_nodes_in_group("tide_sigils").is_empty():
			if text.get_slice("\n", 1).begins_with("潮紋") or text.get_slice("\n", 1).begins_with("潮浪"):
				tide_line_seen = true
			if not showing:
				tide_replaced = true
	gm.toast_requested.disconnect(on_notice)
	row["bar_on_warning_notice"] = at_notice
	check(not at_notice.is_empty() and at_notice.line1 == at_notice.lesson, "%s the bar shows the lesson on the very frame the warning notice arrives (%s)" % [label, at_notice.get("line1", "")])
	row["shown_from"] = snappedf(shown_from, 0.01)
	row["shown_until"] = snappedf(shown_until, 0.01)
	row["shown_seconds"] = snappedf(shown_until - shown_from, 0.01)
	row["lesson"] = lesson
	var strike := -1.0
	for event in relay.pressure.events:
		if str(event.phase) == "active":
			strike = float(event.time)
			break
	row["first_strike_at"] = snappedf(strike, 0.01)
	check(shown_from >= 0.0, "%s lesson appeared" % label)
	check(float(row.get("warning_left_at_first_frame", 0.0)) >= 3.0 and str(row.get("phase_at_first_frame", "")) == "warning", "%s lesson appears with at least 3 s of warning left (%s)" % [label, row.get("warning_left_at_first_frame", -1)])
	check(shown_from <= float(row.get("pressure_started_at", 99.0)) + 0.017, "%s lesson appears on the frame the warning starts" % label)
	check(shown_until - shown_from >= 4.0, "%s lesson stays at least 4 s (%.2f)" % [label, shown_until - shown_from])
	check(not broken, "%s lesson line never replaced while active (%s)" % [label, row.get("broken_by", "")])
	check(tide_injected and tide_line_seen and not tide_replaced, "%s a tide during the lesson takes the second line" % label)
	# R94.2：任務列的倒數改白話「1.9 秒後來」（原本「預警 1.9 秒」）。
	check(str(row.get("bar_at_first_frame", "")).contains("預警") or str(row.get("bar_at_first_frame", "")).contains("秒後來"), "%s the warning countdown is on the bar when the lesson appears" % label)
	check(absf(strike - (open_time + PRESSURE.WARNING)) <= 0.05, "%s first strike still lands at open + warning (%.2f)" % [label, strike])
	check(absf(float(row.get("guards_spawned_at", -1.0)) - open_time) <= 0.05, "%s seal guards still spawn when the seal opens (%s)" % [label, row.get("guards_spawned_at", -1)])
	check(meta.seal_lesson_seen, "%s lesson is saved as seen" % label)
	# The seal wave's verdict reached the battle report without a toast.
	var journal: Node = hud.battle_journal
	var verdicts: Array = journal.entries.filter(func(entry): return str(entry.kind) == "verdict")
	row["report_verdicts"] = verdicts.map(func(entry): return str(entry.text))
	check(verdicts.any(func(entry): return str(entry.text).begins_with("第 1 道攻勢：")), "%s the seal wave verdict is in the battle report" % label)
	check(verdicts.any(func(entry): return str(entry.text).begins_with("潮紋對上") or str(entry.text).begins_with("潮浪拍隊")), "%s the tide verdict is in the battle report" % label)
	check(not hud.toast_queue.any(func(message): return str(message).begins_with("第 1 道攻勢：")) and not str(hud.toast_current_text).begins_with("第 1 道攻勢："), "%s a verdict never opens a toast" % label)
	if not phone:
		row["template"] = await _template_checks(arena, squad)
		row["verdict_window"] = await _verdict_window(relay)
		row["storm_report"] = await _storm_report(arena, hud)
	gm.game_running = false
	arena.queue_free()
	view.queue_free()
	await process_frame
	TUNING.set_device_hints_override_for_tests({})
	return row

func _template_checks(arena: Node, squad: Node) -> Dictionary:
	var template: Node2D = squad.get("ground_template")
	var row := {}
	check(is_instance_valid(template) and template.get_parent() == squad, "ground template lives under the squad manager")
	if not is_instance_valid(template):
		return row
	var template_z := _abs_z(template)
	var lowest := 1 << 20
	for member in squad.get_members():
		lowest = mini(lowest, _min_hero_z(member))
	row["z"] = template_z
	row["lowest_hero_layer_z"] = lowest
	check(template_z < lowest, "template draws under every hero layer (template %d, heroes from %d)" % [template_z, lowest])
	check(template.visible and template.global_position.distance_to(gm.player.global_position) < 1.0, "template follows the captain")
	# R51 integration: the template is B line's "guide" centre layer. It sits on
	# the ground band (CombatClarity.TEMPLATE_Z, under GROUND_Z), registers at
	# the squad every frame and yields when attack and seal already meet there.
	var clarity: GDScript = load("res://scripts/vfx/combat_clarity.gd")
	check(template_z == clarity.TEMPLATE_Z and clarity.TEMPLATE_Z < clarity.GROUND_Z, "template sits on the clarity ground band (%d)" % template_z)
	await process_frame
	check(clarity.active_center_layers().has("guide"), "template registers as the guide layer at the squad")
	var squad_px: Rect2 = clarity.squad_screen_area(template)
	clarity.note_center_layer("attack", squad_px, template)
	clarity.note_center_layer("seal", squad_px, template)
	await process_frame
	check(is_equal_approx(template.self_modulate.a, clarity.YIELD_ALPHA), "template yields to %.2f under attack and seal (%.2f)" % [clarity.YIELD_ALPHA, template.self_modulate.a])
	row["guide_yield_alpha"] = template.self_modulate.a
	# After the injected notes expire the live seal may still be there, so the
	# alpha is only recorded (it follows the live layers, not this test).
	for i in range(clarity.LAYER_MEMORY_FRAMES + 2):
		await process_frame
	row["guide_alpha_after"] = {"alpha": template.self_modulate.a, "layers": clarity.active_center_layers()}
	var morphs := {}
	for id in ["ring", "scatter", "wedge"]:
		squad.formation_cooldown = 0.0
		check(squad.set_formation(id, true), "switch to %s" % id)
		# The template picks the switch up on its next frame.
		await process_frame
		var frames := 1
		# R93：戰鬥命中的頓格（Engine.time_scale 0.18）讓同樣 0.3 秒的遊戲時間多佔幾格，
		# 改用遊戲時間（縮放後的 delta）量；門檻不變，仍是 60fps 下 16～22 格（0.267～0.367 秒）。
		var game_seconds := get_root().get_process_delta_time()
		var midway := false
		while template.morph_progress() < 1.0 and frames < 60:
			await process_frame
			frames += 1
			game_seconds += get_root().get_process_delta_time()
			if frames == 9:
				var points: PackedVector2Array = template.current_points()
				var target: PackedVector2Array = TEMPLATE.shape_points(id)
				midway = points[0].distance_to(target[0]) > 1.0 or points[12].distance_to(target[12]) > 1.0
		morphs[id] = {"frames": frames, "seconds": snappedf(game_seconds, 0.001), "midway": midway}
		check(game_seconds >= 16.0 / 60.0 - 0.001 and game_seconds <= 22.0 / 60.0 + 0.001, "%s morph takes about 0.3 s of game time (%d frames, %.3f s)" % [id, frames, game_seconds])
		check(midway, "%s morph passes through in-between shapes" % id)
		check(template.probe().shape == id, "template now shows %s" % id)
		var settled: int = template.redraws
		var outer_before: bool = template.outer_ring
		for i in range(60):
			await process_frame
		# A recruit crossing eight members adds the ring's outer circle: one redraw.
		var allowed := 0 if template.outer_ring == outer_before else 1
		check(template.redraws <= settled + allowed, "%s template does not redraw while idle (%d → %d)" % [id, settled, template.redraws])
	row["morphs"] = morphs
	gm.game_running = false
	await process_frame
	check(not template.visible, "template hides when the run is not running")
	gm.game_running = true
	await process_frame
	return row

func _verdict_window(relay: Node) -> Dictionary:
	# The seal wave verdict still draws 1.6 s after its strike, at full opacity.
	var pressure: Node = relay.pressure
	pressure.last_result = {"kind": pressure.kind, "members": 3, "hit": 0, "protected": 0, "reduced": 0, "formation": "wedge", "correct": true}
	relay.seal_flash_time = 99.0
	pressure.result_age = 1.6
	pressure.enabled = false
	relay.text_layer.queue_redraw()
	await process_frame
	await process_frame
	var drawn: bool = relay.verdict_bounds.size.x > 0.0
	var alpha := clampf((2.4 - pressure.result_age) / 0.5, 0.0, 1.0)
	check(drawn and alpha >= 0.99, "seal verdict is still fully drawn 1.6 s after the strike")
	pressure.enabled = true
	return {"drawn_at_1_6s": drawn, "alpha": alpha}

func _storm_report(arena: Node, hud: Node) -> Dictionary:
	# The storm split verdict leaves the ground after 1.2 s; the report keeps it.
	var storm: Node2D = load("res://scripts/vfx/storm_pylons.gd").new()
	storm.global_position = gm.player.global_position + Vector2(900, 900)
	arena.add_child(storm)
	storm._strike()
	var last: Dictionary = hud.battle_journal.entries.back()
	check(str(last.kind) == "verdict" and str(last.text).begins_with("分流"), "storm verdict is in the battle report")
	storm.queue_free()
	return {"report": str(last.text)}

# ---------------------------------------------------------------- endless result

func _endless_run() -> Dictionary:
	var row := {}
	meta.reset_progress()
	var file := "user://qa_r51_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_save_path = file
	gm._load_campaign()
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.forced_run_seed = 51014
	gm.tactical_launch = false
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(4):
		await process_frame
	var relay: Node = gm.tactical_director.relay
	# Fixture: the campaign part's counters (no gameplay claim).
	gm.kills = 2433
	relay.pressure.waves_resolved = 9
	relay.pressure.waves_answered = 8
	relay.wrong_penalties = 1
	relay.pressure_seconds = 60.0
	relay.matched_seconds = 60.0
	gm.elapsed_time = 120.0
	gm.stage_victory_pending = true
	gm.continue_after_stage_victory()
	gm.elapsed_time = 120.0 + 16 * 30.0 + 5.0
	gm.kills += 15748
	gm.tide_sigils_cast += 3
	gm.tide_sigils_matched += 1
	gm.player_died()
	var screen: Node = arena.get_node("GameOverScreen")
	screen.tab = 0
	screen._refresh()
	var summary := str(screen.summary_label.text)
	var gain := str(screen.gain_label.text)
	row["summary"] = summary
	row["gain"] = gain
	check(summary.contains("到達第 17 波・存活"), "endless result names the wave reached")
	check(summary.contains("擊殺 18181：關卡段 2433・無盡段 15748"), "endless result splits kills into 關卡段 and 無盡段")
	check(summary.contains("無盡段：遇到"), "endless rule line is labelled 無盡段")
	check(not summary.contains("三道已封") and not summary.contains("・第 1 道"), "the defeat line does not carry the campaign seal state")
	check(gain.contains("關卡段：封隙攻勢處理成功 8/9 次・陣形不對 1 次"), "campaign seal line is labelled 關卡段 and counted like the endless rules")
	# R94.3B：新舊兩種寫法都不能沒標「關卡段」就出現。
	check(not gain.contains("攻勢中對陣") and not gain.contains("封隙：快封") and not gain.contains("\n來襲時陣形對") and not gain.contains("封隙：最快陣形"), "no unlabelled campaign seal statistics in the endless result")
	for line in (summary + "\n" + gain).split("\n"):
		if line.contains("處理成功"):
			check(line.begins_with("關卡段：") or line.begins_with("無盡段："), "every 處理成功 line names its part: " + line)
	var records: Array = screen._records()
	var record_card := ""
	for card in records:
		if str(card).begins_with("本局紀錄"):
			record_card = str(card)
	row["record_card"] = record_card
	check(record_card.contains("擊殺 18181（無盡段 15748）"), "the record card covers both parts and says so")
	var best: Dictionary = gm.endless_best.get("moon", {})
	row["best"] = best
	check(int(best.get("wave", 0)) == 17 and int(best.get("kills", 0)) == 15748, "best endless record keeps wave 17 and the 無盡段 kills")
	gm.game_running = false
	arena.queue_free()
	view.queue_free()
	await process_frame
	# The world map shows the same number with the same label.
	gm.system_pause_owners.clear()
	paused = false
	if not gm.campaign_clears.has("moon"):
		gm.campaign_clears.append("moon")
	var note := await _map_note("moon")
	row["map_note"] = note
	check(note.contains("無盡最高 17 波／15748 擊殺（無盡段）"), "map record matches the result's 無盡段 kills and wave")
	# An old save (pre-R51 endless_best) reads the same way.
	var legacy := ConfigFile.new()
	legacy.set_value("campaign", "clears", ["moon"])
	legacy.set_value("campaign", "endless_best", {"moon": {"wave": 12, "kills": 985721, "seconds": 400.0}})
	check(legacy.save(file) == OK, "old campaign fixture saved")
	gm._load_campaign()
	var old_note := await _map_note("moon")
	row["old_save_note"] = old_note
	check(old_note.contains("無盡最高 12 波／985721 擊殺（無盡段）"), "old save record shows with the same label")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	return row

func _map_note(stage_id: String) -> String:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var world: Node = load("res://scripts/ui/world_map.gd").new()
	view.add_child(world)
	for i in range(2):
		await process_frame
	for button: Button in world.node_buttons:
		if button.get_meta("stage_id") == stage_id:
			button.pressed.emit()
	for i in range(2):
		await process_frame
	var note := str(world.detail_description.text)
	view.queue_free()
	await process_frame
	return note
