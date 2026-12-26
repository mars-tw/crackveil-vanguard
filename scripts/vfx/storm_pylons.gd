extends Node2D

# 第四關菁英：隊長兩側升起兩根引雷石柱，柱子之間的地面開始冒電，時間到一道雷從這根劈到那根。
# 站在兩根柱子中間會被劈到，往旁邊走開就沒事。
const WARN_SECONDS := 2.4
const FADE_SECONDS := 1.2
const SPREAD := 170.0
# 落雷打到的寬度：兩柱連線左右各這麼多。
const REACH := 58.0
const STRIKE_DAMAGE := 20.0
const SHOCK_SLOW_SECONDS := 1.0
const SHOCK_SLOW := 0.5
const MAX_ACTIVE := 1
const PILLAR_FOOT := Vector2(0, -14)
const PILLAR_ZOOM := 0.92
# 柱子放的位置要避開畫面邊緣和上下的介面。
const SAFE_TOP := 150.0
const SAFE_BOTTOM := 120.0
const SAFE_SIDE := 60.0
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
static var last_spawned: Node2D = null

var age := 0.0
# 中心到其中一根柱子的距離，另一根在反方向。
var half := Vector2(SPREAD, 0.0)
var struck := false
var hits := 0
var ground: Node2D
var props: Node2D
var sky: Node2D


# 柱子擺在隊長前進方向的左右兩側；快出畫面就換個角度。
static func onscreen_half(captain: Node2D) -> Vector2:
	var forward := Vector2.RIGHT
	if is_instance_valid(captain) and captain.has_method("get_locomotion_facing_direction"):
		forward = captain.get_locomotion_facing_direction()
	var lateral := forward.rotated(PI * 0.5).normalized() * SPREAD
	if not is_instance_valid(captain) or not captain.is_inside_tree():
		return lateral
	var xf := captain.get_viewport().get_canvas_transform()
	var view := captain.get_viewport().get_visible_rect().size
	var best := lateral
	var best_margin := -INF
	for step in range(8):
		var candidate := lateral.rotated(PI * 0.25 * float(step))
		var margin := INF
		for side in [-1.0, 1.0]:
			var screen: Vector2 = xf * (captain.global_position + candidate * side)
			margin = minf(margin, minf(minf(screen.x - SAFE_SIDE, view.x - SAFE_SIDE - screen.x), minf(screen.y - SAFE_TOP, view.y - SAFE_BOTTOM - screen.y)))
		if margin > best_margin + 1.0:
			best_margin = margin
			best = candidate
	return best


static func spawn(parent: Node, at: Vector2, half_offset: Vector2 = Vector2(SPREAD, 0.0)) -> Node2D:
	if parent.get_tree() != null and parent.get_tree().get_nodes_in_group("storm_pylons").size() >= MAX_ACTIVE:
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(at, REACH) != at:
		return null
	var pair: Node2D = load("res://scripts/vfx/storm_pylons.gd").new()
	pair.global_position = at
	pair.half = half_offset
	pair.add_to_group("storm_pylons")
	pair.add_to_group("auto_dodge")
	parent.add_child(pair)
	last_spawned = pair
	return pair


# offset 是人和兩柱中心的距離。
static func in_bolt(offset: Vector2, half_offset: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(offset, -half_offset, half_offset).distance_to(offset) <= REACH


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_pillars)
	sky = FIELD.layer(self, 60, _draw_bolts)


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
	for sheet_layer in [ground, props, sky]:
		sheet_layer.queue_redraw()


## 自動戰鬥用：站在 at 的隊長要往哪邊走才躲得掉，已經安全就是零。
func escape(at: Vector2) -> Vector2:
	var offset := at - global_position
	var away := offset - Geometry2D.get_closest_point_to_segment(offset, -half, half)
	if struck or away.length() > REACH + 24.0:
		return Vector2.ZERO
	return away.normalized() if away.length() > 2.0 else half.orthogonal().normalized()


func _strike() -> void:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false:
			continue
		if not in_bolt(hero.global_position - global_position, half):
			continue
		if hero.has_method("take_damage"):
			hero.take_damage(STRIKE_DAMAGE, global_position)
		if hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(SHOCK_SLOW_SECONDS, SHOCK_SLOW)
		hits += 1
		GameManager.storm_pylon_hits += 1
	if hits == 0:
		GameManager.storm_pylons_grounded += 1
		GameManager.exclude_campaign_hazard(self, &"storm_pylons_grounded")


func _fade() -> float:
	return clampf(1.0 - (age - WARN_SECONDS - 0.4) / (FADE_SECONDS - 0.4), 0.0, 1.0) if struck else clampf(age / 0.25, 0.0, 1.0)


# 手繪電弧，每 0.06 秒換一道，才像真的在跳。
func _arc(from: Vector2, to: Vector2, thickness: float, alpha: float, salt := 0) -> void:
	FIELD.span(sky, "bolt_%d" % ((int(age / 0.06) + salt) % 4), from, to, thickness, Color(1, 1, 1, alpha))


func _draw_ground() -> void:
	FIELD.crack_lane(ground, "storm", -half, half, REACH, clampf(age / WARN_SECONDS, 0.0, 1.0), _fade())


func _draw_pillars() -> void:
	var order := [-half, half] if half.y >= 0.0 else [half, -half]
	var part := "pylon_3" if struck else ("pylon_1" if age > WARN_SECONDS * 0.35 else "pylon_0")
	for post in order:
		var foot: Vector2 = post + PILLAR_FOOT
		FIELD.shadow(props, foot + Vector2(0, -8), 130.0, 1.2 * _fade())
		FIELD.stand(props, part, foot, PILLAR_ZOOM, Color(1, 1, 1, _fade()))


func _draw_bolts() -> void:
	var crown := PILLAR_FOOT - Vector2(0, FIELD.size_of("pylon_0", PILLAR_ZOOM).y * 0.86)
	if not struck:
		# 快劈下來時，柱頂先冒出小火花，不拉線
		var heat := clampf(age / WARN_SECONDS, 0.0, 1.0)
		for post in [-half, half]:
			var size := 60.0 + 60.0 * heat
			sky.draw_texture_rect(GLOW, Rect2(post + crown - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color(FIELD.DANGER.storm[2], 0.35 + 0.5 * heat))
		return
	var flash := clampf(1.0 - (age - WARN_SECONDS) / 0.45, 0.0, 1.0)
	if flash <= 0.0:
		return
	_arc(-half + crown, half + crown, 120.0, flash)
	_arc(-half + Vector2(0, -20), half + Vector2(0, -20), 96.0, flash, 2)
	for spot in FIELD.lane_spots(-half, half, REACH):
		sky.draw_texture_rect(GLOW, Rect2(spot - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(FIELD.DANGER.storm[2], 0.7 * flash))
