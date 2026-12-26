extends Node2D

# 第七關菁英：地上浮出兩塊王陵石印，一塊在隊長腳下、一塊在前面。石印越燒越紅，時間到噴出熱砂。
# 離開燒紅的石印就沒事。
const WARN_SECONDS := 1.9
const FADE_SECONDS := 1.1
const AHEAD := 190.0
const GLYPH_RADIUS := 78.0
const STORM_DAMAGE := 14.0
const STORM_SLOW_SECONDS := 1.4
const STORM_SLOW := 0.5
const MAX_ACTIVE := 1
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
static var last_spawned: Node2D = null

var ahead := Vector2(AHEAD, 0.0)
var age := 0.0
var done := false
var solved := false
var ground: Node2D
var props: Node2D


static func spawn(parent: Node, captain: Node2D) -> Node2D:
	if parent.get_tree() == null or not is_instance_valid(captain):
		return null
	if parent.get_tree().get_nodes_in_group("sand_glyphs").size() >= MAX_ACTIVE:
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var glyphs: Node2D = load("res://scripts/vfx/sand_glyphs.gd").new()
	var forward := Vector2.RIGHT
	if captain.has_method("get_locomotion_facing_direction"):
		forward = captain.get_locomotion_facing_direction()
	glyphs.ahead = (forward.normalized() if forward.length() > 0.01 else Vector2.RIGHT) * AHEAD
	glyphs.global_position = captain.global_position
	glyphs.add_to_group("sand_glyphs")
	glyphs.add_to_group("auto_dodge")
	parent.add_child(glyphs)
	last_spawned = glyphs
	return glyphs


func spots() -> Array[Vector2]:
	return [Vector2.ZERO, ahead]


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_seals)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_sand)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	age += delta
	if age >= WARN_SECONDS and not done:
		done = true
		_erupt()
	if age >= WARN_SECONDS + FADE_SECONDS:
		queue_free()
		return
	ground.queue_redraw()
	props.queue_redraw()


## 自動戰鬥用：站在 at 的隊長要往哪邊走才躲得掉，已經安全就是零。
func escape(at: Vector2) -> Vector2:
	var offset := at - global_position
	var away := offset if offset.length() <= offset.distance_to(ahead) else offset - ahead
	if done or away.length() > GLYPH_RADIUS + 24.0:
		return Vector2.ZERO
	# 往兩塊石印的旁邊走，不會剛離開一塊又踏進另一塊
	var side := ahead.orthogonal().normalized()
	return side if away.dot(side) >= 0.0 else -side


func _erupt() -> void:
	solved = true
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false:
			continue
		var at: Vector2 = hero.global_position - global_position
		if minf(at.length(), at.distance_to(ahead)) > GLYPH_RADIUS:
			continue
		solved = false
		if hero.has_method("take_damage"):
			hero.take_damage(STORM_DAMAGE, hero.global_position + Vector2(0, -1))
		if hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(STORM_SLOW_SECONDS, STORM_SLOW)
		GameManager.sand_storm_hits += 1
	if solved:
		GameManager.sand_glyphs_solved += 1
		GameManager.exclude_campaign_hazard(self, &"sand_glyphs_solved")


func _fade() -> float:
	return clampf(1.0 - (age - WARN_SECONDS) / FADE_SECONDS, 0.0, 1.0) if done else clampf(age / 0.25, 0.0, 1.0)


func _draw_seals() -> void:
	var heat := clampf(age / WARN_SECONDS, 0.0, 1.0)
	var where := spots()
	for index in range(2):
		var at := where[index]
		var glow := GLYPH_RADIUS * 3.0
		ground.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * glow * 0.5, Vector2.ONE * glow), false, Color(FIELD.DANGER.sand[2], (0.15 + 0.6 * heat) * _fade()))
		FIELD.lay(ground, "sand_%d" % (index * 3), at, GLYPH_RADIUS * 2.0, Color(1, 1, 1, _fade()))
		FIELD.lay(ground, "sand_%d" % (index * 3 + 1), at, GLYPH_RADIUS * 2.0, Color(1, 1, 1, smoothstep(0.1, 0.8, heat) * _fade()))


func _draw_sand() -> void:
	if not done:
		return
	for at in spots():
		FIELD.erupt(props, "fire", FIELD.disc_spots(at, GLYPH_RADIUS * 0.8), age - WARN_SECONDS, _fade(), 0.95)
