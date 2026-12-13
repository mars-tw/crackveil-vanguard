extends Node2D

# Draw contact strokes instead of stretching the legacy bitmap across space.
const MAX_CONTACT_STREAK := 18.0
const MAX_LIFETIME := 0.12

var points: Array[Vector2] = []
var arc_color: Color = Color(0.6, 0.9, 1.0)
var age: float = 0.0
var lifetime: float = 0.22
var sprite_path: String = "res://assets/sprites/proj_lightning.png"
var arc_width: float = 24.0
var is_active: bool = false
var segments: Array[Sprite2D] = []


func pool_on_acquire() -> void:
	is_active = true
	visible = true
	set_process(true)
	queue_redraw()


func pool_on_release() -> void:
	is_active = false
	visible = false
	set_process(false)
	points.clear()
	age = 0.0
	rotation = 0.0
	position = Vector2.ZERO
	scale = Vector2.ONE
	for segment in segments:
		if segment != null and is_instance_valid(segment):
			segment.visible = false
			segment.rotation = 0.0
			segment.texture = null
			segment.position = Vector2.ZERO
			segment.scale = Vector2.ONE
			segment.modulate = Color.TRANSPARENT
	queue_redraw()


func pool_reset(args: Dictionary) -> void:
	setup(
		args.get("points", []),
		args.get("color", Color(0.6, 0.9, 1.0)),
		float(args.get("lifetime", 0.22)),
		str(args.get("sprite_path", "res://assets/sprites/proj_lightning.png")),
		float(args.get("width", 24.0))
	)


func setup(world_points: Array[Vector2], color_value: Color, duration: float, new_sprite_path: String = "res://assets/sprites/proj_lightning.png", width_value: float = 24.0) -> void:
	points = world_points.duplicate()
	arc_color = color_value
	lifetime = clampf(duration, 0.08, MAX_LIFETIME)
	sprite_path = new_sprite_path
	arc_width = clamp(width_value, 8.0, 48.0)
	age = 0.0
	rotation = 0.0
	position = Vector2.ZERO
	scale = Vector2.ONE
	_sync_segments()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_active:
		return
	age += delta
	if age >= lifetime:
		is_active = false
		EntityFactory.release_lightning_arc(self)
	else:
		queue_redraw()


func _sync_segments() -> void:
	# Clear previously pooled billboard geometry as well as hiding it. No new
	# segments are made: weapon damage has already resolved its hit snapshot.
	for segment in segments:
		if segment != null and is_instance_valid(segment):
			segment.visible = false
			segment.texture = null
			segment.position = Vector2.ZERO
			segment.rotation = 0.0
			segment.scale = Vector2.ONE
			segment.modulate = Color.TRANSPARENT


func _draw() -> void:
	if not is_active or points.size() < 2:
		return
	var progress := clampf(age / maxf(0.001, lifetime), 0.0, 1.0)
	var alpha := pow(1.0 - progress, 1.7) * crowd_alpha_factor()
	var outer_c := Color(arc_color.r, arc_color.g, arc_color.b, alpha * 0.38)
	var mid_c := arc_color.lerp(Color.WHITE, 0.52)
	mid_c.a = alpha * 0.86
	var core_c := Color(1.0, 0.99, 0.94, alpha * 0.96)
	for index in range(1, points.size()):
		var incoming := points[index] - points[index - 1]
		if incoming.length_squared() < 0.01:
			continue
		var direction := incoming.normalized()
		var side := direction.orthogonal()
		var contact := to_local(points[index])
		var length := minf(MAX_CONTACT_STREAK, incoming.length())
		var start_pt := contact - direction * length
		var jitter_sign := 1.0 if (index % 2 == 0) else -1.0
		var kink1 := start_pt.lerp(contact, 0.34) + side * (2.6 * jitter_sign)
		var kink2 := start_pt.lerp(contact, 0.68) - side * (2.1 * jitter_sign)
		var bolt := PackedVector2Array([start_pt, kink1, kink2, contact])
		draw_polyline(bolt, outer_c, 4.6, true)
		draw_polyline(bolt, mid_c, 2.2, true)
		draw_polyline(bolt, core_c, 1.1, true)
		# Crisp 4-point impact flash star at contact
		var star_r := (4.8 - progress * 2.2)
		var inner_r := star_r * 0.28
		var star := PackedVector2Array([
			contact + Vector2(star_r, 0.0), contact + Vector2(inner_r, inner_r),
			contact + Vector2(0.0, star_r), contact + Vector2(-inner_r, inner_r),
			contact + Vector2(-star_r, 0.0), contact + Vector2(-inner_r, -inner_r),
			contact + Vector2(0.0, -star_r), contact + Vector2(inner_r, -inner_r)
		])
		draw_colored_polygon(star, Color(1.0, 0.98, 0.88, alpha * 0.92))


static func crowd_alpha_for_count(enemy_count: int) -> float:
	return 0.45 if enemy_count >= 24 else 0.7 if enemy_count >= 12 else 1.0
func crowd_alpha_factor() -> float:
	var count := 0
	if EntityFactory != null and EntityFactory.has_method("get_enemy_live_count"):
		count = EntityFactory.get_enemy_live_count()
	elif EntityFactory != null and EntityFactory.has_method("get_enemy_active_count"):
		count = EntityFactory.get_enemy_active_count()
	return crowd_alpha_for_count(count)
func get_debug_state() -> Dictionary:
	var visible_segments := 0
	for segment in segments:
		if segment != null and is_instance_valid(segment) and segment.visible:
			visible_segments += 1
	return {"active": is_active, "points": points.size(), "legacy_segments_visible": visible_segments, "max_contact_streak": MAX_CONTACT_STREAK, "lifetime": lifetime, "age": age}
