extends Node2D

# R53 (B3): a spirit flower (靈花) grown by an open moon bloom is the same
# 月華靈火 as the stage's own crowd and the pink-white flowers on the grass, so
# in the R52 review nobody could count the four of them (「月華盛放・長出 4 隻
# 靈花」, image 20). Each one now carries the bloom's own look for as long as
# it lives: a white light pillar with a violet rim rising from a scalloped
# white ring at its feet, and a moon-flower badge (white petals, gold heart,
# violet ring on a dark disc) above its head, drawn over the crowd. Nothing
# else on the field uses this pillar or badge.
# Presentation only: the sprout's stats, target and behaviour are unchanged.
const MOON_WHITE := Color("fbf7ff")
const MOON_VIOLET := Color("b26bff")
const MOON_INK := Color("1c0b33")
const MOON_GOLD := Color("ffd65a")
const PILLAR_HEIGHT := 150.0
const PILLAR_HALF := 13.0
const RING_RADIUS := 26.0
const BADGE_RADIUS := 17.0
const BADGE_LIFT := 74.0
# Under the feet instead when the spot above the head is past the screen edge
# or under a HUD box (a sprout just below the top bar); when neither is clear
# the badge takes the shortest step that is (combat_clarity.clear_shift).
const BADGE_DROP := 40.0
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
# Under the sprout's shadow (-4) and sprite (0), over the ground decals.
const PILLAR_Z := -5
# Over the crowd and the ground marks, under the plates of the bloom (120).
const BADGE_Z := 112

var target: Node2D = null
var token := -1
var badge: Node2D = null
var age := 0.0
var badge_below := false
# The badge's centre in this node's frame, chosen each frame.
var badge_at := Vector2(0, -BADGE_LIFT)

static func attach(parent: Node, sprout: Node2D) -> Node2D:
	if parent == null or not is_instance_valid(sprout):
		return null
	var beacon: Node2D = load("res://scripts/vfx/bloom_sprout_beacon.gd").new()
	beacon.name = "BloomSproutBeacon"
	beacon.target = sprout
	beacon.token = int(sprout.get("spawn_token")) if sprout.get("spawn_token") != null else -1
	beacon.add_to_group("bloom_sprout_beacons")
	parent.add_child(beacon)
	beacon.global_position = sprout.global_position
	return beacon

# The sprout this beacon marks is still the one it was attached to and alive.
func tracking() -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return false
	if target.get("is_active") == false or target.get("is_dying") == true:
		return false
	return token < 0 or int(target.get("spawn_token")) == token

func _ready() -> void:
	z_index = PILLAR_Z
	badge = Node2D.new()
	badge.name = "Badge"
	badge.z_as_relative = false
	badge.z_index = BADGE_Z
	badge.draw.connect(_draw_badge)
	add_child(badge)

func _process(delta: float) -> void:
	if not tracking():
		queue_free()
		return
	age += delta
	global_position = target.global_position
	badge_at = _badge_spot()
	badge_below = badge_at.y > 0.0
	queue_redraw()
	badge.queue_redraw()

func _spot_clear(center: Vector2) -> bool:
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var area: Rect2 = xf * Rect2(center - Vector2.ONE * (BADGE_RADIUS + 3.0), Vector2.ONE * (BADGE_RADIUS + 3.0) * 2.0)
	if not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(area):
		return false
	for rect in Enemy.hud_areas():
		if rect.intersects(area):
			return false
	return true

func _badge_spot() -> Vector2:
	var above := Vector2(0, -BADGE_LIFT)
	if _spot_clear(above):
		return above
	var below := Vector2(0, BADGE_DROP)
	if _spot_clear(below):
		return below
	# the shortest step from above the head that clears the edge and the HUD,
	# only for a sprout the player can see (one past the edge keeps its badge
	# with it, off screen, so no badge sits on the edge like a hint)
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var room_check := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	if not room_check.has_point(xf.origin):
		return above
	var half := Vector2.ONE * (BADGE_RADIUS + 3.0)
	var area: Rect2 = xf * Rect2(above - half, half * 2.0)
	var room := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var inside := Vector2(clampf(area.position.x, room.position.x, room.end.x - area.size.x), clampf(area.position.y, room.position.y, room.end.y - area.size.y))
	area.position = inside
	var shift: Vector2 = CLARITY.clear_shift(area, Enemy.hud_areas(), room, CLARITY.text_reach(self))
	if not shift.is_finite():
		return above
	area.position += shift
	return xf.affine_inverse() * area.get_center()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(age * 5.0)
	# the pillar: a white column fading upward, with violet rims
	var top := Vector2(0, -PILLAR_HEIGHT)
	var quad := PackedVector2Array([Vector2(-PILLAR_HALF, 0), Vector2(PILLAR_HALF, 0), top + Vector2(PILLAR_HALF * 0.55, 0), top + Vector2(-PILLAR_HALF * 0.55, 0)])
	var white := Color(MOON_WHITE, 0.55 + 0.15 * pulse)
	var clear := Color(MOON_WHITE, 0.0)
	draw_polygon(quad, PackedColorArray([white, white, clear, clear]))
	var rim := Color(MOON_VIOLET, 0.9)
	var rim_clear := Color(MOON_VIOLET, 0.0)
	for side in [-1.0, 1.0]:
		draw_polyline_colors(PackedVector2Array([Vector2(PILLAR_HALF * side, 0), top + Vector2(PILLAR_HALF * 0.55 * side, 0)]), PackedColorArray([rim, rim_clear]), 2.5, true)
	# the ring at its feet: the bud's scalloped white edge on a dark track
	var edge := PackedVector2Array()
	for i in range(49):
		var a := TAU * float(i) / 48.0
		edge.append(Vector2.RIGHT.rotated(a) * (RING_RADIUS - 4.0 * (1.0 - absf(cos(a * 3.0)))) * Vector2(1.0, 0.5))
	draw_polyline(edge, Color(MOON_INK, 0.85), 6.0, true)
	draw_polyline(edge, Color(MOON_WHITE, 0.95), 2.5, true)

func badge_center() -> Vector2:
	return badge_at

func _draw_badge() -> void:
	var at := badge_center()
	badge.draw_circle(at, BADGE_RADIUS + 3.0, MOON_INK)
	badge.draw_arc(at, BADGE_RADIUS, 0.0, TAU, 28, MOON_VIOLET, 3.0, true)
	for i in range(6):
		var dir := Vector2.UP.rotated(TAU * float(i) / 6.0)
		var side := dir.orthogonal() * 3.2
		badge.draw_colored_polygon(PackedVector2Array([at, at + dir * 4.5 + side, at + dir * 10.0, at + dir * 4.5 - side]), MOON_WHITE)
	badge.draw_circle(at, 3.0, MOON_GOLD)

# For tests and the review probe: where the pillar and badge sit on screen.
func probe() -> Dictionary:
	if not is_inside_tree():
		return {}
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var pillar: Rect2 = xf * Rect2(Vector2(-PILLAR_HALF, -PILLAR_HEIGHT), Vector2(PILLAR_HALF * 2.0, PILLAR_HEIGHT))
	var mark: Rect2 = xf * Rect2(badge_center() - Vector2.ONE * (BADGE_RADIUS + 3.0), Vector2.ONE * (BADGE_RADIUS + 3.0) * 2.0)
	return {"tracking": tracking(), "pillar": pillar, "badge": mark, "at": xf.origin}
