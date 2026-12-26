extends Node2D

# 第十關菁英：一顆停擺的大齒輪掉在隊長和菁英中間。隊長走過去撿起來，附近的怪就會變慢、變脆，
# 子彈也清掉。放太久齒輪會過熱爆開，碎片往外噴。
const LIMIT_SECONDS := 8.0
const RESULT_SECONDS := 1.6
const PICK_RADIUS := 62.0
const DROP_DISTANCE := 170.0
const EFFECT := {"radius": 420.0, "lag": 4.0, "slow": 0.55, "vulnerable": 0.2, "volley_delay": 3.0, "clear_shots": true, "rally": 6.0}
const OVERLOAD_RADIUS := 150.0
const OVERLOAD_DAMAGE := 14.0
const SHARDS := 10
const SHARD_DAMAGE := 6.0
const MAX_ACTIVE := 1
const MIN_GAP_SECONDS := 12.0
const BRASS := Color("f2c66d")
const HAZARD := Color("ff8a6a")
const SAFE := Color("8ff0a4")
const GEAR_ART := preload("res://assets/art/r47/forge_core.png")
const GEAR_SIZE := 96.0
const GLOW := preload("res://assets/art/radial_glow.png")
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const MOON_BLOOM := preload("res://scripts/vfx/moon_bloom.gd")
const FIELD := preload("res://scripts/services/field_art.gd")
static var last_spawned: Node2D = null
static var last_verdict_time := -99.0

var age := 0.0
var done := false
var solved := false
var done_age := 0.0
var hits := 0
var lagged := 0
var sortie_token := -1
var ground: Node2D
var props: Node2D


static func too_soon(now: float, last: float) -> bool:
	return now >= last and now - last < MIN_GAP_SECONDS


static func spawn(parent: Node, from: Node2D, captain: Node2D) -> Node2D:
	if parent.get_tree() == null or not is_instance_valid(captain) or not is_instance_valid(from):
		return null
	if parent.get_tree().get_nodes_in_group("forge_cores").size() >= MAX_ACTIVE:
		return null
	if too_soon(GameManager.elapsed_time, last_verdict_time):
		return null
	# 正在封印的時候不放，兩件事不同時來。
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var dir := from.global_position - captain.global_position
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	var core: Node2D = load("res://scripts/vfx/forge_core.gd").new()
	core.global_position = MOON_BLOOM.on_screen(captain, captain.global_position + dir.normalized() * DROP_DISTANCE)
	core.add_to_group("forge_cores")
	parent.add_child(core)
	last_spawned = core
	return core


# 讓範圍裡的怪變慢變脆，順便清掉牠們的子彈。
static func apply_lag(tree: SceneTree, at: Vector2, config: Dictionary) -> Dictionary:
	var out := {"lagged": 0, "boss": false, "shots": 0}
	var reach := float(config.get("radius", 0.0))
	for enemy in tree.get_nodes_in_group("enemies"):
		if not enemy is Node2D or not enemy.has_method("apply_time_lag") or (enemy as Node2D).global_position.distance_to(at) > reach:
			continue
		if enemy.apply_time_lag(float(config.lag), float(config.slow), float(config.vulnerable), float(config.volley_delay)):
			out.lagged += 1
			if enemy.get("is_boss") == true and float(config.volley_delay) > 0.0:
				out.boss = true
	if bool(config.get("clear_shots", false)):
		for shot in EntityFactory.active_enemy_projectiles.duplicate():
			if is_instance_valid(shot) and shot is Node2D and shot.get("is_active") == true and (shot as Node2D).global_position.distance_to(at) <= reach:
				shot.set("is_active", false)
				EntityFactory.release_projectile(shot)
				out.shots += 1
	return out


static func shard_stats() -> Dictionary:
	return {"damage": SHARD_DAMAGE, "range": 520.0, "projectile_speed": 230.0, "projectile_radius": 6.0, "pierce": 0, "color": BRASS, "projectile_sprite_path": "res://assets/art/r95/attack_enemy_ember.webp", "sprite_scale": 1.0, "source_weapon_id": "forge_shard", "visual_level": 0, "evolved_visual": false, "target_group": "heroes"}


func _ready() -> void:
	sortie_token = GameManager.run_token
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_gear)


# 這一局還在打才撿得到、才會爆；結算或重開就直接收掉。
func _sortie_live() -> bool:
	return sortie_token == GameManager.run_token and GameManager.game_running and not GameManager.is_game_over and is_instance_valid(GameManager.player) and GameManager.player.get("is_alive") != false


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if done:
		done_age += delta
		if done_age >= RESULT_SECONDS:
			queue_free()
			return
	else:
		if not _sortie_live():
			queue_free()
			return
		age += delta
		if age > 0.35 and GameManager.player.global_position.distance_to(global_position) <= PICK_RADIUS:
			_pick_up()
		elif age >= LIMIT_SECONDS:
			_overload()
	ground.queue_redraw()
	props.queue_redraw()


func _pick_up() -> void:
	done = true
	solved = true
	last_verdict_time = GameManager.elapsed_time
	GameManager.forge_cores_set += 1
	GameManager.forge_cores_far += 1
	GameManager.exclude_campaign_hazard(self, &"forge_cores_set")
	var result := apply_lag(get_tree(), global_position, EFFECT)
	lagged = int(result.lagged)
	if bool(result.boss):
		GameManager.forge_boss_delays += 1
	GameManager.forge_core_lagged += lagged
	GameManager.grant_forge_rally(float(EFFECT.rally))
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("pickup")
	EntityFactory.spawn_death_burst(global_position, SAFE, 2.6, "gold_rain")
	GameManager.request_combat_impact(4.0, 0.03)


func _overload() -> void:
	done = true
	last_verdict_time = GameManager.elapsed_time
	GameManager.forge_core_overloads += 1
	for hero in get_tree().get_nodes_in_group("heroes"):
		if hero is Node2D and hero.get("is_alive") != false and hero.has_method("take_damage") and (hero as Node2D).global_position.distance_to(global_position) <= OVERLOAD_RADIUS:
			if hero.take_damage(OVERLOAD_DAMAGE, global_position):
				hits += 1
	GameManager.forge_core_hits += hits
	for i in range(SHARDS):
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / float(SHARDS))
		EntityFactory.spawn_enemy_projectile(global_position + dir * 24.0, dir, shard_stats(), null, "normal")
	EntityFactory.spawn_death_burst(global_position, HAZARD, 3.0, "burst")


# 最後三秒開始過熱
func _heat() -> float:
	return clampf((age - LIMIT_SECONDS + 3.0) / 3.0, 0.0, 1.0)


func _draw_ground() -> void:
	if done:
		if not solved:
			FIELD.crack(ground, "fire", Vector2.ZERO, OVERLOAD_RADIUS, 1.0, clampf(1.0 - done_age / RESULT_SECONDS, 0.0, 1.0))
		return
	var heat := _heat()
	if heat > 0.0:
		FIELD.crack(ground, "fire", Vector2.ZERO, OVERLOAD_RADIUS, heat)
	var light := 190.0 + 18.0 * sin(age * 4.0)
	ground.draw_texture_rect(GLOW, Rect2(-Vector2.ONE * light * 0.5, Vector2.ONE * light), false, Color(BRASS, 0.75 * (1.0 - heat)))


func _draw_gear() -> void:
	if done:
		if not solved:
			FIELD.erupt(props, "fire", FIELD.disc_spots(Vector2.ZERO, OVERLOAD_RADIUS * 0.7), done_age, clampf(1.0 - done_age / 0.9, 0.0, 1.0), 1.1)
			return
		if done_age > 0.5:
			return
	# 從天上掉下來，落地後在原地輕輕浮著、轉動
	var fall := 1.0 - clampf(age / 0.35, 0.0, 1.0)
	var lift := Vector2(0, -34.0 - 300.0 * fall * fall - 5.0 * sin(age * 3.0) - 60.0 * done_age)
	var heat := 0.0 if done else _heat()
	FIELD.shadow(props, Vector2(0, 8), 96.0 * (1.0 - 0.4 * fall), 1.1 * (1.0 - fall))
	var tint := Color(1, 1, 1, 1.0 - done_age / 0.5 if done else 1.0).lerp(Color(1.5, 0.75, 0.55), 0.7 * heat)
	var shake := Vector2(sin(age * 70.0), cos(age * 63.0)) * 3.0 * heat
	props.draw_set_transform(lift + shake, age * (0.8 + 4.0 * heat))
	props.draw_texture_rect(GEAR_ART, Rect2(-Vector2.ONE * GEAR_SIZE * 0.5, Vector2.ONE * GEAR_SIZE), false, tint)
	props.draw_set_transform(Vector2.ZERO)
