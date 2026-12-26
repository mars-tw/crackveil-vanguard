extends Node2D

const SPARKS := preload("res://scripts/vfx/newskill_fx_catalog.gd")
# One bounded canvas batch serves every damage route. Character poses remain
# driven by TrueAnimationLibrary; these are impact marks, never fake animation.
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const HIT_CAP := 28
const MOBILE_HIT_CAP := 12
const KILL_WINDOW := 0.45
const ANNOUNCE_COOLDOWN := 0.28
const MOBILE_SLASH_FOOTPRINT_SCALE := 0.84
const MOBILE_SLASH_FLOOR_PERSPECTIVE := 0.60
static var active_instance: WeakRef = null

var feedback_enabled: bool = true
var effects: Array[Dictionary] = []
var recent_kills: Array[Dictionary] = []
var combat_clock: float = 0.0
var announce_timer: float = 0.0
var announced_tier: int = 0
var hits_recorded: int = 0
var kills_recorded: int = 0
var harvest_announcements: int = 0
var dropped_hit_effects: int = 0
var peak_effects: int = 0
var slashes_recorded: int = 0
var redraw_requests: int = 0
var last_feedback_kind := "hit"


func _ready() -> void:
	add_to_group("combat_feedback")
	active_instance = weakref(self)
	z_index = 36
	set_process(false)


func _exit_tree() -> void:
	if active_instance != null and active_instance.get_ref() == self:
		active_instance = null


static func report_hit(world_position: Vector2, source_position: Vector2, severity: float, lethal: bool, feature_enemy: bool, critical: bool = false) -> void:
	var host: Node = active_instance.get_ref() if active_instance != null else null
	if host != null and is_instance_valid(host):
		host.register_hit(world_position, source_position, severity, lethal, feature_enemy, critical)

static func feedback_kind(lethal: bool, critical: bool, feature_enemy: bool) -> String:
	if lethal and feature_enemy:
		return "elite_kill"
	if lethal:
		return "kill"
	if critical:
		return "critical"
	return "hit"


static func report_slash(world_position: Vector2, direction: Vector2, radius: float, half_angle: float, empowered: bool) -> void:
	var host: Node = active_instance.get_ref() if active_instance != null else null
	if host != null and is_instance_valid(host):
		host.register_slash(world_position, direction, radius, half_angle, empowered)


func register_slash(world_position: Vector2, direction: Vector2, radius: float, half_angle: float, empowered: bool) -> void:
	if not feedback_enabled:
		return
	slashes_recorded += 1
	var presentation := get_tree().get_first_node_in_group("combat_presentation")
	if presentation != null and bool(presentation.get_debug_state().get("assets_ready", false)):
		return
	_queue_effect({"kind": "slash", "position": world_position, "direction": direction.normalized(), "size": radius,
		"half_angle": half_angle, "empowered": empowered, "age": 0.0, "lifetime": 0.18 if empowered else 0.12})
	set_process(true)
	_request_redraw()


func register_hit(world_position: Vector2, source_position: Vector2, severity: float, lethal: bool, feature_enemy: bool, critical: bool = false) -> void:
	hits_recorded += 1
	last_feedback_kind = feedback_kind(lethal, critical, feature_enemy)
	if lethal:
		kills_recorded += 1
	if not feedback_enabled:
		return
	if lethal:
		_prune_kills()
		recent_kills.append({"time": combat_clock, "position": world_position})
		if recent_kills.size() > 64:
			recent_kills.pop_front()
	set_process(true)
	var direction := (world_position - source_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if _is_visible_impact(world_position):
		_queue_effect({
			"kind": "hit", "position": world_position, "direction": direction,
			"age": 0.0, "lifetime": 0.55 if lethal and feature_enemy else 0.11 if lethal else 0.09,
			"size": 26.0 if lethal and feature_enemy else 5.8 if lethal else lerpf(3.5, 4.8, clampf(severity, 0.0, 1.0)),
			"lethal": lethal, "feature": feature_enemy, "critical": critical,
		})
	if lethal:
		_try_announce_harvest()
	if not effects.is_empty():
		_request_redraw()


func set_feedback_enabled(value: bool) -> void:
	feedback_enabled = value
	if not value:
		effects.clear()
		recent_kills.clear()
		announced_tier = 0
		set_process(false)
		_request_redraw()


func _process(delta: float) -> void:
	var had_effects := not effects.is_empty()
	combat_clock += delta
	announce_timer = maxf(0.0, announce_timer - delta)
	_prune_kills()
	for index in range(effects.size() - 1, -1, -1):
		effects[index]["age"] = float(effects[index]["age"]) + delta
		if float(effects[index]["age"]) >= float(effects[index]["lifetime"]):
			effects.remove_at(index)
	_try_announce_harvest()
	if had_effects:
		_request_redraw()
	if effects.is_empty() and recent_kills.is_empty():
		set_process(false)


func _request_redraw() -> void:
	redraw_requests += 1
	queue_redraw()


func _prune_kills() -> void:
	while not recent_kills.is_empty() and combat_clock - float(recent_kills[0]["time"]) > KILL_WINDOW:
		recent_kills.pop_front()
	if recent_kills.is_empty():
		announced_tier = 0


func _try_announce_harvest() -> void:
	if not feedback_enabled or announce_timer > 0.0:
		return
	var count := recent_kills.size()
	var tier := 8 if count >= 8 else (5 if count >= 5 else (3 if count >= 3 else 0))
	if tier <= announced_tier:
		return
	announced_tier = tier
	announce_timer = ANNOUNCE_COOLDOWN
	harvest_announcements += 1
	# Hurt/death poses and the main blade carry the event. Do not add another
	# pair of centroid circles that looks like a leftover aim/debug overlay.
	# A brief directional camera kick preserves impact without stacking global
	# time-scale owners or extending every hit into a permanent slow motion.
	if GameManager.has_method("request_combat_impact"):
		GameManager.request_combat_impact(2.0 + float(tier) * 0.26, 0.0)
	if AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("combo", false, -6.0, 1.0 + float(tier) * 0.035)


func _queue_effect(effect: Dictionary) -> void:
	var cap := get_effect_cap()
	while effects.size() > cap:
		effects.pop_front()
	if effects.size() >= cap:
		dropped_hit_effects += 1
		if str(effect["kind"]) == "hit":
			return
		effects.pop_front()
	effects.append(effect)
	peak_effects = maxi(peak_effects, effects.size())


func get_effect_cap() -> int:
	return MOBILE_HIT_CAP if MOBILE_TUNING.mobile_lod_enabled(get_viewport_rect().size) else HIT_CAP


func _is_visible_impact(world_position: Vector2) -> bool:
	if GameManager.player == null or not is_instance_valid(GameManager.player):
		return true
	var offset: Vector2 = world_position - GameManager.player.global_position
	var half_size := get_viewport_rect().size * 0.6 + Vector2(80.0, 80.0)
	return absf(offset.x) <= half_size.x and absf(offset.y) <= half_size.y


func _draw() -> void:
	for effect in effects:
		var t := clampf(float(effect["age"]) / float(effect["lifetime"]), 0.0, 1.0)
		var origin := to_local(effect["position"] as Vector2)
		var size := float(effect["size"])
		if str(effect["kind"]) == "slash":
			_draw_slash(effect, origin, t)
			continue
		if str(effect["kind"]) == "harvest":
			continue
		# 一般命中用怪身上的受擊動作表現，只有爆擊和擊殺才炸光
		var lethal := bool(effect["lethal"])
		var critical := bool(effect.get("critical", false))
		if not lethal and not critical:
			continue
		var frames: Array[Texture2D] = SPARKS.get_frame_textures("critical_impact")
		if frames.is_empty():
			continue
		var span := size * (6.0 if critical else 4.6)
		draw_texture_rect(frames[clampi(int(t * frames.size()), 0, frames.size() - 1)], Rect2(origin - Vector2.ONE * span * 0.5, Vector2.ONE * span), false)


# 揮刀：八格手繪刀光，方向和範圍跟著這一刀走。
func _draw_slash(effect: Dictionary, anchor: Vector2, t: float) -> void:
	var direction: Vector2 = effect["direction"]
	var frames: Array[Texture2D] = SPARKS.get_frame_textures("slash_b" if bool(effect["empowered"]) else "slash_a")
	if frames.is_empty():
		return
	var reach := float(effect["size"]) * lerpf(0.86, 1.04, t)
	var span := reach * 2.0
	draw_set_transform(anchor, direction.angle(), get_slash_visual_scale())
	draw_texture_rect(frames[clampi(int(t * frames.size()), 0, frames.size() - 1)], Rect2(Vector2(reach * 0.5 - span * 0.5, -span * 0.5), Vector2.ONE * span), false, Color(1, 1, 1, 1.0 - t * t * 0.6))
	draw_set_transform(Vector2.ZERO)


func get_slash_visual_scale() -> Vector2:
	if MOBILE_TUNING.mobile_lod_enabled(get_viewport_rect().size):
		return Vector2(MOBILE_SLASH_FOOTPRINT_SCALE, MOBILE_SLASH_FOOTPRINT_SCALE * MOBILE_SLASH_FLOOR_PERSPECTIVE)
	return Vector2.ONE


func get_debug_state() -> Dictionary:
	var slash_scale := get_slash_visual_scale()
	return {"hits": hits_recorded, "kills": kills_recorded, "harvest_announcements": harvest_announcements, "slashes": slashes_recorded, "slash_visual_scale": [slash_scale.x, slash_scale.y], "live_effects": effects.size(), "peak_effects": peak_effects, "effect_cap": get_effect_cap(), "dropped_hit_effects": dropped_hit_effects, "recent_kills": recent_kills.size(), "feedback_enabled": feedback_enabled, "redraw_requests": redraw_requests}
