class_name CrackveilVirtualJoystick
extends Control

const BASE_ART := preload("res://assets/art/r111/badge_ring.webp")
const KNOB_ART := preload("res://assets/art/r111/badge_seal.webp")
signal direction_changed(direction: Vector2)

@export var stick_radius: float = 86.0
@export var knob_radius: float = 26.0
@export var heat_zone_multiplier: float = 1.24
@export var dead_zone: float = 0.045
@export var follow_drag_enabled: bool = true

var direction: Vector2 = Vector2.ZERO
var active_touch_index: int = -1
var mouse_active: bool = false
var touch_origin := Vector2.ZERO
var dynamic_center: Vector2 = Vector2.ZERO
var center_active: bool = false
var feedback_scale: float = 1.0
var feedback_tween: Tween = null
var phone_compact := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_radius(stick_radius)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if get_tree().paused or not GameManager.game_running or not is_visible_in_tree():
		reset_input()
		return
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.canceled:
			if active_touch_index == touch_event.index:
				_reset_direction()
			return
		if touch_event.pressed and active_touch_index == -1:
			active_touch_index = touch_event.index
			center_active = true
			touch_origin = touch_event.position
			dynamic_center = _clamped_center(touch_origin)
			# Clipping the visual knob must not generate movement on touch-down.
			_update_direction(touch_origin)
			_animate_feedback(0.92)
			accept_event()
		elif not touch_event.pressed and touch_event.index == active_touch_index:
			_reset_direction()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag_event := event as InputEventScreenDrag
		if drag_event.index == active_touch_index:
			_update_direction(drag_event.position)
			accept_event()
	elif event is InputEventMouseButton:
		if active_touch_index != -1:
			return
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			mouse_active = mouse_button.pressed
			if mouse_active:
				center_active = true
				dynamic_center = _clamped_center(mouse_button.position)
				_update_direction(mouse_button.position)
				_animate_feedback(0.92)
			else:
				_reset_direction()
			accept_event()
	elif event is InputEventMouseMotion and mouse_active:
		if active_touch_index != -1:
			return
		var motion := event as InputEventMouseMotion
		_update_direction(motion.position)
		accept_event()


func configure_for_viewport(viewport_size: Vector2, mobile: bool, size_index: int = 1, tablet: bool = false) -> Vector2:
	var safe_size: Vector2 = viewport_size
	if safe_size.x <= 0.0 or safe_size.y <= 0.0:
		safe_size = Vector2(390.0, 844.0)
	var portrait: bool = safe_size.y > safe_size.x
	phone_compact = mobile
	var clamped_index: int = clamp(size_index, 0, 2)
	var radius: float = 66.0
	if mobile:
		# Keep the whole heat zone at the edge; menus use a different UI scale.
		var radii := [34.0, 40.0, 48.0] if portrait and safe_size.x <= 360.0 else [40.0, 48.0, 56.0] if portrait else [38.0, 44.0, 52.0]
		radius = float(radii[clamped_index])
	elif tablet:
		var tablet_radii := [74.0, 86.0, 98.0] if portrait else [70.0, 82.0, 94.0]
		radius = tablet_radii[clamped_index]
	else:
		var desktop_radii: Array[float] = [58.0, 66.0, 76.0]
		radius = desktop_radii[clamped_index]
	_apply_radius(radius)
	return custom_minimum_size


func _update_direction(local_position: Vector2) -> void:
	var center: Vector2 = dynamic_center if center_active else _default_center()
	var touch := active_touch_index >= 0
	var delta := local_position - (touch_origin if touch else center)
	var reach := stick_radius * (0.78 if touch else 1.0)
	if delta.length() > reach:
		var dir_n := delta.normalized()
		if follow_drag_enabled and center_active:
			if touch:
				touch_origin = local_position - dir_n * reach
			dynamic_center = _clamped_center(local_position - dir_n * reach)
		delta = dir_n * reach
	var raw_direction: Vector2 = delta / maxf(1.0, reach)
	var magnitude: float = raw_direction.length()
	var threshold := maxf(dead_zone,0.09) if touch else dead_zone
	if magnitude < threshold:
		direction = Vector2.ZERO
	elif magnitude > 0.001:
		var strength := clampf((magnitude - threshold) / (1.0 - threshold), 0.0, 1.0) if touch else magnitude
		direction = raw_direction.normalized() * minf(1.0, pow(strength, 0.9))
	else:
		direction = Vector2.ZERO
	direction_changed.emit(direction)
	queue_redraw()


func _reset_direction() -> void:
	reset_input()


func reset_input() -> void:
	active_touch_index = -1
	touch_origin = Vector2.ZERO
	mouse_active = false
	center_active = false
	dynamic_center = _default_center()
	direction = Vector2.ZERO
	direction_changed.emit(direction)
	if is_inside_tree() and is_node_ready():
		_animate_feedback(1.0)
	else:
		feedback_scale = 1.0
	queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		reset_input()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset_input()


func _draw() -> void:
	var center := dynamic_center if center_active else _default_center()
	var radius := stick_radius * feedback_scale
	# 銅盤當底座、鑲晶的圓盤當握把，都是手繪圖。沒在用的時候淡一點，不擋視線。
	var base_alpha := (0.62 if center_active else 0.30) if phone_compact else (0.66 if center_active else 0.42)
	var knob_alpha := (0.95 if center_active else 0.55) if phone_compact else (1.0 if center_active else 0.72)
	var rim := radius + 8.0
	draw_texture_rect(BASE_ART, Rect2(center - Vector2.ONE * rim, Vector2.ONE * rim * 2.0), false, Color(1, 1, 1, base_alpha))
	var knob_center := center + direction * radius
	var grip := knob_radius + 5.0
	draw_texture_rect(KNOB_ART, Rect2(knob_center - Vector2.ONE * grip, Vector2.ONE * grip * 2.0), false, Color(1, 1, 1, knob_alpha))


func _animate_feedback(target_scale: float) -> void:
	if feedback_tween != null and feedback_tween.is_valid():
		feedback_tween.kill()
	feedback_tween = create_tween()
	feedback_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	feedback_tween.tween_method(_set_feedback_scale, feedback_scale, target_scale, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_feedback_scale(value: float) -> void:
	feedback_scale = value
	queue_redraw()


func _apply_radius(radius: float) -> void:
	stick_radius = max(32.0, radius)
	knob_radius = max(16.0 if phone_compact else 22.0, stick_radius * 0.3)
	var heat_radius: float = stick_radius * max(1.0, heat_zone_multiplier)
	custom_minimum_size = Vector2.ONE * heat_radius * 2.0
	if not center_active:
		dynamic_center = _default_center()
	queue_redraw()


func _default_center() -> Vector2:
	var basis := size if size.x > 0.0 and size.y > 0.0 else custom_minimum_size
	return basis * 0.5


func _clamped_center(local_position: Vector2) -> Vector2:
	var basis := size if size.x > 0.0 and size.y > 0.0 else custom_minimum_size
	var margin := stick_radius + 8.0
	if basis.x <= margin * 2.0 or basis.y <= margin * 2.0:
		return basis * 0.5
	return Vector2(
		clamp(local_position.x, margin, basis.x - margin),
		clamp(local_position.y, margin, basis.y - margin)
	)
