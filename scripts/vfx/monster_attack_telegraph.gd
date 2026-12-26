extends Node2D

# 精英和頭目的大招預告：會被打到的那塊地先裂開、燒紅，時間到就竄火。
# 一般怪的普通攻擊不預告，看牠自己的出手動作就好。
const FIELD := preload("res://scripts/services/field_art.gd")
const WARM_SECONDS := 0.55
const BLAST_SECONDS := 0.45
const DASH_LENGTH := 150.0
const DASH_WIDTH := 26.0
var active := false
var feature := false
var kind: StringName = &"contact"
var forward := Vector2.RIGHT
var reach := 0.0
var age := 0.0
# 招式打出去後留在原地燒一下。
var blast_age := INF
var ground: Node2D
var props: Node2D


func _ready() -> void:
	add_to_group("attack_telegraphs")
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_blast)
	visible = false
	set_process(false)


# damage_radius 大於 0 才是會打一整圈的招；衝撞則預告牠要衝過的那條路。
func show_cue(next_kind: StringName, direction: Vector2, _radius: float, is_feature: bool, _color: Color, damage_radius: float = 0.0) -> void:
	kind = next_kind
	feature = is_feature
	reach = damage_radius
	forward = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	if not is_feature or (damage_radius <= 0.0 and next_kind != &"dash"):
		hide_cue()
		return
	active = true
	age = 0.0
	blast_age = INF
	visible = true
	set_process(true)
	_redraw()


# 時間到，換成竄火；沒有預告過就什麼都不做。
func hide_cue() -> void:
	if active and reach > 0.0 and age >= WARM_SECONDS * 0.6:
		active = false
		blast_age = 0.0
		return
	active = false
	blast_age = INF
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	age += delta
	if not active:
		blast_age += delta
		if blast_age >= BLAST_SECONDS:
			hide_cue()
			return
	_redraw()


func _redraw() -> void:
	ground.queue_redraw()
	props.queue_redraw()


func _draw_ground() -> void:
	var heat := clampf(age / WARM_SECONDS, 0.0, 1.0)
	var fade := 1.0 if active else clampf(1.0 - blast_age / BLAST_SECONDS, 0.0, 1.0)
	if reach > 0.0:
		FIELD.crack(ground, "fire", Vector2.ZERO, reach, heat, fade)
	elif active:
		FIELD.crack_lane(ground, "stone", forward * 30.0, forward * DASH_LENGTH, DASH_WIDTH, heat * 0.8, 0.9)


func _draw_blast() -> void:
	if reach <= 0.0:
		return
	var spots := FIELD.disc_spots(Vector2.ZERO, reach * 0.86)
	if active:
		FIELD.simmer(props, "fire", spots, age, clampf(age / WARM_SECONDS, 0.0, 1.0))
	else:
		FIELD.erupt(props, "fire", spots, blast_age, clampf(1.0 - blast_age / BLAST_SECONDS, 0.0, 1.0), 1.15)


func get_debug_state() -> Dictionary:
	return {"active": active, "kind": str(kind), "age": age, "feature": feature, "reach": reach, "direction": forward}
