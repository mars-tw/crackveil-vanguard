extends Node2D

const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const REDRAW_INTERVAL := 1.0 / 30.0
const DANGER := Color("ff4569")
# R53 (B1): ordinary cues join the enemy's red family (combat_lines.gd); the
# R49 salmon e59468 sat next to the orange-red wedge arrow of R52.
const ORDINARY := Color("e8707e")
const INK := Color("321628")
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
var active := false
var feature := false
var kind: StringName = &"contact"
var forward := Vector2.RIGHT
var reach := 50.0
var age := 0.0
var tint := Color("ff865d")
var redraw_clock := 0.0
var cone := PackedVector2Array()
var arrow := PackedVector2Array()
var cue_angle := 0.0
var cue_half_angle := 0.70
var cue_length := 50.0
var redraw_requests := 0

func _ready() -> void:
	add_to_group("attack_telegraphs")
	z_index = -3
	visible = false
	set_process(false)
	scale = Vector2.ONE

func show_cue(next_kind: StringName, direction: Vector2, radius: float, is_feature: bool, _color: Color, damage_radius: float = 0.0) -> void:
	var cap := 5 if MOBILE.mobile_lod_enabled(get_viewport_rect().size) else 10
	var live := 0
	for other in get_tree().get_nodes_in_group("attack_telegraphs"):
		if other != self and other.get("active") == true:
			live += 1
	if not is_feature and live >= cap:
		hide_cue()
		return
	active = true
	feature = is_feature
	kind = next_kind
	forward = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	# The shield slam keeps its exact circular world-space hit radius. Direction
	# arrows also stay in world space so vertical attacks never look compressed.
	reach = damage_radius if damage_radius > 0.0 else clampf(radius * 2.1, 42.0, 92.0)
	scale = Vector2.ONE
	tint = DANGER if feature else ORDINARY
	z_index = 42 if feature else -3
	age = 0.0
	redraw_clock = 0.0
	_rebuild_direction_geometry()
	visible = true
	set_process(true)
	redraw_requests += 1
	queue_redraw()

func hide_cue() -> void:
	active = false
	visible = false
	age = 0.0
	redraw_clock = 0.0
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	redraw_clock += delta
	if redraw_clock < REDRAW_INTERVAL:
		return
	redraw_clock = fmod(redraw_clock, REDRAW_INTERVAL)
	redraw_requests += 1
	queue_redraw()

func _rebuild_direction_geometry() -> void:
	cone.clear()
	arrow.clear()
	if kind == &"ring":
		return
	cue_angle = forward.angle()
	cue_half_angle = 0.25 if kind in [&"dash", &"ranged"] else 0.70
	cue_length = 112.0 if kind == &"dash" else 86.0 if kind == &"ranged" else reach
	cone.append(Vector2.ZERO)
	for step in range(13):
		cone.append(Vector2.RIGHT.rotated(cue_angle - cue_half_angle + 2.0 * cue_half_angle * float(step) / 12.0) * cue_length)
	var tip := forward * cue_length
	var side := forward.orthogonal() * 6.0
	arrow.append(tip - forward * 11.0 - side)
	arrow.append(tip)
	arrow.append(tip - forward * 11.0 + side)

func _draw() -> void:
	CLARITY.begin_covers(self)
	if not active:
		return
	var progress := clampf(age / 0.50, 0.0, 1.0)
	var alpha := 0.07 + progress * 0.07
	var stroke := Color(tint, 0.72 + progress * 0.20)
	if kind == &"ring":
		if not _ring_on_screen(reach):
			return
		draw_circle(Vector2.ZERO, reach, Color(tint, alpha))
		# The danger boundary stays fixed; only the faint inner cue advances.
		var boundary_width := clampf(reach * 0.05, 3.5, 8.0)
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, INK, boundary_width + 3.0, true)
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, stroke, boundary_width, true)
		CLARITY.rec_ring(self, Vector2.ZERO, reach, boundary_width + 3.0, "threat")
		if feature:
			draw_arc(Vector2.ZERO, reach * (0.62 + progress * 0.25), 0.0, TAU, 32, Color(tint, 0.19), 1.0, true)
		for ray in range(6):
			var axis := Vector2.RIGHT.rotated(float(ray) * TAU / 6.0)
			draw_line(axis * (reach - 10.0), axis * reach, Color(tint, 0.85), 3.0, true)
	else:
		draw_set_transform(Vector2.ZERO, cue_angle)
		var end := Vector2(cue_length, 0)
		match kind:
			&"dash":
				for offset in [24.0, 0.0]:
					var tip := end - Vector2(offset, 0)
					if _mark_inside(tip):
						_stroke(PackedVector2Array([tip + Vector2(-17,-13), tip, tip + Vector2(-17,13)]), stroke)
			&"ranged":
				for x in [0.38, 0.60, 0.82]:
					var mid: Vector2 = end * x
					_stroke(PackedVector2Array([mid - Vector2(4,0), mid + Vector2(4,0)]), stroke)
				if _mark_inside(end):
					_stroke(PackedVector2Array([end+Vector2(-9,-6), end, end+Vector2(-9,6)]), stroke)
			_:
				draw_set_transform(Vector2.ZERO)
				draw_colored_polygon(cone, Color(tint, alpha))
				_stroke(PackedVector2Array([cone[1], Vector2.ZERO, cone[-1]]), stroke)
				draw_arc(Vector2.ZERO, cue_length, cue_angle - cue_half_angle, cue_angle + cue_half_angle, 16, stroke, 3.5, true)
		draw_set_transform(Vector2.ZERO)
	if feature:
		# All high-threat attacks carry the same ink-backed rose diamond. Keep it
		# beside the footprint so it cannot hide the projectile path or slam edge.
		var badge := Vector2(0, -reach+13) if kind == &"ring" else forward * (cue_length * 0.61) + forward.orthogonal()*14
		var diamond := PackedVector2Array([badge+Vector2.UP*11, badge+Vector2.RIGHT*11, badge+Vector2.DOWN*11, badge+Vector2.LEFT*11])
		draw_colored_polygon(diamond, INK)
		diamond.append(diamond[0])
		draw_polyline(diamond, DANGER, 3.4, true)
		CLARITY.rec_disc(self, badge, 11.0, "threat")

# R54: a chevron whose tip sits on the screen edge reads as a leaked guide
# arrow. The filled danger zone still draws; only the arrow mark waits until
# its tip is inside the safe margin. Local point is in the cue's rotated frame.
# R55: a circle cut by the viewport reads as a half ring. Screen radius is
# returned only when the whole circle sits inside the margin; otherwise 0.
static func clipped_ring_radius(center: Vector2, radius: float, view: Vector2) -> float:
	var edge := 18.0
	if center.x < edge or center.y < edge or center.x > view.x - edge or center.y > view.y - edge:
		return 0.0
	var room := minf(minf(center.x, view.x - center.x), minf(center.y, view.y - center.y)) - 8.0
	if room < edge or radius > room:
		return 0.0
	return radius

func _ring_on_screen(world_radius: float) -> bool:
	if not is_inside_tree():
		return true
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var center: Vector2 = get_viewport().get_canvas_transform() * global_position
	var scale := maxf(0.01, absf(xf.get_scale().x))
	return clipped_ring_radius(center, world_radius * scale, get_viewport().get_visible_rect().size) > 0.0

func _mark_inside(local_point: Vector2) -> bool:
	if not is_inside_tree():
		return true
	var at: Vector2 = get_viewport().get_canvas_transform() * get_global_transform() * Transform2D(cue_angle, Vector2.ZERO) * local_point
	var view := get_viewport().get_visible_rect().size
	var margin := 36.0
	return at.x >= margin and at.y >= margin and at.x <= view.x - margin and at.y <= view.y - margin

func _stroke(points: PackedVector2Array, color: Color) -> void:
	CLARITY.rec_line(self, Transform2D(cue_angle, Vector2.ZERO) * points if kind in [&"dash", &"ranged"] else points, 8.0, "threat")
	draw_polyline(points, INK, 8.0, true)
	draw_polyline(points, color, 4.5, true)

func get_debug_state() -> Dictionary:
	return {"active": active, "kind": str(kind), "age": age, "feature": feature, "reach": reach, "scale": scale, "position": position, "direction": forward, "direction_tip": forward * cue_length, "redraw_hz": 30, "redraw_requests": redraw_requests, "cached_cone_points": cone.size()}
