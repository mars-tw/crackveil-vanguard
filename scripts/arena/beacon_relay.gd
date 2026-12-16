extends Node2D
## An optional route inside the campaign. Steering is the only input.
## Distances are world units. The pointer is clamped next to the leader.
const Stages := preload("res://scripts/services/stage_catalog.gd")
const PATHS := [
	[Vector2.RIGHT, Vector2.DOWN, Vector2(1,-1)],
	[Vector2.LEFT, Vector2.UP, Vector2(-1,1)],
	[Vector2(1,1), Vector2.LEFT, Vector2.UP]
]
const TEAL := Color("67f6da")
const GOLD := Color("ffe37d")
const DARK := Color("122239")
const RADIUS := 42.0
var route := -1
var step := 0
var picked := -1
var targets: Array[Vector2] = []
var leader_point := Vector2.ZERO
var elapsed := 0.0
var last_redraw := 0.0
var next_trial_check := 0.0
var started := false
var satisfied := false
var retry_at := 0.0

func _ready() -> void:
	z_index = 22
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(delta: float) -> void:
	if not GameManager.game_running or GameManager.is_game_over or GameManager.run_mode != "campaign" or not str(GameManager.special_mode).is_empty():
		visible = false
		return
	var leader := GameManager.player as Node2D if is_instance_valid(GameManager.player) else null
	if not is_instance_valid(leader) or leader.get("is_alive") == false:
		visible = false
		return
	elapsed += delta
	if satisfied:
		_check_trial()
		return
	if elapsed < 4.0:
		return
	visible = true
	var here := to_local(leader.global_position)
	if not started:
		begin(here, MetaProgress.next_beacon_route())
		var id := str(GameManager.selected_stage_id)
		if Stages.RELAY_TRIALS.has(id) and not MetaProgress.relay_trials.has(id):
			GameManager.show_toast("循箭頭移動 · "+Stages.trial_text(id,false))
		else:
			GameManager.show_toast("循金色箭頭移動，點亮三座星燈。途中選護盾或強攻。")
	leader_point = here
	if elapsed >= retry_at:
		for i in targets.size():
			if here.distance_squared_to(targets[i]) <= RADIUS * RADIUS:
				collect(i, leader)
				break
	if elapsed >= last_redraw + 0.04:
		last_redraw = elapsed
		queue_redraw()

func begin(origin: Vector2, route_id: int) -> void:
	route = clampi(route_id, 0, 2)
	step = 0
	started = true
	satisfied = false
	picked = -1
	_place(origin)

func _place(origin: Vector2) -> void:
	targets.clear()
	var direction: Vector2 = (PATHS[route][step] as Vector2).normalized()
	if step == 1:
		targets.append(origin + direction.rotated(-0.85) * 190.0)
		targets.append(origin + direction.rotated(0.85) * 190.0)
	else:
		targets.append(origin + direction * (165.0 if step == 0 else 255.0))
	queue_redraw()

func collect(index: int, leader: Node2D) -> void:
	if not started or satisfied or index < 0 or index >= targets.size() or not is_instance_valid(leader):
		return
	var here := to_local(leader.global_position)
	if here.distance_to(targets[index]) > RADIUS:
		return
	if step == 0:
		GameManager.show_toast("星燈 1 / 3　走進青色護盾或金色強攻，選一個。")
	elif step == 1:
		if index == 0:
			if not leader.has_method("add_temporary_shield"):
				return
			leader.add_temporary_shield(35.0, 18.0)
		elif not GameManager.grant_forge_rally(18.0):
			return
		picked = index
		GameManager.show_toast("護盾吸收 35 傷害，維持 18 秒" if index == 0 else "全隊強攻 +15%，維持 18 秒")
	else:
		var result: int = MetaProgress.complete_beacon_route(route)
		if result < 0:
			retry_at = elapsed + 3.0
			GameManager.show_toast("進度暫時存不下來，停在星燈旁可重試。")
			return
		satisfied = true
		targets.clear()
		GameManager.show_toast("三燈全亮！殘響 +18，回首頁可強化。" if result > 0 else "星燈接力完成！本局金幣 +25")
		if result == 0:
			GameManager.add_gold(25)
		queue_redraw()
		return
	step += 1
	_place(here)

func _check_trial() -> void:
	if elapsed < next_trial_check:
		return
	next_trial_check = elapsed + 0.5
	var stage := str(GameManager.selected_stage_id)
	if not Stages.RELAY_TRIALS.has(stage) or MetaProgress.relay_trials.has(stage):
		set_process(false)
		return
	var spec: Array = Stages.RELAY_TRIALS[stage]
	if GameManager.elapsed_time > spec[3] or (spec[1] != -1 and picked != spec[1]):
		set_process(false)
		return
	if MetaProgress.complete_relay_trial(stage,picked,GameManager.kills,GameManager.elapsed_time):
		GameManager.show_toast("%s 完成 · 契約券 +1" % spec[0])
		set_process(false)


func _draw() -> void:
	if satisfied or not started:
		return
	var font := ThemeDB.fallback_font
	var zoom := maxf(0.25, get_viewport().get_canvas_transform().get_scale().x)
	var guide_length := minf(98.0, get_viewport_rect().size.x * 0.18 / zoom)
	for i in targets.size():
		var pos := targets[i]
		var branch := step == 1
		var color := TEAL if branch and i == 0 else GOLD
		var direction := leader_point.direction_to(pos)
		var pointer := leader_point + direction * minf(guide_length, leader_point.distance_to(pos) * 0.5)
		var side := direction.orthogonal() * 9.0
		var tip := pointer + direction * 14.0
		var poly := PackedVector2Array([pointer - side, tip, pointer + side])
		draw_polyline(poly, DARK, 10.0, true)
		draw_polyline(poly, color, 5.0, true)
		draw_circle(pos, RADIUS, Color(DARK,0.78))
		draw_arc(pos, RADIUS, 0, TAU, 36, color, 4.0, true)
		draw_arc(pos, RADIUS + 6 + 3 * sin(elapsed * 3), 0, TAU, 36, Color(color,0.55), 2.0, true)
		var label := ("護盾" if i == 0 else "強攻") if branch else "%d/3" % (step + 1)
		draw_string(font,pos + Vector2(-40,8),label,HORIZONTAL_ALIGNMENT_CENTER,80,23,color)
