extends Node2D

# 第八關菁英：一道大浪從畫面旁邊捲過來，直直往前衝，不會轉彎。往上或往下跑出浪的寬度就不會被拍到。
const START_AHEAD := 470.0
const PASS_BEHIND := 330.0
const SPEED := 195.0
const HALF_WIDTH := 165.0
const WAVE_DAMAGE := 16.0
const SLOW_SECONDS := 1.4
const SLOW := 0.55
const MAX_ACTIVE := 1
const MIN_GAP_SECONDS := 12.0
const FADE_SECONDS := 0.7
const WATER := Color("5fd0ea")
# 一道浪由好幾段浪頭前後疊成，每段錯開一點，翻捲才不會整齊劃一。
const CREST_STEP := 55.0
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
static var last_spawned: Node2D = null
static var last_verdict_time := -99.0

var travel_dir := Vector2.LEFT
var travel := 0.0
var age := 0.0
var crossed := {}
var hits := 0
var done := false
var done_age := 0.0
var ground: Node2D
var props: Node2D


static func too_soon(now: float, last: float) -> bool:
	return now >= last and now - last < MIN_GAP_SECONDS


static func spawn(parent: Node, captain: Node2D, _seed_value: float) -> Node2D:
	if parent.get_tree() == null or not is_instance_valid(captain):
		return null
	if parent.get_tree().get_nodes_in_group("tide_sigils").size() >= MAX_ACTIVE:
		return null
	if too_soon(GameManager.elapsed_time, last_verdict_time):
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var tide: Node2D = load("res://scripts/vfx/tide_sigil.gd").new()
	# 從畫面空間比較大的那一邊來
	var heading := Vector2.LEFT
	if captain.is_inside_tree():
		var screen: Vector2 = captain.get_viewport().get_canvas_transform() * captain.global_position
		heading = Vector2.RIGHT if screen.x > captain.get_viewport().get_visible_rect().size.x * 0.5 else Vector2.LEFT
	tide.travel_dir = heading
	tide.global_position = captain.global_position - heading * START_AHEAD
	tide.add_to_group("tide_sigils")
	tide.add_to_group("auto_dodge")
	parent.add_child(tide)
	last_spawned = tide
	return tide


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_wash)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_wave)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	age += delta
	if done:
		done_age += delta
		if done_age >= FADE_SECONDS:
			queue_free()
			return
	global_position += travel_dir * SPEED * delta
	travel += SPEED * delta
	if not done:
		_check_crossings()
		if travel >= START_AHEAD + PASS_BEHIND:
			_finish()
	ground.queue_redraw()
	props.queue_redraw()


## 自動戰鬥用：站在 at 的隊長要往哪邊走才躲得掉，已經安全就是零。
func escape(at: Vector2) -> Vector2:
	var rel := at - global_position
	if done or absf(rel.y) > HALF_WIDTH + 24.0 or rel.dot(travel_dir) < -60.0:
		return Vector2.ZERO
	return Vector2.DOWN if rel.y >= 0.0 else Vector2.UP


func _check_crossings() -> void:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or hero.get("is_alive") == false or crossed.has(hero.get_instance_id()):
			continue
		var rel: Vector2 = hero.global_position - global_position
		if rel.dot(travel_dir) > 0.0:
			continue
		crossed[hero.get_instance_id()] = true
		# 浪剛出現時就在浪後面的人不算
		if absf(rel.y) > HALF_WIDTH or rel.dot(travel_dir) < -60.0:
			continue
		if hero.has_method("take_damage"):
			hero.take_damage(WAVE_DAMAGE, hero.global_position - travel_dir)
		if hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(SLOW_SECONDS, SLOW)
		hits += 1


func _finish() -> void:
	done = true
	last_verdict_time = GameManager.elapsed_time
	GameManager.tide_wave_hits += hits
	if hits == 0:
		GameManager.tide_sigils_matched += 1
		GameManager.exclude_campaign_hazard(self, &"tide_sigils_matched")


func _fade() -> float:
	return clampf(1.0 - done_age / FADE_SECONDS, 0.0, 1.0) if done else clampf(age / 0.3, 0.0, 1.0)


# 浪的前緣就是會拍到人的地方，兩端稍微落後一點，看起來是一道弧形的浪。
func _crests() -> Array:
	var rows: Array = []
	var count := int(HALF_WIDTH * 2.0 / CREST_STEP) + 1
	for i in range(count):
		var slide := -HALF_WIDTH + HALF_WIDTH * 2.0 * float(i) / float(count - 1)
		var lag := absf(slide) / HALF_WIDTH
		rows.append([Vector2(0, slide * 0.92) - travel_dir * 26.0 * lag * lag, int(age * 8.0 + float(i) * 2.3) % 6])
	return rows


func _draw_wash() -> void:
	var rows := _crests()
	for i in range(rows.size()):
		var at: Vector2 = rows[i][0]
		for k in range(2):
			var drift := 78.0 + 84.0 * float(k) + (30.0 if i % 2 == 0 else 0.0)
			FIELD.lay(ground, "decal_3", at - travel_dir * drift + Vector2(0, 12.0 * sin(float(i) * 2.1)), 196.0, Color(1, 1, 1, (0.55 - 0.24 * float(k)) * _fade()), 0.0, 1.5)
		ground.draw_texture_rect(GLOW, Rect2(at + travel_dir * 18.0 - Vector2(80, 44), Vector2(160, 88)), false, Color(WATER, 0.42 * _fade()))


func _draw_wave() -> void:
	for row in _crests():
		FIELD.stand(props, "wave_%d" % int(row[1]), row[0] - travel_dir * 46.0 + Vector2(0, 34), 0.86, Color(1, 1, 1, _fade()), travel_dir.x < 0.0)
