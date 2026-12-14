extends Node2D

# R99: High-craft painted multi-layer visual bursts for Dark & Light SSS Extra Combat Skills
# plus Captain Crescent Slash Muzzle Flash (replaces flat draw_rect / draw_arc shapes).

const SPRITE_LOADER := preload("res://scripts/services/sprite_loader.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")
const SLASH_TEX_PATH := "res://assets/art/r95/attack_blade_wave.webp"
const LIGHT_BURST_PATH := "res://assets/art/r95/vfx_light_burst.webp"
const VOID_BURST_PATH := "res://assets/art/r95/vfx_void_burst.webp"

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
		fx._accent = Color(1.0, 0.36, 0.64)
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
	draw_set_transform(Vector2.ZERO, _angle)
	var reach := _radius * (0.68 + t * 0.42)
	var glow_tex := ART_RESOURCES.get_radial_glow()
	if glow_tex != null:
		var g_sz := reach * 2.1
		draw_texture_rect(glow_tex, Rect2(-g_sz * 0.32, -g_sz * 0.5, g_sz, g_sz), false, Color(_color.r, _color.g, _color.b, 0.28 * fade))
	var tex := SPRITE_LOADER.get_texture(SLASH_TEX_PATH)
	if tex != null:
		var sz := reach * 1.55
		var tint := Color(lerpf(1.0, _color.r, 0.42), lerpf(1.0, _color.g, 0.42), lerpf(1.0, _color.b, 0.42), 0.86 * fade)
		draw_texture_rect(tex, Rect2(reach * 0.12 - sz * 0.45, -sz * 0.5, sz, sz), false, tint)
	else:
		draw_arc(Vector2.ZERO, reach, -0.58, 0.58, 16, Color(_color.r, _color.g, _color.b, 0.72 * fade), 6.0 * fade, true)
	# Crisp tapered speed arc highlight
	var segs := 8
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-0.62, 0.62, u0)
		var a1 := lerpf(-0.62, 0.62, u1)
		var bell := sin(u1 * PI)
		draw_line(Vector2.from_angle(a0) * (reach * 0.94), Vector2.from_angle(a1) * (reach * 0.94), Color(_accent.r, _accent.g, _accent.b, 0.88 * fade * bell), maxf(0.8, 3.0 * fade * bell), true)
	draw_set_transform(Vector2.ZERO)

func _draw_tapered_pillar(cx: float, base_y: float, height: float, half_w: float, col: Color) -> void:
	var top_c := Color(col.r, col.g, col.b, 0.0)
	var mid_c := Color(col.r, col.g, col.b, col.a * 0.78)
	var bot_c := Color(col.r, col.g, col.b, 0.0)
	var y_top := base_y - height
	var y_mid := base_y - height * 0.22
	var y_bot := base_y + 20.0
	draw_polygon(
		PackedVector2Array([Vector2(cx - half_w * 0.35, y_top), Vector2(cx + half_w * 0.35, y_top), Vector2(cx + half_w, y_mid), Vector2(cx - half_w, y_mid)]),
		PackedColorArray([top_c, top_c, mid_c, mid_c])
	)
	draw_polygon(
		PackedVector2Array([Vector2(cx - half_w, y_mid), Vector2(cx + half_w, y_mid), Vector2(cx + half_w * 0.75, y_bot), Vector2(cx - half_w * 0.75, y_bot)]),
		PackedColorArray([mid_c, mid_c, bot_c, bot_c])
	)

func _draw_dark_sss(t: float, fade: float) -> void:
	var expand := _radius * (0.24 + 0.76 * (1.0 - pow(1.0 - t, 2.5)))
	var glow_tex := ART_RESOURCES.get_radial_glow()
	if glow_tex != null:
		var g_sz := expand * 2.35
		draw_texture_rect(glow_tex, Rect2(-g_sz * 0.5, -g_sz * 0.5, g_sz, g_sz), false, Color(_color.r, _color.g, _color.b, 0.34 * fade))
	# Singularity dark core + luminous magenta rim
	draw_circle(Vector2.ZERO, expand * 0.28, Color(0.04, 0.01, 0.10, 0.72 * fade))
	draw_arc(Vector2.ZERO, expand * 0.30, 0.0, TAU, 28, Color(_accent.r, _accent.g, _accent.b, 0.88 * fade), maxf(1.0, 3.6 * fade), true)
	# Painted rotating void rift burst sprite
	var void_tex := SPRITE_LOADER.get_texture(VOID_BURST_PATH)
	if void_tex != null:
		draw_set_transform(Vector2.ZERO, t * 2.4)
		var v_sz := expand * 1.95
		draw_texture_rect(void_tex, Rect2(-v_sz * 0.5, -v_sz * 0.5, v_sz, v_sz), false, Color(1.0, 0.92, 1.0, 0.90 * fade))
		draw_set_transform(Vector2.ZERO, -t * 1.6 + PI)
		var v_sz2 := expand * 1.45
		draw_texture_rect(void_tex, Rect2(-v_sz2 * 0.5, -v_sz2 * 0.5, v_sz2, v_sz2), false, Color(_accent.r, _accent.g, _accent.b, 0.55 * fade))
		draw_set_transform(Vector2.ZERO)
	# Counter-rotating segmented abyssal rune ring & outer shockwave
	draw_arc(Vector2.ZERO, expand, 0.0, TAU, 40, Color(_color.r, _color.g, _color.b, 0.78 * fade), maxf(1.2, 4.6 * fade), true)
	for i in range(6):
		var a0 := TAU * float(i) / 6.0 + t * 2.2
		draw_arc(Vector2.ZERO, expand * 0.76, a0, a0 + 0.62, 10, Color(_accent.r, _accent.g, _accent.b, 0.72 * fade), maxf(1.0, 2.8 * fade), true)

func _draw_light_sss(t: float, fade: float) -> void:
	var expand := _radius * (0.20 + 0.80 * (1.0 - pow(1.0 - t, 2.2)))
	var glow_tex := ART_RESOURCES.get_radial_glow()
	if glow_tex != null:
		var g_sz := expand * 2.4
		draw_texture_rect(glow_tex, Rect2(-g_sz * 0.5, -g_sz * 0.5, g_sz, g_sz), false, Color(_color.r, _color.g, _color.b, 0.36 * fade))
	# Three smoothly tapered heavenly light beams (zero blunt draw_rect edges)
	for offset_x in [-expand * 0.38, 0.0, expand * 0.38]:
		var center_beam := absf(offset_x) < 1.0
		var hw := (22.0 if center_beam else 13.0) * (0.45 + 0.55 * fade)
		var h := (240.0 if center_beam else 190.0) * (1.0 - t * 0.18)
		_draw_tapered_pillar(offset_x, 0.0, h, hw, Color(_color.r, _color.g, _color.b, 0.44 * fade))
		_draw_tapered_pillar(offset_x, 0.0, h * 0.92, hw * 0.42, Color(_accent.r, _accent.g, _accent.b, 0.82 * fade))
	# Painted radiant golden crystal sunburst sprite
	var light_tex := SPRITE_LOADER.get_texture(LIGHT_BURST_PATH)
	if light_tex != null:
		draw_set_transform(Vector2.ZERO, -t * 1.1)
		var l_sz := expand * 1.85
		draw_texture_rect(light_tex, Rect2(-l_sz * 0.5, -l_sz * 0.5, l_sz, l_sz), false, Color(1.0, 1.0, 0.96, 0.92 * fade))
		draw_set_transform(Vector2.ZERO)
	# Twin sacred golden shockwave rings & segmented halo arcs
	draw_arc(Vector2.ZERO, expand, 0.0, TAU, 40, Color(_color.r, _color.g, _color.b, 0.82 * fade), maxf(1.2, 4.4 * fade), true)
	draw_arc(Vector2.ZERO, expand * 0.68, 0.0, TAU, 32, Color(_accent.r, _accent.g, _accent.b, 0.72 * fade), maxf(1.0, 2.2 * fade), true)
	for i in range(8):
		var a0 := TAU * float(i) / 8.0 - t * 1.6
		draw_arc(Vector2.ZERO, expand * 0.84, a0, a0 + 0.42, 8, Color(_accent.r, _accent.g, _accent.b, 0.68 * fade), maxf(1.0, 2.4 * fade), true)
