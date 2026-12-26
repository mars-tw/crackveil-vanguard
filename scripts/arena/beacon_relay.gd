extends Node2D
## 星燈：附近亮起一盞，走過去就點著；第二步兩盞選一盞，第三盞點亮後領獎。
## 燈一定放在隊長旁邊看得到的地方，不用箭頭帶路。
const Stages := preload("res://scripts/services/stage_catalog.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const PATHS := [
	[Vector2.RIGHT, Vector2.DOWN, Vector2(1,-1)],
	[Vector2.LEFT, Vector2.UP, Vector2(-1,1)],
	[Vector2(1,1), Vector2.LEFT, Vector2.UP]
]
const TEAL := Color("67f6da")
const GOLD := Color("ffe37d")
const RADIUS := 52.0
# 燈台離封印圈至少這麼遠，兩個任務的圖不會疊在一起。
const SEAL_GAP := 170.0
# 也不要貼在大型建築上。
const BUILDING_GAP := 190.0
const LOST_DISTANCE := 1000.0
const TURNS := [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]
var route := -1
var step := 0
var picked := -1
var targets: Array[Vector2] = []
var elapsed := 0.0
var last_redraw := 0.0
var next_trial_check := 0.0
var started := false
var satisfied := false
var retry_at := 0.0
# 點過的燈留在原地繼續亮：[位置, 圖, 點亮時間]
var lit: Array = []
var ground: Node2D
var props: Node2D

func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_lanterns)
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
	if not lit.is_empty() and elapsed >= last_redraw + 0.04:
		_redraw()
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
			GameManager.show_toast("附近亮起一盞星燈，走過去點亮它\n"+Stages.trial_text(id,false))
		else:
			GameManager.show_toast("附近亮起一盞星燈，走過去點亮它，連點三盞有獎勵")
	# 跑太遠就換到身邊再亮一盞，原本那盞早就看不到了
	if not targets.is_empty() and targets.all(func(at): return here.distance_to(at) > LOST_DISTANCE):
		_place(here)
	if elapsed >= retry_at:
		for i in targets.size():
			if here.distance_squared_to(targets[i]) <= RADIUS * RADIUS:
				collect(i, leader)
				break
	if elapsed >= last_redraw + 0.04:
		_redraw()

func _redraw() -> void:
	last_redraw = elapsed
	for sheet_layer in [ground, props]:
		if is_instance_valid(sheet_layer):
			sheet_layer.queue_redraw()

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
	var reaches: Array[Vector2] = [direction * (165.0 if step == 0 else 255.0)]
	if step == 1:
		reaches = [direction.rotated(-0.85) * 190.0, direction.rotated(0.85) * 190.0]
	targets.assign(_open_spots(origin, reaches))
	_redraw()

# 目標剛好落在封印石或建築上時，整組換個方向放燈，還是擠就放遠一點。真的都不行時至少避開封印石。
func _open_spots(origin: Vector2, reaches: Array[Vector2]) -> Array:
	var fallback: Array = reaches.map(func(reach: Vector2) -> Vector2: return origin + reach)
	if not is_inside_tree():
		return fallback
	var relay: Node2D = GameManager.tactical_director.get("relay") if is_instance_valid(GameManager.tactical_director) else null
	# 封好的石頭留在地上，也要避開
	var stones: Array = []
	if is_instance_valid(relay):
		stones = (relay.get("closed") as Array).duplicate()
		if not bool(relay.get("completed")):
			stones.append(relay.to_global(relay.get("anchor")))
	var found := false
	for try in TURNS.size() * 2:
		var turn: float = TURNS[try % TURNS.size()]
		var stretch := 1.0 if try < TURNS.size() else 1.35
		var here: Array = reaches.map(func(reach: Vector2) -> Vector2: return origin + reach.rotated(turn) * stretch)
		var spots: Array = here.map(func(at: Vector2) -> Vector2: return to_global(at))
		if not spots.all(func(at: Vector2) -> bool: return stones.all(func(stone: Vector2) -> bool: return at.distance_to(stone) >= SEAL_GAP)):
			continue
		if spots.all(_off_buildings):
			return here
		if not found:
			fallback = here
			found = true
	return fallback


func _off_buildings(at: Vector2) -> bool:
	var background: Node = GameManager.arena.get_node_or_null("Background") if is_instance_valid(GameManager.arena) else null
	if background != null and background.has_method("get_landmarks"):
		for landmark in background.get_landmarks():
			if at.distance_to(background._nearest_image(landmark.visual_position, at)) < BUILDING_GAP:
				return false
	return true


func collect(index: int, leader: Node2D) -> void:
	if not started or satisfied or index < 0 or index >= targets.size() or not is_instance_valid(leader):
		return
	var here := to_local(leader.global_position)
	if here.distance_to(targets[index]) > RADIUS:
		return
	if step == 0:
		GameManager.show_toast("再選一盞：青色給護盾，橘色讓全隊打得更痛")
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
		lit.append([targets[index], "lantern_1", elapsed])
		targets.clear()
		GameManager.show_toast("三燈全亮！殘響 +18，回首頁可強化。" if result > 0 else "星燈接力完成！本局金幣 +25")
		if result == 0:
			GameManager.add_gold(25)
		_redraw()
		return
	lit.append([targets[index], "lantern_1" if step == 0 else "lantern_%d" % (2 + index), elapsed])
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


# 還沒點的燈：一般燈是暗的，分岔的兩盞先亮出顏色，一眼分得出護盾和強攻。
func _part(index: int) -> String:
	return "lantern_%d" % (2 + index) if step == 1 else "lantern_0"

func _tone(index: int) -> Color:
	return TEAL if step == 1 and index == 0 else GOLD

func _light(canvas: CanvasItem, at: Vector2, width: float, tone: Color, alpha: float) -> void:
	canvas.draw_texture_rect(GLOW, Rect2(at - Vector2(width, width * 0.42) * 0.5, Vector2(width, width * 0.42)), false, Color(tone, alpha))

func _draw_ground() -> void:
	for row in lit:
		var tone: Color = {"lantern_2": TEAL}.get(row[1], GOLD)
		_light(ground, row[0] + Vector2(0, 14), 300.0 + 12.0 * sin(elapsed * 6.0), tone, 0.55)
	if satisfied or not started:
		return
	for i in targets.size():
		var tone := _tone(i)
		_light(ground, targets[i] + Vector2(0, 14), 250.0 + 24.0 * sin(elapsed * 3.0), tone, 0.62 + 0.18 * sin(elapsed * 3.0))

func _draw_lanterns() -> void:
	var rows: Array = []
	for row in lit:
		rows.append([row[0], row[1], clampf((elapsed - float(row[2])) / 0.35, 0.0, 1.0)])
	if started and not satisfied:
		for i in targets.size():
			rows.append([targets[i], _part(i), 1.0])
	rows.sort_custom(func(a, b): return a[0].y < b[0].y)
	for row in rows:
		var foot: Vector2 = row[0] + Vector2(0, 26)
		FIELD.shadow(props, foot + Vector2(0, -8), 140.0, 1.4)
		if row[1] == "lantern_1" and row[2] < 1.0:
			FIELD.stand(props, "lantern_0", foot, 1.0)
		FIELD.stand(props, row[1], foot, 1.0, Color(1, 1, 1, row[2]))
