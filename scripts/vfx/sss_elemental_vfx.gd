extends Node2D

# R75: Elaborate multi-layer visual bursts for Dark & Light SSS Extra Combat Skills
# plus Captain Crescent Slash Muzzle Flash.

var _kind: String = "light"
var _radius: float = 240.0
var _color: Color = Color(1.0, 0.88, 0.36)
var _accent: Color = Color(1.0, 1.0, 0.92)
var _age: float = 0.0
var _duration: float = 0.82
var _angle: float = 0.0

static func spawn_sss_burst(parent: Node, world_pos: Vector2, element: String, radius: float = 260.0) -> Node2D:
	if parent == null:
		return null
	var script_res: GDScript = load("res://scripts/vfx/sss_elemental_vfx.gd")
	var fx: Node2D = script_res.new()
	fx.name = "SSSElementalVFX"
	fx.global_position = world_pos
	fx._kind = "dark" if element == "dark" else "light"
	fx._radius = clampf(radius, 120.0, 340.0)
	fx._duration = 0.82
	fx.z_index = 18
	if fx._kind == "dark":
		fx._color = Color(0.68, 0.22, 1.0)
		fx._accent = Color(1.0, 0.32, 0.58)
	else:
		fx._color = Color(1.0, 0.86, 0.32)
		fx._accent = Color(1.0, 0.98, 0.86)
	parent.add_child(fx)
	return fx

static func spawn_slash_flash(parent: Node, world_pos: Vector2, direction: Vector2, blade_color: Color, scale_mult: float = 1.0) -> Node2D:
	if parent == null:
		return null
	var script_res: GDScript = load("res://scripts/vfx/sss_elemental_vfx.gd")
	var fx: Node2D = script_res.new()
	fx.name = "CaptainSlashFlash"
	fx.global_position = world_pos
	fx._kind = "slash"
	fx._angle = direction.angle()
	fx._radius = 34.0 * clampf(scale_mult, 0.85, 1.6)
	fx._color = blade_color
	fx._accent = Color(1.0, 1.0, 0.95)
	fx._duration = 0.16
	fx.z_index = 14
	parent.add_child(fx)
	return fx

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := clampf(_age / maxf(0.001, _duration), 0.0, 1.0)
	var fade := pow(1.0 - t, 1.35)
	if _kind == "slash":
		_draw_slash_flash(t, fade)
	elif _kind == "dark":
		_draw_dark_sss(t, fade)
	else:
		_draw_light_sss(t, fade)

func _draw_slash_flash(t: float, fade: float) -> void:
	var r := _radius * (0.72 + t * 0.55)
	var span := 1.15
	var a0 := _angle - span * 0.5
	var a1 := _angle + span * 0.5
	draw_arc(Vector2.ZERO, r, a0, a1, 16, Color(_color.r, _color.g, _color.b, 0.72 * fade), 7.5 * fade, true)
	draw_arc(Vector2.ZERO, r * 0.92, a0 + 0.12, a1 - 0.12, 14, Color(_accent.r, _accent.g, _accent.b, 0.95 * fade), 3.2 * fade, true)

func _draw_dark_sss(t: float, fade: float) -> void:
	var expand := _radius * (0.22 + 0.78 * (1.0 - pow(1.0 - t, 2.5)))
	# Dark gravity core
	draw_circle(Vector2.ZERO, expand * 0.34, Color(0.05, 0.01, 0.12, 0.78 * fade))
	draw_arc(Vector2.ZERO, expand * 0.36, 0.0, TAU, 28, Color(_accent.r, _accent.g, _accent.b, 0.92 * fade), 4.5 * fade, true)
	# Outer violet-crimson shockwave ring
	draw_arc(Vector2.ZERO, expand, 0.0, TAU, 36, Color(_color.r, _color.g, _color.b, 0.85 * fade), 6.0 * fade, true)
	draw_arc(Vector2.ZERO, expand * 0.72, t * 4.0, t * 4.0 + PI * 1.4, 24, Color(_accent.r, _accent.g, _accent.b, 0.75 * fade), 3.5 * fade, true)
	# 8 Swirling void rift slash lines
	for i in range(8):
		var ang := float(i) * (TAU / 8.0) + t * 2.8
		var inner := Vector2.from_angle(ang) * (expand * 0.25)
		var outer := Vector2.from_angle(ang + 0.25) * (expand * 1.04)
		draw_line(inner, outer, Color(_color.r, _color.g, _color.b, 0.88 * fade), 3.6 * fade, true)
		draw_line(inner, outer, Color(1.0, 0.82, 0.96, 0.75 * fade), 1.4 * fade, true)

func _draw_light_sss(t: float, fade: float) -> void:
	var expand := _radius * (0.18 + 0.82 * (1.0 - pow(1.0 - t, 2.2)))
	# 3 Descending heavenly judgment pillars
	for offset_x in [-expand * 0.42, 0.0, expand * 0.42]:
		var w := (26.0 if absf(offset_x) < 1.0 else 16.0) * fade
		var top_y := -220.0 * (1.0 - t * 0.25)
		draw_rect(Rect2(offset_x - w * 0.5, top_y, w, absf(top_y) + 28.0), Color(_color.r, _color.g, _color.b, 0.42 * fade))
		draw_rect(Rect2(offset_x - w * 0.2, top_y, w * 0.4, absf(top_y) + 28.0), Color(_accent.r, _accent.g, _accent.b, 0.88 * fade))
	# Twin sacred golden rings
	draw_arc(Vector2.ZERO, expand, 0.0, TAU, 36, Color(_color.r, _color.g, _color.b, 0.9 * fade), 5.5 * fade, true)
	draw_arc(Vector2.ZERO, expand * 0.65, 0.0, TAU, 28, Color(_accent.r, _accent.g, _accent.b, 0.8 * fade), 3.0 * fade, true)
	# 8-point radiant starburst cross
	for i in range(8):
		var ang := float(i) * (TAU / 8.0) - t * 1.2
		var len_r := expand * (1.05 if i % 2 == 0 else 0.68)
		draw_line(Vector2.ZERO, Vector2.from_angle(ang) * len_r, Color(_accent.r, _accent.g, _accent.b, 0.92 * fade), (4.0 if i % 2 == 0 else 2.2) * fade, true)
