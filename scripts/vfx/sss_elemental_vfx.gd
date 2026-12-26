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
	draw_set_transform(Vector2.ZERO)

# 從天上灑下來的一道柔光。
func _light_shaft(cx: float, height: float, half_w: float, tone: Color) -> void:
	draw_texture_rect(ART_RESOURCES.get_radial_glow(), Rect2(cx - half_w * 2.0, -height, half_w * 4.0, height * 1.25), false, tone)

func _draw_dark_sss(t: float, fade: float) -> void:
	var expand := _radius * (0.24 + 0.76 * (1.0 - pow(1.0 - t, 2.5)))
	var glow_tex := ART_RESOURCES.get_radial_glow()
	if glow_tex != null:
		var g_sz := expand * 2.35
		draw_texture_rect(glow_tex, Rect2(-g_sz * 0.5, -g_sz * 0.5, g_sz, g_sz), false, Color(_color.r, _color.g, _color.b, 0.34 * fade))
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
		_light_shaft(offset_x, h, hw, Color(_color.r, _color.g, _color.b, 0.44 * fade))
		_light_shaft(offset_x, h * 0.92, hw * 0.42, Color(_accent.r, _accent.g, _accent.b, 0.82 * fade))
	# Painted radiant golden crystal sunburst sprite
	var light_tex := SPRITE_LOADER.get_texture(LIGHT_BURST_PATH)
	if light_tex != null:
		draw_set_transform(Vector2.ZERO, -t * 1.1)
		var l_sz := expand * 1.85
		draw_texture_rect(light_tex, Rect2(-l_sz * 0.5, -l_sz * 0.5, l_sz, l_sz), false, Color(1.0, 1.0, 0.96, 0.92 * fade))
		draw_set_transform(Vector2.ZERO)
