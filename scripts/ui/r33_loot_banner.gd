extends Control

const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const LAYOUT := preload("res://scripts/ui/battle_layout.gd")
const CATALOG:=preload("res://scripts/services/equipment_catalog.gd")
const ART:=preload("res://scripts/services/armory_art.gd")
var priority:=0
var duration:=1.7
var waiting:Array[Dictionary]=[]
var age := 0.0
var title: Label
var benefit: Label
var accent := Color("8ebaff")
var active := false
var panel_style: StyleBoxFlat
var gear_icon: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.045, 0.085, 0.95)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	gear_icon = TextureRect.new()
	gear_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gear_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gear_icon.position = Vector2(8,10)
	gear_icon.size = Vector2(36,36)
	gear_icon.mouse_filter = MOUSE_FILTER_IGNORE
	gear_icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(gear_icon)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 17)
	title.position = Vector2(49, 8)
	title.size = Vector2(244, 25)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	benefit = Label.new()
	benefit.add_theme_font_size_override("font_size", 12)
	benefit.position = Vector2(49, 33)
	benefit.size = Vector2(244, 19)
	benefit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(benefit)
	visible = false

func clear() -> void:
	active=false
	visible=false
	waiting.clear()
	priority=0
	age=0.

func show_keepsake(item:Dictionary) -> void:
	if not CATALOG.TROPHY_NAMES.has(item.get("tier","")):return
	if active and priority>=4:
		waiting.append(item.duplicate())
		return
	age=0.
	active=true
	priority=5 if item.tier=="red" else 4
	duration=3.1
	gear_icon.texture=ART.icon(item.definition_id)
	accent=CATALOG.TROPHY_COLOR[item.tier]
	panel_style.border_color=accent
	title.text="%s · %s"%[CATALOG.TROPHY_NAMES[item.tier],item.name]
	title.add_theme_color_override("font_color",accent)
	benefit.text="永久裝備已保留"
	benefit.add_theme_color_override("font_color",Color("ecf4ff"))
	queue_redraw()

func show_item(item: Dictionary, _replaced: Dictionary, equipped: bool) -> void:
	if not equipped or (active and priority>int(item.get("rarity",0))):
		return
	priority=int(item.get("rarity",0))
	duration=1.45
	age = 0.0
	active = true
	accent = item.get("color", Color("8ebaff"))
	gear_icon.texture = preload("res://scripts/services/equipment_icon_catalog.gd").get_slot_icon(str(item.get("slot","core")),int(item.get("rarity",0)))
	panel_style.border_color = Color(accent, 0.85)
	title.text = "本局%s · %s" % [str(item.get("rarity_name", "裝備")), str(item.get("name", ""))]
	title.add_theme_color_override("font_color", accent.lightened(0.45))
	benefit.text = str(item.get("description", "")).split("\n")[0]
	benefit.add_theme_color_override("font_color", Color("d3ddf2"))
	queue_redraw()

func _process(delta: float) -> void:
	if not active:
		return
	# Equipment is informational. Keep both its contents and display time until
	# telegraphed danger and important battle feedback have cleared.
	if _notification_blocked():
		visible = false
		return
	age += delta
	if age > duration:
		active = false
		visible = false
		priority=0
		if not waiting.is_empty():show_keepsake(waiting.pop_front())
		return
	var view := MOBILE.ui_layout_size(get_viewport().get_visible_rect().size)
	var phone := MOBILE.use_mobile_ui(view)
	var portrait := view.y > view.x
	# The generic touch-control pass can enlarge labels; restore this compact
	# notification's measured typography after every viewport/layout update.
	title.add_theme_font_size_override("font_size", 16 if priority>=4 else 14)
	benefit.add_theme_font_size_override("font_size", 12)
	title.clip_text = true
	benefit.clip_text = true
	LAYOUT.place(self,LAYOUT.regions(view,phone).notice)
	title.size.x = maxf(1.0, size.x - 57.0)
	benefit.size.x = title.size.x
	var face:=title.get_theme_font("font")
	var px:=title.get_theme_font_size("font_size")
	while px>11 and face.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>title.size.x:
		px-=1
	title.add_theme_font_size_override("font_size",px)
	var bond_active: bool = is_instance_valid(GameManager.squad_manager) and GameManager.squad_manager.bond_reveal_timer > 0.0
	var picker := get_parent().get_node_or_null("FormationPicker")
	var choosing: bool = is_instance_valid(picker) and picker.visible
	visible = not choosing and not bond_active and not GameManager.is_system_pause_active() and not GameManager.manual_paused and GameManager.game_running
	modulate.a = minf(1.0, age / 0.08) * minf(1.0, (duration - age) / 0.24)
	queue_redraw()

func _notification_blocked() -> bool:
	var director: Node = GameManager.tactical_director
	if is_instance_valid(director) and is_instance_valid(director.relay):
		var pressure: Node = director.relay.pressure
		if is_instance_valid(pressure) and pressure.enabled and pressure.started and pressure.phase in ["warning", "active"]:
			return true
	var hud := get_parent().get_parent()
	if hud.has_method("has_urgent_toast") and hud.has_urgent_toast():
		return true
	var squad: Node = GameManager.squad_manager
	var picker := get_parent().get_node_or_null("FormationPicker")
	return (is_instance_valid(picker) and picker.visible) or (is_instance_valid(squad) and squad.bond_reveal_timer > 0.0) or get_tree().paused or not GameManager.game_running

func _draw() -> void:
	if not active:
		return
	draw_style_box(panel_style, Rect2(Vector2.ZERO, size))
