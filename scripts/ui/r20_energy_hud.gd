extends RefCounted
## 只讀取戰鬥狀態，不改能量或關卡。第一次進戰場才建立，村口不載入特效。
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

	# 只使用這間房已載入的底圖。頭像和目標以相同投影定位，不靠猜測地圖邊界。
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

	# 方向取自實際地板投影，鏡頭俯角與高低差已包含在內。
	pointer=_group(root)
	var shadow:TextureRect=u.pic("ic_up",pointer,Vector2(52,60))
	shadow.self_modulate=Color(.045,.04,.06,.94)
	u.put(shadow,Vector2(0,2))
	var arrow:TextureRect=u.pic("ic_up",pointer,Vector2(45,53))
	arrow.self_modulate=Color(3.5,2.25,.95)
	u.put(arrow,Vector2.ZERO)

func _prepare_flash(u:CanvasLayer) -> void:
	# 逐格原畫從聚光到碎散，透明亮度受玩家的特效設定控制。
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
	# 第一關可直接點箭頭帶路。後續只有「多」且停下來找路時短暫顯示。
	var stage:int=g.room.locks26.keys.level if is_instance_valid(g.trail.field) else g.run_n
	var more:bool=g.keep.get("r26",{}).get("hints",{}).get("mode","少")=="多"
	var resting:bool=more and g.energy.idle>=4.0 and g.energy.idle<7.0
	pointer.visible=(stage==1 or resting) and target.is_finite() and g.hero.spot.distance_to(target)>.95
	if not pointer.visible:return
	var v:Vector2=g.ui.view
	var pad:Vector2=g.ui.pad
	var foot:Vector2=g.to_screen(g.room.to_px(g.hero.spot))
	var to:Vector2=g.to_screen(g.room.to_px(target))-foot
	var aim:=to.normalized()
	pointer.rotation=aim.angle()+PI*.5
	var from:Vector2=g.to_screen(g.room.to_px(g.hero.spot,1.03))
	var p:=from+aim*(v.y*.155+5.0*sin(clock*6.0))
	# 靠近邊緣時仍留在螢幕內，避開左右操作區。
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
	var phrase:String=g.energy.hint
	var span:=minf(624.0,view.x-u.pad.x*2-666)
	var story:bool=field and g.room.tasks.has(g.room.map.here)
	bar.visible=not boss_fight and not g.won
	if bar.visible:
		var percent:int=g.energy.percent()
		fill.value=percent
		fill.self_modulate=Color(1.46,2.75,.80) if percent==100 else Color(.55,2.45,4.6)
		var message:="裂隙能量　%d%%"%percent
		if field:
			message=g.room.locks26.status()
			var keys:RefCounted=g.room.locks26.keys
			# 一般探索把目標併入進度條。必要對話、地底目標和教學另留一行。
			if keys.level>1 and keys.hints.mode()!="多" and not story and not g.room.map.below() and g.loot.is_empty() and not g.boss:
				var door:Dictionary=keys.door()
				if door.ready:message="王門已開，進門挑戰首領"
				elif door.awake>door.have:message+="　打倒守鑰者"
				else:message+="　打怪引出守鑰者"
				phrase=""
		_write(u,goal,message,BAR*.5-Vector2(0,1),BAR.x-80)
		bar.scale=Vector2.ONE*minf(1.0,span/BAR.x)
		u.put(bar,Vector2(view.x*.5,42))
	chart.position=Vector2(view.x-u.pad.x-MAP.x-118,12)
	if field:chart.hide()
	else:_map(g,g.energy.boss_at)
	_guide(g,g.energy.target)
	if not pointer.visible and not field:
		phrase=phrase.replace("沿箭頭走，","").replace("沿箭頭","").replace("往箭頭走，","").replace("箭頭處","火盆")
	hint.visible=phrase!="" and g.energy.flash<=0 and (not boss_fight or (g.fervor.note_time<=0 and g.boss.state not in ["tell","charge"]))
	if hint.visible:
		var center_y:=157 if boss_fight else 52 if g.won else 98
		if story and phrase.length()>21:
			var mid:=ceili(phrase.length()*.5)
			phrase=phrase.left(mid)+"\n"+phrase.substr(mid)
			center_y=110
		_write(u,hint,phrase,Vector2(view.x*.5,center_y),span)
	_flash(g,g.energy.flash)
