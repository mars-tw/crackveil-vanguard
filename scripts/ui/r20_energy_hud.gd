extends RefCounted
const ART:=preload("res://scripts/room/art.gd")
const ATLAS:=preload("res://r15/atlas.gd")
const MAP:=Vector2(158,124)
const BAR:=Vector2(600,62)
var root:Control
var bar:Control
var fill:TextureProgressBar
var goal:Label
var hint:Label
var journey_title:Label
var chart:Control
var floor_pic:TextureRect
var player:Control
var crown:Control
var pointer:Control
var spark:TextureRect
var herald:Control
var room_key:=""
var clock:=0.0
var flashes:Array[Texture2D]=[]

func _group(parent:Control,extent:Vector2=Vector2.ZERO) -> Control:
	var layer:=Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.size=extent
	parent.add_child(layer)
	return layer

func _caption(u:CanvasLayer,parent:Control,px:int,tone:Color) -> Label:
	var line:Label=u.word("",parent,px,u.serif,tone)
	line.add_theme_color_override("font_outline_color",Color("150e16"))
	line.add_theme_constant_override("outline_size",7)
	return line

func _write(u:CanvasLayer,line:Label,txt:String,center:Vector2,limit:float) -> void:
	if txt!=line.text:
		line.text=txt
		line.reset_size()
	line.scale=Vector2.ONE*minf(1,limit/maxf(1,line.size.x))
	u.put(line,center)

func _setup(u:CanvasLayer) -> void:
	root=_group(u.hud)
	bar=_group(root,BAR)
	var frame:TextureRect=u.pic("hp_frame",bar,BAR)
	frame.stretch_mode=TextureRect.STRETCH_SCALE
	fill=TextureProgressBar.new()
	fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fill.texture_progress=load("res://art/ui/hp_fill.png")
	fill.nine_patch_stretch=true
	fill.size=Vector2(BAR.x*.902,35)
	fill.position=(BAR-fill.size)*.5
	bar.add_child(fill)
	goal=_caption(u,bar,29,Color("fff9dc"))
	hint=_caption(u,root,26,Color("ffdf96"))
	journey_title=_caption(u,root,28,Color("ffe4aa"))

	chart=u.plate("slot_none",root,MAP,15)
	floor_pic=u.pic("gem_off",chart,MAP-Vector2(18,18))
	floor_pic.position=Vector2(9,9)
	floor_pic.self_modulate=Color(.80,.84,.92)
	crown=_group(chart)
	var badge:TextureRect=u.pic("icon_lamp",crown,Vector2(36,36))
	u.put(badge,Vector2.ZERO)
	var red:Label=_caption(u,crown,23,Color("ffdf92"))
	red.add_theme_color_override("font_outline_color",Color("781a0d"))
	_write(u,red,"王",Vector2.ZERO,32)
	player=_group(chart)
	u.put(u.pic("gem_off",player,Vector2(34,34)),Vector2.ZERO)
	var dot:TextureRect=u.pic("gem_on",player,Vector2(23,23))
	dot.self_modulate=Color(.28,1.22,1.65)
	u.put(dot,Vector2.ZERO)

	pointer=_group(root)
	var shadow:TextureRect=u.pic("ic_up",pointer,Vector2(52,60))
	shadow.self_modulate=Color(.045,.04,.06,.94)
	u.put(shadow,Vector2(0,2))
	var arrow:TextureRect=u.pic("ic_up",pointer,Vector2(45,53))
	arrow.self_modulate=Color(3.5,2.25,.95)
	u.put(arrow,Vector2.ZERO)

func _prepare_flash(u:CanvasLayer) -> void:
	for i in 6:flashes.append(ATLAS.tile("impact",18+i))
	spark=u.pic("gem_on",root)
	spark.stretch_mode=TextureRect.STRETCH_SCALE
	ATLAS.additive(spark)
	herald=_group(root)
	u.put(u.pic("ribbon",herald,Vector2(600,86)),Vector2.ZERO)
	var title:=_caption(u,herald,39,Color("ffdd88"))
	_write(u,title,"能量已滿，王出現了",Vector2.ZERO,490)

func _flash(g:Node2D,seconds:float) -> void:
	if seconds<=0:
		if spark:
			spark.hide()
			herald.hide()
		return
	var u:CanvasLayer=g.ui
	if not spark:_prepare_flash(u)
	var age:=maxf(0,1.6-seconds)
	spark.visible=age<.54
	if spark.visible:
		spark.texture=flashes[mini(5,int(age/.09))]
		spark.size=u.view
		spark.modulate=Color(1,.74,.38,.68*clampf(g.fx.vfx_bright,0,1))
	herald.show()
	herald.modulate.a=smoothstep(0,.15,age)*smoothstep(0,.28,seconds)
	herald.position=Vector2(u.view.x*.5,u.view.y*.31)

func _map(g:Node2D,boss_at:Vector2) -> void:
	var r:Node2D=g.room
	if room_key!=r.id:
		room_key=r.id
		var path:="res://art/rooms/%s/base.webp"%room_key
		floor_pic.texture=ART.tex(path) if ResourceLoader.exists(path) else null
	chart.visible=floor_pic.texture!=null
	if not chart.visible:return
	var bounds:Vector2=r.plane.size
	var scale_k:=minf(floor_pic.size.x/bounds.x,floor_pic.size.y/bounds.y)
	var offset:Vector2=(MAP-bounds*scale_k)*.5
	player.position=offset+r.to_px(g.hero.spot)*scale_k
	crown.visible=boss_at.is_finite()
	if crown.visible:
		crown.position=offset+r.to_px(boss_at)*scale_k
		crown.modulate.a=.86+.14*cos(clock*6.0)

func _guide(g:Node2D,target:Vector2) -> void:
	var field := is_instance_valid(g.trail.field)
	var more:bool=g.keep.get("r26",{}).get("hints",{}).get("mode","少")=="多"
	var resting:bool=more and g.energy.idle>=4.0 and g.energy.idle<7.0
	pointer.visible=(field or g.run_n==1 or resting) and target.is_finite() and g.hero.spot.distance_to(target)>.95
	if not pointer.visible:return
	var v:Vector2=g.ui.view
	var pad:Vector2=g.ui.pad
	var foot:Vector2=g.to_screen(g.room.to_px(g.hero.spot))
	var to:Vector2=g.to_screen(g.room.to_px(target))-foot
	var aim:=to.normalized()
	pointer.rotation=aim.angle()+PI*.5
	var from:Vector2=g.to_screen(g.room.to_px(g.hero.spot,1.03))
	var p:=from+aim*(v.y*.155+5.0*sin(clock*6.0))
	p=p.clamp(pad+Vector2(36,168),v-pad-Vector2(36,54))
	if p.y>v.y-pad.y-435:p.x=minf(p.x,v.x-pad.x-458)
	if p.y>v.y-318:p.x=maxf(p.x,pad.x+316)
	pointer.position=p

func draw_hud(g:Node2D,dt:float) -> void:
	var u:CanvasLayer=g.ui
	if g.trail.expanded or g.mode not in ["room","boss"] or u.page!="" or g.hero.dead() or (g.won and g.loot.is_empty()):
		if root:
			root.hide()
			if g.mode=="village":
				floor_pic.texture=null
				room_key=""
		return
	if not root:_setup(u)
	root.show()
	clock+=dt
	var view:Vector2=u.view
	root.size=view
	var boss_fight:bool=u.parts.boss.visible
	journey_title.visible=g.journey.inside()
	if journey_title.visible:
		bar.hide()
		hint.hide()
		pointer.hide()
		chart.hide()
		_flash(g,0)
		var title:String=g.journey.caption()
		if journey_title.text!=title:
			journey_title.text=title
			journey_title.reset_size()
		journey_title.scale=Vector2.ONE*minf(1,(view.x-2*u.pad.x-194)/maxf(1,journey_title.size.x))
		journey_title.position=Vector2(u.pad.x+26,19)
		return
	var field:=is_instance_valid(g.trail.field)
	var span:=minf(624.0,view.x-u.pad.x*2-666)
	hint.hide()
	bar.visible=not boss_fight and not g.won
	if bar.visible:
		var percent:int=g.energy.percent()
		fill.value=percent
		fill.self_modulate=Color(1.46,2.75,.80) if percent==100 else Color(.55,2.45,4.6)
		var message:=_objective(g,field,percent)
		_write(u,goal,message.replace("\n","　"),BAR*.5-Vector2(0,1),BAR.x-80)
		bar.scale=Vector2.ONE*minf(1.0,span/BAR.x)
		u.put(bar,Vector2(view.x*.5,42))
	chart.position=Vector2(view.x-u.pad.x-MAP.x-118,12)
	if field:chart.hide()
	else:_map(g,g.energy.boss_at)
	_guide(g,g.energy.target)
	_flash(g,g.energy.flash)
	if herald:herald.hide()

func _objective(g:Node2D,field:bool,percent:int) -> String:
	var u:CanvasLayer=g.ui
	if g.fervor.warning_time>0:return g.fervor.notice
	if field and g.room.map.below():return g.room.locks26.objective()
	if field and g.room.locks26.nav_label in ["事件","隱藏王"]:return g.room.locks26.objective()
	if g.energy.flash>0:return "能量已滿，挑戰首領"
	if g.fervor.note_time>0 and is_instance_valid(g.fervor.note) and g.fervor.note.text!="":
		return g.fervor.note.text
	if u.line_t>0 and u.parts.line.text!="" and u.parts.line.text.length()<=21:
		return u.parts.line.text
	if not g.loot.is_empty() and (not field or g.room.locks26.nav_label=="裝備"):return "撿起裝備，繼續前進"
	if not field:
		var msg:String=g.energy.hint
		return "能量 %d%%　%s"%[percent,msg] if msg.length()<=13 else msg
	var link:RefCounted=g.room.locks26
	var d:Dictionary=link.keys.door()
	var lead:="單命　" if g.iron.active else ""
	if not g.voyage.run.is_empty():lead=g.voyage.caption()+"　"
	if g.room.following:
		return lead+"帶路到%s　推搖桿接手"%link.nav_label
	if g.room.map.near_camp>=0 and g.energy.target.is_finite():
		return lead+"點箭頭繼續前往"+link.nav_label
	if g.run_n==1 and g.kills==0 and d.awake==0:
		return lead+"靠近怪物自動攻擊，打怪集能量"
	return lead+link.objective()
