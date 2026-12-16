class_name CrackveilVirtualJoystick
extends Control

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


func get_direction() -> Vector2:
	return direction


func force_direction_for_test(new_direction: Vector2) -> void:
	direction = new_direction.limit_length(1.0)
	direction_changed.emit(direction)
	queue_redraw()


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
	var base_alpha := (0.18 if center_active else 0.03) if phone_compact else (0.40 if center_active else 0.15)
	var ring_alpha := (0.65 if center_active else 0.22) if phone_compact else (0.7 if center_active else 0.32)
	var knob_alpha := (0.8 if center_active else 0.28) if phone_compact else (0.9 if center_active else 0.52)
	var base_color := Color(0.025, 0.075, 0.12, base_alpha)
	var ring_color := Color(0.42, 0.86, 1.0, ring_alpha)
	var knob_color := Color(0.46, 0.9, 1.0, knob_alpha)
	# 疊兩層半透明圓與偏心亮斑，做出不靠 shader 的低成本玻璃感。
	if phone_compact and center_active:
		draw_circle(center, radius + 8.0, Color(0.0, 0.02, 0.06, 0.10))
	elif not phone_compact:
		draw_circle(center, radius + 10.0, Color(0.0, 0.02, 0.06, 0.26))
	draw_circle(center, radius + 6.0, base_color)
	draw_arc(center, radius, 0.0, TAU, 48, ring_color, 3.0)
	draw_arc(center, radius - 7.0, -2.75, -0.35, 32, Color(0.82, 0.98, 1.0, 0.24), 2.0)
	var knob_center := center + direction * radius
	draw_circle(knob_center, knob_radius + 4.0, Color(0.0, 0.04, 0.08, 0.42))
	draw_circle(knob_center, knob_radius, knob_color)
	draw_circle(knob_center - Vector2(knob_radius * 0.2, knob_radius * 0.24), knob_radius * 0.42, Color(1.0, 1.0, 1.0, 0.66))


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
