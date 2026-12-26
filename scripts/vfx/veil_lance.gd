extends Node2D

# 第六關菁英：黑影長槍浮在菁英旁邊瞄準，隊長剛才站的那塊地裂開發紫光，時間到長槍刺下來。
# 走出那塊裂地就躲過了。落點在出招時就決定，不會跟著人跑。
const WARN_SECONDS := 2.6
const FLIGHT_SECONDS := 0.16
const FADE_SECONDS := 0.9
const REACH := 82.0
const LANCE_DAMAGE := 30.0
const MAX_ACTIVE := 1
const LANCE_LENGTH := 230.0
const LANCE_THICK := 45.0
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
static var last_spawned: Node2D = null

# 長槍從哪裡丟出來，相對落點的位置。
var launch := Vector2(0, -260)
var age := 0.0
var struck := false
var blocked := false
var ground: Node2D
var air: Node2D


static func spawn(parent: Node, from: Node2D, captain: Node2D) -> Node2D:
	if parent.get_tree() == null or not is_instance_valid(captain) or not is_instance_valid(from):
		return null
	if parent.get_tree().get_nodes_in_group("veil_lances").size() >= MAX_ACTIVE:
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var lance: Node2D = load("res://scripts/vfx/veil_lance.gd").new()
	lance.global_position = captain.global_position
	var away := from.global_position - captain.global_position
	lance.launch = (away.normalized() if away.length() > 1.0 else Vector2.UP) * clampf(away.length(), 200.0, 340.0) + Vector2(0, -60)
	lance.add_to_group("veil_lances")
	lance.add_to_group("auto_dodge")
	parent.add_child(lance)
	last_spawned = lance
	return lance


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	air = FIELD.layer(self, 60, _draw_lance)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	age += delta
	if age >= WARN_SECONDS and not struck:
		struck = true
		_strike()
	if age >= WARN_SECONDS + FADE_SECONDS:
		queue_free()
		return
	ground.queue_redraw()
	air.queue_redraw()


## 自動戰鬥用：站在 at 的隊長要往哪邊走才躲得掉，已經安全就是零。
func escape(at: Vector2) -> Vector2:
	var away := at - global_position
	if struck or away.length() > REACH + 24.0:
		return Vector2.ZERO
	return away.normalized() if away.length() > 2.0 else launch.orthogonal().normalized()


func _strike() -> void:
	blocked = true
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false or hero.global_position.distance_to(global_position) > REACH:
			continue
		blocked = false
		if hero.has_method("take_damage"):
			hero.take_damage(LANCE_DAMAGE, global_position + launch)
	if blocked:
		GameManager.veil_lances_blocked += 1
		GameManager.exclude_campaign_hazard(self, &"veil_lances_blocked")
	else:
		GameManager.veil_lance_hits += 1
	GameManager.request_combat_impact(4.0, 0.03)


func _fade() -> float:
	return clampf(1.0 - (age - WARN_SECONDS - 0.2) / (FADE_SECONDS - 0.2), 0.0, 1.0) if struck else 1.0


func _draw_ground() -> void:
	FIELD.crack(ground, "void", Vector2.ZERO, REACH, clampf(age / WARN_SECONDS, 0.0, 1.0), _fade())


func _draw_lance() -> void:
	var aim := (-launch).normalized()
	if age < WARN_SECONDS - FLIGHT_SECONDS:
		# 越接近出手，長槍往後拉得越開
		var pull := clampf(age / WARN_SECONDS, 0.0, 1.0)
		var tip := launch - aim * 46.0 * pull
		FIELD.span(air, "lance", tip - aim * LANCE_LENGTH, tip, LANCE_THICK, Color(1, 1, 1, clampf(age / 0.4, 0.0, 1.0)))
		return
	if not struck:
		var fly := clampf((age - WARN_SECONDS + FLIGHT_SECONDS) / FLIGHT_SECONDS, 0.0, 1.0)
		var head := (launch - aim * 46.0).lerp(Vector2.ZERO, fly)
		FIELD.span(air, "lance", head - aim * LANCE_LENGTH, head, LANCE_THICK)
		return
	var since := age - WARN_SECONDS
	FIELD.span(air, "lance", -aim * (LANCE_LENGTH - 20.0), aim * 20.0, LANCE_THICK, Color(1, 1, 1, _fade()))
	FIELD.erupt(air, "void", [Vector2.ZERO], since, _fade(), 1.7)
