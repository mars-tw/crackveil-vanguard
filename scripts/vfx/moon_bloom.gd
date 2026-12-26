extends Node2D

# 第九關菁英：地上長出一朵月花，慢慢綻放。隊長走過去，自動攻擊幾下就把它砍斷；
# 放著不管，花開了會幫附近的怪補血，還長出四隻花妖、把隊伍纏慢。
const LIMIT_SECONDS := 6.5
const RESULT_SECONDS := 1.4
const CUT_SECONDS := 0.6
const CUT_RADIUS := 120.0
const PLANT_DISTANCE := 250.0
const HEAL_RADIUS := 380.0
const HEAL_SHARE := 0.25
const ROOT_SECONDS := 1.6
const ROOT_SLOW := 0.4
const SPROUTS := 4
const SPROUT_CAP := 260
const MAX_ACTIVE := 1
const MIN_GAP_SECONDS := 12.0
const HAZARD := Color("ff9ad5")
const SAFE := Color("8ff0a4")
const MOON_VIOLET := Color("b26bff")
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const SLASHES := preload("res://scripts/vfx/newskill_fx_catalog.gd")
const R38_ENEMIES := preload("res://scripts/services/r38_enemy_catalog.gd")
static var last_spawned: Node2D = null
static var last_verdict_time := -99.0

var age := 0.0
var cut := 0.0
var done := false
var solved := false
var healed := 0
var sprouted := 0
var done_age := 0.0
var ground: Node2D
var props: Node2D
var front: Node2D


static func too_soon(now: float, last: float) -> bool:
	return now >= last and now - last < MIN_GAP_SECONDS


# 花長在菁英那個方向，離隊長走幾步的地方。
static func plant_at(captain_at: Vector2, elite_at: Vector2) -> Vector2:
	var dir := elite_at - captain_at
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	return captain_at + dir.normalized() * minf(PLANT_DISTANCE, maxf(CUT_RADIUS * 1.6, dir.length()))


static func spawn(parent: Node, from: Node2D, captain: Node2D) -> Node2D:
	if parent.get_tree() == null or not is_instance_valid(captain) or not is_instance_valid(from):
		return null
	if parent.get_tree().get_nodes_in_group("moon_blooms").size() >= MAX_ACTIVE:
		return null
	if too_soon(GameManager.elapsed_time, last_verdict_time):
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var bloom: Node2D = load("res://scripts/vfx/moon_bloom.gd").new()
	bloom.global_position = on_screen(captain, plant_at(captain.global_position, from.global_position))
	bloom.add_to_group("moon_blooms")
	parent.add_child(bloom)
	last_spawned = bloom
	return bloom


# 花一定長在畫面裡、不被上下的介面擋住的地方，才看得到、走得到。
static func on_screen(captain: Node2D, at: Vector2) -> Vector2:
	if not captain.is_inside_tree():
		return at
	var xf := captain.get_viewport().get_canvas_transform()
	var view := captain.get_viewport().get_visible_rect().size
	var screen := xf * at
	var layout := MobileTuning.ui_layout_size(view)
	var unit := view.x / maxf(1.0, layout.x)
	var band := spawn_band(layout)
	screen = Vector2(clampf(screen.x, band.position.x * unit, band.end.x * unit), clampf(screen.y, band.position.y * unit, band.end.y * unit))
	return xf.affine_inverse() * screen


static func spawn_band(layout: Vector2) -> Rect2:
	var side := minf(220.0, layout.x * 0.28)
	var top := minf(200.0, layout.y * 0.4)
	var bottom := maxf(top, layout.y - minf(200.0, layout.y * 0.34))
	return Rect2(side, top, maxf(1.0, layout.x - side * 2.0), bottom - top)


func captain_near() -> bool:
	return is_instance_valid(GameManager.player) and GameManager.player.global_position.distance_to(global_position) <= CUT_RADIUS


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_flower)
	front = FIELD.layer(self, 60, _draw_cut)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if done:
		done_age += delta
		if done_age >= RESULT_SECONDS:
			queue_free()
			return
	else:
		age += delta
		if captain_near():
			cut += delta
		if cut >= CUT_SECONDS:
			_finish(true)
		elif age >= LIMIT_SECONDS:
			_finish(false)
	for sheet_layer in [ground, props, front]:
		sheet_layer.queue_redraw()


func _finish(ok: bool) -> void:
	done = true
	solved = ok
	last_verdict_time = GameManager.elapsed_time
	if ok:
		GameManager.moon_blooms_cut += 1
		GameManager.exclude_campaign_hazard(self, &"moon_blooms_cut")
		EntityFactory.spawn_death_burst(global_position, SAFE, 2.6, "gold_rain")
		GameManager.request_combat_impact(4.0, 0.03)
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.has_method("apply_support_heal") and (enemy as Node2D).global_position.distance_to(global_position) <= HEAL_RADIUS:
			if float(enemy.apply_support_heal(float(enemy.get("max_hp")) * HEAL_SHARE)) > 0.0:
				healed += 1
	var wisp: Dictionary = R38_ENEMIES.get_config("bloom_wisp")
	wisp["xp"] = 1
	wisp["gold"] = 1
	wisp["spirit_flower"] = true
	for i in range(SPROUTS):
		if EntityFactory.get_enemy_live_count() >= SPROUT_CAP:
			break
		EntityFactory.spawn_enemy("bloom_wisp", wisp.duplicate(), global_position + Vector2.RIGHT.rotated(TAU * float(i) / float(SPROUTS)) * 64.0)
		sprouted += 1
	GameManager.moon_bloom_sprouts += sprouted
	for hero in get_tree().get_nodes_in_group("heroes"):
		if hero is Node2D and hero.get("is_alive") != false and hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(ROOT_SECONDS, ROOT_SLOW)
	GameManager.moon_bloom_heals += healed
	EntityFactory.spawn_death_burst(global_position, HAZARD, 3.2, "burst")


func _flower_part() -> String:
	if done:
		return "bloom_3" if solved else "bloom_2"
	return "bloom_0" if age < LIMIT_SECONDS * 0.45 else "bloom_1"


func _flower_alpha() -> float:
	return clampf((RESULT_SECONDS - done_age) / 0.6, 0.0, 1.0) if done else clampf(age / 0.25, 0.0, 1.0)


func _draw_ground() -> void:
	var alpha := _flower_alpha()
	var open := clampf(age / LIMIT_SECONDS, 0.0, 1.0)
	# 越接近開花，地上的月光越亮、鋪得越開
	var light := 230.0 + 150.0 * open + 14.0 * sin(age * (3.0 + 6.0 * open))
	ground.draw_texture_rect(GLOW, Rect2(-Vector2.ONE * light * 0.5, Vector2.ONE * light), false, Color(MOON_VIOLET, (0.35 + 0.5 * open) * alpha))
	FIELD.lay(ground, "petals", Vector2(0, 6), 120.0 + 60.0 * open, Color(1, 1, 1, 0.95 * alpha), 0.0, 1.3)


func _draw_flower() -> void:
	var foot := Vector2(0, 34)
	var alpha := _flower_alpha()
	# 被砍的時候花會抖
	var shake := Vector2(sin(age * 60.0) * 3.0, 0) if cut > 0.0 and not done else Vector2.ZERO
	FIELD.shadow(props, foot + Vector2(0, -8), 110.0, 1.2 * alpha)
	FIELD.stand(props, _flower_part(), foot + shake, 1.0 + 0.22 * clampf(age / LIMIT_SECONDS, 0.0, 1.0), Color(1, 1, 1, alpha))


func _draw_cut() -> void:
	if done and not solved:
		# 花開了，藤蔓纏住每個人的腳
		var hold := clampf(1.0 - done_age / ROOT_SECONDS, 0.0, 1.0)
		for hero in get_tree().get_nodes_in_group("heroes"):
			if hero is Node2D and hero.get("is_alive") != false:
				FIELD.stand(front, "vine_6", (hero as Node2D).global_position - global_position + Vector2(0, 28), 0.52, Color(0.85, 1.0, 0.9, hold))
		return
	if cut <= 0.0 or (done and done_age > 0.3):
		return
	var frames: Array[Texture2D] = SLASHES.get_frame_textures("slash_a" if int(cut / 0.2) % 2 == 0 else "slash_b")
	if frames.is_empty():
		return
	var step := clampi(int(fmod(cut + done_age, 0.2) / 0.2 * frames.size()), 0, frames.size() - 1)
	front.draw_texture_rect(frames[step], Rect2(Vector2(-95, -120), Vector2(190, 190)), false)
