extends Node2D

const CATALOG := preload("res://scripts/services/equipment_catalog.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")

var director: Node = null
var item: Dictionary = {}
var age: float = 0.0
var animation_timer: float = 0.0
var start_angle: float = 0.0
var drift: Vector2 = Vector2.ZERO
var magnetized: bool = false
var collected: bool = false
var rarity_color := Color.WHITE
var name_label: Label = null
var icon: Sprite2D
var glow: Sprite2D = null
var shadow: Sprite2D = null
var echo:Sprite2D
var tier:=0
var lift:=0.0
var distance_from_start:=0.0


func setup(loot_director: Node, equipment: Dictionary, angle: float = 0.0) -> void:
	director = loot_director
	item = equipment.duplicate(true)
	tier=clampi(int(item.get("rarity",0)),0,3)
	rarity_color = item.get("color", Color.WHITE)
	start_angle = angle
	drift=Vector2(cos(angle),sin(angle)*.55)*(29.0 if tier==0 else 48.0)
	z_index = 4
	add_to_group("equipment_drops")
	shadow = Sprite2D.new()
	shadow.texture = ART_RESOURCES.get_ellipse_shadow()
	shadow.modulate = Color(0, 0, 0, 0.66)
	shadow.position.y = 7.0
	shadow.z_index = -2
	ART_RESOURCES.fit_sprite(shadow, shadow.texture, 37.0)
	add_child(shadow)
	glow = Sprite2D.new()
	glow.texture = ART_RESOURCES.get_radial_glow()
	glow.material = ART_RESOURCES.get_additive_material()
	glow.modulate = Color(rarity_color, 0.3)
	glow.z_index = -1
	ART_RESOURCES.fit_sprite(glow, glow.texture, 48.0+16.0*tier)
	add_child(glow)
	icon = Sprite2D.new()
	icon.texture = preload("res://scripts/services/equipment_icon_catalog.gd").get_slot_icon(str(item.slot),int(item.rarity))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ART_RESOURCES.fit_sprite(icon,icon.texture,25.0+3*tier)
	icon.position.y = -7
	add_child(icon)
	name_label = Label.new()
	var title:=str(item.get("name",""))
	name_label.text = title.get_slice("·",1) if tier==0 and title.contains("·") else title
	name_label.position = Vector2(-92.0, 7.0)
	name_label.size = Vector2(184.0, 26.0)
	name_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 13 if tier<2 else 15)
	name_label.add_theme_color_override("font_color", rarity_color)
	name_label.add_theme_color_override("font_outline_color", Color(0.015, 0.02, 0.04))
	name_label.add_theme_constant_override("outline_size", 4)
	add_child(name_label)
	if tier>=1:
		echo=Sprite2D.new()
		echo.texture=icon.texture
		echo.texture_filter=icon.texture_filter
		echo.scale=icon.scale*Vector2(1,.28)
		echo.flip_v=true
		echo.position.y=10
		echo.z_index=-1
		echo.modulate=Color(rarity_color,.19)
		add_child(echo)
	# Nameplates stay below all HUD layers and never intercept a touch.
	name_label.visible=false


func _physics_process(delta: float) -> void:
	if collected or item.is_empty():
		return
	age += delta
	animation_timer += delta
	if age-delta < .43:
		# Ballistic rise and a softer landing bounce. Do not feed any of
		# this movement or sampling back into the random combat streams.
		var t:=clampf(age/.31,0.,1.)
		var dist:=1.-(1.-t)*(1.-t)
		global_position+=drift*(dist-distance_from_start)
		distance_from_start=dist
		var hop:=clampf((age-.31)/.12,0.,1.)
		lift=4.*t*(1.-t)*(24.+tier*6.)+4.*hop*(1.-hop)*5.
		icon.position.y=-8.-lift
		icon.rotation=sin(start_angle)*.48*(1.-t)
		shadow.scale=Vector2.ONE*((37.-lift*.26)/maxf(shadow.texture.get_width(),shadow.texture.get_height()))
		glow.position.y=icon.position.y
		if is_instance_valid(echo):echo.modulate.a=.2*t
	if age>=.47+.06*tier:
		var collector := _find_collector()
		if collector != null:
			var distance := global_position.distance_to(collector.global_position)
			var radius := maxf(145.0, float(collector.get_pickup_radius()) + 42.0) if collector.has_method("get_pickup_radius") else 145.0
			if distance <= radius:
				magnetized = true
			if magnetized:
				global_position = global_position.move_toward(collector.global_position, (390.0 + maxf(0.0, radius - distance) * 5.0) * delta)
				if global_position.distance_squared_to(collector.global_position) <= 24.0 * 24.0:
					collect_now()
	# One short label for a white item. Blue and violet keep their names
	# longer; all labels yield to the pickup motion.
	if animation_timer >= 0.1:
		animation_timer = 0.0
		name_label.visible=not magnetized and age>=.15 and age<(.62 if tier==0 else 1.5 if tier==1 else 2.5)
		glow.modulate.a = .19+.12*tier+sin(age*4.+start_angle)*.06
		if age>.43:
			icon.position.y=-8.-sin(age*4.+start_angle)*2.
			glow.position.y=icon.position.y


func _find_collector() -> Node2D:
	var members: Array = []
	if GameManager.squad_manager != null and is_instance_valid(GameManager.squad_manager):
		members = GameManager.squad_manager.get_members()
	elif GameManager.player != null and is_instance_valid(GameManager.player):
		members = [GameManager.player]
	var nearest: Node2D = null
	var nearest_distance := INF
	for member in members:
		if member == null or not is_instance_valid(member) or member.get("is_alive") == false:
			continue
		var distance: float = global_position.distance_squared_to(member.global_position)
		if distance < nearest_distance:
			nearest = member as Node2D
			nearest_distance = distance
	return nearest


func collect_now() -> void:
	if collected:
		return
	collected = true
	remove_from_group("equipment_drops")
	if director != null and is_instance_valid(director):
		director.collect_item(item)
	queue_free()
