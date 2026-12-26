extends Node2D

# 第三關菁英：隊伍周圍一圈地面燒起來，時間到整圈竄火。站在中間沒燒到的地方，或走出去，都不會受傷。
const WARN_SECONDS := 1.4
const BURN_SECONDS := 1.2
const INNER := 64.0
const OUTER := 170.0
const BURST_DAMAGE := 14.0
const MAX_ACTIVE := 1
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
static var last_spawned: Node2D = null

var age := 0.0
var burst_done := false
var hits := 0
var ground: Node2D
var props: Node2D


static func spawn(parent: Node, at: Vector2) -> Node2D:
	if parent.get_tree() != null and parent.get_tree().get_nodes_in_group("ember_rings").size() >= MAX_ACTIVE:
		return null
	var ring: Node2D = load("res://scripts/vfx/ember_ring.gd").new()
	ring.global_position = VINE_SNARE.off_seal(at, OUTER)
	ring.add_to_group("ember_rings")
	parent.add_child(ring)
	last_spawned = ring
	return ring


static func on_band(offset: Vector2) -> bool:
	var d := offset.length()
	return d >= INNER and d <= OUTER


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_scorch)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_fire)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	age += delta
	if age >= WARN_SECONDS and not burst_done:
		burst_done = true
		_burst()
	if age >= WARN_SECONDS + BURN_SECONDS:
		queue_free()
		return
	ground.queue_redraw()
	props.queue_redraw()


func _burst() -> void:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false:
			continue
		if not on_band(hero.global_position - global_position):
			continue
		if hero.has_method("take_damage"):
			hero.take_damage(BURST_DAMAGE, global_position)
		hits += 1
		GameManager.ember_ring_hits += 1
	if hits == 0:
		GameManager.ember_rings_clean += 1
		GameManager.exclude_campaign_hazard(self, &"ember_rings_clean")


func _fade() -> float:
	return clampf(1.0 - (age - WARN_SECONDS - 0.12) / (BURN_SECONDS - 0.12), 0.0, 1.0) if age >= WARN_SECONDS else 1.0


func _draw_scorch() -> void:
	var heat := clampf(age / WARN_SECONDS, 0.0, 1.0)
	var spots := FIELD.ring_spots(Vector2.ZERO, (INNER + OUTER) * 0.5, 72.0)
	for i in range(spots.size()):
		FIELD.crack(ground, "fire", spots[i], (OUTER - INNER) * 0.5, heat, _fade(), 0.6 * float(i % 3 - 1))


func _draw_fire() -> void:
	var fade := _fade()
	if age < WARN_SECONDS:
		FIELD.simmer(props, "fire", FIELD.ring_spots(Vector2.ZERO, (INNER + OUTER) * 0.5, 58.0), age, clampf(age / WARN_SECONDS, 0.0, 1.0))
		return
	var spots := FIELD.ring_spots(Vector2.ZERO, OUTER - 18.0, 54.0)
	spots.append_array(FIELD.ring_spots(Vector2.ZERO, INNER + 26.0, 52.0))
	FIELD.erupt(props, "fire", spots, age - WARN_SECONDS, fade, 1.05 * (0.55 + 0.45 * fade))
