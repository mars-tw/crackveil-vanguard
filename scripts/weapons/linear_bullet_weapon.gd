extends "res://scripts/weapons/base_weapon.gd"

const EQUIP_VISUAL := preload("res://scripts/services/hero_equipment_visual_catalog.gd")
const SSS_VFX := preload("res://scripts/vfx/sss_elemental_vfx.gd")

func _process(delta: float) -> void:
	if not available():return
	if owner_player == null or data == null or not GameManager.game_running:
		return
	firing_clock += delta

	cooldown_timer -= delta
	if cooldown_timer > 0.0:
		return

	var target := find_nearest_enemy(data_float("range", 560.0))
	if target == null:
		return

	_fire_at(target)
	cooldown_timer = scaled_cooldown(data_float("cooldown", 1.0))


func _fire_at(target: Node2D) -> void:
	var base_direction: Vector2 = (target.global_position - owner_player.global_position).normalized()
	if base_direction == Vector2.ZERO:
		base_direction = Vector2.RIGHT

	var base_stats := _projectile_stats_for_fire()
	var is_leader_blade: bool = owner_player != null and owner_player.get("is_leader") == true and get_weapon_id() == "riftline_emitter"
	if is_leader_blade:
		var eq_vis := EQUIP_VISUAL.resolve_from_meta(MetaProgress)
		var blade_col: Color = eq_vis.get("core_color", Color(0.48, 0.92, 1.0))
		var blade_scale: float = float(eq_vis.get("core_scale", 1.0))
		base_stats["color"] = blade_col
		base_stats["sprite_scale"] = float(base_stats.get("sprite_scale", 1.0)) * blade_scale
		SSS_VFX.spawn_slash_flash(owner_player.get_parent(), owner_player.global_position, base_direction, blade_col, blade_scale)
		var pv := owner_player.get_node_or_null("Visual")
		if pv != null and pv.has_method("trigger_equipped_blade_flash"):
			pv.call("trigger_equipped_blade_flash", base_direction)
	var evolved_fan := int(base_stats.get("evo_rift_fan_level", 0)) > 0
	var projectile_count: int = max(1, data_int("projectile_count", 1))
	var spread_degrees: float = data_float("spread_degrees", 24.0)
	if evolved_fan:
		projectile_count = clamp(projectile_count, 12, 20)
		spread_degrees = max(spread_degrees, 60.0)
	var spread: float = deg_to_rad(min(spread_degrees, spread_degrees * 0.32 * float(projectile_count - 1)))
	if get_weapon_id() == "riftline_emitter" and not evolved_fan:
		spread = deg_to_rad(spread_degrees)
	for index in range(projectile_count):
		var angle_offset: float = 0.0
		if projectile_count > 1:
			angle_offset = -spread * 0.5 + spread * float(index) / float(projectile_count - 1)

		var direction: Vector2 = base_direction.rotated(angle_offset).normalized()
		var spawn_position: Vector2 = owner_player.global_position + direction * 20.0
		var shot_stats := base_stats.duplicate(true)
		# R94.2: where this shot sits in the fan (-1 left edge, 0 middle, 1 right edge); drawing only.
		shot_stats["fan_ratio"] = angle_offset / (spread * 0.5) if spread > 0.0001 else 0.0
		if evolved_fan and abs(angle_offset) > 0.001:
			shot_stats["damage"] = float(shot_stats.get("damage", 10.0)) * 0.82
			shot_stats["range"] = float(shot_stats.get("range", 520.0)) * 0.82
		var projectile := EntityFactory.spawn_projectile(spawn_position, direction, shot_stats, owner_player)
		register_projectile_spawn(projectile)

	register_trigger()
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("fire")


func _projectile_stats_for_fire() -> Dictionary:
	var stats := data_projectile_stats().duplicate(true)
	stats["damage"] = float(stats.get("damage", data_float("damage", 10.0))) * GameManager.get_outgoing_damage_multiplier(owner_player)
	return stats
