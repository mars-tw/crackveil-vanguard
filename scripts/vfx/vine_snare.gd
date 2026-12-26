extends Node2D

# 第二關菁英：隊長腳下的地裂開、冒出荊棘，過一會兒整叢竄起來，站在裡面會變慢、一直扣血。
# 走出那塊裂地就沒事。
const WARN_SECONDS := 1.1
const ACTIVE_SECONDS := 2.4
const RADIUS := 96.0
const SLOW_STRENGTH := 0.45
const TICK_SECONDS := 0.4
const TICK_DAMAGE := 3.0
const MAX_ACTIVE := 2
const SEAL_CLEARANCE := 150.0
const FIELD := preload("res://scripts/services/field_art.gd")
# 每一叢藤的位置（佔半徑的比例）、長成後用哪張圖、慢多少秒冒出來
const THICKET := [
	[Vector2(0.04, -0.66), "vine_3", 0.00], [Vector2(-0.66, -0.34), "vine_4", 0.10], [Vector2(0.70, -0.26), "vine_5", 0.06],
	[Vector2(-0.74, 0.36), "vine_7", 0.12], [Vector2(0.72, 0.44), "vine_4", 0.16], [Vector2(-0.12, 0.64), "vine_6", 0.04],
	[Vector2(0.36, 0.86), "vine_7", 0.08],
]
static var last_spawned: Node2D = null

var age := 0.0
var tick := 0.0
var hits := 0
var resolved := false
var sortie_token := -1
var active_observed := false
var ground: Node2D
var props: Node2D
# 前排的藤長在人前面，看起來才是把人纏住
var front: Node2D


# 機關不會壓在開著的封印石上，兩件事不搶同一塊地。reach 是機關自己的範圍。
static func off_seal(at: Vector2, reach: float = RADIUS) -> Vector2:
	if GameManager.run_mode == "endless":
		return at
	var director = GameManager.get("tactical_director")
	if director == null or not is_instance_valid(director) or director.get("relay") == null or not is_instance_valid(director.relay):
		return at
	var relay = director.relay
	if not relay.has_method("is_open") or not relay.is_open():
		return at
	var seal: Vector2 = relay.to_global(relay.anchor)
	var away := at - seal
	if away.length() >= SEAL_CLEARANCE + reach:
		return at
	if away.length() < 1.0:
		away = Vector2.RIGHT
	return seal + away.normalized() * (SEAL_CLEARANCE + reach)


static func spawn(parent: Node, at: Vector2) -> Node2D:
	if parent.get_tree() != null and parent.get_tree().get_nodes_in_group("vine_snares").size() >= MAX_ACTIVE:
		return null
	var snare: Node2D = load("res://scripts/vfx/vine_snare.gd").new()
	snare.global_position = off_seal(at)
	snare.add_to_group("vine_snares")
	parent.add_child(snare)
	last_spawned = snare
	return snare


func _ready() -> void:
	sortie_token = GameManager.run_token
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, func() -> void: _draw_vines(props, false))
	front = FIELD.layer(self, 46, func() -> void: _draw_vines(front, true))


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	age += delta
	if age >= WARN_SECONDS + ACTIVE_SECONDS:
		_finish()
		return
	if age >= WARN_SECONDS:
		active_observed = true
		tick -= delta
		if tick <= 0.0:
			tick = TICK_SECONDS
			_apply_tick()
	ground.queue_redraw()
	props.queue_redraw()
	front.queue_redraw()


func _finish() -> void:
	# 整段時間都活著、沒有人被纏到，才算躲過。中途結算或重開不算。
	if not is_inside_tree() or resolved or age < WARN_SECONDS + ACTIVE_SECONDS:
		return
	resolved = true
	if active_observed and hits == 0 and sortie_token == GameManager.run_token and GameManager.game_running and not GameManager.is_game_over and not get_tree().paused and is_instance_valid(GameManager.player) and GameManager.player.get("is_alive") == true:
		GameManager.vine_snares_clean += 1
		GameManager.exclude_campaign_hazard(self, &"vine_snares_clean")
	queue_free()


func _apply_tick() -> void:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false:
			continue
		if hero.global_position.distance_squared_to(global_position) > RADIUS * RADIUS:
			continue
		if hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(TICK_SECONDS + 0.1, SLOW_STRENGTH)
		if hero.has_method("take_damage"):
			hero.take_damage(TICK_DAMAGE, global_position)
		hits += 1
		GameManager.vine_snare_hits += 1


func _growth(delay: float) -> float:
	return clampf((age - WARN_SECONDS - delay) / 0.28, 0.0, 1.0)


# 最後 0.35 秒縮回去
func _fade() -> float:
	return clampf((WARN_SECONDS + ACTIVE_SECONDS - age) / 0.35, 0.0, 1.0)


func _draw_ground() -> void:
	FIELD.crack(ground, "stone", Vector2(0, 4), RADIUS, 0.25 + 0.75 * clampf(age / WARN_SECONDS, 0.0, 1.0) if age < WARN_SECONDS else 0.3, _fade())


func _draw_vines(canvas: Node2D, near: bool) -> void:
	for row in THICKET:
		if ((row[0] as Vector2).y > 0.5) != near:
			continue
		var foot: Vector2 = (row[0] as Vector2) * RADIUS + Vector2(0, 10)
		var grown := _growth(row[2])
		var part := "vine_0"
		if grown >= 1.0:
			part = row[1]
		elif grown > 0.5:
			part = "vine_2"
		elif age > WARN_SECONDS * 0.55:
			part = "vine_1"
		var zoom := 0.92 if grown >= 1.0 else 0.80
		FIELD.shadow(canvas, foot + Vector2(0, -5), 92.0, 0.9 * _fade())
		FIELD.stand(canvas, part, foot, zoom, Color(1, 1, 1, clampf(age / 0.2, 0.0, 1.0) * _fade()), int(foot.x) % 2 == 0)
