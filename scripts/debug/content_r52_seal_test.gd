extends SceneTree

# R52 A line: the seal rule says what it counts.
#   1. 封隙上 N 人 counts the captain on the seal's centre plus the members in
#      their formation spots while the captain is there; with the whole squad
#      away from the seal the bar, the 第N道 marker and the ground plate read 0
#      (R51 counted members in formation anywhere: 到位 5～8 人 far away).
#      With the captain and two members on, 封隙 x/3 steps forward within the
#      seal seconds plus two warning/strike windows (the seal fills only
#      between attacks, and the bar and plate say so).
#   2. First-seal lesson (new save): for its 6 s the captain loses no HP (the
#      strike lands inside it) and no enemy, the seal guards included, comes
#      within LESSON_CLEAR_RADIUS of the captain or the seal; the wave keeps
#      its R51 timing (guards at open, strike at open + WARNING) so every later
#      wave is unchanged; the bar keeps 封隙 x/3 and names the formation button
#      where it is, and a frame pulses on that button. A save that has seen the
#      lesson gets no shield and the same timing.
#   3. Wording: one set of words (封隙／回血／秒) in the player strings; the
#      reviewed jargon is gone; every new string is in the CJK subset.
# Run (isolated save; the lesson runs start from a new save):
#   CV_QA_PROFILE=content_r52_seal <godot> --headless --fixed-fps 60 --path . --script res://scripts/debug/content_r52_seal_test.gd
var RELAY: GDScript
var PRESSURE: GDScript
var CATALOG: GDScript
var TUNING: GDScript
var LAYOUT: GDScript
var FONT: Font
const OUT := "res://docs/content/r52/a/seal-test.json"
const RETIRED := ["整補", "封合", "到位", "本段已用完", "斷連後重啟", "預警出招", "閃開刻線", "契約槽", "第二次免費選擇", "隊員追擊", "陣記穩定", "選錯扣血重來"]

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
		printerr("R52 seal test requires CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	RELAY = load("res://scripts/services/formation_relay.gd")
	PRESSURE = load("res://scripts/services/encounter_pressure.gd")
	CATALOG = load("res://scripts/services/starting_build_catalog.gd")
	TUNING = load("res://scripts/services/mobile_tuning.gd")
	LAYOUT = load("res://scripts/ui/battle_layout.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	_wording_checks()
	evidence["count_phone"] = await _count_run(Vector2i(844, 390), true)
	evidence["count_desktop"] = await _count_run(Vector2i(1280, 720), false)
	evidence["lesson_phone"] = await _lesson_run(Vector2i(844, 390), true)
	evidence["lesson_desktop"] = await _lesson_run(Vector2i(1280, 720), false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "status": "PASS" if failures.is_empty() else "FAIL", "checks": checks, "failures": failures, "evidence": evidence}, "\t") + "\n")
		file.close()
	print("CONTENT_R52_SEAL status=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- wording

func _player_sources() -> Array[String]:
	var out: Array[String] = []
	var stack: Array[String] = ["res://scripts"]
	while not stack.is_empty():
		var dir_path: String = stack.pop_back()
		if dir_path.ends_with("/debug"):
			continue
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for sub in dir.get_directories():
			stack.append(dir_path + "/" + sub)
		for name in dir.get_files():
			if name.ends_with(".gd"):
				out.append(dir_path + "/" + name)
	return out

func _wording_checks() -> void:
	# The retired words are gone from every player string (comments may name
	# them to say what they replaced).
	var hits: Array[String] = []
	for path in _player_sources():
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var line := lines[i].strip_edges()
			if line.begins_with("#"):
				continue
			for word in RETIRED:
				if line.contains(word):
					hits.append("%s:%d %s" % [path.get_file(), i + 1, word])
	evidence["retired_word_hits"] = hits
	check(hits.is_empty(), "retired seal words and jargon still in player strings: %s" % ", ".join(hits))
	# One set of words for the seal: 封隙, 回血, 秒.
	# R94.2：「快／慢」改白話「最快／也行」，回血、秒數不變。
	check(RELAY.compare_text("front") == "楔形最快6秒回8血／圓陣也行9秒回16血", "fast/slow comparison uses 回血: " + RELAY.compare_text("front"))
	check(CATALOG.node("spec_prepare").cost_text == "封隙回血 8→0 HP" and CATALOG.node("spec_prepare").benefit == "封隙後反擊 5→10 秒", "prepare node reads 封隙／回血")
	# R94.2：白話「站6秒・回8血」（原本「6秒 回8」），和教學一樣寫「回…血」。
	check(PRESSURE.pace_detail("front", "wedge") == "站6秒・回8血" and PRESSURE.pace_detail("front", "ring") == "站9秒・回16血", "ground tags read 回 like the lesson")
	var relay: Node = RELAY.new()
	check(relay.seal_text(1) == "封隙 1/3・回血 +8・反擊 +20% 5 秒" and relay.seal_text(2, 10, 16) == "封隙 2/3・回血 +16・反擊 +20% 10 秒", "seal banner reads 封隙／回血: " + relay.seal_text(1))
	relay.free()
	# Lesson lines: answers with the real heals, then where to switch; no
	# 「選錯扣血重來」 (it read as if one of the two answers was wrong).
	var lines: Array[String] = []
	var view := Vector2(844, 390)
	var mission: Rect2 = LAYOUT.regions(view, true).mission
	for kind in PRESSURE.KINDS:
		for build in ["", "spec_prepare", "spec_escort", "spec_collect"]:
			var touch: String = RELAY.lesson_text(kind, build, "點右下陣形鈕換陣")
			var keys: String = RELAY.lesson_text(kind, build, "按 Q 或點左下陣形鈕換陣")
			lines.append(touch)
			lines.append(keys)
			check(not touch.contains("選錯") and touch.ends_with("，點右下陣形鈕換陣"), "%s/%s lesson ends with the switch: %s" % [kind, build, touch])
			check(FONT.get_string_size(touch, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= mission.size.x - 34.0, "phone lesson fits the top bar at 12 px: " + touch)
	check(RELAY.button_side(Vector2(780, 300), Vector2(844, 390)) == "右下" and RELAY.button_side(Vector2(60, 560), Vector2(1280, 720)) == "左下", "the switch words follow the button's corner")
	# Plain replacements for the reviewed jargon.
	gm.last_combo_milestone_count = 100
	gm.combo_fire_rate_timer = 0.0
	var combo: String = gm.combo_status_text()
	check(combo == "加速已拿滿・連斬斷了再重算", "combo box says the speed-ups are used up: " + combo)
	gm.last_combo_milestone_count = 0
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	check(result.catch_up_line({"catch_up_peak": 1.84, "catch_up_damage": 2310.4}) == "隊員傷害加成最高 ×1.8・多打 2310 HP", "result names the members' damage bonus")
	meta.reset_progress()
	check(meta.starting_choice_progress_text() == "再打完 4 局送 1 次免費解鎖", "free unlock progress in runs left: " + meta.starting_choice_progress_text())
	var strings: Array[String] = lines.duplicate()
	strings.append_array([combo, "要出招了・躲出紅框", "躲避後・等待下一輪", "隊員傷害加成最高 ×1.8・多打 2310 HP", "｜隊員傷害 ×1.2", "已打完 4 局・免費解鎖 1 次可用", "免費解鎖已用完", "再打 4 局送免費・第4張契約差60 殘響", "免費 1 次可用", "免費已用完", "第 4 張契約", "第4張契約", "第 1 道・封隙上 0 人・需 3", "0 人・站滿 6 秒", "3 人・再站 4 秒", "3 人・攻勢後計時", "1 人・要換陣", "攻勢間隙・隊長走進封隙中心，站滿 6 秒", "攻勢間隙・隊員還差 2 人站好・站滿 9 秒", "攻勢間隙・封隙中・再站 4 秒", "封隙中・再站 4 秒・快封", "回到封隙・再站 4 秒・慢封", "封隙 12 秒後開啟", "封隙 1/3｜第 2 道 22 秒後開啟・加成 5 秒", "第 1 道・完成", "不回血・反擊增傷 +20%・剩 9 秒", "三陣封隙完成！全隊回血；", "陣形正確・封隙照算・走位躲開落點", "陣形正確・站進封隙累積進度", "已換圓陣・站進封隙重新累積", "需圓陣才能封隙・點陣形鈕", "無人中招・圓陣不能封隙", "錯陣反噬・進度歸零・已換圓陣，重新站進封隙", "一局內完成兩道封隙。", "三陣封隙：已完成（首取 +4 殘響）", "未完成", "緊急回血", "替代陣形實際封隙 7.0 秒", "圓陣實際封正面封隙 7.0 秒", "散兵實際封包抄封隙 6.0 秒", "下次：三道已封，趁封隙後的反擊增傷集火守門者", "封隙：快封 3・慢封 0", "移速 100%→88%；圓陣封正面封隙 6→7 秒", "6秒 不回", "攻勢間隙讓隊長站上封隙中心、兩名隊友排在身邊，站滿 6 秒完成封隙；錯陣會扣血、進度歸零。三道封隙分段開啟，最後一道最快 90 秒完成。", "錯陣會扣血，對陣封隙回血 8 點並加強反擊 5 秒。"])
	var missing := ""
	for text in strings:
		for character in text:
			if character.unicode_at(0) > 127 and not FONT.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
	check(missing == "", "new strings are covered by the CJK subset (missing: %s)" % missing)
	evidence["lesson_lines"] = lines

# ---------------------------------------------------------------- arena

func _open_arena(size: Vector2i, phone: bool, stage: String, seed: int) -> Dictionary:
	gm.selected_stage_id = stage
	gm.run_mode = "campaign"
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = seed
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
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "squad": gm.squad_manager}

func _close_arena(ctx: Dictionary) -> void:
	gm.game_running = false
	(ctx.arena as Node).queue_free()
	(ctx.view as Node).queue_free()
	await process_frame
	TUNING.set_device_hints_override_for_tests({})

func _step(ctx: Dictionary) -> void:
	await process_frame
	if gm.waiting_for_shop:
		ctx.arena.get_node("RiftShopScreen").skip_button.pressed.emit()
	if paused:
		gm.system_pause_owners.clear()
		paused = false

# Keeps the count run about counting: every enemy (seal guards too) is moved
# far away each frame, so no fight moves or kills the squad.
func _clear_enemies() -> void:
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") != false:
			(enemy as Node2D).global_position = gm.player.global_position + Vector2(2600, 2600)

func _place_squad(ctx: Dictionary, captain_at: Vector2) -> void:
	var squad: Node = ctx.squad
	gm.player.global_position = captain_at
	for member in squad.get_members():
		if member != gm.player and member.is_alive:
			member.global_position = squad.get_formation_world_position(member.formation_index)

# Members in their formation spots wherever the captain is: R51's 到位.
func _old_count(squad: Node) -> int:
	var count := 0
	for member in squad.get_members():
		if member != gm.player and member.is_alive and member.global_position.distance_to(squad.get_formation_world_position(member.formation_index)) <= RELAY.FOLLOWER_TOLERANCE:
			count += 1
	return count

func _bar(ctx: Dictionary) -> String:
	return str(ctx.hud.tactical_hint.text) if ctx.hud.tactical_hint.visible else ""

func _shown_count_matches(ctx: Dictionary, phone: bool) -> bool:
	var relay: Node = ctx.relay
	var expected := "封隙上 %d 人・需 3" % relay.on_seal
	# The desktop marker steps aside while a verdict or the seal banner is
	# shown (R10); only a marker on screen has to match.
	var shown := _bar(ctx) if phone else (str(relay.marker_label.text) if relay.marker_label.visible else expected)
	return shown.contains(expected) and str(relay.seal_plate_text()).begins_with("%d 人" % relay.on_seal)

func _count_run(size: Vector2i, phone: bool) -> Dictionary:
	var label := "phone" if phone else "desktop"
	meta.reset_progress()
	meta.seal_lesson_seen = true
	var ctx := await _open_arena(size, phone, "moon", 52011)
	var relay: Node = ctx.relay
	var squad: Node = ctx.squad
	var hud: Node = ctx.hud
	ctx.arena.get_node("EnemySpawner").set_process(false)
	var row := {"view": [size.x, size.y]}
	# The squad walks off: far from the seal, members in formation around the captain.
	gm.elapsed_time = relay.OPEN_TIMES[0] - 1.0
	var away: Vector2 = relay.anchor + Vector2(-520, 120)
	var guards_at := -1.0
	# Four seconds: past the open time and the first strike.
	for i in 240:
		_place_squad(ctx, away)
		_clear_enemies()
		await _step(ctx)
		if guards_at < 0.0 and not relay.pressure.enemies.is_empty():
			guards_at = gm.elapsed_time
	_place_squad(ctx, away)
	await _step(ctx)
	hud._update_tactical_hint()
	row["away"] = {"on_seal": relay.on_seal, "old_count": _old_count(squad), "bar": _bar(ctx), "marker": str(relay.marker_text()), "plate": str(relay.seal_plate_text())}
	check(relay.is_open(), "%s seal is open" % label)
	check(relay.on_seal == 0 and relay.settled == 0, "%s whole squad away from the seal counts 0 (on_seal %d)" % [label, relay.on_seal])
	check(_old_count(squad) >= 2, "%s the R51 count would have said %d people far from the seal" % [label, _old_count(squad)])
	check(str(relay.marker_text()) == "第 1 道・封隙上 0 人・需 3", "%s marker reads 0 away from the seal: %s" % [label, relay.marker_text()])
	if phone:
		check(_bar(ctx).contains("封隙上 0 人・需 3"), "%s top bar reads 0 away from the seal: %s" % [label, _bar(ctx)])
	check(_shown_count_matches(ctx, phone), "%s bar/marker and ground plate show the same 0" % label)
	# R51 timing is kept when the lesson was already seen: guards at open time,
	# strike WARNING later, no lesson shield.
	var strike := -1.0
	for event in relay.pressure.events:
		if str(event.phase) == "active":
			strike = float(event.time)
			break
	row["seen_lesson_guards_at"] = snappedf(guards_at, 0.01)
	row["seen_lesson_first_strike_at"] = snappedf(strike, 0.01)
	check(absf(guards_at - relay.OPEN_TIMES[0]) <= 0.05, "%s seen-lesson save: guards still arrive at open time (%.2f)" % [label, guards_at])
	check(absf(strike - (relay.OPEN_TIMES[0] + PRESSURE.WARNING)) <= 0.05, "%s seen-lesson save: strike still at open + warning (%.2f)" % [label, strike])
	check(not relay.lesson_shield_active() and absf(relay.pressure.warning_seconds - PRESSURE.WARNING) < 0.01, "%s seen-lesson save: no lesson shield, normal warning" % label)
	# The captain alone on the seal: 1 person, no progress.
	var fast: String = str(CATALOG.PRIMARY[relay.pressure.kind])
	squad.formation_cooldown = 0.0
	squad.set_formation(fast, true)
	for i in 30:
		gm.player.global_position = relay.anchor
		for member in squad.get_members():
			if member != gm.player and member.is_alive:
				member.global_position = relay.anchor + Vector2(0, 420)
		_clear_enemies()
		await _step(ctx)
	hud._update_tactical_hint()
	row["captain_only"] = {"on_seal": relay.on_seal, "bar": _bar(ctx), "marker": str(relay.marker_text()), "plate": str(relay.seal_plate_text()), "hold": relay.hold}
	check(relay.on_seal == 1 and relay.captain_on and relay.hold == 0.0, "%s captain alone on the seal counts 1 and does not fill it" % label)
	check(_shown_count_matches(ctx, phone), "%s captain alone: shown counts match (%s)" % [label, relay.seal_plate_text()])
	# Captain and members on: count, then 封隙 x/3 steps within a fixed time.
	var entered := -1.0
	var stepped := -1.0
	var mismatches := 0
	var counting_frames := 0
	var plate_seconds := false
	var bar_seconds := false
	var plate_drawn := false
	var samples: Array = []
	var limit: float = gm.elapsed_time + 20.0
	while gm.elapsed_time < limit and relay.step == 0:
		_place_squad(ctx, relay.anchor)
		_clear_enemies()
		await _step(ctx)
		hud._update_tactical_hint()
		if relay.step > 0:
			stepped = gm.elapsed_time
			break
		if entered < 0.0 and relay.seal_counting():
			entered = gm.elapsed_time
		if relay.seal_counting():
			counting_frames += 1
			plate_drawn = plate_drawn or relay.seal_plate_bounds.has_area()
			if not _shown_count_matches(ctx, phone):
				mismatches += 1
			if relay.hold > 0.0 and relay.pressure.phase == "recovery":
				plate_seconds = plate_seconds or str(relay.seal_plate_text()).contains("再站")
				bar_seconds = bar_seconds or _bar(ctx).contains("再站")
			if samples.size() < 4 and counting_frames % 90 == 1:
				samples.append({"t": snappedf(gm.elapsed_time, 0.01), "phase": relay.pressure.phase, "on_seal": relay.on_seal, "bar": _bar(ctx), "marker": str(relay.marker_text()), "plate": str(relay.seal_plate_text()), "hold": snappedf(relay.hold, 0.01)})
	var bound: float = CATALOG.seal_seconds(gm.active_starting_node, relay.pressure.kind if relay.step == 0 else str(relay.history[0].pressure), fast) + 2.0 * (PRESSURE.WARNING + PRESSURE.ACTIVE)
	row["on_seal"] = {"entered_at": snappedf(entered, 0.01), "stepped_at": snappedf(stepped, 0.01), "seconds": snappedf(stepped - entered, 0.01), "bound": bound, "samples": samples, "count_mismatch_frames": mismatches, "counting_frames": counting_frames}
	check(entered >= 0.0, "%s captain and two members counted on the seal" % label)
	check(stepped > 0.0 and stepped - entered <= bound + 0.1, "%s 封隙 1/3 within %.1f s of standing on it (%.2f s)" % [label, bound, stepped - entered])
	check(mismatches == 0, "%s bar/marker and plate always show the live count (%d mismatched frames)" % [label, mismatches])
	check(plate_seconds and bar_seconds, "%s the plate and the bar count the standing seconds down" % label)
	check(plate_drawn, "%s the count plate is drawn beside the seal" % label)
	await _step(ctx)
	hud._update_tactical_hint()
	check(str(hud.tactical_hint.text).contains("封隙 1/3"), "%s top bar shows 封隙 1/3" % label)
	# The next seal: everyone away again reads 0.
	for i in 20:
		_place_squad(ctx, relay.anchor + Vector2(600, 260))
		await _step(ctx)
	check(relay.on_seal == 0 and str(relay.marker_text()).contains("封隙上 0 人"), "%s second seal: away reads 0" % label)
	await _close_arena(ctx)
	return row

# ---------------------------------------------------------------- lesson

func _lesson_run(size: Vector2i, phone: bool) -> Dictionary:
	var label := "phone" if phone else "desktop"
	meta.reset_progress()
	var ctx := await _open_arena(size, phone, "tide", 51008)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	var squad: Node = ctx.squad
	check(not meta.seal_lesson_seen, "%s starts from a new save" % label)
	var row := {"view": [size.x, size.y]}
	var started := -1.0
	var hp_start := -1.0
	var hp_min := INF
	var nearest := INF
	var crowded_frames := 0
	var bar_progress := true
	var bar_first: Array = []
	var pointer := {}
	var guards_at := -1.0
	var injected := 0
	var frames := 0
	var open_time: float = relay.OPEN_TIMES[0]
	while frames < 3000 and gm.elapsed_time < open_time + 12.0:
		await _step(ctx)
		frames += 1
		if gm.waiting_for_shop or paused or not gm.game_running:
			continue
		if not row.has("guards_at") and not relay.pressure.enemies.is_empty():
			row["guards_at"] = snappedf(gm.elapsed_time, 0.01)
			guards_at = gm.elapsed_time
		if relay.lesson_active():
			if started < 0.0:
				started = relay.lesson_started_at
				hp_start = float(gm.player.current_hp)
				# Crowd the captain on purpose: ten enemies right next to it.
				for enemy in get_nodes_in_group("enemies"):
					if injected >= 10:
						break
					if enemy is Node2D and enemy.get("is_active") != false:
						(enemy as Node2D).global_position = gm.player.global_position + Vector2(30, 0).rotated(injected * 0.6)
						injected += 1
				row["injected_enemies"] = injected
			hp_min = minf(hp_min, float(gm.player.current_hp))
			if gm.elapsed_time > started + 0.1:
				for enemy in get_nodes_in_group("enemies"):
					if not (enemy is Node2D) or not enemy.is_inside_tree() or enemy.get("is_active") == false:
						continue
					for centre in [gm.player.global_position, relay.anchor]:
						var d: float = (enemy as Node2D).global_position.distance_to(centre)
						nearest = minf(nearest, d)
						if d < RELAY.LESSON_CLEAR_RADIUS - 12.0:
							crowded_frames += 1
			var text := _bar(ctx)
			# R94.2：第二行的字變長（「站上去開始計時」），窄手機上會照「・｜」再折一行；
			# 封隙進度仍在任務列最後（第一行之後的最後一行結尾）。
			if not text.substr(text.find("\n") + 1).strip_edges().ends_with("封隙 %d/3" % relay.step):
				bar_progress = false
			if bar_first.size() < 2:
				bar_first.append(text)
			if pointer.is_empty() and gm.elapsed_time > started + 0.5:
				pointer = hud.lesson_pointer_probe()
	row["lesson_started_at"] = snappedf(started, 0.01)
	row["lesson_until"] = snappedf(relay.lesson_until, 0.01)
	row["captain_hp_at_start"] = hp_start
	row["captain_hp_min_in_lesson"] = hp_min
	row["nearest_enemy_in_lesson"] = snappedf(nearest, 0.1)
	row["bar_in_lesson"] = bar_first
	var strike := -1.0
	for event in relay.pressure.events:
		if str(event.phase) == "active":
			strike = float(event.time)
			break
	row["first_strike_at"] = snappedf(strike, 0.01)
	check(started >= 0.0, "%s lesson appeared" % label)
	check(hp_start > 0.0 and hp_min >= hp_start, "%s captain loses no HP during the lesson (%.0f → %.0f)" % [label, hp_start, hp_min])
	check(injected > 0, "%s enemies were pushed onto the captain to test the lesson" % label)
	check(crowded_frames == 0, "%s no enemy within %d px of the captain or seal during the lesson (nearest %.0f)" % [label, int(RELAY.LESSON_CLEAR_RADIUS), nearest])
	# The wave keeps its timing: guards at open, strike at open + WARNING, both
	# inside the lesson, where the guards stay out and the captain is not hurt.
	check(absf(guards_at - open_time) <= 0.05 and guards_at < relay.lesson_until, "%s seal guards arrive at open time, inside the lesson (%.2f)" % [label, guards_at])
	check(absf(strike - (open_time + PRESSURE.WARNING)) <= 0.05 and strike < relay.lesson_until, "%s first strike at open + warning, inside the lesson (%.2f)" % [label, strike])
	check(bar_progress, "%s 封隙 x/3 stays on the bar through the lesson" % label)
	var first_line: String = str(bar_first[0]).get_slice("\n", 0) if not bar_first.is_empty() else ""
	# R94.1：要換陣時白話寫「這道要換成X：點右下「陣形」」；這一波楔形本來就對，改說「陣形對了：走進發光的圈」，
	# 陣形鈕仍有脈動框（下面檢查）。
	var words := "點右下「陣形」" if phone else "按 Q 或點"
	check(first_line.contains(words) or (first_line.begins_with("陣形對了") and str(gm.squad_manager.get_formation_id()) == "wedge" and str(relay.pressure.kind) == "front"), "%s lesson names the formation button or says the held formation is right: %s" % [label, first_line])
	check(not first_line.contains("選錯"), "%s lesson no longer says 選錯扣血重來" % label)
	row["pointer"] = {"visible": pointer.get("visible", false)}
	check(bool(pointer.get("visible", false)) and (pointer.rect as Rect2).encloses(pointer.button as Rect2), "%s a frame pulses on the formation button during the lesson" % label)
	if phone:
		var view: Vector2 = TUNING.ui_layout_size(Vector2(size))
		var button: Rect2 = pointer.get("button", Rect2())
		check(button.get_center().x > view.x * 0.5 and button.get_center().y > view.y * 0.5, "%s the button really is bottom right (%s)" % [label, button])
	# After the lesson the shield is off and the frame is gone.
	check(not relay.lesson_shield_active(), "%s shield ends with the lesson" % label)
	check(not bool(hud.lesson_pointer_probe().visible), "%s the button frame hides after the lesson" % label)
	gm.player.invulnerability_timer = 0.0
	var hurt: bool = gm.player.take_damage(1.0, gm.player.global_position + Vector2(10, 0))
	check(hurt, "%s the captain can be hurt again after the lesson" % label)
	await _close_arena(ctx)
	return row
