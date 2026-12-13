extends SceneTree

## R94.2 P2：R95 青色月牙尾跡太長、太密（第三次體驗試玩手 019：同時三串；平 018）。
## 一串就是裂線發射器一次射出的扇形 12～20 發（42 度），每發畫一個月牙＋兩個殘影，月牙一個挨一個排成
## 200～300px 的長串；冷卻 0.34 秒，常有 2～4 串同時在飛。
## 只改畫法（projectile.gd 的 _draw_cel_blade_wave，射出的數量、方向、傷害、命中時間都不變）：
## 1. 殘影從兩個減成一個（尾巴減半）。
## 2. 只有扇形中間那一半畫成完整月牙，越往兩邊越淡越小（邊上 ≤ 0.15）：一串看起來的長度減半。
## 3. 飛過射程一半之後慢慢變淡（後段漸淡，到射程盡頭 ≤ 0.2）。
## 4. 同時畫成完整月牙的最多 24 發（兩串），其餘最多 0.35。
## 舊寫法（ded164b）：兩個殘影、每一發都是完整月牙、飛到盡頭都不變淡、沒有上限。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")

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
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	var script: GDScript = load("res://scripts/projectiles/projectile.gd")
	var constants: Dictionary = script.get_script_constant_map()
	evidence["constants"] = {"echoes": constants.get("BLADE_WAVE_ECHOES", 2), "cap": constants.get("BLADE_WAVE_CAP", -1), "fan_full": constants.get("BLADE_WAVE_FAN_FULL", 1.0)}
	check(int(constants.get("BLADE_WAVE_ECHOES", 2)) == 1, "the crescent keeps one motion echo instead of two (%s)" % str(constants.get("BLADE_WAVE_ECHOES", 2)))
	var has_strength := script.has_method("blade_wave_strength")
	check(has_strength, "the crescent strength follows fan position, range and the cap (blade_wave_strength)")
	if has_strength:
		var middle := float(script.blade_wave_strength(0.0, 0.1, false))
		var inner := float(script.blade_wave_strength(0.45, 0.1, false))
		var edge := float(script.blade_wave_strength(1.0, 0.1, false))
		var late := float(script.blade_wave_strength(0.0, 1.0, false))
		var mid_range := float(script.blade_wave_strength(0.0, 0.4, false))
		var lite := float(script.blade_wave_strength(0.0, 0.1, true))
		evidence["strength"] = {"middle": middle, "inner": inner, "edge": snappedf(edge, 0.001), "late": snappedf(late, 0.001), "mid_range": mid_range, "lite": lite}
		check(is_equal_approx(middle, 1.0) and is_equal_approx(inner, 1.0), "the middle half of the fan keeps the full crescent")
		check(edge <= 0.15, "the fan's edge fades to %.2f (≤ 0.15)" % edge)
		check(is_equal_approx(mid_range, 1.0) and late <= 0.2 + 0.0001, "the crescent fades over the second half of its range (%.2f at the end)" % late)
		check(lite <= 0.35, "shots over the cap draw faint (%.2f)" % lite)
	await _real_fan()
	meta.debug_use_save_path("", false)
	print("R94_2_BLADE_WAVE_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


# 真的開火：隊長的裂線發射器射三輪
func _real_fan() -> void:
	meta.debug_use_save_path("user://r94_2_blade_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_2_blade_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	TUNING.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone", "native_ui_size": Vector2(390, 844)})
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.tactical_launch = false
	gm.forced_run_seed = 94251
	var view := SubViewport.new()
	view.size = Vector2i(1280, 2770)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(4)
	arena.get_node("EnemySpawner").set_process(false)
	var weapon: Node = null
	for child in gm.player.find_children("*", "", true, false):
		if child.has_method("_fire_at") and child.has_method("get_weapon_id") and str(child.get_weapon_id()) == "riftline_emitter":
			weapon = child
			break
	check(weapon != null, "the captain carries the riftline emitter")
	if weapon == null:
		_close(view)
		return
	var target := Node2D.new()
	(gm.player as Node2D).get_parent().add_child(target)
	target.global_position = (gm.player as Node2D).global_position + Vector2(400, 0)
	for volley in range(3):
		weapon._fire_at(target)
	await _frames(1)
	var shots: Array = []
	for node in get_nodes_in_group("projectiles"):
		if node.get("is_active") == true and str(node.get("source_weapon_id")) == "riftline_emitter":
			shots.append(node)
	var ratios: Array = shots.map(func(p: Node) -> float: return snappedf(float(p.get("fan_ratio") if p.get("fan_ratio") != null else 0.0), 0.01))
	var full := 0
	var middle_of_first := 0
	var per_volley: int = shots.size() / 3 if shots.size() >= 3 else shots.size()
	for i in range(shots.size()):
		var p: Node = shots[i]
		var lite: bool = bool(p.get("blade_wave_lite")) if p.get("blade_wave_lite") != null else false
		if not lite:
			full += 1
		if absf(float(p.get("fan_ratio") if p.get("fan_ratio") != null else 0.0)) <= 0.5 + 0.0001:
			middle_of_first += 1
	evidence["fire"] = {"shots": shots.size(), "per_volley": per_volley, "fan_ratios_first_volley": ratios.slice(0, per_volley), "full_crescents": full, "middle_half_shots": middle_of_first}
	check(shots.size() >= 24, "three volleys put %d shots in the air (count unchanged)" % shots.size())
	var spread_ok: bool = not ratios.is_empty() and float(ratios.min()) <= -0.99 and float(ratios.max()) >= 0.99
	check(spread_ok, "each shot knows its place in the fan, edge to edge (%s)" % str(ratios.slice(0, per_volley)))
	check(shots.size() > 0 and float(middle_of_first) / float(shots.size()) <= 0.6, "only about half of each volley draws a full crescent (%d of %d)" % [middle_of_first, shots.size()])
	check(full <= 24, "at most 24 full crescents at once (%d of %d)" % [full, shots.size()])
	target.queue_free()
	_close(view)
	await _frames(2)


func _close(view: Node) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	view.queue_free()


func _finish() -> void:
	if failures.is_empty():
		print("R94_2_BLADE_WAVE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_2_BLADE_WAVE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
