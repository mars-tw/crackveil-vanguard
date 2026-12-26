class_name Hero
extends CharacterBody2D

signal spell_impact(origin:Vector2, target:Vector2, spirit:bool)

func _reach() -> float:
	match MetaProgress.captain_path:
		"necromancer":return 480.0
		"storm":return 420.0
	return AUTO_CLEAVE_RANGE

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const HAPTICS := preload("res://scripts/services/haptics.gd")
const COMBAT_FEEDBACK := preload("res://scripts/vfx/combat_feedback.gd")
const DAMAGE_NUMBER_METRICS := preload("res://scripts/vfx/damage_number.gd")
const BONUS_STAGE_CATALOG := preload("res://scripts/services/bonus_stage_catalog.gd")

const LEADER_CAMERA_ZOOM := Vector2(1.28, 1.28)
const LEADER_THREAT_CAMERA_ZOOM := Vector2(1.12, 1.12)
const LEADER_CAMERA_ZOOM_LERP_SPEED := 7.5
const RIFT_PULSE_COOLDOWN := 2.35
const RIFT_PULSE_RANGE := 360.0
const RIFT_PULSE_HALF_ANGLE := deg_to_rad(69.0)
const RIFT_PULSE_DAMAGE := 72.0
const RIFT_PULSE_KNOCKBACK := 108.0
const RIFT_PULSE_SLOW_DURATION := 0.55
const RIFT_PULSE_SLOW_STRENGTH := 0.34
const RIFT_PULSE_MAX_TARGETS := 48
const AUTO_CLEAVE_COOLDOWN := 0.40
const AUTO_CLEAVE_RANGE := 220.0
const AUTO_CLEAVE_HALF_ANGLE := deg_to_rad(57.5)
const AUTO_CLEAVE_DAMAGE := 26.0
const MOMENTUM_CHARGE_SECONDS := 1.15
const COMBO_ANIMATIONS: Array[StringName] = [&"attack_combo_a", &"attack_combo_b", &"attack_combo_finisher"]
const CHANNEL_HOLD_THRESHOLD := 0.23
const CHANNEL_INTERVAL := 0.34
const CHANNEL_MAX_ENERGY := 180.0
const CHANNEL_ENERGY_COST := 8.0
const CHANNEL_START_ENERGY := 16.0
const CHANNEL_ENERGY_REGEN := 32.0
const CHANNEL_RANGE := 280.0
const CHANNEL_DAMAGE := 38.0
const AUTO_CHANNEL_TRIGGER_RANGE := 360.0
const AUTO_CHANNEL_START_ENERGY := 80.0
const AUTO_CHANNEL_STOP_ENERGY := 40.0
const DRAW_CUT_STEP_MAX := 200.0
const DRAW_CUT_STEP_TARGET_RANGE := RIFT_PULSE_RANGE + DRAW_CUT_STEP_MAX - 24.0
const DRAW_CUT_ANTICIPATION_SECONDS := 2.0 / 18.0
const EMPTY_AUTO_CLEAVE_RETRY := 0.08
const DASH_COOLDOWN := 3.0
const DASH_DURATION := 0.24
const DASH_SPEED_MULT := 2.65

@export var weapon_catalog: Resource = preload("res://resources/weapons/weapon_catalog.tres")
@export var invulnerability_time: float = 0.65

var hero_data: Resource = null
var squad_manager: Node = null
var is_leader: bool = false
var formation_index: int = 0
var hero_id: String = ""
var display_name: String = "裂隙隊員"
var passive_id: String = ""
var passive_value: float = 0.0
var max_hp: float = 100.0
var current_hp: float = 100.0
# R94 A2：等級血量已套用到哪一級、加了多少（以角色原始 HP 計，未乘局外倍率）。
var level_hp_level: int = 0
var level_hp_bonus_raw: float = 0.0
var temporary_shield_hp: float = 0.0
var temporary_shield_timer: float = 0.0
var move_speed: float = 220.0
var pickup_radius: float = 80.0
var hit_radius: float = 13.0
var invulnerability_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_active_timer: float = 0.0
var dash_direction: Vector2 = Vector2.RIGHT
var last_move_direction: Vector2 = Vector2.RIGHT
var desired_velocity: Vector2 = Vector2.ZERO
var movement_slow_timer: float = 0.0
var movement_slow_strength: float = 0.0
var weapons: Dictionary = {}
var weapon_order: Array[String] = []
var is_alive: bool = true
var facing_refresh_timer: float = 0.0
var cached_facing_enemy: Node2D = null
var cached_facing_token: int = 0
var screen_shake_timer: float = 0.0
var screen_shake_duration: float = 0.0
var screen_shake_strength: float = 0.0
var active_ability_cooldown_timer: float = 0.0
var active_ability_cast_count: int = 0
var active_ability_pending: bool = false
var pending_active_ability_direction: Vector2 = Vector2.RIGHT
var active_ability_queued: bool = false
var active_ability_queue_timer: float = 0.0
var auto_cleave_cooldown_timer: float = 0.15
var auto_cleave_pending: bool = false
var pending_cleave_direction: Vector2 = Vector2.RIGHT
var pending_ability_charge: float = 0.0
var momentum_charge: float = 0.0
var auto_cleave_count: int = 0
var auto_cleave_hit_count: int = 0
var active_ability_hit_count: int = 0
var cleave_kills_total: int = 0
var last_cleave_hit_count: int = 0
var last_cleave_kill_count: int = 0
var peak_cleave_hit_count: int = 0
var impact_feedback_cooldown: float = 0.0
var charge_draw_timer: float = 0.0
var reclaim_generation: int = 0
var death_finalized: bool = false
var combo_index: int = 0
var pending_combo_index: int = 0
var combo_impact_counts: Array[int] = [0, 0, 0]
var attack_direction_lock := Vector2.RIGHT
var active_ability_touch_held: bool = false
var active_ability_hold_timer: float = 0.0
var channel_energy: float = CHANNEL_MAX_ENERGY
var channel_active: bool = false
var channel_exhausted: bool = false
var channel_pending: bool = false
var channel_reserved_energy: float = 0.0
var channel_cooldown_timer: float = 0.0
var channel_impacts: int = 0
var channel_hits: int = 0
var channel_energy_spent: float = 0.0
var channel_effect_started: bool = false
var auto_channel_enabled: bool = false
var auto_channel_active: bool = false
var auto_channel_user_override: bool = false
var auto_channel_actions: int = 0
var auto_channel_scan_timer: float = 0.0
var auto_channel_has_target: bool = false
var auto_channel_manual_guard: float = 0.0
var draw_cut_step_active := false
var draw_cut_step_direction := Vector2.RIGHT
var draw_cut_step_remaining := 0.0
var draw_cut_step_timer := 0.0
var draw_cut_step_target: Node2D = null
var draw_cut_step_token := 0
var draw_cut_step_distance := 0.0
var draw_cut_step_total_distance := 0.0
var draw_cut_assisted_casts := 0
var draw_cut_step_aborts := 0
var draw_cut_step_last_reason := "idle"
var active_ability_empty_impacts := 0
var auto_cleave_target_queries := 0
var cleave_candidate_checks := 0
var cleave_cone_sqrt_calls := 0
var presentation_cached_ref: WeakRef = null
var presentation_cached_arena_id := 0
var presentation_cached_generation := -1
var presentation_retry_msec := 0
var presentation_lookups := 0
var presentation_ready_checks := 0

@onready var visual: Node2D = $Visual
@onready var weapons_root: Node2D = $Weapons
@onready var camera: Camera2D = $Camera2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("heroes")
	_connect_visual_animation_signals()


func _connect_visual_animation_signals() -> void:
	if visual == null:
		return
	var impact_callback := Callable(self, "_on_visual_attack_impact")
	if visual.has_signal("attack_impact") and not visual.is_connected("attack_impact", impact_callback):
		visual.connect("attack_impact", impact_callback)
	var death_callback := Callable(self, "_on_visual_death_finished")
	if visual.has_signal("death_finished") and not visual.is_connected("death_finished", death_callback):
		visual.connect("death_finished", death_callback)
	var pause_callback := Callable(self, "_on_combat_pause_changed")
	if not GameManager.pause_changed.is_connected(pause_callback):
		GameManager.pause_changed.connect(pause_callback)
	# R94 A2：局內升級當下就補上等級血量（不等下一個物理格）。
	if not GameManager.level_flash_requested.is_connected(_sync_level_hp):
		GameManager.level_flash_requested.connect(_sync_level_hp)


func setup(new_hero_data: Resource, new_squad_manager: Node, leader_flag: bool, slot_index: int) -> void:
	hero_data = new_hero_data.duplicate(true) if new_hero_data != null else null
	squad_manager = new_squad_manager
	is_leader = leader_flag
	formation_index = slot_index
	_apply_hero_data()
	reset_for_run()
	_configure_controller()


func _apply_hero_data() -> void:
	if hero_data == null:
		return

	hero_id = str(hero_data.get("id"))
	display_name = str(hero_data.get("display_name"))
	passive_id = str(hero_data.get("passive_id"))
	passive_value = float(hero_data.get("passive_value"))
	max_hp = float(hero_data.get("max_hp"))
	level_hp_level = 0
	level_hp_bonus_raw = 0.0
	move_speed = float(hero_data.get("move_speed"))
	pickup_radius = float(hero_data.get("pickup_radius"))
	hit_radius = float(hero_data.get("hit_radius"))
	name = hero_id

	if visual != null:
		if visual.has_method("configure_visual"):
			visual.configure_visual(
				str(hero_data.get("sprite_path")),
				float(hero_data.get("sprite_scale")),
				hit_radius + 2.0,
				hero_data.get("body_color"),
				hero_data.get("core_color")
			)
		else:
			visual.set("body_color", hero_data.get("body_color"))
			visual.set("core_color", hero_data.get("core_color"))

	var shape_node := collision_shape
	if shape_node != null:
		var circle := CircleShape2D.new()
		circle.radius = hit_radius
		shape_node.shape = circle

	if camera != null:
		camera.enabled = is_leader
		if is_leader:
			camera.zoom = _leader_camera_zoom()
			camera.make_current()
		else:
			camera.zoom = Vector2.ONE


func reset_for_run() -> void:
	_stop_channel(true)
	_end_draw_cut_step("reset")
	draw_cut_step_distance = 0.0
	draw_cut_step_total_distance = 0.0
	draw_cut_assisted_casts = 0
	draw_cut_step_aborts = 0
	active_ability_empty_impacts = 0
	auto_cleave_target_queries = 0
	cleave_candidate_checks = 0
	cleave_cone_sqrt_calls = 0
	presentation_cached_ref = null
	presentation_cached_generation = -1
	presentation_retry_msec = 0
	presentation_lookups = 0
	presentation_ready_checks = 0
	combo_index = 0
	pending_combo_index = 0
	combo_impact_counts = [0, 0, 0]
	attack_direction_lock = Vector2.RIGHT
	active_ability_touch_held = false
	active_ability_hold_timer = 0.0
	channel_energy = CHANNEL_MAX_ENERGY
	channel_exhausted = false
	channel_cooldown_timer = 0.0
	channel_impacts = 0
	channel_hits = 0
	channel_energy_spent = 0.0
	auto_channel_active = false
	auto_channel_actions = 0
	auto_channel_scan_timer = 0.0
	auto_channel_has_target = false
	auto_channel_manual_guard = 0.0
	if not auto_channel_user_override:
		auto_channel_enabled = false
	reclaim_generation += 1
	current_hp = max_hp
	_sync_level_hp()
	temporary_shield_hp = 0.0
	temporary_shield_timer = 0.0
	invulnerability_timer = 0.0
	last_move_direction = Vector2.RIGHT
	desired_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	screen_shake_timer = 0.0
	screen_shake_duration = 0.0
	screen_shake_strength = 0.0
	active_ability_cooldown_timer = 0.0
	active_ability_cast_count = 0
	active_ability_pending = false
	active_ability_queued = false
	active_ability_queue_timer = 0.0
	auto_cleave_cooldown_timer = 0.15
	auto_cleave_pending = false
	pending_ability_charge = 0.0
	momentum_charge = 0.0
	auto_cleave_count = 0
	auto_cleave_hit_count = 0
	active_ability_hit_count = 0
	cleave_kills_total = 0
	last_cleave_hit_count = 0
	last_cleave_kill_count = 0
	peak_cleave_hit_count = 0
	impact_feedback_cooldown = 0.0
	pending_active_ability_direction = Vector2.RIGHT
	death_finalized = false
	movement_slow_timer = 0.0
	movement_slow_strength = 0.0
	is_alive = true
	if collision_shape != null:
		collision_shape.set_deferred("disabled", false)
	if not is_in_group("heroes"):
		add_to_group("heroes")
	if is_leader and not is_in_group("players"):
		add_to_group("players")
	if visual != null:
		visual.visible = true
		visual.modulate = Color.WHITE
		if visual.has_method("reset_facing_direction"):
			visual.reset_facing_direction()
		if visual.has_method("_resume_locomotion"):
			visual.call("_resume_locomotion")
	if camera != null:
		camera.offset = Vector2.ZERO
		if is_leader:
			camera.zoom = _leader_camera_zoom()
	_clear_weapons()
	_equip_starting_weapons()
	set_physics_process(true)
	set_process(true)


func _clear_weapons() -> void:
	weapons.clear()
	weapon_order.clear()
	if weapons_root == null:
		return

	for child in weapons_root.get_children():
		child.set_process(false)
		child.set_physics_process(false)
		if child.has_method("release_owned_nodes"):
			child.release_owned_nodes()
		child.free()


func _equip_starting_weapons() -> void:
	if hero_data == null:
		return

	var starting_weapon_ids: PackedStringArray = hero_data.get("starting_weapon_ids")
	for weapon_id in starting_weapon_ids:
		unlock_weapon(str(weapon_id))


func _configure_controller() -> void:
	for child in get_children():
		if child.is_in_group("hero_controllers"):
			child.queue_free()

	if is_leader:
		var controller := preload("res://scripts/heroes/player_controller.gd").new()
		controller.name = "PlayerController"
		add_child(controller)
		controller.setup(self)
	else:
		var follower := preload("res://scripts/heroes/follower_controller.gd").new()
		follower.name = "FollowerController"
		add_child(follower)
		follower.setup(self, squad_manager, formation_index)


func _physics_process(delta: float) -> void:
	if not is_alive:
		return
	if level_hp_level != GameManager.level:
		_sync_level_hp()

	if desired_velocity.length_squared() > 1.0:
		last_move_direction = desired_velocity.normalized()

	_tick_movement_slow(delta)
	var target_vel := desired_velocity.limit_length(move_speed * 1.35) * _movement_multiplier()
	if GameManager.gear_effects.enabled:
		target_vel *= GameManager.gear_effects.speed(is_leader)
	# R68: Smooth velocity damping removes micro-twitching on mobile touch & follower arrival
	# while remaining ultra-snappy (~0.06s full ramp).
	var accel := maxf(move_speed * 16.0, 1800.0)
	velocity = velocity.move_toward(target_vel, accel * delta)
	var stepping := _draw_cut_step_valid() and desired_velocity.length_squared() < 16.0
	if stepping:
		velocity = draw_cut_step_direction * minf(draw_cut_step_remaining / maxf(delta, 0.0001), DRAW_CUT_STEP_MAX / DRAW_CUT_ANTICIPATION_SECONDS)
	var previous_position := global_position
	move_and_slide()
	_constrain_to_stage()
	if stepping:
		var distance := maxf(0.0, (global_position - previous_position).dot(draw_cut_step_direction))
		draw_cut_step_distance += distance
		draw_cut_step_total_distance += distance
		draw_cut_step_remaining = maxf(0.0, draw_cut_step_remaining - distance)
		draw_cut_step_timer -= delta
		if draw_cut_step_timer <= 0.0 or draw_cut_step_remaining <= 0.01:
			_end_draw_cut_step("anticipation_complete")
	_update_facing(delta)

	if invulnerability_timer > 0.0:
		invulnerability_timer = max(invulnerability_timer - delta, 0.0)
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	if dash_active_timer > 0.0:
		dash_active_timer = maxf(0.0, dash_active_timer - delta)
		velocity = dash_direction * move_speed * DASH_SPEED_MULT
		move_and_slide()
		if is_leader and dash_active_timer<=0.0:
			GameManager.gear_effects.on_dash_end()
	if temporary_shield_timer > 0.0:
		temporary_shield_timer = max(temporary_shield_timer - delta, 0.0)
		if temporary_shield_timer <= 0.0:
			if temporary_shield_hp>0.0:
				GameManager.gear_effects.on_shield_end(self)
			temporary_shield_hp = 0.0


func _process(delta: float) -> void:
	_tick_active_ability_cooldown(delta)
	_tick_captain_cleave(delta)
	_update_flash()
	_update_camera_zoom(delta)
	_update_camera_shake(delta)


func set_move_direction(direction: Vector2) -> void:
	if direction.length() < 0.12:
		desired_velocity = Vector2.ZERO
		return
	desired_velocity = direction.limit_length(1.0) * move_speed


func get_dash_cooldown_duration() -> float:
	var skill_red := float(MetaProgress.get_talent_skill_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_skill_cd_reduction") else 0.0
	var seconds := maxf(1.0, DASH_COOLDOWN * (1.0 - clampf(skill_red, 0.0, 0.25)))
	return GameManager.gear_effects.cooldown("dash",seconds * GameManager.dash_research) if is_leader else seconds


func get_dash_invulnerability_duration() -> float:
	var invuln_bonus := float(MetaProgress.get_talent_dodge_invuln_bonus()) if MetaProgress != null and MetaProgress.has_method("get_talent_dodge_invuln_bonus") else 0.0
	return DASH_DURATION + 0.08 + clampf(invuln_bonus, 0.0, 0.25)


func get_dodge_shield_amount(perfect_dodge: bool) -> float:
	var bonus := float(MetaProgress.get_talent_dodge_shield_bonus()) if MetaProgress != null and MetaProgress.has_method("get_talent_dodge_shield_bonus") else 0.0
	if perfect_dodge:
		return max_hp * 0.15 + bonus + (5*GameManager.gear_effects.v("base05")+8*GameManager.gear_effects.v("d12") if is_leader else 0.0)
	return bonus


func try_dash_dodge() -> bool:
	if not is_alive or dash_cooldown_timer > 0.0 or dash_active_timer > 0.0:
		return false
	dash_direction = desired_velocity.normalized() if desired_velocity.length() > 10.0 else get_facing_direction()
	if dash_direction == Vector2.ZERO:
		dash_direction = Vector2.RIGHT
	dash_active_timer = DASH_DURATION
	dash_cooldown_timer = get_dash_cooldown_duration()
	invulnerability_timer = maxf(invulnerability_timer, get_dash_invulnerability_duration())
	var perfect_dodge := false
	if is_inside_tree():
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Node2D and is_instance_valid(enemy):
				if (enemy as Node2D).global_position.distance_to(global_position) <= 96.0:
					perfect_dodge = true
					break
	var shield_amount := get_dodge_shield_amount(perfect_dodge)
	if perfect_dodge:
		add_temporary_shield(shield_amount,2.0)
		if is_leader:
			GameManager.gear_effects.on_dodge()
		if MetaProgress != null and MetaProgress.has_method("record_perfect_dodge"):
			MetaProgress.record_perfect_dodge()
		if EntityFactory != null and EntityFactory.has_method("spawn_death_burst"):
			EntityFactory.spawn_death_burst(global_position, Color(1.0, 0.85, 0.32), 1.55)
		if GameManager != null and GameManager.has_method("show_toast"):
			GameManager.show_toast("極限閃避！獲得護盾", "verdict", false)
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("combo", false, -3.0, 1.25)
	else:
		if shield_amount > 0.0:
			add_temporary_shield(shield_amount,2.0)
		if EntityFactory != null and EntityFactory.has_method("spawn_death_burst"):
			EntityFactory.spawn_death_burst(global_position, Color(0.45, 0.85, 1.0), 1.2)
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("ui_click", false, -4.0, 1.35)
	if GameManager != null and GameManager.has_method("request_combat_impact"):
		GameManager.request_combat_impact(2.4 if perfect_dodge else 1.6, 0.015)
	return true


func get_dash_cooldown_remaining() -> float:
	return dash_cooldown_timer


func revive_in_place() -> void:
	# R93：看廣告「滿血原地復活」。_die() 與 _finalize_death() 關掉的東西要全部開回來，
	# 否則隊長留在倒地動畫、沒有碰撞、不吃搖桿，畫面停在 HP 0/0（稽核重現 2 次）。
	# HP 上限沿用本局的建構：局內升級加的上限都已累積在 max_hp 裡，不回到初始值。
	death_finalized = false
	is_alive = true
	if max_hp <= 0.0 and hero_data != null:
		max_hp = maxf(1.0, float(hero_data.get("max_hp")))
	current_hp = max_hp
	invulnerability_timer = 3.0
	dash_cooldown_timer = 0.0
	if is_leader:
		# R94 A2：看廣告原地復活，手機原生版震一下。
		HAPTICS.pulse("revive")
	velocity = Vector2.ZERO
	desired_velocity = Vector2.ZERO
	if not is_in_group("heroes"):
		add_to_group("heroes")
	if is_leader and not is_in_group("players"):
		add_to_group("players")
	if collision_shape != null:
		collision_shape.set_deferred("disabled", false)
	set_process(true)
	set_physics_process(true)
	if weapons_root != null:
		for child in weapons_root.get_children():
			child.set_process(true)
			child.set_physics_process(true)
			if child.has_method("mark_dirty"):
				child.mark_dirty()
	if visual != null:
		visual.visible = true
		visual.modulate = Color.WHITE
		if visual.has_method("_resume_locomotion"):
			visual.call("_resume_locomotion")
	if camera != null and is_leader:
		camera.enabled = true
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("recompute_bonds"):
		squad_manager.recompute_bonds()
	queue_redraw()
	if is_inside_tree():
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Node2D and is_instance_valid(enemy):
				if (enemy as Node2D).global_position.distance_to(global_position) <= 280.0 and enemy.has_method("take_damage"):
					# R93：Enemy.take_damage 第二個參數是傷害來源位置；原本傳 true 會直接報錯，清場那段沒執行。
					enemy.take_damage(999.0, global_position)


func _input(event: InputEvent) -> void:
	if not is_leader or hero_id != "rift_captain" or not is_alive:
		return
	if event.is_action_released("active_ability") and not active_ability_touch_held:
		active_ability_hold_timer = 0.0
		channel_exhausted = false
		_stop_channel()


func _on_combat_pause_changed(_visible_manual_pause: bool) -> void:
	# Scene replacement can emit pause_changed after this actor left the tree
	# but before deferred freeing. get_tree() itself reports an error then.
	if not is_inside_tree():
		return
	if get_tree().paused:
		_end_draw_cut_step("pause")
		active_ability_touch_held = false
		active_ability_hold_timer = 0.0
		channel_exhausted = false
		_stop_channel()


func set_desired_velocity(new_velocity: Vector2) -> void:
	# R37: a member pinned by a shadow lance holds still until the strike.
	desired_velocity = Vector2.ZERO if pinned_until > Time.get_ticks_msec() else new_velocity

# R37: game-clock deadline (ms) a shadow lance pins this member in place.
var pinned_until := 0


func apply_movement_slow(duration: float, strength: float) -> void:
	if not is_alive:
		return
	if is_leader:
		duration *= 1.0-0.05*GameManager.gear_effects.v("base21")
	movement_slow_timer = max(movement_slow_timer, duration)
	movement_slow_strength = max(movement_slow_strength, clamp(strength, 0.0, 0.65))


func _tick_movement_slow(delta: float) -> void:
	if movement_slow_timer <= 0.0:
		movement_slow_strength = 0.0
		return
	movement_slow_timer = max(movement_slow_timer - delta, 0.0)
	if movement_slow_timer <= 0.0:
		movement_slow_strength = 0.0


func _movement_multiplier() -> float:
	var formation_speed := 1.0
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_formation_speed_multiplier"):
		formation_speed = float(squad_manager.get_formation_speed_multiplier())
	var meta_speed := 1.0
	if MetaProgress != null and MetaProgress.has_method("get_move_speed_multiplier"):
		meta_speed = clampf(float(MetaProgress.get_move_speed_multiplier()), 1.0, 1.35)
	var mode_speed := 1.0
	if GameManager != null:
		if GameManager.special_mode == "bonus":
			mode_speed = 1.0 + BONUS_STAGE_CATALOG.MOVE_SPEED_BONUS
		elif GameManager.special_mode == "daily_rift" and GameManager.daily_rift_id == "rift_gale":
			mode_speed = 1.25
	return (1.0 - clamp(movement_slow_strength, 0.0, 0.65)) * formation_speed * meta_speed * mode_speed * (GameManager.carry_speed if is_leader else 1.0)


func get_facing_direction() -> Vector2:
	return get_visual_facing_direction()


func get_locomotion_facing_direction() -> Vector2:
	# A direction key and Space may arrive in the same controller tick.
	if desired_velocity.length_squared() > 1.0:
		return desired_velocity.normalized()
	if last_move_direction == Vector2.ZERO:
		return Vector2.RIGHT
	return last_move_direction.normalized()


func get_visual_facing_direction() -> Vector2:
	if visual != null:
		if visual.has_method("is_attack_animation") and visual.is_attack_animation():
			return attack_direction_lock
		if visual.has_method("get_animation_state") and visual.get_animation_state() in [&"hurt", &"death"]:
			return visual.get("facing_direction")
	return get_locomotion_facing_direction()


func begin_directional_attack(direction: Vector2, animation_name: StringName = &"attack",variant:int=-1) -> bool:
	if visual == null or not visual.has_method("play_attack"):
		return false
	var aim := direction.normalized() if direction.length_squared() > 0.001 else get_facing_direction()
	if not bool(visual.call("play_attack",animation_name,variant)):
		return false
	# Commit once, only after the authored animation accepts this cast.
	attack_direction_lock = aim
	visual.call("set_facing_direction", aim)
	return true


func try_cast_active_ability() -> bool:
	if auto_channel_active and active_ability_cooldown_timer <= 0.0 and is_alive and GameManager.game_running and not get_tree().paused:
		_stop_channel()
		auto_channel_manual_guard = 0.45
	if not can_cast_active_ability():
		return false
	# A Space press during the recovery of an automatic cut is buffered. It
	# still starts a new authored attack, and damage remains on frame 2.
	if _captain_attack_busy():
		active_ability_queued = true
		active_ability_queue_timer = 0.65
		return true
	return _begin_active_ability()


func _begin_active_ability() -> bool:
	var target := get_nearest_enemy(DRAW_CUT_STEP_TARGET_RANGE)
	var forward := (target.global_position - global_position).normalized() if is_instance_valid(target) else get_facing_direction()
	if forward == Vector2.ZERO:
		forward = get_facing_direction()
	if visual == null or not visual.has_method("play_attack"):
		push_error("Active ability requires the articulated attack animation")
		return false
	if not begin_directional_attack(forward, &"attack_combo_a",3):
		return false
	active_ability_cooldown_timer = get_active_ability_cooldown_duration()
	active_ability_cast_count += 1
	active_ability_pending = true
	active_ability_queued = false
	pending_active_ability_direction = forward
	pending_ability_charge = momentum_charge
	momentum_charge = 0.0
	if MetaProgress.captain_path=="captain":
		_begin_draw_cut_step(target, forward)
	GameManager.emit_stats()
	return true


func _begin_draw_cut_step(target: Node2D, forward: Vector2) -> void:
	_end_draw_cut_step("new_cast")
	draw_cut_step_distance = 0.0
	if not is_instance_valid(target):
		return
	var distance := global_position.distance_to(target.global_position)
	# Close-range casts remain stationary. A manual new draw cut can close the
	# ranged build's empty outer gap during its real anticipation body poses.
	if distance <= RIFT_PULSE_RANGE:
		return
	draw_cut_step_remaining = minf(DRAW_CUT_STEP_MAX, distance - RIFT_PULSE_RANGE * 0.72)
	draw_cut_step_direction = forward
	draw_cut_step_timer = DRAW_CUT_ANTICIPATION_SECONDS
	draw_cut_step_target = target
	draw_cut_step_token = _hit_key_for(target)
	draw_cut_step_active = true
	draw_cut_step_last_reason = "anticipation"
	draw_cut_assisted_casts += 1


func _draw_cut_step_valid() -> bool:
	if not draw_cut_step_active:
		return false
	if not active_ability_pending or not is_alive or not GameManager.game_running:
		_end_draw_cut_step("inactive")
		return false
	if not is_instance_valid(draw_cut_step_target) or draw_cut_step_target.get("is_active") != true or _hit_key_for(draw_cut_step_target) != draw_cut_step_token:
		_end_draw_cut_step("target_invalid")
		return false
	if visual != null and visual.has_method("get_animation_state") and visual.call("get_animation_state") in [&"hurt", &"death"]:
		_end_draw_cut_step("hurt")
		return false
	return true


func _end_draw_cut_step(reason: String) -> void:
	if draw_cut_step_active and reason in ["hurt", "death", "pause", "reset", "target_invalid", "inactive"]:
		draw_cut_step_aborts += 1
	draw_cut_step_active = false
	draw_cut_step_remaining = 0.0
	draw_cut_step_timer = 0.0
	draw_cut_step_target = null
	draw_cut_step_token = 0
	draw_cut_step_last_reason = reason


func _on_visual_attack_impact() -> void:
	if not is_alive:
		return
	if channel_pending:
		channel_pending = false
		channel_reserved_energy = 0.0
		channel_energy_spent += CHANNEL_ENERGY_COST
		channel_impacts += 1
		var channel_hit_count := 0
		match MetaProgress.captain_path:
			"necromancer":
				channel_hit_count = _damage_cleave(attack_direction_lock,520,deg_to_rad(32),CHANNEL_DAMAGE*1.18,12,8,true,"spin")
			"storm":
				channel_hit_count = _damage_cleave(attack_direction_lock,460,deg_to_rad(56),CHANNEL_DAMAGE,24,12,true,"spin")
			_:
				channel_hit_count = _damage_cleave(attack_direction_lock, CHANNEL_RANGE, PI, CHANNEL_DAMAGE, 54.0, 36, true, "spin")
		channel_hits += channel_hit_count
		if MetaProgress.captain_path!="captain":
			return
		if not channel_effect_started:
			channel_effect_started = _set_channel_presentation(true)
		if not channel_effect_started:
			_play_combat_presentation("cyclone", attack_direction_lock, 3.4, CHANNEL_RANGE, PI, true)
		if channel_hit_count > 0 and channel_impacts % 3 == 0:
			_request_cleave_impact(3.8, 0.0)
		return
	if active_ability_pending:
		_end_draw_cut_step("impact")
		active_ability_pending = false
		var hit_count := _cast_rift_pulse_damage(pending_active_ability_direction)
		active_ability_hit_count += hit_count
		if hit_count == 0:
			active_ability_empty_impacts += 1
		if MetaProgress.captain_path=="captain":
			_spawn_rift_pulse_visuals(pending_active_ability_direction)
		if hit_count > 0:
			_request_cleave_impact(6.0 + minf(2.0, float(hit_count) * 0.2), 0.045)
			EntityFactory.call_deferred("magnetize_xp_near", global_position, RIFT_PULSE_RANGE + 60.0)
			_reclaim_draw_cut_drops(global_position, reclaim_generation)
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("cleave_heavy", false, -4.0, 0.94)
		return
	if auto_cleave_pending:
		auto_cleave_pending = false
		auto_cleave_count += 1
		var finisher := pending_combo_index == 2
		var swing_damage: float = float([AUTO_CLEAVE_DAMAGE, 30.0, 44.0][pending_combo_index])
		var swing_range := 260.0 if finisher else AUTO_CLEAVE_RANGE
		var swing_angle := PI if finisher else (deg_to_rad(72.5) if pending_combo_index == 1 else AUTO_CLEAVE_HALF_ANGLE)
		var count := 0
		match MetaProgress.captain_path:
			"necromancer":
				count = _damage_cleave(pending_cleave_direction,_reach(),deg_to_rad(22 if finisher else 12),swing_damage*1.1,10,4 if finisher else 2)
			"storm":
				count = _damage_cleave(pending_cleave_direction,_reach(),deg_to_rad(40 if finisher else 24),swing_damage,18,5 if finisher else 3)
			_:
				count = _damage_cleave(pending_cleave_direction, swing_range, swing_angle, swing_damage, 62.0 if finisher else 36.0, 32 if finisher else 20)
		auto_cleave_hit_count += count
		combo_impact_counts[pending_combo_index] += 1
		combo_index = (pending_combo_index + 1) % 3
		if MetaProgress.captain_path!="captain":return
		_play_combat_presentation("cyclone" if finisher else ("slash_b" if pending_combo_index == 1 else "slash_a"), pending_cleave_direction, 3.15 if finisher else 2.65, swing_range, swing_angle, finisher)
		if count > 0 and finisher:
			_request_cleave_impact(2.5, 0.0)
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("cleave", false, -10.0, 1.04)


func can_cast_active_ability() -> bool:
	return (
		is_leader
		and hero_id == "rift_captain"
		and is_alive
		and active_ability_cooldown_timer <= 0.0
		and not active_ability_queued
		and not active_ability_pending
		and not channel_active
		and not channel_pending
		and GameManager.game_running
		and not get_tree().paused
	)


func get_active_ability_cooldown_remaining() -> float:
	return max(active_ability_cooldown_timer, 0.0)


func get_active_ability_cooldown_duration() -> float:
	var cleave_red := float(MetaProgress.get_talent_cleave_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_cleave_cd_reduction") else 0.0
	var skill_red := float(MetaProgress.get_talent_skill_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_skill_cd_reduction") else 0.0
	var seconds := maxf(0.8, RIFT_PULSE_COOLDOWN * (1.0 - clampf(cleave_red + skill_red, 0.0, 0.45)))
	return GameManager.gear_effects.cooldown("draw",seconds) if is_leader else seconds


func get_auto_cleave_cooldown_duration() -> float:
	var cleave_red := float(MetaProgress.get_talent_cleave_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_cleave_cd_reduction") else 0.0
	var seconds := maxf(0.20, AUTO_CLEAVE_COOLDOWN * (1.0 - clampf(cleave_red, 0.0, 0.30)))
	if is_leader and GameManager.gear_effects.enabled:
		seconds *= (1.0+0.10*GameManager.gear_effects.v("uniq_05"))/GameManager.gear_effects.attack_rate(false)
	return seconds


func get_channel_interval_duration() -> float:
	var cleave_red := float(MetaProgress.get_talent_cleave_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_cleave_cd_reduction") else 0.0
	return maxf(0.18, CHANNEL_INTERVAL * (1.0 - clampf(cleave_red, 0.0, 0.30)))


func get_active_ability_cast_count() -> int:
	return active_ability_cast_count


func _tick_active_ability_cooldown(delta: float) -> void:
	if active_ability_cooldown_timer <= 0.0:
		return
	active_ability_cooldown_timer = max(active_ability_cooldown_timer - delta, 0.0)


func _tick_captain_cleave(delta: float) -> void:
	if not is_leader or hero_id != "rift_captain" or not is_alive or not GameManager.game_running or get_tree().paused:
		return
	impact_feedback_cooldown = maxf(0.0, impact_feedback_cooldown - delta)
	auto_cleave_cooldown_timer = maxf(0.0, auto_cleave_cooldown_timer - delta)
	_tick_channel(delta)
	if desired_velocity.length_squared() > move_speed * move_speed * 0.1:
		momentum_charge = minf(1.0, momentum_charge + delta / MOMENTUM_CHARGE_SECONDS)
	charge_draw_timer -= delta
	if charge_draw_timer <= 0.0:
		charge_draw_timer = 0.08
		queue_redraw()
	# A dying/disabled visual cannot leave a pending hit armed forever.
	if (auto_cleave_pending or active_ability_pending) and not _captain_attack_busy():
		auto_cleave_pending = false
		active_ability_pending = false
		_end_draw_cut_step("inactive")
	if channel_pending and not _captain_attack_busy():
		_cancel_channel_pending()
	if channel_active:
		if channel_effect_started:
			_set_channel_presentation(true)
		if channel_cooldown_timer <= 0.0 and not _captain_attack_busy():
			_begin_channel_swing()
		return
	if active_ability_queued:
		active_ability_queue_timer -= delta
		if active_ability_queue_timer <= 0.0:
			active_ability_queued = false
		elif not _captain_attack_busy():
			_begin_active_ability()
		return
	if auto_cleave_cooldown_timer > 0.0 or _captain_attack_busy() or active_ability_pending:
		return
	auto_cleave_target_queries += 1
	var target := get_nearest_enemy(_reach() * GameManager.gear_effects.basic_range() + 12.0)
	if target == null or not is_instance_valid(target) or visual == null or not visual.has_method("play_attack"):
		auto_cleave_cooldown_timer = EMPTY_AUTO_CLEAVE_RETRY
		return
	pending_combo_index = combo_index
	var aim := (target.global_position - global_position).normalized()
	if not begin_directional_attack(aim, COMBO_ANIMATIONS[pending_combo_index]):
		return
	pending_cleave_direction = attack_direction_lock
	auto_cleave_pending = true
	auto_cleave_cooldown_timer = get_auto_cleave_cooldown_duration()


func _captain_attack_busy() -> bool:
	return visual != null and ((visual.has_method("is_attack_animation") and bool(visual.call("is_attack_animation"))) or (visual.has_method("get_animation_state") and visual.call("get_animation_state") in [&"hurt", &"death"]))


func set_active_ability_held(value: bool) -> void:
	active_ability_touch_held = value
	if not value and not Input.is_action_pressed("active_ability"):
		active_ability_hold_timer = 0.0
		channel_exhausted = false
		_stop_channel()


func set_auto_channel_enabled(value: bool) -> void:
	auto_channel_user_override = true
	auto_channel_enabled = value
	if not value and auto_channel_active and not active_ability_touch_held and not Input.is_action_pressed("active_ability"):
		_stop_channel()


func _tick_channel(delta: float) -> void:
	channel_cooldown_timer = maxf(0.0, channel_cooldown_timer - delta)
	auto_channel_manual_guard = maxf(0.0, auto_channel_manual_guard - delta)
	var held := active_ability_touch_held or Input.is_action_pressed("active_ability")
	if not held:
		active_ability_hold_timer = 0.0
		channel_exhausted = false
		if (channel_active or channel_pending or channel_effect_started) and not auto_channel_active:
			_stop_channel()
	else:
		auto_channel_active = false
		active_ability_hold_timer += delta
		if active_ability_hold_timer >= CHANNEL_HOLD_THRESHOLD and not channel_exhausted and channel_energy >= CHANNEL_START_ENERGY:
			if not channel_active:
				# A long gesture takes over an unstarted tap buffered during a
				# prior swing. Do not fire that old tap when the channel ends.
				active_ability_queued = false
				active_ability_queue_timer = 0.0
			channel_active = true
	if not held and auto_channel_enabled and auto_channel_manual_guard <= 0.0 and not active_ability_pending and not active_ability_queued:
		auto_channel_scan_timer -= delta
		if auto_channel_scan_timer <= 0.0:
			auto_channel_scan_timer = 0.12
			auto_channel_has_target = get_nearest_enemy(maxf(AUTO_CHANNEL_TRIGGER_RANGE,_reach())) != null
		if auto_channel_active:
			if not auto_channel_has_target or (channel_energy <= AUTO_CHANNEL_STOP_ENERGY and not channel_pending):
				_stop_channel()
		elif auto_channel_has_target and channel_energy >= AUTO_CHANNEL_START_ENERGY:
			auto_channel_active = true
			channel_active = true
			auto_channel_actions += 1
	if not channel_active and not channel_pending and not held:
		var gain := CHANNEL_ENERGY_REGEN * (0.75 if GameManager.active_starting_node=="crew_gunner" else 1.0)
		channel_energy = minf(GameManager.gear_effects.capacity(), channel_energy + delta*(gain+GameManager.gear_effects.regen()))


func _begin_channel_swing() -> void:
	if channel_energy < CHANNEL_ENERGY_COST:
		channel_exhausted = true
		_stop_channel()
		return
	if not begin_directional_attack(_active_ability_direction(), &"attack_combo_finisher" if MetaProgress.captain_path=="captain" else &"attack_combo_b",4):
		return
	channel_energy -= CHANNEL_ENERGY_COST
	channel_reserved_energy = CHANNEL_ENERGY_COST
	channel_pending = true
	channel_cooldown_timer = get_channel_interval_duration()


func _cancel_channel_pending() -> void:
	if channel_pending:
		channel_energy = minf(GameManager.gear_effects.capacity(), channel_energy + channel_reserved_energy)
	channel_pending = false
	channel_reserved_energy = 0.0


func _stop_channel(reset: bool = false) -> void:
	var was_pending := channel_pending
	var was_active := channel_active or channel_pending or channel_effect_started
	if was_active and is_leader and GameManager.gear_effects.enabled:
		GameManager.gear_effects.interrupt_spin()
	_cancel_channel_pending()
	channel_active = false
	auto_channel_active = false
	if channel_effect_started:
		_set_channel_presentation(false)
	channel_effect_started = false
	if was_pending and not reset and visual != null and visual.has_method("finish_attack_recovery"):
		visual.call("finish_attack_recovery")
	if not reset and was_active:
		auto_cleave_cooldown_timer = maxf(auto_cleave_cooldown_timer, 0.25)


func _presentation_service() -> Node:
	# Scene teardown can stop a channel after its actor leaves the tree.
	if not is_inside_tree():
		return null
	var arena_id := GameManager.arena.get_instance_id() if is_instance_valid(GameManager.arena) else 0
	if presentation_cached_arena_id == arena_id and presentation_cached_generation == reclaim_generation:
		var cached: Node = presentation_cached_ref.get_ref() if presentation_cached_ref != null else null
		if is_instance_valid(cached) and cached.is_inside_tree():
			return cached
		if presentation_cached_ref != null:
			# A positively cached service was removed: a replacement in this same
			# frame must be discoverable immediately, not wait for the miss TTL.
			presentation_retry_msec = 0
		if Time.get_ticks_msec() < presentation_retry_msec:
			return null
	presentation_cached_ref = null
	presentation_cached_arena_id = arena_id
	presentation_cached_generation = reclaim_generation
	presentation_retry_msec = Time.get_ticks_msec() + 250
	var tree := get_tree()
	presentation_lookups += 1
	var service: Node = tree.get_first_node_in_group("combat_presentation") if tree != null else null
	if service != null and service.has_method("get_debug_state"):
		presentation_ready_checks += 1
		var state: Dictionary = service.call("get_debug_state")
		if state.get("assets_ready", true) == false:
			return null
	if service != null:
		presentation_cached_ref = weakref(service)
	return service


func _set_channel_presentation(value: bool) -> bool:
	var service := _presentation_service()
	if service == null or not service.has_method("set_channel"):
		return false
	service.call("set_channel", self, value, global_position, attack_direction_lock, 3.4)
	return true


func _play_combat_presentation(kind: String, direction: Vector2, strength: float, fallback_range: float, fallback_angle: float, heavy: bool) -> void:
	var service := _presentation_service()
	if service != null and service.has_method("play_effect"):
		service.call("play_effect", kind, global_position, direction, strength)
	else:
		COMBAT_FEEDBACK.report_slash(global_position, direction, fallback_range, fallback_angle, heavy)


func get_channel_debug_state() -> Dictionary:
	return {"energy": channel_energy, "energy_max": GameManager.gear_effects.capacity(), "energy_ratio": channel_energy / GameManager.gear_effects.capacity(), "held": active_ability_touch_held or Input.is_action_pressed("active_ability"), "hold_seconds": active_ability_hold_timer, "active": channel_active, "pending": channel_pending, "exhausted": channel_exhausted, "impacts": channel_impacts, "hits": channel_hits, "energy_spent": channel_energy_spent, "combo_index": combo_index, "combo_impacts": combo_impact_counts.duplicate(), "auto_channel_enabled": auto_channel_enabled, "auto_channel_active": auto_channel_active, "auto_channel_actions": auto_channel_actions, "mode": "manual" if (active_ability_touch_held or Input.is_action_pressed("active_ability")) else ("automatic" if auto_channel_active else "idle"), "pose_name": str(visual.call("get_animation_state")) if visual != null else "missing", "effect_active": channel_effect_started}


func get_debug_state() -> Dictionary:
	return {"alive": is_alive, "generation": reclaim_generation, "cleave": get_cleave_debug_state(), "channel": get_channel_debug_state(), "animation": visual.call("get_debug_state") if visual != null and visual.has_method("get_debug_state") else {}}


func _exit_tree() -> void:
	_stop_channel(true)


func _request_cleave_impact(strength: float, hitstop: float) -> void:
	if impact_feedback_cooldown > 0.0:
		return
	impact_feedback_cooldown = 0.22
	if GameManager.has_method("request_combat_impact"):
		GameManager.request_combat_impact(strength, hitstop)


func _reclaim_draw_cut_drops(cut_origin: Vector2, generation: int) -> void:
	# Death poses finish before their rewards spawn. Reclaim again after those
	# poses, rather than making a convincing effect that vacuums an empty area.
	await get_tree().create_timer(0.7, false, false, false).timeout
	if not is_inside_tree() or not is_alive or generation != reclaim_generation or not GameManager.game_running:
		return
	EntityFactory.magnetize_xp_near(cut_origin, RIFT_PULSE_RANGE + 60.0)


# Momentum is shown in the combat HUD. No permanent selection circle.

func _active_ability_direction() -> Vector2:
	var target := get_nearest_enemy(RIFT_PULSE_RANGE + 120.0)
	if target != null and is_instance_valid(target):
		var to_target := target.global_position - global_position
		if to_target.length_squared() > 1.0:
			return to_target.normalized()
	return get_facing_direction()


func _cast_rift_pulse_damage(forward: Vector2) -> int:
	var power := RIFT_PULSE_DAMAGE * (1.0 + pending_ability_charge * 0.5)
	if MetaProgress.captain_path=="necromancer":
		return _damage_cleave(forward,560,deg_to_rad(20),power*1.40,14,6,true)
	if MetaProgress.captain_path=="storm":
		return _damage_cleave(forward,540,deg_to_rad(36),power*1.12,22,10,true)
	var count := _damage_cleave(forward, RIFT_PULSE_RANGE, RIFT_PULSE_HALF_ANGLE, power, RIFT_PULSE_KNOCKBACK, RIFT_PULSE_MAX_TARGETS, true)
	if count > 0 and GameManager.has_method("request_captain_ability_hit_flash"):
		GameManager.request_captain_ability_hit_flash()
	return count


func _damage_cleave(forward: Vector2, cleave_range: float, half_angle: float, base_damage: float, knockback: float, target_cap: int, heavy: bool = false, attack_kind := "") -> int:
	var damaged_count := 0
	var killed_count := 0
	var pulse_damage := base_damage * GameManager.get_melee_damage_multiplier(self,false)
	var forward_normalized := forward.normalized()
	var effects := GameManager.gear_effects
	var strike := {}
	if effects.enabled:
		strike = effects.begin(attack_kind if not attack_kind.is_empty() else "draw" if heavy else "basic",pending_combo_index,forward_normalized)
		cleave_range *= float(strike.radius)
	var cosine := cos(half_angle)
	var cosine_squared := cosine * cosine
	for enemy in EntityFactory.get_enemies_in_radius(global_position, cleave_range + 42.0):
		if damaged_count >= target_cap:
			break
		if enemy == null or not is_instance_valid(enemy):
			continue
		var active_value: Variant = enemy.get("is_active")
		if active_value != null and not bool(active_value):
			continue
		cleave_candidate_checks += 1
		var to_enemy: Vector2 = enemy.global_position - global_position
		var distance_squared := to_enemy.length_squared()
		var enemy_radius: float = float(enemy.get("radius"))
		var range_limit := cleave_range + enemy_radius
		if distance_squared > range_limit * range_limit:
			continue
		# Bodies already touching the captain belong to the blade's inner cut.
		if distance_squared > 1600.0 and half_angle < PI - 0.001:
			var projection := forward_normalized.dot(to_enemy)
			if half_angle <= PI * 0.5:
				if projection < 0.0 or projection * projection < distance_squared * cosine_squared - 0.001:
					continue
			else:
				cleave_cone_sqrt_calls += 1
				if projection < sqrt(distance_squared) * cosine:
					continue
		if enemy.has_method("take_damage"):
			var actual_damage := effects.strike(strike,enemy,pulse_damage,global_position) if effects.enabled else float(enemy.take_damage(pulse_damage, global_position))
			if actual_damage <= 0.0:
				continue
			var source_id := "captain_blade"
			if MetaProgress.captain_path!="captain":
				var soul := MetaProgress.captain_path=="necromancer"
				source_id = "spirit_guard" if soul else "storm_arc"
				spell_impact.emit(global_position,enemy.global_position,soul)
			GameManager.record_weapon_damage(self,source_id,actual_damage,"draw_cut" if heavy else "auto_cut",enemy)
			damaged_count += 1
			if enemy.get("is_dying") == true:
				killed_count += 1
		if enemy.has_method("apply_knockback"):
			enemy.apply_knockback(global_position, knockback)
		if enemy.has_method("apply_status_effect"):
			enemy.apply_status_effect("slow", RIFT_PULSE_SLOW_DURATION, RIFT_PULSE_SLOW_STRENGTH)
	if effects.enabled:
		effects.finish(strike)
	last_cleave_hit_count = damaged_count
	last_cleave_kill_count = killed_count
	cleave_kills_total += killed_count
	peak_cleave_hit_count = maxi(peak_cleave_hit_count, damaged_count)
	return damaged_count


func _spawn_rift_pulse_visuals(forward: Vector2) -> void:
	_play_combat_presentation("slash_a", forward, 4.35, RIFT_PULSE_RANGE, RIFT_PULSE_HALF_ANGLE, true)


func get_cleave_debug_state() -> Dictionary:
	return {"attack_direction": [attack_direction_lock.x, attack_direction_lock.y], "auto_cuts": auto_cleave_count, "auto_hits": auto_cleave_hit_count, "active_hits": active_ability_hit_count, "empty_active_impacts": active_ability_empty_impacts, "kills": cleave_kills_total, "last_hits": last_cleave_hit_count, "last_kills": last_cleave_kill_count, "max_hits": peak_cleave_hit_count, "momentum": momentum_charge, "queued": active_ability_queued, "auto_pending": auto_cleave_pending, "active_pending": active_ability_pending, "auto_cooldown": auto_cleave_cooldown_timer, "step_active": draw_cut_step_active, "step_distance": draw_cut_step_distance, "step_total_distance": draw_cut_step_total_distance, "assisted_casts": draw_cut_assisted_casts, "step_aborts": draw_cut_step_aborts, "step_reason": draw_cut_step_last_reason, "auto_target_queries": auto_cleave_target_queries, "candidate_checks": cleave_candidate_checks, "cone_sqrt_calls": cleave_cone_sqrt_calls, "presentation_lookups": presentation_lookups, "presentation_ready_checks": presentation_ready_checks}


func _update_facing(_delta: float) -> void:
	if visual != null and visual.has_method("set_facing_direction"):
		visual.set_facing_direction(get_visual_facing_direction())


func _hit_key_for(body: Node) -> int:
	if body == null or not is_instance_valid(body):
		return 0
	if body.has_method("get_hit_token"):
		return int(body.get_hit_token())
	return int(body.get_instance_id())


func _update_flash() -> void:
	if visual == null:
		return

	if invulnerability_timer > 0.0:
		var flash_on := int(invulnerability_timer * 22.0) % 2 == 0
		visual.modulate = Color(1.0, 0.35, 0.32, 0.55) if flash_on else Color.WHITE
	else:
		visual.modulate = Color.WHITE


func take_damage(amount: float, source_position: Vector2 = Vector2.ZERO, force_heavy_reaction: bool = false, kind := "area", attacker: Node = null) -> bool:
	if invulnerability_timer > 0.0 or current_hp <= 0.0 or not is_alive:
		return false
	_end_draw_cut_step("hurt")

	var final_incoming := amount * (GameManager.get_incoming_damage_multiplier(self) if GameManager.has_method("get_incoming_damage_multiplier") else 1.0)
	var health_before := current_hp
	if GameManager.gear_effects.enabled:
		final_incoming = GameManager.gear_effects.incoming(self,final_incoming,kind,attacker,source_position)
	var remaining_damage := final_incoming
	var shield_before := temporary_shield_hp
	if temporary_shield_hp > 0.0:
		var absorbed: float = min(temporary_shield_hp, remaining_damage)
		temporary_shield_hp -= absorbed
		remaining_damage -= absorbed
	GameManager.contribution_row(hero_id).taken += minf(current_hp,remaining_damage)
	GameManager.contribution_row(hero_id)["name"] = display_name
	if squad_manager != null and squad_manager.has_active_bond("bond_guard_echo"):
		var multiplier: float = GameManager.get_incoming_damage_multiplier(self)
		var unbonded: float = GameManager.get_incoming_damage_multiplier(self,false)
		var hp_without_guard := minf(current_hp,maxf(0,amount*unbonded-shield_before))
		var hp_with_guard := minf(current_hp,maxf(0,final_incoming-shield_before))
		# Count reduction only inside the HP + shield that could really be lost,
		# so overkill hits never inflate the bond ledger.
		var pool := current_hp + shield_before
		GameManager.bond_benefits.prevented += maxf(0,minf(pool,amount*unbonded)-minf(pool,final_incoming))
		GameManager.record_support("orbit_guard",0,maxf(0,hp_without_guard-hp_with_guard))
		GameManager.bond_benefits.triggers += 1
	current_hp = max(current_hp - remaining_damage, 0.0)
	if is_leader and GameManager.gear_effects.enabled:
		if shield_before>0 and temporary_shield_hp<=0:
			GameManager.gear_effects.on_shield_end(self)
		GameManager.gear_effects.hurt(health_before,kind,attacker)
	invulnerability_timer = invulnerability_time

	var number_position := global_position + Vector2(0.0, -30.0)
	if source_position != Vector2.ZERO:
		number_position += (global_position - source_position).normalized() * 8.0
	EntityFactory.spawn_damage_number(final_incoming, number_position, Color(1.0, 0.28, 0.22), 0, "", true)
	if visual != null and visual.has_method("play_hurt"):
		var heavy_reaction := remaining_damage >= max_hp * 0.12 or (force_heavy_reaction and remaining_damage > 0.0)
		visual.call("play_hurt", source_position, heavy_reaction)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("hurt", false, -10.0, 0.92 if is_leader else 1.08)

	if is_leader and GameManager.has_method("notify_captain_hurt"):
		var hurt_from := (source_position - global_position).normalized() if source_position != Vector2.ZERO else Vector2.RIGHT
		GameManager.notify_captain_hurt(hurt_from, current_hp / maxf(1.0, max_hp))
	GameManager.emit_stats()
	if current_hp <= 0.0:
		_die()
	return true


func request_screen_shake(strength: float, duration: float) -> void:
	if not is_leader or camera == null:
		return
	if PlayerSettings != null and not bool(PlayerSettings.get("screen_shake_enabled")):
		return
	screen_shake_strength = max(screen_shake_strength, strength)
	screen_shake_duration = max(screen_shake_duration, duration)
	screen_shake_timer = max(screen_shake_timer, duration)


func _update_camera_zoom(delta: float) -> void:
	if camera == null or not is_leader:
		return
	var target_zoom := _leader_camera_zoom()
	if GameManager.has_method("is_camera_threat_zoom_requested") and GameManager.is_camera_threat_zoom_requested():
		target_zoom = _leader_threat_camera_zoom()
	var weight: float = 1.0 - exp(-delta * LEADER_CAMERA_ZOOM_LERP_SPEED)
	camera.zoom = camera.zoom.lerp(target_zoom, clamp(weight, 0.0, 1.0))


func _leader_camera_zoom() -> Vector2:
	return _fit_stage_camera(MOBILE_TUNING.leader_camera_zoom(_camera_viewport_size()))


func _leader_threat_camera_zoom() -> Vector2:
	return _fit_stage_camera(MOBILE_TUNING.leader_threat_camera_zoom(_camera_viewport_size()))


func _stage_background() -> Node:
	if is_instance_valid(GameManager.arena):
		return GameManager.arena.get_node_or_null("Background")
	return null


func _constrain_to_stage() -> void:
	if is_instance_valid(GameManager.arena) and GameManager.arena.get_node_or_null("LoopWorldTopology") != null:
		return
	var background := _stage_background()
	if background == null or not background.has_method("get_playable_rect"):
		return
	var bounds: Rect2 = background.get_playable_rect().grow(-12.0)
	global_position = global_position.clamp(bounds.position, bounds.end)


func _fit_stage_camera(base_zoom: Vector2) -> Vector2:
	if is_instance_valid(GameManager.arena) and GameManager.arena.get_node_or_null("LoopWorldTopology") != null:
		if camera != null:
			camera.limit_left = -10000000
			camera.limit_right = 10000000
			camera.limit_top = -10000000
			camera.limit_bottom = 10000000
			camera.limit_smoothed = false
		var view := MOBILE_TUNING.ui_layout_size(_camera_viewport_size())
		var zoom := 1.0
		var tier := MOBILE_TUNING.layout_tier(view)
		if tier == MOBILE_TUNING.LayoutTier.TABLET:
			zoom = tablet_stage_zoom(_camera_viewport_size())
		elif tier == MOBILE_TUNING.LayoutTier.PHONE:
			zoom = 2.2 if view.y > view.x else 1.22
		return Vector2.ONE * zoom
	var background := _stage_background()
	if background == null or not background.has_method("get_map_world_rect"):
		return base_zoom
	var bounds: Rect2 = background.get_map_world_rect()
	if camera != null:
		camera.limit_left = ceili(bounds.position.x)
		camera.limit_right = floori(bounds.end.x)
		camera.limit_top = ceili(bounds.position.y)
		camera.limit_bottom = floori(bounds.end.y)
		camera.limit_smoothed = false
	var view := _camera_viewport_size()
	var fit := maxf(view.x / bounds.size.x, view.y / bounds.size.y) * 1.03
	return Vector2.ONE * maxf(base_zoom.x, fit)


# R94 A2：平板原本固定 1.12。iPad 直拿時畫面寬 1280 單位只對應 1024 CSS px，
# 主角約 90 CSS px、只佔短邊 9%（手機約 18%），橫拿卻約 120 CSS px。
# 改成短邊固定看到 800 個世界單位（直拿 1.60、橫拿 1.20），不低於原本的 1.12。
const TABLET_VISIBLE_SHORT_SIDE := 800.0
const TABLET_MIN_STAGE_ZOOM := 1.12
static func tablet_stage_zoom(viewport_units: Vector2) -> float:
	var short_side := minf(viewport_units.x, viewport_units.y)
	if short_side <= 0.0:
		return TABLET_MIN_STAGE_ZOOM
	return maxf(TABLET_MIN_STAGE_ZOOM, short_side / TABLET_VISIBLE_SHORT_SIDE)


func _camera_viewport_size() -> Vector2:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return Vector2(1280.0, 720.0)
	return viewport_size


func _update_camera_shake(delta: float) -> void:
	if camera == null or not is_leader:
		return
	if screen_shake_timer <= 0.0:
		camera.offset = Vector2.ZERO
		return
	screen_shake_timer = max(screen_shake_timer - delta, 0.0)
	var ratio: float = screen_shake_timer / max(0.001, screen_shake_duration)
	var amount: float = screen_shake_strength * ratio * ratio
	camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	if screen_shake_timer <= 0.0:
		camera.offset = Vector2.ZERO


func heal(amount: float) -> bool:
	if not is_alive or amount <= 0.0:
		return false
	if is_leader and GameManager.gear_effects.enabled:
		amount *= GameManager.gear_effects.healing_multiplier()
	var before := current_hp
	current_hp = min(max_hp, current_hp + amount)
	GameManager.emit_stats()
	return current_hp > before


func add_temporary_shield(amount: float, duration: float) -> void:
	if not is_alive:
		return
	if is_leader and GameManager.gear_effects.enabled:
		amount *= GameManager.gear_effects.shield_multiplier()
		duration += GameManager.gear_effects.v("aff12")
	temporary_shield_hp = max(temporary_shield_hp, amount)
	temporary_shield_timer = max(temporary_shield_timer, duration)


func _die() -> void:
	_end_draw_cut_step("death")
	_stop_channel(true)
	is_alive = false
	reclaim_generation += 1
	active_ability_pending = false
	active_ability_queued = false
	auto_cleave_pending = false
	queue_redraw()
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("recompute_bonds"):
		squad_manager.recompute_bonds()
	remove_from_group("heroes")
	set_physics_process(false)
	velocity = Vector2.ZERO
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if weapons_root != null:
		for child in weapons_root.get_children():
			child.set_process(false)
			child.set_physics_process(false)
			if child.has_method("release_owned_nodes"):
				child.release_owned_nodes()
	if visual != null and visual.has_method("play_death") and bool(visual.call("play_death")):
		return
	_finalize_death()


func _on_visual_death_finished() -> void:
	_finalize_death()


func _finalize_death() -> void:
	if death_finalized:
		return
	death_finalized = true
	if is_leader:
		set_process(false)
		# R94 A2：隊長倒下，手機原生版震一下（較長、較重）。
		HAPTICS.pulse("captain_down")
		if camera != null:
			# Preserve the bounded battlefield behind the defeat screen.
			camera.enabled = true
			camera.offset = Vector2.ZERO
		GameManager.player_died()
	else:
		EntityFactory.call_deferred("spawn_death_burst", global_position, Color(0.7, 0.82, 1.0))
		if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("member_died"):
			squad_manager.member_died(self)
		queue_free()


func build_upgrade_pool(base_pool: Array) -> Array:
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("build_upgrade_pool"):
		return squad_manager.build_upgrade_pool(base_pool)
	return base_pool


func apply_upgrade(upgrade: Dictionary) -> void:
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("apply_upgrade"):
		squad_manager.apply_upgrade(upgrade)
	else:
		apply_personal_upgrade(upgrade)


func apply_personal_upgrade(upgrade: Dictionary) -> void:
	var upgrade_id: String = upgrade.get("id", "")

	match upgrade_id:
		"move_speed":
			move_speed += 20.0
		"max_hp":
			max_hp += 20.0
			current_hp = min(current_hp + 20.0, max_hp)
		"pickup_radius":
			pickup_radius += 24.0

	GameManager.emit_stats()


func unlock_weapon(weapon_id: String) -> bool:
	if weapon_id == "" or weapons.has(weapon_id) or weapon_catalog == null:
		return false

	var source_data: Resource = weapon_catalog.get_weapon_data(weapon_id)
	if source_data == null:
		return false

	var weapon_scene: PackedScene = source_data.get("weapon_scene")
	if weapon_scene == null:
		return false

	var weapon_node: Node = weapon_scene.instantiate()
	weapons_root.add_child(weapon_node)
	if weapon_node.has_method("setup"):
		weapon_node.setup(self, source_data)

	weapons[weapon_id] = weapon_node
	weapon_order.append(weapon_id)
	return true


func upgrade_weapon(weapon_id: String, upgrade_kind: String) -> bool:
	var weapon: Node = weapons.get(weapon_id)
	if weapon == null or not is_instance_valid(weapon):
		return false

	if weapon.has_method("apply_data_upgrade"):
		return bool(weapon.apply_data_upgrade(upgrade_kind))
	return false


func get_weapon_trigger_counts() -> Dictionary:
	var counts: Dictionary = {}
	for weapon_id in weapon_order:
		var weapon: Node = weapons.get(weapon_id)
		if weapon != null and is_instance_valid(weapon):
			counts[weapon_id] = int(weapon.get("trigger_count"))
	return counts


func get_firepower_debug_state() -> Dictionary:
	var projectile_weapons: Dictionary = {}
	for weapon_id in weapon_order:
		var weapon: Node = weapons.get(weapon_id)
		if weapon != null and weapon.has_method("get_firepower_debug_state"):
			projectile_weapons[weapon_id] = weapon.call("get_firepower_debug_state")
	var ranged: Node = weapons.get("riftline_emitter")
	var orbit: Node = weapons.get("orbit_blades")
	var chain: Node = weapons.get("arc_chain")
	return {
		"projectile_weapons": projectile_weapons,
		"r37_polish": {"draw_cut_step_max": DRAW_CUT_STEP_MAX, "assisted_casts": draw_cut_assisted_casts, "step_total_distance": draw_cut_step_total_distance, "empty_active_impacts": active_ability_empty_impacts, "auto_target_queries": auto_cleave_target_queries, "cleave_candidate_checks": cleave_candidate_checks, "cleave_cone_sqrt_calls": cleave_cone_sqrt_calls, "presentation_lookups": presentation_lookups, "presentation_ready_checks": presentation_ready_checks, "damage_number_layout_updates": DAMAGE_NUMBER_METRICS.label_layout_updates, "damage_number_process_updates": DAMAGE_NUMBER_METRICS.process_updates, "damage_number_alpha_updates": DAMAGE_NUMBER_METRICS.alpha_updates, "damage_number_scale_updates": DAMAGE_NUMBER_METRICS.scale_updates},
		"engine_physics_frames": Engine.get_physics_frames(),
		"projectile_physics_ticks": Projectile.physics_tick_count,
		"projectile_readability_checks": Projectile.readability_check_count,
		"dart_redraw_requests": Projectile.dart_redraw_request_count,
		"projectiles_logical": EntityFactory.get_pool_live_count("projectile") + EntityFactory.get_pool_live_count("fork_projectile"),
		"enemies_live": int(EntityFactory.enemy_spatial_index.get("live_count")) if is_instance_valid(EntityFactory.enemy_spatial_index) else 0,
		"enemy_spatial_queries": int(EntityFactory.enemy_spatial_index.get("query_count")) if is_instance_valid(EntityFactory.enemy_spatial_index) else 0,
		"friendly_projectiles_visible": Projectile.active_friendly_visuals,
		"friendly_visual_rejections": Projectile.friendly_visual_rejections,
		"projectile_visual_caps": {"desktop": Projectile.FRIENDLY_VISUAL_DESKTOP_CAP, "phone": Projectile.FRIENDLY_VISUAL_PHONE_CAP, "tablet": Projectile.FRIENDLY_VISUAL_TABLET_CAP},
		"riftline": ranged.get_firepower_debug_state() if ranged != null and ranged.has_method("get_firepower_debug_state") else {},
		"auto_cleave_interval": get_auto_cleave_cooldown_duration(),
		"orbit_blades": int(orbit.call("data_int", "projectile_count", 0)) if orbit != null else 0,
		"orbit_angular_speed": float(orbit.call("data_float", "orbit_angular_speed", 0.0)) if orbit != null else 0.0,
		"chain_targets": int(chain.call("data_int", "chain_count", 0)) if chain != null else 0,
		"chain_cooldown": float(chain.call("scaled_cooldown", chain.call("data_float", "cooldown", 0.0))) if chain != null else 0.0,
	}


func get_nearest_enemy(max_range: float = 1000000.0) -> Node2D:
	return EntityFactory.find_nearest_enemy(global_position, max_range)


func get_current_hp() -> float:
	return current_hp


func get_max_hp() -> float:
	return max_hp


# R94 A2（使用者決定：保留等級，血量跟著長）。等級跨局保留，最大 HP 也照等級長：
# 每升一級 +1.5%（以角色原始 HP 計），Lv.31 封頂 +45%。隊長與隊員同一條公式。
# 封頂比 5 張「裂隙護甲」（+20×5）還少，高等級不會變成完全無敵，難度留給最終頭目。
const LEVEL_HP_PER_LEVEL := 0.015
const LEVEL_HP_MAX_BONUS := 0.45
static func level_hp_ratio(level: int) -> float:
	return clampf(LEVEL_HP_PER_LEVEL * float(maxi(1, level) - 1), 0.0, LEVEL_HP_MAX_BONUS)


# R94 A2（C 線轉來）：「繼續上次戰鬥」還原撤退當時的血量與上限。原本只還原目前 HP，
# 而且被重設後的上限（只剩原始 HP）夾掉：Lv.16 撤退前 168/175，繼續後變 115/115。
# 先把等級血量對齊存檔的等級（start_run 已先還原 level），上限取「存檔當時的上限」與
# 「現在照等級、局外加成算出的上限」較大者（舊存檔沒有上限，或撤退後又買了生命強化），再還原目前 HP。
func restore_run_hp(saved_hp: float, saved_max_hp: float) -> void:
	_sync_level_hp()
	if saved_max_hp > max_hp:
		max_hp = saved_max_hp
	current_hp = clampf(saved_hp, 1.0, max_hp)


# 開局（reset_for_run）與局內每次升級都走這裡，只補「目標加成 − 已加成」的差額：
# Lv.5 開局升到 Lv.10，和 Lv.10 開局的最大 HP 相同。差額乘上本角色目前的局外 HP 倍率
# 與本局契約倍率，和開局時被那兩個倍率放大的部分一致。加上限時同時回同量（同「裂隙護甲」）。
func _sync_level_hp() -> void:
	if hero_data == null or GameManager == null:
		return
	var level := maxi(1, int(GameManager.level))
	if level == level_hp_level:
		return
	var raw_max := maxf(1.0, float(hero_data.get("max_hp")))
	var target_raw := raw_max * level_hp_ratio(level)
	var delta_raw := target_raw - level_hp_bonus_raw
	level_hp_level = level
	level_hp_bonus_raw = target_raw
	if is_zero_approx(delta_raw):
		return
	var meta_scale := float(get_meta(GameManager.META_HP_APPLIED_KEY, 1.0))
	var contract_scale := float((GameManager.contract_modifiers as Dictionary).get("max_hp_multiplier", 1.0))
	var delta := delta_raw * maxf(0.0, meta_scale) * maxf(0.0, contract_scale)
	max_hp = maxf(1.0, max_hp + delta)
	if delta > 0.0 and is_alive:
		current_hp = minf(max_hp, current_hp + delta)
	else:
		current_hp = minf(current_hp, max_hp)


func get_pickup_radius() -> float:
	var radius := GameManager.gear_effects.pickup(pickup_radius,is_leader)
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_formation_pickup_multiplier"):
		return radius * float(squad_manager.get_formation_pickup_multiplier())
	return radius


func get_hit_radius() -> float:
	return hit_radius
