extends Node2D
## Cosmetic burst only. The director settles scraps and the boss reward
## before spawning this node, including on an immediate victory pause.
const CATALOG:=preload("res://scripts/services/equipment_catalog.gd")
const ICONS:=preload("res://scripts/services/equipment_icon_catalog.gd")
const ART:=preload("res://scripts/services/armory_art.gd")
const FX:=preload("res://scripts/services/art_resources.gd")
var is_keepsake:=false
var time:=0.0
var lifetime:=1.3
var pieces:Array[Sprite2D]=[]
var offsets:Array[Vector2]=[]
var title:Label
var title_at:=Vector2.ZERO
var glow:Sprite2D
var echo:Sprite2D

func _icon(texture:Texture2D,diameter:float) -> Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	FX.fit_sprite(sprite,texture,diameter)
	add_child(sprite)
	return sprite

func _tag(value:String,color:Color,px:int,at:Vector2) -> void:
	title=Label.new()
	title.text=value
	title.size=Vector2(242,32)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size",px)
	title.add_theme_color_override("font_color",color)
	title.add_theme_color_override("font_outline_color",Color("091424"))
	title.add_theme_constant_override("outline_size",4)
	title.z_index=4
	title_at=at-Vector2(121,16)
	add_child(title)

func _feature(tex:Texture2D,color:Color,diameter:float,at:Vector2) -> void:
	glow=_icon(FX.get_radial_glow(),diameter*3.3)
	glow.modulate=Color(color,.7)
	glow.material=FX.get_additive_material()
	glow.z_index=-1
	var hero:=_icon(tex,diameter)
	hero.z_index=2
	pieces.append(hero)
	offsets.append(at)
	echo=_icon(tex,diameter)
	echo.flip_v=true
	echo.scale.y*=.30
	echo.modulate=Color(color,.24)
	echo.z_index=1

func setup(ids:Array[String],boss:Dictionary,gold:int,trophy:Dictionary) -> void:
	is_keepsake=not trophy.is_empty()
	z_index=10 if is_keepsake else 3
	if is_keepsake:
		var color:Color=CATALOG.TROPHY_COLOR[trophy.tier]
		lifetime=2.15
		_feature(ART.icon(trophy.definition_id),color,51,Vector2(0,-62))
		_tag("%s · %s"%[CATALOG.TROPHY_NAMES[trophy.tier],trophy.name],color,18,Vector2(0,-107))
	else:
		var total:=ids.size()
		for i in total:
			var angle:=TAU*float(i)/total+.48
			var sprite:=_icon(ART.icon(ids[i]),25.0 if total>1 else 20.0)
			sprite.modulate=Color("8692a5")
			sprite.set_meta("definition_id",ids[i])
			sprite.rotation=angle*.4
			pieces.append(sprite)
			offsets.append(Vector2(56*cos(angle),26*sin(angle)+6))
		if not boss.is_empty():
			var texture:=ICONS.get_slot_icon(boss.slot,boss.rarity)
			_feature(texture,boss.color,34,Vector2(0,-25))
			_tag("%s · 殘裝 ×%d"%[boss.name,total],boss.color,15,Vector2(0,44))
		elif total>1 or gold>0:
			var text:="回收殘裝 ×%d"%total
			if gold>0:text+="  金幣 +%d"%gold
			_tag(text,CATALOG.SCRAP_COLOR,13,Vector2(0,42))
	_tick()

func _process(delta:float) -> void:
	time+=delta
	if time>=lifetime:
		queue_free()
		return
	_tick()

func _tick() -> void:
	var fade:=clampf((lifetime-time)/.32,0.,1.)
	modulate.a=fade
	var last:=pieces.size()-1
	for i in pieces.size():
		var t:=clampf((time-.021*(i%4))/.45,0.,1.)
		var h:=(54.0 if is_keepsake else 32.0+6*(i%3))*4*t*(1-t)
		var bounce:=clampf((time-.45-.021*(i%4))/.19,0.,1.)
		h+=6.0*4*bounce*(1-bounce)
		var at:=offsets[i]*(1.0-(1.-t)*(1.-t))
		pieces[i].position=at-Vector2(0,h+5)
		if i==last and glow:
			glow.position=pieces[i].position
			glow.modulate.a=.57+.15*sin(time*6.)
			echo.position=at+Vector2(0,24 if is_keepsake else 16)
			echo.modulate.a=.24*t
	if title:
		title.position=title_at+Vector2.DOWN*8.0*(1.-clampf(time/.23,0,1))
		title.modulate.a=clampf(time/.19,0.,1.)
