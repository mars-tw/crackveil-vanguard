extends Node2D

# 第五關菁英：一道冰牆從隊伍前面推過來，中間有一個缺口。隊長從缺口走過去，整隊就跟著過去；
# 被冰牆撞到會受傷、變慢。
const START_AHEAD := 360.0
const PASS_BEHIND := 280.0
const SPEED := 160.0
const HALF_LENGTH := 460.0
const GAP := 260.0
const GAP_OFFSET_MAX := 120.0
const FREEZE_DAMAGE := 12.0
const FREEZE_SLOW_SECONDS := 1.6
const FREEZE_SLOW := 0.6
const MAX_ACTIVE := 1
const FADE_SECONDS := 0.8
# 冰叢之間的距離：比圖窄，前後疊著才像一整道牆。
const CLUSTER_STEP := 66.0
const ICE := Color("cfefff")
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
static var last_spawned: Node2D = null

var forward := Vector2.RIGHT
var travel := 0.0
var gap_offset := 0.0
var crossed := {}
var hits := 0
var done := false
var done_age := 0.0
var ground: Node2D
var props: Node2D


static func spawn(parent: Node, captain: Node2D, offset_seed: float) -> Node2D:
	if not is_instance_valid(captain) or parent.get_tree() == null:
		return null
	if parent.get_tree().get_nodes_in_group("frost_walls").size() >= MAX_ACTIVE:
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var wall: Node2D = load("res://scripts/vfx/frost_wall.gd").new()
	var facing := Vector2.RIGHT
	if captain.has_method("get_locomotion_facing_direction"):
		facing = captain.get_locomotion_facing_direction()
	wall.forward = facing.normalized() if facing.length() > 0.01 else Vector2.RIGHT
	wall.gap_offset = clampf(offset_seed, -1.0, 1.0) * GAP_OFFSET_MAX
	wall.global_position = captain.global_position + wall.forward * START_AHEAD
	wall.add_to_group("frost_walls")
	parent.add_child(wall)
	last_spawned = wall
	return wall


# lateral 是離冰牆中心的左右距離，整個人在缺口裡才算穿過。
static func in_gap(lateral: float, gap_offset_value: float) -> bool:
	return absf(lateral - gap_offset_value) <= GAP * 0.5 - 12.0


func right() -> Vector2:
	return forward.orthogonal() * -1.0


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_wall)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if done:
		done_age += delta
		if done_age >= FADE_SECONDS:
			queue_free()
			return
	else:
		var step := SPEED * delta
		global_position -= forward * step
		travel += step
		_check_crossings()
		if travel >= START_AHEAD + PASS_BEHIND:
			_finish()
	ground.queue_redraw()
	props.queue_redraw()


# 隊長對準缺口，隊員就會跟著鑽過去，不用管隊員站哪裡。
func _captain_leads_through() -> bool:
	return is_instance_valid(GameManager.player) and in_gap((GameManager.player.global_position - global_position).dot(right()), gap_offset)


func _check_crossings() -> void:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false:
			continue
		var id: int = hero.get_instance_id()
		if crossed.has(id):
			continue
		var rel: Vector2 = hero.global_position - global_position
		if rel.dot(forward) < 0.0:
			continue
		crossed[id] = true
		var lateral := rel.dot(right())
		if absf(lateral) > HALF_LENGTH or in_gap(lateral, gap_offset) or _captain_leads_through():
			continue
		if hero.has_method("take_damage"):
			hero.take_damage(FREEZE_DAMAGE, hero.global_position + forward)
		if hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(FREEZE_SLOW_SECONDS, FREEZE_SLOW)
		hits += 1
		GameManager.frost_wall_hits += 1


func _finish() -> void:
	done = true
	if hits == 0:
		GameManager.frost_walls_clean += 1
		GameManager.exclude_campaign_hazard(self, &"frost_walls_clean")


func _fade() -> float:
	return clampf(1.0 - done_age / FADE_SECONDS, 0.0, 1.0) if done else clampf(travel / 60.0, 0.0, 1.0)


func _ice_segment(from: Vector2, to: Vector2) -> Array:
	var rows: Array = []
	var count := maxi(2, int(ceil(from.distance_to(to) / CLUSTER_STEP)))
	for i in range(count):
		var pick := (i * 7 + int(from.x + from.y)) % 4
		rows.append([from.lerp(to, (float(i) + 0.5) / float(count)), "ice_%d" % absi(pick), 1.0 + 0.10 * sin(float(i) * 2.3), i % 2 == 1])
	return rows


func _ends() -> Array:
	var r := right()
	return [r * -HALF_LENGTH, r * (gap_offset - GAP * 0.5), r * (gap_offset + GAP * 0.5), r * HALF_LENGTH]


func _draw_ground() -> void:
	var ends := _ends()
	var fade := _fade()
	for seg in [[ends[0], ends[1]], [ends[2], ends[3]]]:
		var steps := maxi(2, int((seg[0] as Vector2).distance_to(seg[1]) / 92.0))
		for i in range(steps):
			var at: Vector2 = (seg[0] as Vector2).lerp(seg[1], (float(i) + 0.5) / float(steps))
			# 走過的地面留著霜，牆前面先飄來一層寒氣
			FIELD.lay(ground, "decal_2", at + forward * 64.0, 170.0, Color(1, 1, 1, 0.42 * fade))
			FIELD.lay(ground, "decal_2", at, 150.0, Color(1, 1, 1, 0.9 * fade))
			var drift := 44.0 + 16.0 * sin(travel * 0.05 + float(i) * 1.9)
			ground.draw_texture_rect(GLOW, Rect2(at - forward * drift - Vector2(105, 62), Vector2(210, 124)), false, Color(ICE, 0.34 * fade))


func _draw_wall() -> void:
	var ends := _ends()
	var rows := _ice_segment(ends[0], ends[1]) + _ice_segment(ends[2], ends[3])
	rows.append([ends[1], "gate_0", 0.94, false])
	rows.append([ends[2], "gate_1", 0.94, true])
	rows.sort_custom(func(a, b): return a[0].y < b[0].y)
	for row in rows:
		FIELD.stand(props, row[1], row[0] + Vector2(0, 22), row[2], Color(1, 1, 1, _fade()), row[3])
