class_name Projectile
extends Area2D

const FIELD := preload("res://scripts/services/field_art.gd")
const SPRITE_LOADER := preload("res://scripts/services/sprite_loader.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

const FRIENDLY_VISUAL_DESKTOP_CAP := 320
const FRIENDLY_VISUAL_PHONE_CAP := 180
const FRIENDLY_VISUAL_TABLET_CAP := 240
const READABILITY_CHECK_INTERVAL := 0.2
const DART_GLINT_REDRAW_INTERVAL := 1.0 / 30.0
static var active_friendly_visuals: int = 0
static var friendly_visual_rejections: int = 0
static var physics_tick_count: int = 0
static var readability_check_count: int = 0
static var dart_redraw_request_count: int = 0
# R94.2 (playtest 3, phone 019 / ipad 018): one riftline fan (12-20 shots) drew a 200-300 px chain of
# cyan crescents, often 2-4 chains at once. Drawing only: the crescent keeps full strength in the middle
# half of the fan, fades and shrinks toward the fan edges and over the second half of its range, draws
# one motion echo instead of two, and at most BLADE_WAVE_CAP shots draw a full crescent at once.
# Shot count, direction, damage and hit timing are unchanged.
const BLADE_WAVE_FAN_FULL := 0.5
const BLADE_WAVE_CAP := 24
const BLADE_WAVE_ECHOES := 1
static var active_blade_waves: int = 0
var fan_ratio: float = 0.0
var blade_wave_registered: bool = false
var blade_wave_lite: bool = false

var direction: Vector2 = Vector2.RIGHT
var speed: float = 560.0
var damage: float = 12.0
var source_weapon_id: String = ""
var max_range: float = 560.0
var radius: float = 4.5
var projectile_color: Color = Color(0.7, 0.96, 1.0)
var sprite_path: String = ""
var return_sprite_path: String = ""
var trail_sprite_path: String = ""
var impact_sprite_path: String = ""
var sprite_scale: float = 1.0
var pierce_left: int = 0
var traveled: float = 0.0
var source: Node = null
var hit_bodies: Dictionary = {}
var is_active: bool = false
var target_group: String = "enemies"
var riftline_fork_level: int = 0
var evo_rift_fan_level: int = 0
var motion_mode: String = "linear"
var lob_target_position: Vector2 = Vector2.ZERO
var lob_start_position: Vector2 = Vector2.ZERO
var lob_distance: float = 1.0
var lob_arc_height: float = 42.0
var lob_explosion_stats: Dictionary = {}
var lob_hazard_stats: Dictionary = {}
var lob_cluster_count: int = 1
var lob_cluster_radius: float = 0.0
var homing_turn_rate: float = 0.0
var homing_retarget_radius: float = 0.0
var homing_retarget_timer: float = 0.0
var homing_target: Node2D = null
var homing_target_token: int = 0
var boomerang_return_ratio: float = 0.52
var boomerang_catch_radius: float = 30.0
var boomerang_returning: bool = false
var boomerang_rebound_level: int = 0
var evo_razor_bulwark_level: int = 0
var missile_guidance_level: int = 0
var evo_hunter_swarm_level: int = 0
var fork_depth: int = 0
var fork_stats_cache: Dictionary = {}
var muzzle_flash_timer: float = 0.0
var muzzle_flash_base_scale: Vector2 = Vector2.ONE
var mobile_readability_active: bool = false
var visual_level: int = 0
var evolved_visual: bool = false
var visual_slot_registered: bool = false
var cosmetic_suppressed: bool = false
var head_animation_clock: float = 0.0
var readability_check_timer: float = 0.0
var visual_redraw_timer: float = 0.0
var cel_render_kind: int = 0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var sprite: Sprite2D = null
var glow: Sprite2D = null
var trail_art: Sprite2D = null
var muzzle_flash: Sprite2D = null


func _ready() -> void:
	_ensure_sprite()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func pool_on_acquire() -> void:
	is_active = true
	visible = true
	set_process(true)
	set_physics_process(true)
	monitoring = true
	if not is_in_group("projectiles"):
		add_to_group("projectiles")
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		shape_node.disabled = false


func pool_on_release() -> void:
	_release_visual_slot()
	_release_blade_wave()
	is_active = false
	visible = false
	set_process(false)
	set_physics_process(false)
	monitoring = false
	remove_from_group("projectiles")
	hit_bodies.clear()
	source = null
	source_weapon_id = ""
	target_group = "enemies"
	riftline_fork_level = 0
	evo_rift_fan_level = 0
	motion_mode = "linear"
	lob_target_position = Vector2.ZERO
	lob_start_position = Vector2.ZERO
	lob_distance = 1.0
	lob_arc_height = 42.0
	lob_explosion_stats.clear()
	lob_hazard_stats.clear()
	lob_cluster_count = 1
	lob_cluster_radius = 0.0
	homing_turn_rate = 0.0
	homing_retarget_radius = 0.0
	homing_retarget_timer = 0.0
	homing_target = null
	homing_target_token = 0
	boomerang_return_ratio = 0.52
	boomerang_catch_radius = 30.0
	boomerang_returning = false
	return_sprite_path = ""
	trail_sprite_path = ""
	impact_sprite_path = ""
	boomerang_rebound_level = 0
	evo_razor_bulwark_level = 0
	missile_guidance_level = 0
	evo_hunter_swarm_level = 0
	fork_depth = 0
	fork_stats_cache.clear()
	traveled = 0.0
	muzzle_flash_timer = 0.0
	muzzle_flash_base_scale = Vector2.ONE
	mobile_readability_active = false
	visual_level = 0
	evolved_visual = false
	cosmetic_suppressed = false
	head_animation_clock = 0.0
	readability_check_timer = 0.0
	visual_redraw_timer = 0.0
	cel_render_kind = 0
	rotation = 0.0
	if sprite != null:
		sprite.rotation = 0.0
		sprite.position = Vector2.ZERO
	if glow != null:
		glow.visible = false
		glow.position = Vector2.ZERO
	if trail_art != null:
		trail_art.visible = false
		trail_art.texture = null
		trail_art.position = Vector2.ZERO
		trail_art.scale = Vector2.ONE
	if muzzle_flash != null:
		muzzle_flash.visible = false
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		shape_node.disabled = true
	queue_redraw()


func pool_reset(args: Dictionary) -> void:
	setup(args.get("position", Vector2.ZERO), args.get("direction", Vector2.RIGHT), args.get("stats", {}), args.get("source", null))


func setup(world_position: Vector2, projectile_direction: Vector2, projectile_stats: Dictionary, projectile_source: Node) -> void:
	global_position = world_position
	direction = projectile_direction.normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	speed = float(projectile_stats.get("projectile_speed", speed))
	damage = float(projectile_stats.get("damage", damage))
	source_weapon_id = str(projectile_stats.get("source_weapon_id", ""))
	max_range = float(projectile_stats.get("range", max_range))
	radius = float(projectile_stats.get("projectile_radius", radius))
	projectile_color = projectile_stats.get("color", projectile_color)
	sprite_path = str(projectile_stats.get("projectile_sprite_path", "res://assets/sprites/proj_bullet.png"))
	return_sprite_path = str(projectile_stats.get("projectile_return_sprite_path", ""))
	trail_sprite_path = str(projectile_stats.get("trail_sprite_path", ""))
	impact_sprite_path = str(projectile_stats.get("impact_sprite_path", ""))
	sprite_scale = float(projectile_stats.get("sprite_scale", 1.0))
	pierce_left = int(projectile_stats.get("pierce", pierce_left))
	target_group = str(projectile_stats.get("target_group", "enemies"))
	riftline_fork_level = int(projectile_stats.get("riftline_fork_level", 0))
	evo_rift_fan_level = int(projectile_stats.get("evo_rift_fan_level", 0))
	motion_mode = str(projectile_stats.get("motion_mode", "linear"))
	lob_target_position = projectile_stats.get("lob_target_position", world_position)
	lob_start_position = world_position
	lob_distance = max(1.0, world_position.distance_to(lob_target_position))
	lob_arc_height = float(projectile_stats.get("lob_arc_height", 42.0))
	lob_explosion_stats = projectile_stats.get("lob_explosion_stats", {}).duplicate(true)
	lob_hazard_stats = projectile_stats.get("lob_hazard_stats", {}).duplicate(true)
	lob_cluster_count = max(1, int(projectile_stats.get("lob_cluster_count", 1)))
	lob_cluster_radius = max(0.0, float(projectile_stats.get("lob_cluster_radius", 0.0)))
	if motion_mode == "lob":
		target_group = "none"
		max_range = lob_distance
		direction = (lob_target_position - world_position).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
	homing_turn_rate = float(projectile_stats.get("homing_turn_rate", 0.0))
	homing_retarget_radius = float(projectile_stats.get("homing_retarget_radius", 0.0))
	homing_retarget_timer = 0.0
	homing_target = projectile_stats.get("homing_target", null)
	homing_target_token = _hit_key_for(homing_target) if _is_homing_target_valid() else 0
	boomerang_return_ratio = float(projectile_stats.get("boomerang_return_ratio", 0.52))
	boomerang_catch_radius = float(projectile_stats.get("boomerang_catch_radius", 30.0))
	boomerang_returning = false
	boomerang_rebound_level = int(projectile_stats.get("boomerang_rebound_level", 0))
	evo_razor_bulwark_level = int(projectile_stats.get("evo_razor_bulwark_level", 0))
	missile_guidance_level = int(projectile_stats.get("missile_guidance_level", 0))
	evo_hunter_swarm_level = int(projectile_stats.get("evo_hunter_swarm_level", 0))
	visual_level = clamp(int(projectile_stats.get("visual_level", 0)), 0, 8)
	evolved_visual = bool(projectile_stats.get("evolved_visual", false))
	fork_depth = int(projectile_stats.get("fork_depth", 0))
	_rebuild_fork_stats_cache()
	source = projectile_source
	traveled = 0.0
	head_animation_clock = 0.0
	readability_check_timer = READABILITY_CHECK_INTERVAL
	visual_redraw_timer = 0.0
	_cache_cel_geometry()
	fan_ratio = clampf(float(projectile_stats.get("fan_ratio", 0.0)), -1.0, 1.0)
	_reserve_blade_wave()
	hit_bodies.clear()
	_reserve_visual_slot()
	if target_group == "none":
		collision_mask = 0
		monitoring = false
	else:
		collision_mask = 1 if target_group == "heroes" else 2
		monitoring = true
	_apply_shape()
	_apply_sprite()
	rotation = direction.angle()
	muzzle_flash_timer = 0.06
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	physics_tick_count += 1
	# Friendly cel bodies do not vary by layout tier. Avoid repeated CSS/UA Web
	# bridge calls for every shot, every physics tick. Enemy palettes still adapt
	# to an orientation/input change within 200 ms.
	if cel_render_kind == 0:
		readability_check_timer -= delta
		if readability_check_timer <= 0.0:
			readability_check_timer = READABILITY_CHECK_INTERVAL
			_refresh_projectile_readability()
	head_animation_clock += delta
	_update_motion(delta)
	var step := direction * speed * delta
	global_position += step
	traveled += speed * delta
	_tick_projectile_vfx(delta)
	if not cosmetic_suppressed:
		if cel_render_kind == 1 or cel_render_kind == 2:
			visual_redraw_timer -= delta
			if visual_redraw_timer <= 0.0:
				visual_redraw_timer += DART_GLINT_REDRAW_INTERVAL
				dart_redraw_request_count += 1
				queue_redraw()
		elif cel_render_kind >= 3:
			queue_redraw()
	if _should_release_after_step():
		is_active = false
		EntityFactory.release_projectile(self)


func _update_motion(delta: float) -> void:
	match motion_mode:
		"homing":
			_tick_homing(delta)
		"boomerang":
			_tick_boomerang(delta)


func _tick_homing(delta: float) -> void:
	if target_group != "enemies":
		return
	homing_retarget_timer -= delta
	if not _is_homing_target_valid() or homing_retarget_timer <= 0.0:
		homing_retarget_timer = 0.1 if missile_guidance_level <= 0 else 0.07
		var search_radius := homing_retarget_radius
		if search_radius <= 0.0:
			search_radius = max_range
		homing_target = EntityFactory.find_nearest_enemy(global_position, search_radius)
		homing_target_token = _hit_key_for(homing_target) if _is_homing_target_valid() else 0
	if not _is_homing_target_valid():
		return
	var desired: Vector2 = (homing_target.global_position - global_position).normalized()
	if desired == Vector2.ZERO:
		return
	var max_turn: float = max(0.1, homing_turn_rate) * delta
	var angle_delta := direction.angle_to(desired)
	direction = direction.rotated(clamp(angle_delta, -max_turn, max_turn)).normalized()
	rotation = direction.angle()


func _tick_boomerang(delta: float) -> void:
	if not boomerang_returning and traveled >= max_range * clamp(boomerang_return_ratio, 0.2, 0.82):
		boomerang_returning = true
		_apply_sprite()
		if boomerang_rebound_level > 0 or evo_razor_bulwark_level > 0:
			hit_bodies.clear()
	if not boomerang_returning or source == null or not is_instance_valid(source):
		return
	var desired: Vector2 = (source.global_position - global_position).normalized()
	if desired == Vector2.ZERO:
		return
	var turn_rate := 7.2 + float(boomerang_rebound_level) * 1.6 + float(evo_razor_bulwark_level) * 1.8
	var max_turn: float = turn_rate * delta
	var angle_delta := direction.angle_to(desired)
	direction = direction.rotated(clamp(angle_delta, -max_turn, max_turn)).normalized()
	rotation = direction.angle()


func _should_release_after_step() -> bool:
	if motion_mode == "lob":
		if traveled >= max_range:
			_on_lob_landed()
			return true
		return false
	if motion_mode == "boomerang":
		if boomerang_returning and source != null and is_instance_valid(source):
			if global_position.distance_squared_to(source.global_position) <= boomerang_catch_radius * boomerang_catch_radius:
				_play_boomerang_catch_feedback()
				return true
		return traveled >= max_range * (1.6 + float(evo_razor_bulwark_level) * 0.18)
	return traveled >= max_range


func _on_body_entered(body: Node) -> void:
	if not is_active or not can_hit(body):
		return

	var hit_key := _hit_key_for(body)
	if hit_bodies.has(hit_key):
		return

	hit_bodies[hit_key] = true
	if body.has_method("take_damage"):
		var applied_damage: float
		if target_group=="heroes" and body.has_method("get_channel_debug_state"):
			applied_damage=float(body.take_damage(_damage_for_current_hit(),global_position,false,"projectile",source if is_instance_valid(source) else null))
		else:
			applied_damage=float(body.take_damage(_damage_for_current_hit(), global_position))
		if target_group == "enemies":
			GameManager.record_weapon_damage(source if is_instance_valid(source) else null, source_weapon_id, applied_damage,"",body)
			_apply_enemy_hit_feedback(body)
	_try_spawn_riftline_forks()

	if pierce_left <= 0:
		is_active = false
		EntityFactory.release_projectile(self)
	else:
		pierce_left -= 1


func _apply_enemy_hit_feedback(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if source_weapon_id == "riftline_emitter" and body.has_method("apply_knockback"):
		var knockback_origin := global_position
		if source != null and is_instance_valid(source):
			knockback_origin = source.global_position
		var knockback_strength := 18.0 + minf(6.0, radius * 0.5)
		if bool(body.get("is_boss")):
			knockback_strength *= 0.62
		body.apply_knockback(knockback_origin, knockback_strength)
	if motion_mode == "homing":
		EntityFactory.spawn_death_burst(global_position, Color(1.0, 0.48, 0.22), 0.82, "burst")
		EntityFactory.spawn_death_burst(global_position, Color(0.48, 0.44, 0.38), 0.9, "smoke_ring")
	elif source_weapon_id == "rift_shield_boomerang":
		if impact_sprite_path != "" and not _uses_cel_weapon():
			# The generated impact is emitted only after the active Area2D hit succeeds;
			# visual feedback never advances the damage timing.
			EntityFactory.spawn_death_burst(global_position, Color.WHITE, 0.82, "r24_weapon_impact", impact_sprite_path)


func _play_boomerang_catch_feedback() -> void:
	if AudioManager == null or not AudioManager.has_method("play_sfx"):
		return
	if target_group != "enemies":
		return
	AudioManager.play_sfx("boomerang_catch", false, -5.0, 1.0 + float(boomerang_rebound_level) * 0.04)


func _damage_for_current_hit() -> float:
	if motion_mode == "boomerang" and boomerang_returning:
		return damage * (1.0 + float(boomerang_rebound_level) * 0.18 + float(evo_razor_bulwark_level) * 0.22)
	return damage


func can_hit(body: Node) -> bool:
	if body == source:
		return false
	if body == null or not is_instance_valid(body):
		return false
	if not body.is_in_group(target_group):
		return false
	if target_group == "heroes":
		var alive_value: Variant = body.get("is_alive")
		return alive_value == null or bool(alive_value)
	var active_value: Variant = body.get("is_active")
	return active_value == null or bool(active_value)


func _hit_key_for(body: Node) -> int:
	if body != null and body.has_method("get_hit_token"):
		return int(body.get_hit_token())
	return int(body.get_instance_id())


func _is_homing_target_valid() -> bool:
	if homing_target == null or not is_instance_valid(homing_target):
		return false
	var active_value: Variant = homing_target.get("is_active")
	if active_value != null and not bool(active_value):
		return false
	if homing_target_token != 0 and homing_target.has_method("get_hit_token") and int(homing_target.get_hit_token()) != homing_target_token:
		return false
	return true


func _try_spawn_riftline_forks() -> void:
	if target_group != "enemies" or riftline_fork_level <= 0 or fork_depth > 0:
		return
	if fork_stats_cache.is_empty():
		return

	fork_stats_cache["pierce"] = max(0, min(pierce_left, riftline_fork_level - 1))
	var fork_angles: Array[float] = [-deg_to_rad(20.0), deg_to_rad(20.0)]
	if evo_rift_fan_level > 0:
		fork_angles = [-deg_to_rad(30.0), 0.0, deg_to_rad(30.0)]
	for angle in fork_angles:
		var fork_direction := direction.rotated(float(angle)).normalized()
		EntityFactory.call_deferred("spawn_fork_projectile", global_position + fork_direction * (radius + 4.0), fork_direction, fork_stats_cache.duplicate(true), source)


func _rebuild_fork_stats_cache() -> void:
	fork_stats_cache.clear()
	if target_group != "enemies" or riftline_fork_level <= 0 or fork_depth > 0:
		return

	var evolved_fan := evo_rift_fan_level > 0
	fork_stats_cache = {
		"damage": damage * (0.38 if evolved_fan else 0.5),
		"range": max_range * (0.58 if evolved_fan else (0.46 + 0.12 * float(min(riftline_fork_level, 2) - 1))),
		"projectile_speed": speed,
		"projectile_radius": radius,
		"pierce": max(0, min(pierce_left, riftline_fork_level - 1)),
		"color": projectile_color,
		"projectile_sprite_path": sprite_path,
		"sprite_scale": sprite_scale,
		"source_weapon_id": source_weapon_id,
		"target_group": "enemies",
		"riftline_fork_level": 0,
		"fork_depth": fork_depth + 1
	}


func _apply_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return

	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape_node.shape = circle
	circle.radius = radius


func _ensure_sprite() -> void:
	if sprite != null and is_instance_valid(sprite):
		return
	glow = get_node_or_null("Glow") as Sprite2D
	if glow == null:
		glow = Sprite2D.new()
		glow.name = "Glow"
		add_child(glow)
	glow.texture = ART_RESOURCES.get_radial_glow()
	glow.centered = true
	glow.material = ART_RESOURCES.get_additive_material()
	glow.z_index = -2

	trail_art = get_node_or_null("TrailArt") as Sprite2D
	if trail_art == null:
		trail_art = Sprite2D.new()
		trail_art.name = "TrailArt"
		add_child(trail_art)
	trail_art.centered = true
	trail_art.z_index = -1
	trail_art.visible = false

	muzzle_flash = get_node_or_null("MuzzleFlash") as Sprite2D
	if muzzle_flash == null:
		muzzle_flash = Sprite2D.new()
		muzzle_flash.name = "MuzzleFlash"
		add_child(muzzle_flash)
	muzzle_flash.texture = ART_RESOURCES.get_radial_glow()
	muzzle_flash.centered = true
	muzzle_flash.material = ART_RESOURCES.get_additive_material()
	muzzle_flash.z_index = 2

	sprite = get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)
	sprite.centered = true


func _apply_sprite() -> void:
	_ensure_sprite()
	if cosmetic_suppressed:
		for layer in [sprite, glow, trail_art, muzzle_flash]:
			layer.visible = false
		return
	if _uses_cel_weapon():
		sprite.visible = false
		glow.visible = false
		trail_art.visible = false
		muzzle_flash.visible = false
		mobile_readability_active = MOBILE_TUNING.use_mobile_ui(_viewport_size_for_lod())
		queue_redraw()
		return
	var display_sprite_path := return_sprite_path if boomerang_returning and return_sprite_path != "" else sprite_path
	if display_sprite_path == "res://assets/sprites/proj_bullet.png":
		display_sprite_path = R99_FX_ENEMY_EMBER if target_group == "heroes" else R95_FX_ARCANE_BOLT
	var texture: Texture2D = SPRITE_LOADER.get_texture(display_sprite_path)
	if texture == null:
		sprite.visible = false
		return
	sprite.visible = true
	if source_weapon_id == "rift_shield_boomerang" or display_sprite_path == R99_FX_ENEMY_EMBER:
		sprite.modulate = Color.WHITE
	else:
		sprite.modulate = _projectile_display_color()
	var growth := _visual_growth(0.035, 0.14)
	var fit_mult := 5.6 if (display_sprite_path == R95_FX_ARCANE_BOLT or display_sprite_path == R99_FX_ENEMY_EMBER) else 4.0
	SPRITE_LOADER.fit_sprite(sprite, texture, radius * fit_mult * growth, sprite_scale)
	match source_weapon_id:
		"riftline_emitter":
			sprite.scale.x *= 1.75
		"rift_seeker_missiles":
			sprite.scale.x *= 1.3
		"grenade_lob", "boss_ring":
			sprite.scale *= 1.16
		"rift_shield_boomerang":
			sprite.scale *= 1.12
	_configure_r24_trail_art()
	_configure_projectile_vfx()


func _configure_r24_trail_art() -> void:
	if trail_art == null:
		return
	if source_weapon_id != "rift_shield_boomerang" or trail_sprite_path == "":
		trail_art.visible = false
		return
	var texture := SPRITE_LOADER.get_texture(trail_sprite_path)
	if texture == null:
		trail_art.visible = false
		return
	trail_art.visible = true
	trail_art.texture = texture
	trail_art.modulate = Color(1.0, 1.0, 1.0, 0.72)
	trail_art.flip_h = false
	trail_art.position = Vector2(-radius * 1.5, 0.0)
	ART_RESOURCES.fit_sprite(trail_art, texture, radius * 7.2)


func _configure_projectile_vfx() -> void:
	if _uses_cel_weapon():
		return
	var vfx_color := projectile_color
	var glow_alpha: float = 0.34
	var mobile_readability := MOBILE_TUNING.use_mobile_ui(_viewport_size_for_lod())
	mobile_readability_active = mobile_readability
	var enemy_projectile := target_group == "heroes"
	if source_weapon_id == "boss_ring":
		vfx_color = Color(0.9, 0.42, 1.0, 1.0)
		glow_alpha = 0.62
	elif target_group == "heroes":
		vfx_color = Color(1.0, 0.36, 0.18, 1.0)
		glow_alpha = 0.44
	elif fork_depth > 0:
		glow_alpha = 0.22
	elif motion_mode == "homing":
		glow_alpha = 0.42
	elif motion_mode == "boomerang":
		glow_alpha = 0.48
	if glow != null:
		glow.visible = true
		glow.position = Vector2.ZERO
		if enemy_projectile and source_weapon_id != "boss_ring":
			# A dark, normal-blended silhouette is the CVD-safe second channel for
			# enemy ember shots; player ember weapons keep their additive halo.
			glow.material = null
			glow.modulate = Color(0.008, 0.012, 0.02, 0.88 if mobile_readability else 0.76)
			ART_RESOURCES.fit_sprite(glow, ART_RESOURCES.get_radial_glow(), radius * (10.8 if mobile_readability else 9.8))
		else:
			glow.material = ART_RESOURCES.get_additive_material()
			glow.modulate = Color(vfx_color.r, vfx_color.g, vfx_color.b, glow_alpha)
			var glow_growth := _visual_growth(0.0225, 0.12)
			var glow_size := radius * (9.6 if source_weapon_id == "boss_ring" else (8.6 if motion_mode == "boomerang" else 7.8)) * glow_growth
			ART_RESOURCES.fit_sprite(glow, ART_RESOURCES.get_radial_glow(), glow_size)
	if muzzle_flash != null:
		muzzle_flash.visible = true
		muzzle_flash.modulate = Color(vfx_color.r, vfx_color.g, vfx_color.b, 0.72)
		ART_RESOURCES.fit_sprite(muzzle_flash, ART_RESOURCES.get_radial_glow(), radius * 8.5)
		muzzle_flash_base_scale = muzzle_flash.scale


func _visual_growth(level_step: float, evolved_bonus: float) -> float:
	# Mobile retains each weapon's color/shape language without increasing its
	# fill footprint as it levels. Desktop keeps a deliberately shallower ramp.
	if MOBILE_TUNING.mobile_lod_enabled(_viewport_size_for_lod()):
		return 1.0
	return 1.0 + float(visual_level) * level_step + (evolved_bonus if evolved_visual else 0.0)


func _uses_cel_weapon() -> bool:
	return cel_render_kind != 0


func _cache_cel_geometry() -> void:
	cel_render_kind = 0
	if target_group == "heroes":
		return
	match source_weapon_id:
		"riftline_emitter":
			cel_render_kind = 1
		"rift_seeker_missiles":
			cel_render_kind = 2
		"rift_shield_boomerang", "shadow_twinblades":
			cel_render_kind = 3
		"grenade_lob":
			cel_render_kind = 4


const R95_FX_BLADE_WAVE := "res://assets/art/r95/attack_blade_wave.webp"
const R95_FX_BOOMERANG := "res://assets/art/r95/attack_boomerang.webp"
const R95_FX_MISSILE := "res://assets/art/r95/attack_homing_missile.webp"
const R95_FX_GRENADE := "res://assets/art/r95/attack_ember_grenade.webp"
const R95_FX_ARCANE_BOLT := "res://assets/art/r95/attack_arcane_bolt.webp"
const R98_FX_SHADOW_TWINBLADE := "res://assets/art/r95/attack_shadow_twinblade.webp"
const R99_FX_ENEMY_EMBER := "res://assets/art/r95/attack_enemy_ember.webp"


func _draw() -> void:
	if not is_active or not _uses_cel_weapon():
		return
	if source_weapon_id == "rift_shield_boomerang" or source_weapon_id == "shadow_twinblades":
		_draw_cel_boomerang()
		return
	if source_weapon_id == "grenade_lob":
		_draw_cel_grenade()
		return
	if source_weapon_id == "rift_seeker_missiles":
		_draw_cel_missile()
		return
	if source_weapon_id == "riftline_emitter" or (source != null and is_instance_valid(source) and source.get("is_leader") == true and target_group == "enemies"):
		_draw_cel_blade_wave()
		return
	var bolt_tex := SPRITE_LOADER.get_texture(R95_FX_ARCANE_BOLT)
	if bolt_tex != null:
		var pulse := 1.0 + sin(head_animation_clock * 28.0) * 0.04
		var bw := clampf(32.0 * maxf(0.88, sprite_scale), 26.0, 48.0) * pulse
		var bh := bw * 0.62
		var glow_tex := ART_RESOURCES.get_radial_glow()
		if glow_tex != null:
			draw_texture_rect(glow_tex, Rect2(-bw * 0.62, -bh * 0.85, bw * 1.35, bh * 1.7), false, Color(0.42, 0.86, 1.0, 0.24))
		_draw_soft_tail(Vector2.ZERO, bw * 0.95, 5.0, Color(0.6, 0.88, 1.0, 0.5))
		draw_texture_rect(bolt_tex, Rect2(-bw * 0.5, -bh * 0.5, bw, bh), false, Color(1.0, 1.0, 1.0, 0.98))


func _draw_cel_blade_wave() -> void:
	# R96: Layered painted crescent sword-wave with soft aura, motion afterimages and edge glint
	var tex := SPRITE_LOADER.get_texture(R95_FX_BLADE_WAVE)
	if tex != null:
		var pulse := 1.0 + sin(head_animation_clock * 26.0) * 0.045
		var strength := blade_wave_strength(fan_ratio, traveled / maxf(1.0, max_range), blade_wave_lite)
		var sz := clampf(40.0 * maxf(0.88, sprite_scale), 34.0, 64.0) * pulse * lerpf(0.6, 1.0, strength)
		var tint := Color(1.0, 1.0, 1.0, 0.98)
		var aura_c := Color(0.45, 0.88, 1.0)
		if projectile_color.a > 0.1:
			tint = Color(lerpf(1.0, projectile_color.r, 0.32), lerpf(1.0, projectile_color.g, 0.32), lerpf(1.0, projectile_color.b, 0.32), 0.98)
			aura_c = aura_c.lerp(projectile_color, 0.45)
		var glow_tex := ART_RESOURCES.get_radial_glow()
		if glow_tex != null:
			draw_texture_rect(glow_tex, Rect2(-sz * 0.78, -sz * 0.66, sz * 1.48, sz * 1.32), false, Color(aura_c.r, aura_c.g, aura_c.b, 0.24 * strength))
		# R94.2: one short fading echo (was two, reaching back 0.52 sz).
		if BLADE_WAVE_ECHOES > 0:
			var echo1_sz := sz * 0.91
			draw_texture_rect(tex, Rect2(-sz * 0.26 - echo1_sz * 0.5, -echo1_sz * 0.5, echo1_sz, echo1_sz), false, Color(tint.r, tint.g, tint.b, 0.30 * strength))
		# Crisp main painted crescent slash with subtle forward velocity stretch
		var w := sz * 1.06
		draw_texture_rect(tex, Rect2(-w * 0.48, -sz * 0.5, w, sz), false, Color(tint.r, tint.g, tint.b, tint.a * strength))


# R94.2: 1.0 for a full crescent; the outer half of the fan fades to 0.12, the second half of the
# range fades to 0.2 of that, and shots over BLADE_WAVE_CAP stay at most 0.35.
static func blade_wave_strength(fan: float, travel_ratio: float, lite: bool) -> float:
	var side := absf(fan)
	var strength := 1.0 if side <= BLADE_WAVE_FAN_FULL else lerpf(0.55, 0.12, clampf((side - BLADE_WAVE_FAN_FULL) / (1.0 - BLADE_WAVE_FAN_FULL), 0.0, 1.0))
	if travel_ratio > 0.45:
		strength *= clampf(1.0 - (travel_ratio - 0.45) / 0.55, 0.2, 1.0)
	return minf(strength, 0.35) if lite else strength


func _draws_blade_wave() -> bool:
	return _uses_cel_weapon() and (source_weapon_id == "riftline_emitter" or (source != null and is_instance_valid(source) and source.get("is_leader") == true and target_group == "enemies")) and source_weapon_id not in ["rift_shield_boomerang", "shadow_twinblades", "grenade_lob", "rift_seeker_missiles"]


func _reserve_blade_wave() -> void:
	_release_blade_wave()
	blade_wave_lite = false
	if not _draws_blade_wave():
		return
	blade_wave_lite = active_blade_waves >= BLADE_WAVE_CAP
	active_blade_waves += 1
	blade_wave_registered = true


func _release_blade_wave() -> void:
	if blade_wave_registered:
		active_blade_waves = maxi(0, active_blade_waves - 1)
		blade_wave_registered = false


func get_friendly_visual_cap() -> int:
	if MOBILE_TUNING.mobile_lod_enabled(_viewport_size_for_lod()):
		return FRIENDLY_VISUAL_TABLET_CAP if MOBILE_TUNING.use_tablet_ui(_viewport_size_for_lod()) else FRIENDLY_VISUAL_PHONE_CAP
	return FRIENDLY_VISUAL_DESKTOP_CAP


func _reserve_visual_slot() -> void:
	_release_visual_slot()
	cosmetic_suppressed = false
	if target_group == "heroes":
		visible = true
		return
	if active_friendly_visuals < get_friendly_visual_cap():
		active_friendly_visuals += 1
		visual_slot_registered = true
	else:
		cosmetic_suppressed = true
		friendly_visual_rejections += 1
	visible = not cosmetic_suppressed
	# Visibility is cosmetic only: monitoring, physics, hit tokens, damage,
	# homing and return/lob trajectories keep running for every logical shot.


func _release_visual_slot() -> void:
	if visual_slot_registered:
		active_friendly_visuals = maxi(0, active_friendly_visuals - 1)
		visual_slot_registered = false


func _exit_tree() -> void:
	_release_visual_slot()
	_release_blade_wave()


# 飛行物後面拖的一小團柔光，不是線。
func _draw_soft_tail(origin: Vector2, length: float, half_width: float, tone: Color) -> void:
	draw_texture_rect(ART_RESOURCES.get_radial_glow(), Rect2(origin + Vector2(-length, -half_width * 2.4), Vector2(length * 1.2, half_width * 4.8)), false, tone)


func _draw_cel_boomerang() -> void:
	var spin_angle := traveled * 0.042
	var is_shadow := source_weapon_id == "shadow_twinblades"
	var aura_c := Color(0.74, 0.44, 1.0) if is_shadow else (Color(0.38, 0.94, 1.0) if boomerang_returning else Color(1.0, 0.84, 0.38))
	var sz := clampf(48.0 * maxf(0.9, sprite_scale), 42.0, 68.0)
	var glow_tex := ART_RESOURCES.get_radial_glow()
	if glow_tex != null:
		draw_texture_rect(glow_tex, Rect2(-sz * 0.72, -sz * 0.72, sz * 1.44, sz * 1.44), false, Color(aura_c.r, aura_c.g, aura_c.b, 0.24))
	# Sleek tapered wake behind spinning chakram
	_draw_soft_tail(Vector2(-sz * 0.12, 0.0), sz * 0.88, 3.8, Color(aura_c.r, aura_c.g, aura_c.b, 0.34))
	draw_set_transform(Vector2.ZERO, spin_angle)
	var tex := SPRITE_LOADER.get_texture(R98_FX_SHADOW_TWINBLADE if is_shadow else R95_FX_BOOMERANG)
	if tex != null:
		var tint := Color.WHITE
		if is_shadow:
			# Dedicated violet art: keep its own colours, brighten slightly on the return leg.
			tint = Color(1.0, 0.94, 1.0, 1.0) if boomerang_returning else Color.WHITE
		else:
			tint = Color(0.78, 0.99, 1.0, 1.0) if boomerang_returning else Color(1.0, 0.97, 0.88, 1.0)
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, tint)
		draw_set_transform(Vector2.ZERO)
		return
	var art := preload("res://scripts/services/equipment_icon_catalog.gd").part(15 if is_shadow else 12)
	draw_set_transform(Vector2.ZERO,spin_angle+PI/2)
	draw_texture_rect(art,Rect2(-sz*0.22,-sz*0.5,sz*0.44,sz),false)
	draw_set_transform(Vector2.ZERO)


func _draw_cel_missile() -> void:
	var tex := SPRITE_LOADER.get_texture(R95_FX_MISSILE)
	if tex != null:
		var flicker := 0.88 + sin(head_animation_clock * 46.0) * 0.14
		var w := clampf(42.0 * maxf(0.9, sprite_scale), 36.0, 60.0)
		var h := w * 0.62
		var tail_len := w * (0.95 + 0.18 * flicker)
		# Layered needle-tapered golden plasma exhaust plume
		_draw_soft_tail(Vector2(-w * 0.26, 0.0), tail_len, 4.4, Color(1.0, 0.50, 0.14, 0.42))
		_draw_soft_tail(Vector2(-w * 0.24, 0.0), tail_len * 0.68, 2.4, Color(1.0, 0.84, 0.34, 0.68))
		_draw_soft_tail(Vector2(-w * 0.22, 0.0), tail_len * 0.40, 1.2, Color(1.0, 0.98, 0.88, 0.86))
		# Flickering thruster core flare
		var glow_tex := ART_RESOURCES.get_radial_glow()
		if glow_tex != null:
			var g_sz := w * 0.68 * flicker
			draw_texture_rect(glow_tex, Rect2(-w * 0.34 - g_sz * 0.5, -g_sz * 0.5, g_sz, g_sz), false, Color(1.0, 0.74, 0.26, 0.38))
		draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(1.0, 1.0, 1.0, 0.98))
		return


func _draw_cel_grenade() -> void:
	var progress := clampf(traveled / maxf(1.0, lob_distance), 0.0, 1.0)
	var arc_factor := sin(progress * PI)
	var lift := arc_factor * lob_arc_height
	# Dynamic ground shadow shrinks & softens as the ember orb climbs higher
	var shadow_scale := 1.0 - arc_factor * 0.36
	var shadow_alpha := 0.44 - arc_factor * 0.16
	FIELD.shadow(self, Vector2(0, 4), 30.0 * shadow_scale, shadow_alpha * 1.6)
	var local_lift := Vector2(0.0, -lift).rotated(-rotation)
	# 飛在空中的火球後面 the airborne orb
	_draw_soft_tail(local_lift, 26.0, 4.2, Color(1.0, 0.46, 0.12, 0.38))
	_draw_soft_tail(local_lift, 15.0, 2.0, Color(1.0, 0.86, 0.42, 0.60))
	draw_set_transform(local_lift, traveled * 0.024)
	var tex := SPRITE_LOADER.get_texture(R95_FX_GRENADE)
	if tex != null:
		var pulse := 1.0 + sin(head_animation_clock * 22.0) * 0.05
		var sz := clampf(36.0 * maxf(0.9, sprite_scale), 30.0, 50.0) * pulse
		var glow_tex := ART_RESOURCES.get_radial_glow()
		if glow_tex != null:
			draw_texture_rect(glow_tex, Rect2(-sz * 0.75, -sz * 0.75, sz * 1.5, sz * 1.5), false, Color(1.0, 0.54, 0.16, 0.34))
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1.0, 1.0, 1.0, 0.98))
		draw_set_transform(Vector2.ZERO)
		return


func _projectile_display_color() -> Color:
	if source_weapon_id == "boss_ring":
		return Color(1.0, 0.66, 1.0, 1.0)
	if target_group == "heroes" and MOBILE_TUNING.use_mobile_ui(_viewport_size_for_lod()):
		return Color(1.0, 0.44, 0.16, 1.0)
	return projectile_color


func _refresh_projectile_readability() -> void:
	readability_check_count += 1
	var next_mobile_readability := MOBILE_TUNING.use_mobile_ui(_viewport_size_for_lod())
	if next_mobile_readability == mobile_readability_active:
		return
	_apply_sprite()


func get_mobile_readability_debug_state() -> Dictionary:
	return {
		"mobile_readability": mobile_readability_active,
		"sprite_color": sprite.modulate if sprite != null else Color.TRANSPARENT,
		"glow_color": glow.modulate if glow != null else Color.TRANSPARENT,
	}


func _tick_projectile_vfx(delta: float) -> void:
	if motion_mode == "lob":
		_tick_lob_arc_vfx()
	if source_weapon_id == "boss_ring" and sprite != null:
		sprite.rotation += delta * 3.8
		if glow != null:
			glow.modulate.a = 0.46 + sin(traveled * 0.045) * 0.16
	if muzzle_flash == null or not muzzle_flash.visible:
		return
	muzzle_flash_timer = max(muzzle_flash_timer - delta, 0.0)
	var ratio: float = muzzle_flash_timer / 0.06
	muzzle_flash.modulate.a = 0.72 * ratio
	muzzle_flash.scale = muzzle_flash_base_scale * (0.72 + ratio * 0.28)
	if muzzle_flash_timer <= 0.0:
		muzzle_flash.visible = false


func _tick_lob_arc_vfx() -> void:
	var t: float = clamp(traveled / max(1.0, lob_distance), 0.0, 1.0)
	var lift: float = sin(t * PI) * lob_arc_height
	if sprite != null:
		sprite.position = Vector2(0.0, -lift)
	if glow != null:
		glow.position = Vector2(0.0, -lift * 0.34)


func _on_lob_landed() -> void:
	# R48: a lob outlives a hero freed mid-flight; pass no owner rather than a
	# freed one (the typed parameter rejects it and the blast was lost).
	var owner_node: Node = source if is_instance_valid(source) else null
	if not lob_explosion_stats.is_empty():
		EntityFactory.spawn_explosion(lob_target_position, lob_explosion_stats, owner_node)
	if not lob_hazard_stats.is_empty():
		EntityFactory.spawn_hazard_zone(lob_target_position, lob_hazard_stats, owner_node)
	if lob_cluster_count <= 1 or lob_cluster_radius <= 0.0 or lob_explosion_stats.is_empty():
		return
	for index in range(1, lob_cluster_count):
		var angle := TAU * float(index) / float(lob_cluster_count) + 0.37
		var distance := lob_cluster_radius * (0.62 + 0.2 * float(index % 2))
		var cluster_position := lob_target_position + Vector2.RIGHT.rotated(angle) * distance
		var cluster_stats := lob_explosion_stats.duplicate(true)
		cluster_stats["damage"] = float(cluster_stats.get("damage", damage)) * 0.58
		cluster_stats["area_radius"] = float(cluster_stats.get("area_radius", radius * 8.0)) * 0.58
		EntityFactory.spawn_delayed_explosion(cluster_position, cluster_stats, owner_node, 0.05 * float(index))


func _viewport_size_for_lod() -> Vector2:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		return viewport_size
	var window_size := DisplayServer.window_get_size()
	if window_size.x > 0 and window_size.y > 0:
		return Vector2(window_size)
	return Vector2(1280.0, 720.0)
