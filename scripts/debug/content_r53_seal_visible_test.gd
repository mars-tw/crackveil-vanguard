extends SceneTree

# R53 A line: the seal's feedback is always readable, the battle centre carries less.
#   1. The 人數牌 lies on its own layer above every world mark (monsters, arrows,
#      red rings, halos, damage numbers): its layer's z is above every other
#      canvas item of the battlefield in a crowded frame, it never shares a
#      pixel with the HUD (joystick ring included) and it keeps off the
#      members' bodies. A crowd is pushed onto the seal and the plate and
#      damage numbers are spawned on them every few frames.
#   2. Floating words (damage numbers, seal verdicts, the lance stamp, hazard
#      verdicts, bond words) keep off the seal frame, the 人數牌, the 第N道
#      marker, the seal's edge pointer, the gear sockets and the joystick ring:
#      zero overlapping frames. They are opaque: full strength until the last
#      WORD_EXIT_SECONDS, on opaque plates.
#   3. Centre: members wear no head icon, the formation template is drawn
#      lighter, a boss or guard attacking over the squad turns see-through and
#      the captain gets a bright frame; hits on one target add to one number.
#   4. The red hurt arrow lies on the ground at the captain's feet.
#   5. First-seal lesson (new save): the top bar's second line says
#      「封隙上 N 人・還要站 N 秒」, the guard line never says 躲出紅框, and the
#      shield guard's slam ring stays LESSON_RING_GAP clear of the seal's rim.
# Run (isolated save):
#   CV_QA_PROFILE=content_r53_seal_visible <godot> --headless --fixed-fps 60 --path . --script res://scripts/debug/content_r53_seal_visible_test.gd
var RELAY: GDScript
var CLARITY: GDScript
var NUMBER: GDScript
var TUNING: GDScript
var IDENTITY: GDScript
var FONT: Font
const OUT := "res://docs/content/r53/a/seal-visible-test.json"

var checks := 0
var failures: Array[String] = []
var evidence := {}
var gm: Node
var meta: Node
var factory: Node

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
	factory = root.get_node("EntityFactory")
	if not str(meta.save_path).get_file().begins_with("qa_"):
		printerr("R53 seal visible test requires CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	RELAY = load("res://scripts/services/formation_relay.gd")
	CLARITY = load("res://scripts/vfx/combat_clarity.gd")
	NUMBER = load("res://scripts/vfx/damage_number.gd")
	TUNING = load("res://scripts/services/mobile_tuning.gd")
	IDENTITY = load("res://scripts/arena/r4_battle_identity.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	_unit_checks()
	evidence["lesson_phone"] = await _lesson_run(Vector2i(844, 390), true)
	evidence["crowd_phone"] = await _crowd_run(Vector2i(844, 390), true, "moon", 53101)
	evidence["crowd_phone3"] = await _crowd_run(Vector2i(2532, 1170), true, "tide", 53102)
	evidence["crowd_desktop"] = await _crowd_run(Vector2i(1280, 720), false, "moon", 53103)
	evidence["forge_phone"] = await _forge_run(Vector2i(844, 390))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "status": "PASS" if failures.is_empty() else "FAIL", "checks": checks, "failures": failures, "evidence": evidence}, "\t") + "\n")
		file.close()
	print("CONTENT_R53_SEAL_VISIBLE status=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- units

func _unit_checks() -> void:
	# Opaque words: full strength until the last WORD_EXIT_SECONDS.
	check(is_equal_approx(CLARITY.word_alpha(1.0), 1.0) and is_equal_approx(CLARITY.word_alpha(CLARITY.WORD_EXIT_SECONDS), 1.0) and CLARITY.word_alpha(0.0) == 0.0 and CLARITY.WORD_EXIT_SECONDS <= 0.15, "floating words hold full strength until their last 0.15 s")
	check(is_equal_approx(NUMBER.BACKING_ALPHA_SMALL, 1.0) and is_equal_approx(NUMBER.BACKING_ALPHA_LARGE, 1.0), "damage number plates are opaque")
	# A damage number's life: alpha 1 through 0.5 s of a 0.62 s life.
	var number: Node2D = (load("res://scenes/vfx/DamageNumber.tscn") as PackedScene).instantiate()
	root.add_child(number)
	number.lifetime = 0.62
	var alphas: Array = []
	for age in [0.0, 0.2, 0.4, 0.49]:
		number.age = age
		number._update_alpha()
		alphas.append(snappedf(number.applied_alpha, 0.01))
	check(alphas.min() >= 0.999, "a damage number stays opaque until its exit: %s" % str(alphas))
	# While a wave is up plain numbers on enemies stand down; crits and the squad's damage stay.
	NUMBER.focus_dim = true
	number.prefix = ""
	number.has_numeric_value = true
	number.priority = false
	var plain_hidden: bool = number.focus_hidden()
	number.prefix = "爆擊 "
	var crit_kept: bool = not number.focus_hidden()
	number.prefix = ""
	number.priority = true
	var squad_kept: bool = not number.focus_hidden()
	NUMBER.focus_dim = false
	check(plain_hidden and crit_kept and squad_kept, "during a wave plain numbers hide (not dim); crits and the squad's own damage stay")
	number.free()
	# The lesson keeps the shield guard's slam ring off the seal's rim.
	check(RELAY.lesson_clear_radius(null, true) == RELAY.LESSON_CLEAR_RADIUS, "ordinary enemies keep the R52 lesson radius")
	var guard_script := GDScript.new()
	guard_script.source_code = "extends Node\nvar special_skill := \"shield_slam\"\n"
	guard_script.reload()
	var guard := Node.new()
	guard.set_script(guard_script)
	var from_seal: float = RELAY.lesson_clear_radius(guard, true)
	check(from_seal >= RELAY.SLAM_RING + RELAY.CAPTAIN_RADIUS + 9.0 + 40.0, "a shield guard's slam ring stays 40 px off the seal's rim (%.0f)" % from_seal)
	guard.free()
	# New player strings are in the CJK subset.
	var strings: Array[String] = ["封隙上 0 人・還要站 6 秒", "重盾正面推進・預警 2.0 秒｜封隙上 3 人・還要站 4 秒｜封隙 0/3", "封隙上 1 人・還要站 9 秒｜封隙 0/3", load("res://scripts/ui/combat_readout.gd").LESSON_GUARD_DETAIL]
	var missing := ""
	for text in strings:
		for character in text:
			if character.unicode_at(0) > 127 and not FONT.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
	check(missing == "", "new strings are covered by the CJK subset (missing: %s)" % missing)
	evidence["strings"] = strings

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
	return {"view": view, "arena": arena, "hud": arena.get_node("HUD"), "relay": gm.tactical_director.relay, "squad": gm.squad_manager, "identity": arena.get_node("BattleIdentity")}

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

func _place_squad(ctx: Dictionary, captain_at: Vector2) -> void:
	var squad: Node = ctx.squad
	gm.player.global_position = captain_at
	for member in squad.get_members():
		if member != gm.player and member.is_alive:
			member.global_position = squad.get_formation_world_position(member.formation_index)

func _bar(ctx: Dictionary) -> String:
	return str(ctx.hud.tactical_hint.text) if ctx.hud.tactical_hint.visible else ""

# The highest z of any canvas item on the battlefield other than the plate
# layer (the HUD CanvasLayer is excluded: it draws above the world anyway).
func _world_top_z(ctx: Dictionary) -> Dictionary:
	var top := -4096
	var top_name := ""
	var plate: Node = ctx.relay.plate_layer
	var stack: Array[Node] = [ctx.arena]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is CanvasLayer or node == plate:
			continue
		if node is CanvasItem and (node as CanvasItem).is_visible_in_tree():
			var z: int = CLARITY.absolute_z(node as CanvasItem)
			if z > top:
				top = z
				top_name = "%s (%s)" % [node.name, CLARITY._source_name(node)]
		for child in node.get_children():
			stack.append(child)
	return {"z": top, "name": top_name}

func _screen_to_world(ctx: Dictionary, screen: Vector2) -> Vector2:
	return (ctx.view as SubViewport).get_canvas_transform().affine_inverse() * screen

func _any_enemy_id() -> int:
	for enemy in get_nodes_in_group("enemies"):
		if enemy.get("is_active") == true:
			return enemy.get_instance_id()
	return 1

# Damage numbers spawned on the marks the words must keep off.
func _spawn_on_marks(ctx: Dictionary, frame: int) -> int:
	var relay: Node = ctx.relay
	var spawned := 0
	var targets: Array[Vector2] = [relay.anchor]
	if relay.seal_plate_bounds.has_area():
		targets.append(_screen_to_world(ctx, relay.seal_plate_bounds.get_center()))
	for row in CLARITY.keep_clear_rows(relay):
		targets.append(_screen_to_world(ctx, (row.rect as Rect2).get_center()))
	for i in range(targets.size()):
		var crit := (frame + i) % 3 == 0
		var node = factory.spawn_damage_number(37 + i, targets[i] + Vector2(float((frame * 7 + i * 13) % 21 - 10), 0), Color("ffd57a") if crit else Color("8ea4b0"), 22 if crit else 13, "爆擊 " if crit else "", false, _any_enemy_id() + i + 1)
		if node != null:
			spawned += 1
	return spawned

func _crowd_onto_seal(ctx: Dictionary, frame: int) -> void:
	var relay: Node = ctx.relay
	var spots: Array[Vector2] = [relay.anchor]
	if relay.seal_plate_bounds.has_area():
		spots.append(_screen_to_world(ctx, relay.seal_plate_bounds.get_center()))
	var moved := 0
	for enemy in get_nodes_in_group("enemies"):
		if moved >= 12:
			break
		if enemy is Node2D and enemy.get("is_active") == true:
			(enemy as Node2D).global_position = spots[moved % spots.size()] + Vector2(18, 0).rotated(float(moved + frame) * 0.9)
			moved += 1

# One frame of the visibility probe, folded into the run's tallies.
func _tally(ctx: Dictionary, row: Dictionary) -> void:
	var relay: Node = ctx.relay
	var probe: Dictionary = relay.visibility_probe()
	if probe.is_empty():
		return
	if (probe.plate as Array).size() == 4:
		row.plate_frames += 1
		if float(probe.plate_hud_px) > 0.0:
			row.plate_hud_frames += 1
		if float(probe.plate_body_px) > 0.0:
			row.plate_body_frames += 1
		if bool(probe.plate_link):
			row.plate_link_frames += 1
	for overlap in probe.word_mark_overlaps:
		row.word_mark_frames += 1
		if (row.word_mark_samples as Array).size() < 6:
			row.word_mark_samples.append(overlap)
		break
	row.words_seen += (probe.words as Array).size()

func _new_row(size: Vector2i) -> Dictionary:
	return {"view": [size.x, size.y], "frames": 0, "plate_frames": 0, "plate_hud_frames": 0, "plate_body_frames": 0, "plate_link_frames": 0, "word_mark_frames": 0, "word_mark_samples": [], "words_seen": 0, "numbers_spawned": 0, "top_z": {}, "plate_z": 0}

func _plate_checks(label: String, row: Dictionary, ctx: Dictionary) -> void:
	var relay: Node = ctx.relay
	row["plate_z"] = CLARITY.absolute_z(relay.plate_layer)
	check(int(row.plate_frames) > 60, "%s the 人數牌 was drawn (%d frames)" % [label, int(row.plate_frames)])
	check(int(row.plate_z) > int(row.top_z.get("z", 0)), "%s the 人數牌 draws above every battlefield item (plate z %d, highest other %s)" % [label, int(row.plate_z), str(row.top_z)])
	check(int(row.plate_hud_frames) == 0, "%s the 人數牌 never shares a pixel with the HUD (%d frames)" % [label, int(row.plate_hud_frames)])
	check(float(row.plate_body_frames) <= float(row.plate_frames) * 0.02, "%s the 人數牌 keeps off the members' bodies (%d of %d frames on a body)" % [label, int(row.plate_body_frames), int(row.plate_frames)])
	check(int(row.word_mark_frames) == 0, "%s floating words never overlap the seal frame, 人數牌, marker, pointer, sockets or joystick (%d frames: %s)" % [label, int(row.word_mark_frames), str(row.word_mark_samples)])

# ---------------------------------------------------------------- lesson

func _lesson_run(size: Vector2i, phone: bool) -> Dictionary:
	var label := "lesson %dx%d" % [size.x, size.y]
	meta.reset_progress()
	var ctx := await _open_arena(size, phone, "tide", 51008)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	var readout: Node = hud.root.find_child("CombatReadout", true, false)
	var row := _new_row(size)
	var lesson_frames := 0
	var line_ok := 0
	var lines: Array = []
	var dodge_lines := 0
	var guard_lines: Array = []
	var nearest_guard := INF
	var guard_checked := 0
	var guard_wrong := 0
	var ring_need: float = RELAY.SLAM_RING + RELAY.CAPTAIN_RADIUS + 9.0 + RELAY.LESSON_RING_GAP
	var placed := false
	var open_time: float = relay.OPEN_TIMES[0]
	var frames := 0
	while frames < 3000 and gm.elapsed_time < open_time + 9.0:
		await _step(ctx)
		frames += 1
		if gm.waiting_for_shop or paused or not gm.game_running:
			continue
		row.frames += 1
		if relay.lesson_active():
			if not placed:
				# the captain and the squad step onto the seal as the lesson starts
				_place_squad(ctx, relay.anchor)
				placed = true
			lesson_frames += 1
			var text := _bar(ctx)
			var second := text.get_slice("\n", 1)
			# the count and the seconds, after the live wave status while it is
			# warned or active (the countdown stays on the bar, R21/R51)
			# R94.2：任務列的攻勢狀態改白話名稱（PLAIN_NAMES：正面衝撞／左右夾擊／遠處砲擊），原本的名稱也算。
			var plain_names: Dictionary = relay.pressure.get("PLAIN_NAMES") if relay.pressure.get("PLAIN_NAMES") != null else {}
			var status_ok: bool = not (relay.pressure.started and relay.pressure.phase in ["warning", "active"]) or second.begins_with(str(relay.pressure.NAMES[relay.pressure.kind]) + "・") or second.begins_with(str(plain_names.get(relay.pressure.kind, "?")) + "・")
			# R94.2：手機橫拿的任務列也照「，・｜」換行（原本交給引擎照字切，會切出「需／3」），第二行放不下時會折到第三行；
			# 人數、秒數、封隙進度仍然都在第一行之後（進度在最後）。
			var rest := text.substr(text.find("\n") + 1).strip_edges()
			if status_ok and (second.contains("封隙上 %d 人・還要站 " % relay.on_seal) or (rest.contains("封隙上 %d 人" % relay.on_seal) and rest.contains("還要站 "))) and rest.ends_with("封隙 %d/3" % relay.step):
				line_ok += 1
			if lines.size() < 3 and not lines.has(second):
				lines.append(second)
			if readout != null and readout.visible and readout.detail != null and readout.detail.visible:
				var detail := str(readout.detail.text)
				if detail.contains("躲出紅框"):
					dodge_lines += 1
				if guard_lines.size() < 3 and not guard_lines.has(detail):
					guard_lines.append(detail)
			if gm.elapsed_time > relay.lesson_started_at + 0.1:
				for enemy in get_nodes_in_group("enemies"):
					if enemy is Node2D and enemy.get("is_active") == true and str(enemy.get("special_skill")) == "shield_slam":
						nearest_guard = minf(nearest_guard, (enemy as Node2D).global_position.distance_to(relay.anchor))
						# what the guard panel says for this guard now
						if readout != null:
							guard_checked += 1
							if str(readout._guard_detail(enemy)) != str(readout.LESSON_GUARD_DETAIL):
								guard_wrong += 1
			_tally(ctx, row)
	row["lesson_frames"] = lesson_frames
	row["bar_lines"] = lines
	row["guard_lines"] = guard_lines
	row["nearest_shield_guard"] = snappedf(nearest_guard, 0.1)
	row["ring_need"] = ring_need
	row["top_z"] = _world_top_z(ctx)
	check(lesson_frames > 200, "%s lesson ran (%d frames)" % [label, lesson_frames])
	check(line_ok >= int(lesson_frames * 0.95), "%s the bar's second line reads 封隙上 N 人・還要站 N 秒｜封隙 x/3 (%d of %d frames: %s)" % [label, line_ok, lesson_frames, str(lines)])
	row["guard_detail_checked"] = guard_checked
	check(dodge_lines == 0 and guard_checked > 100 and guard_wrong == 0, "%s the guard line never says 躲出紅框 during the lesson; it says %s (%d of %d frames otherwise; shown: %s)" % [label, str(load("res://scripts/ui/combat_readout.gd").LESSON_GUARD_DETAIL), guard_wrong, guard_checked, str(guard_lines)])
	check(nearest_guard >= ring_need - 12.0, "%s the shield guard's slam ring stays off the seal's rim (nearest %.0f, need %.0f)" % [label, nearest_guard, ring_need])
	_plate_checks(label, row, ctx)
	await _close_arena(ctx)
	return row

# ---------------------------------------------------------------- crowd

func _crowd_run(size: Vector2i, phone: bool, stage: String, seed: int) -> Dictionary:
	var label := "crowd %s %dx%d" % [stage, size.x, size.y]
	meta.reset_progress()
	meta.seal_lesson_seen = true
	var ctx := await _open_arena(size, phone, stage, seed)
	var relay: Node = ctx.relay
	var hud: Node = ctx.hud
	var identity: Node = ctx.identity
	var row := _new_row(size)
	var open_time: float = relay.OPEN_TIMES[0]
	var frames := 0
	var icon_frames := 0
	var template_max := 0.0
	var attack_frames := 0
	var see_through_frames := 0
	var guard_faded := false
	var restored := true
	var top := {"z": -4096, "name": ""}
	while frames < 3000 and gm.elapsed_time < open_time + 8.0:
		await _step(ctx)
		frames += 1
		if gm.waiting_for_shop or paused or not gm.game_running:
			continue
		if gm.elapsed_time < open_time - 0.5:
			continue
		row.frames += 1
		# the frame as it was drawn first, then the crowd and the numbers for the next one
		_tally(ctx, row)
		if row.frames == 1:
			_place_squad(ctx, relay.anchor)
		_crowd_onto_seal(ctx, frames)
		# the wave's guards stand on the squad while they wind up
		if relay.pressure.started and relay.pressure.phase in ["warning", "active"]:
			for ref in relay.pressure.enemies:
				var guard = ref.get_ref()
				if guard is Node2D and guard.get("is_active") == true:
					(guard as Node2D).global_position = gm.player.global_position + Vector2(36, -10)
		if frames % 3 == 0:
			row.numbers_spawned += _spawn_on_marks(ctx, frames)
		if frames % 30 == 0:
			var now := _world_top_z(ctx)
			if int(now.z) > int(top.z):
				top = now
		var probe: Dictionary = identity.probe()
		if int(probe.ally_head_icons) > 0:
			icon_frames += 1
		var template = ctx.squad.get("ground_template")
		if template is CanvasItem:
			template_max = maxf(template_max, (template as CanvasItem).modulate.a)
		if bool(probe.boss_attacking):
			attack_frames += 1
			if int(probe.see_through) > 0:
				see_through_frames += 1
				for ref in relay.pressure.enemies:
					var guard = ref.get_ref()
					if guard != null and guard.get("animated_sprite") is CanvasItem and (guard.animated_sprite as CanvasItem).self_modulate.a < 0.5:
						guard_faded = true
	# After the wave: nothing stays see-through once the guards walk off.
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D:
			(enemy as Node2D).global_position = gm.player.global_position + Vector2(2400, 2400)
	relay.pressure.phase = "recovery"
	for i in 3:
		await _step(ctx)
	for enemy in get_nodes_in_group("enemies"):
		var art = enemy.get("animated_sprite")
		if art is CanvasItem and (art as CanvasItem).self_modulate.a < 0.99:
			restored = false
	row["top_z"] = top
	row["ally_icon_frames"] = icon_frames
	row["template_alpha_max"] = snappedf(template_max, 0.01)
	row["boss_attack_frames"] = attack_frames
	row["see_through_frames"] = see_through_frames
	_plate_checks(label, row, ctx)
	check(int(row.numbers_spawned) > 100, "%s damage numbers were spawned on the marks (%d)" % [label, int(row.numbers_spawned)])
	check(icon_frames == 0 and identity.ally_markers > 0, "%s members wear no head icon (%d frames with one)" % [label, icon_frames])
	check(template_max > 0.0 and template_max <= IDENTITY.TEMPLATE_ALPHA + 0.001, "%s the formation template is drawn lighter (alpha %.2f)" % [label, template_max])
	check(attack_frames > 30 and see_through_frames > 10 and guard_faded, "%s a guard winding up over the squad turns see-through (%d of %d frames)" % [label, see_through_frames, attack_frames])
	check(restored, "%s monsters are opaque again once the attack is over" % label)
	if size.x == 844:
		# the numbers spawned on the marks run out first (cap free again)
		for i in 60:
			await _step(ctx)
		await _merge_and_hurt(ctx, row)
	await _close_arena(ctx)
	return row

func _merge_and_hurt(ctx: Dictionary, row: Dictionary) -> void:
	var target: Node2D = null
	for enemy in get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_active") == true:
			target = enemy
			break
	if target == null:
		check(false, "an enemy to hit for the merge check")
		return
	# a source no real hit uses, far from every other number (no radius merge)
	var token := RefCounted.new()
	var source := token.get_instance_id()
	var at: Vector2 = gm.player.global_position + Vector2(3200, 3200)
	# (priority: the phone's readable budget of six numbers is often full in a fight)
	var first: Node = factory.spawn_damage_number(10, at + Vector2(-30, -20), Color("8ea4b0"), 13, "", true, source)
	var same := true
	for i in range(4):
		var next: Node = factory.spawn_damage_number(10, at + Vector2(25 * i, 10), Color("8ea4b0"), 13, "", false, source)
		same = same and next == first
	var crit: Node = factory.spawn_damage_number(10, at, Color("ffd57a"), 22, "爆擊 ", false, source)
	row["merge"] = {"same_node": same and crit == first, "total": first.numeric_total if is_instance_valid(first) else -1.0, "text": str(first.text_value) if is_instance_valid(first) else ""}
	check(same and crit == first and is_equal_approx(float(first.numeric_total), 60.0) and str(first.text_value) == "爆擊 60", "hits on one target add to one number, a crit promotes it: %s" % str(row.merge))
	# The red hurt arrow at the captain's feet, under the bodies.
	ctx.hud.show_captain_hurt(Vector2.LEFT, 0.9)
	await _step(ctx)
	var hurt: Dictionary = ctx.hud.captain_hurt_probe()
	var marker: Node2D = ctx.hud.captain_hurt_marker
	var feet: Vector2 = gm.player.global_position + Vector2(0, 14)
	row["hurt"] = {"probe": hurt, "from_feet": snappedf(marker.global_position.distance_to(feet), 0.1) if is_instance_valid(marker) else -1.0}
	check(bool(hurt.get("visible", false)) and bool(hurt.get("on_captain", false)) and int(hurt.get("z", 99)) < CLARITY.UNIT_Z and float(row.hurt.from_feet) <= 60.0, "the hurt arrow lies at the captain's feet under the bodies: %s" % str(row.hurt))

# ---------------------------------------------------------------- forge

func _forge_run(size: Vector2i) -> Dictionary:
	var label := "forge %dx%d" % [size.x, size.y]
	meta.reset_progress()
	meta.seal_lesson_seen = true
	var ctx := await _open_arena(size, true, "forge", 53104)
	var row := _new_row(size)
	var frames := 0
	var socket_frames := 0
	for i in range(30):
		await _step(ctx)
	# a gear core dropped by a stand-in elite 300 px from the captain (as the
	# R52 forge sweep does); the stage's own elites drop theirs later
	var parent: Node = ctx.arena.get_node_or_null("Runtime")
	if parent == null:
		parent = ctx.arena
	var elite := Node2D.new()
	parent.add_child(elite)
	elite.global_position = gm.player.global_position + Vector2(300, 0)
	load("res://scripts/vfx/forge_core.gd").spawn(parent, elite, gm.player)
	elite.queue_free()
	while frames < 1200 and socket_frames < 240:
		await _step(ctx)
		frames += 1
		if gm.waiting_for_shop or paused or not gm.game_running:
			continue
		var cores := get_nodes_in_group("forge_cores")
		var live: Node2D = null
		for core in cores:
			if core is Node2D and not bool(core.get("done")) and (core as Node2D).is_visible_in_tree():
				live = core
		if live == null:
			continue
		socket_frames += 1
		row.frames += 1
		_tally(ctx, row)
		# numbers spawned right on both sockets every other frame
		if frames % 2 == 0:
			for id in ["near", "far"]:
				if factory.spawn_damage_number(41, live.socket_global(id), Color("8ea4b0"), 13, "", false, _any_enemy_id() + (7 if id == "far" else 3)) != null:
					row.numbers_spawned += 1
	row["socket_frames"] = socket_frames
	check(socket_frames >= 120, "%s a gear core with its sockets was up (%d frames)" % [label, socket_frames])
	check(int(row.numbers_spawned) > 60, "%s numbers were spawned on the sockets (%d)" % [label, int(row.numbers_spawned)])
	check(int(row.word_mark_frames) == 0, "%s floating words never overlap a socket or the other marks (%d frames: %s)" % [label, int(row.word_mark_frames), str(row.word_mark_samples)])
	await _close_arena(ctx)
	return row
