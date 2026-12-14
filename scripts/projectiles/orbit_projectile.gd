extends Area2D

const SPRITE_LOADER := preload("res://scripts/services/sprite_loader.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")

var owner_player: Node2D = null
var weapon_node: Node = null
var orbit_index: int = 0
var orbit_total: int = 1
var orbit_angle: float = 0.0
var stats: Dictionary = {}
var hit_cooldowns: Dictionary = {}
var is_active: bool = false
var hit_flash_timer: float = 0.0
var spark_cooldown: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var sprite: Sprite2D = null
var glow: Sprite2D = null
var trail: Line2D = null
var trail_art: Sprite2D = null


func _ready() -> void:
	_ensure_sprite()
	monitoring = false


func pool_on_acquire() -> void:
	is_active = true
	visible = true
	set_process(true)
	set_physics_process(true)
	monitoring = false
	if not is_in_group("projectiles"):
		add_to_group("projectiles")
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		shape_node.disabled = true


func pool_on_release() -> void:
	is_active = false
	visible = false
	set_process(false)
	set_physics_process(false)
	monitoring = false
	remove_from_group("projectiles")
	owner_player = null
	weapon_node = null
	stats = {}
	hit_cooldowns.clear()
	rotation = 0.0
	if sprite != null:
		sprite.rotation = 0.0
	if glow != null:
		glow.visible = false
	if trail != null:
		trail.visible = false
		trail.points = PackedVector2Array()
		trail.gradient = null
		trail.width_curve = null
	if trail_art != null:
		trail_art.visible = false
		trail_art.texture = null
	hit_flash_timer = 0.0
	spark_cooldown = 0.0
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		shape_node.disabled = true
	queue_redraw()


func pool_reset(args: Dictionary) -> void:
	setup(args.get("player", null), args.get("weapon", null), args.get("stats", {}), int(args.get("index", 0)), int(args.get("total", 1)))


func setup(player_node: Node2D, source_weapon: Node, effect_stats: Dictionary, index: int, total: int) -> void:
	owner_player = player_node
	weapon_node = source_weapon
	configure_orbit(index, total, effect_stats)


func configure_orbit(index: int, total: int, effect_stats: Dictionary) -> void:
	var index_changed: bool = orbit_index != index or orbit_total != max(1, total)
	orbit_index = index
	orbit_total = max(1, total)
	stats = effect_stats
	if index_changed:
		orbit_angle = TAU * float(orbit_index) / float(orbit_total)
	rotation = orbit_angle + PI * 0.5
	_apply_shape()
	_apply_sprite()


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	if owner_player == null or not is_instance_valid(owner_player):
		is_active = false
		EntityFactory.release_orbit_projectile(self)
		return

	var angular_speed: float = float(stats.get("orbit_angular_speed", 4.0))
	var orbit_radius: float = float(stats.get("orbit_radius", 58.0))
	orbit_angle += angular_speed * delta
	if int(stats.get("evo_shear_halo_level", 0)) > 0:
		orbit_radius += sin(orbit_angle * 2.0 + float(orbit_index)) * 9.0
	global_position = owner_player.global_position + Vector2.RIGHT.rotated(orbit_angle) * orbit_radius
	rotation = orbit_angle + PI * 0.5
	if str(owner_player.get("hero_id")) == "rift_captain":
		EntityFactory.boost_rift_constructs_near(global_position, float(stats.get("projectile_radius", 8.0)) + 14.0, 1.0)

	_tick_hit_cooldowns(delta)
	spark_cooldown = max(spark_cooldown - delta, 0.0)
	_damage_overlapping_enemies()
	_tick_hit_flash(delta)


func _tick_hit_cooldowns(delta: float) -> void:
	var expired: Array[int] = []
	for instance_id in hit_cooldowns.keys():
		hit_cooldowns[instance_id] = float(hit_cooldowns[instance_id]) - delta
		if float(hit_cooldowns[instance_id]) <= 0.0:
			expired.append(int(instance_id))

	for instance_id in expired:
		hit_cooldowns.erase(instance_id)


func _damage_overlapping_enemies() -> void:
	var max_targets: int = max(1, int(stats.get("pierce", 0)) + 1)
	var damaged_count: int = 0

	var projectile_radius: float = float(stats.get("projectile_radius", 8.0))
	var enemies: Array[Node2D] = EntityFactory.get_enemies_in_radius(global_position, projectile_radius + 24.0)
	for body in enemies:
		if damaged_count >= max_targets:
			return
		if body == null or not is_instance_valid(body) or not body.is_in_group("enemies"):
			continue
		var active_value: Variant = body.get("is_active")
		if active_value != null and not bool(active_value):
			continue
		var enemy_radius: float = float(body.get("radius"))
		var hit_distance: float = projectile_radius + enemy_radius
		if global_position.distance_squared_to(body.global_position) > hit_distance * hit_distance:
			continue

		var hit_key := _hit_key_for(body)
		if hit_cooldowns.has(hit_key):
			continue

		if int(stats.get("orbit_resonance_level", 0)) > 0 and body.has_method("apply_status_effect"):
			body.apply_status_effect("vulnerable", 1.35, 0.2)
		if int(stats.get("evo_shear_halo_level", 0)) > 0 and body.has_method("apply_status_effect"):
			body.apply_status_effect("slow", 0.9, 0.22)

		if body.has_method("take_damage"):
			var applied_damage: float = float(body.take_damage(float(stats.get("damage", 8.0)) * GameManager.get_outgoing_damage_multiplier(owner_player), global_position))
			var weapon_id := ""
			if weapon_node != null and is_instance_valid(weapon_node) and weapon_node.has_method("get_weapon_id"):
				weapon_id = str(weapon_node.get_weapon_id())
			GameManager.record_weapon_damage(owner_player, weapon_id, applied_damage,"",body)
			hit_cooldowns[hit_key] = float(stats.get("hit_interval", 0.42))
			damaged_count += 1
			hit_flash_timer = 0.09
			_spawn_hit_spark()
			if weapon_node != null and is_instance_valid(weapon_node) and weapon_node.has_method("register_orbit_hit"):
				weapon_node.register_orbit_hit()


func _spawn_hit_spark() -> void:
	if spark_cooldown > 0.0:
		return
	spark_cooldown = 0.08
	if _uses_captain_cel_blade():
		# Enemy.register_hit already supplies the directional contact star.
		# A second 72 px bitmap on every orbit hit buried the small target.
		return
	var impact_path := str(stats.get("impact_sprite_path", ""))
	if impact_path != "":
		# Kept on the successful overlap/hit branch so the impact art cannot fire
		# before damage or independently of the active hitbox.
		EntityFactory.spawn_death_burst(global_position, Color.WHITE, 0.75, "r24_weapon_impact", impact_path)
	else:
		var color: Color = stats.get("color", Color(0.8, 0.9, 1.0))
		EntityFactory.spawn_death_burst(global_position, color.lerp(Color(1.0, 0.94, 0.56), 0.56), 0.72, "spark")


func _tick_hit_flash(delta: float) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = max(hit_flash_timer - delta, 0.0)
	var color: Color = stats.get("color", Color(0.8, 0.9, 1.0))
	var ratio := hit_flash_timer / 0.09 if hit_flash_timer > 0.0 else 0.0
	var display_color := Color.WHITE
	if ratio > 0.0:
		display_color = Color(1.0, 0.72, 0.34).lerp(Color.WHITE, ratio)
	if sprite != null:
		sprite.modulate = display_color
	if glow != null:
		glow.modulate = Color(color.r, color.g, color.b, 0.34 + ratio * 0.34)
	if _uses_captain_cel_blade():
		queue_redraw()


func _hit_key_for(body: Node) -> int:
	if body != null and body.has_method("get_hit_token"):
		return int(body.get_hit_token())
	return int(body.get_instance_id())


func _apply_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return

	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape_node.shape = circle
	circle.radius = float(stats.get("projectile_radius", 8.0))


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

	trail = get_node_or_null("Trail") as Line2D
	if trail == null:
		trail = Line2D.new()
		trail.name = "Trail"
		add_child(trail)
	trail.material = ART_RESOURCES.get_additive_material()
	trail.z_index = -3
	trail.width = 5.0
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.joint_mode = Line2D.LINE_JOINT_ROUND

	trail_art = get_node_or_null("TrailArt") as Sprite2D
	if trail_art == null:
		trail_art = Sprite2D.new()
		trail_art.name = "TrailArt"
		add_child(trail_art)
	trail_art.centered = true
	trail_art.z_index = -1
	trail_art.visible = false

	sprite = get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)
	sprite.centered = true


func _apply_sprite() -> void:
	_ensure_sprite()
	if _uses_captain_cel_blade():
		sprite.visible = false
		glow.visible = false
		trail_art.visible = false
		trail.visible = false
		trail.material = null
		trail.width = 2.5
		trail.default_color = Color(0.66, 0.95, 1.0, 0.42)
		trail.gradient = null
		trail.points = PackedVector2Array()
		queue_redraw()
		return
	var sprite_path: String = str(stats.get("orbit_sprite_path", R96_FX_ORBIT_BLADE))
	if sprite_path == "" or sprite_path == "res://assets/sprites/proj_blade.png":
		sprite_path = R96_FX_ORBIT_BLADE
	var alternate_path := str(stats.get("orbit_alternate_sprite_path", ""))
	if alternate_path != "" and orbit_index % 2 == 1:
		sprite_path = alternate_path
	var texture: Texture2D = SPRITE_LOADER.get_texture(sprite_path)
	if texture == null:
		sprite.visible = false
		return
	sprite.visible = true
	sprite.modulate = Color.WHITE
	var projectile_radius: float = float(stats.get("projectile_radius", 8.0))
	var is_r96_saber := sprite_path == R96_FX_ORBIT_BLADE
	SPRITE_LOADER.fit_sprite(sprite, texture, projectile_radius * (4.8 if is_r96_saber else 4.2), float(stats.get("sprite_scale", 1.0)))
	var trail_path := "" if is_r96_saber else str(stats.get("trail_sprite_path", ""))
	if trail_art != null and trail_path != "":
		var trail_texture := SPRITE_LOADER.get_texture(trail_path)
		trail_art.visible = trail_texture != null
		if trail_texture != null:
			trail_art.texture = trail_texture
			trail_art.modulate = Color(1.0, 1.0, 1.0, 0.64)
			trail_art.position = Vector2(-projectile_radius * 0.7, 0.0)
			ART_RESOURCES.fit_sprite(trail_art, trail_texture, projectile_radius * 5.8)
	elif trail_art != null:
		trail_art.visible = false
	var color: Color = Color(0.45, 0.92, 1.0) if is_r96_saber else stats.get("color", Color(0.8, 0.9, 1.0))
	if glow != null:
		glow.visible = true
		glow.modulate = Color(color.r, color.g, color.b, 0.28 if is_r96_saber else 0.34)
		ART_RESOURCES.fit_sprite(glow, ART_RESOURCES.get_radial_glow(), projectile_radius * (7.2 if is_r96_saber else 8.8))
	if trail != null:
		trail.visible = true
		trail.width = clamp(projectile_radius * (0.72 if is_r96_saber else 0.82), 3.0, 8.0)
		trail.default_color = Color.WHITE
		var gradient := Gradient.new()
		gradient.set_color(0, Color(color.r, color.g, color.b, 0.0))
		gradient.set_color(1, Color(color.r, color.g, color.b, 0.48 if is_r96_saber else 0.42))
		gradient.add_point(0.58, Color(color.r, color.g, color.b, 0.18))
		trail.gradient = gradient
		var t_curve := Curve.new()
		t_curve.add_point(Vector2(0.0, 0.08))
		t_curve.add_point(Vector2(0.6, 0.55))
		t_curve.add_point(Vector2(1.0, 1.0))
		trail.width_curve = t_curve
		var length := projectile_radius * 4.0
		var arc_height := projectile_radius * 0.42
		trail.points = PackedVector2Array([
			Vector2(-length, -arc_height),
			Vector2(-length * 0.58, -arc_height * 0.52),
			Vector2(-length * 0.18, 0.0),
			Vector2.ZERO
		])


const R96_FX_ORBIT_BLADE := "res://assets/art/r95/attack_orbit_blade.webp"


func _uses_captain_cel_blade() -> bool:
	return owner_player != null and is_instance_valid(owner_player) and str(owner_player.get("hero_id")) == "rift_captain"


func _draw() -> void:
	if not is_active or not _uses_captain_cel_blade():
		return
	var tex := SPRITE_LOADER.get_texture(R96_FX_ORBIT_BLADE)
	if tex != null:
		var r_scale := clampf(float(stats.get("projectile_radius", 8.0)) / 8.0, 0.85, 1.6)
		var bw := 46.0 * r_scale
		var bh := bw * 0.5
		var hit_ratio := clampf(hit_flash_timer / 0.09, 0.0, 1.0)
		var aura_c := Color(0.45, 0.92, 1.0).lerp(Color(1.0, 0.86, 0.42), hit_ratio)
		var glow_tex := ART_RESOURCES.get_radial_glow()
		if glow_tex != null:
			draw_texture_rect(glow_tex, Rect2(-bw * 0.62, -bh * 0.9, bw * 1.24, bh * 1.8), false, Color(aura_c.r, aura_c.g, aura_c.b, 0.24 + hit_ratio * 0.26))
		# Smooth tapered orbital energy wake behind the saber
		var wake_tip := Vector2(-bw * 0.96, -bh * 0.24)
		var wake_head_top := Vector2(-bw * 0.16, -bh * 0.14)
		var wake_head_bot := Vector2(-bw * 0.16, bh * 0.10)
		var wake_tail_c := Color(aura_c.r, aura_c.g, aura_c.b, 0.0)
		var wake_head_c := Color(aura_c.r, aura_c.g, aura_c.b, 0.44)
		draw_polygon(PackedVector2Array([wake_tip, wake_head_top, wake_head_bot]), PackedColorArray([wake_tail_c, wake_head_c, wake_head_c]))
		var core_tip := Vector2(-bw * 0.68, -bh * 0.14)
		var core_top := Vector2(-bw * 0.12, -bh * 0.05)
		var core_bot := Vector2(-bw * 0.12, bh * 0.04)
		var core_tail_c := Color(0.92, 0.99, 1.0, 0.0)
		var core_head_c := Color(0.92, 0.99, 1.0, 0.62)
		draw_polygon(PackedVector2Array([core_tip, core_top, core_bot]), PackedColorArray([core_tail_c, core_head_c, core_head_c]))
		var tint := Color(1.0, 1.0, 1.0, 0.98).lerp(Color(1.0, 0.94, 0.68, 1.0), hit_ratio)
		draw_texture_rect(tex, Rect2(-bw * 0.5, -bh * 0.5, bw, bh), false, tint)
		return
	var blade := PackedVector2Array([Vector2(19.0, -1.0), Vector2(7.0, -5.0), Vector2(-10.0, -3.0), Vector2(-15.0, 3.0), Vector2(0.0, 2.0), Vector2(13.0, 4.0)])
	var outline := PackedVector2Array([Vector2(21.0, -1.0), Vector2(8.0, -6.5), Vector2(-11.0, -4.5), Vector2(-18.0, 4.0), Vector2(0.0, 3.5), Vector2(14.0, 5.5)])
	draw_colored_polygon(outline, Color(0.03, 0.06, 0.08, 0.97))
	draw_colored_polygon(blade, Color(0.73, 0.96, 1.0) if hit_flash_timer <= 0.0 else Color(1.0, 0.94, 0.61))
	draw_line(Vector2(-10.0, -2.5), Vector2(19.0, -1.0), Color(1.0, 1.0, 0.98), 1.8, true)
	draw_line(Vector2(-22.0, 3.0), Vector2(-14.0, 1.0), Color(0.04, 0.045, 0.04), 5.2, true)
	draw_line(Vector2(-22.0, 3.0), Vector2(-14.0, 1.0), Color(1.0, 0.71, 0.25), 2.5, true)
