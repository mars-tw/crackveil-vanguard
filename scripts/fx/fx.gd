extends Node2D
const HIT:="res://art/fx/hit.webp"
const DUST:="res://art/fx/dust.webp"
const SHARDS:="res://art/fx/shards.png"
const CRACK:="res://art/fx/crack.png"
const BEAM:="res://art/fx/beam.webp"
const FIRE:=preload("res://art/fx/flame.webp")
const GLOW:=preload("res://art/fx/glow.png")
const SLASH:="res://art/fx/slash.png"
const BLADE:="res://art/fx/moonblade.png"
const AB_TEX:={
	"poison":  "res://art/fx/ab_poison.png",
	"electric":"res://art/fx/ab_electric.png",
	"fire":    "res://art/fx/ab_fire.png",
	"ice":     "res://art/fx/ab_ice.png",
	"blood":   "res://art/fx/ab_blood.png",
	"shadow":  "res://art/fx/ab_shadow.png",
	"holy":    "res://art/fx/ab_holy.png",
}
const AB_COL:={
	"poison":  Color(.76,.26,1.0),
	"electric":Color(1.0,.78,.018),
	"fire":    Color(1.0,.235,.012),
	"ice":     Color(.38,.90,1.0),
	"blood":   Color(.88,.12,.18),
	"shadow":  Color(.32,.045,.72),
	"holy":    Color(1.0,.96,.78),
}
const CRACK_SHADER:="res://shaders/crack.gdshader"
const RIBBON:="res://shaders/ribbon.gdshader"
var vfx_bright:=0.85
var damage_numbers:=false
var ab_primary:=""
var ab_accent:=""
var ab_power:=0.0
var _aura_t:=0.0
var room:Node2D
var items:Array=[]
var free:Array[Sprite2D]=[]
var below:=Node2D.new()
var add_mat:=CanvasItemMaterial.new()
var rng:=RandomNumberGenerator.new()
var hero:Node2D
var ribbon:=MeshInstance2D.new()
var marks:Array=[]
var shown:=0
var _warning_areas:Array[Rect2]=[]
var _numbers:Array[Rect2]=[]
var _warning_ready:=false
var _ground_tells:Array[Dictionary]=[]
var _impact_points:Array[Vector2]=[]
var _impact_time:=0.0
const IMPACT:=preload("res://r25/u1_impact.gd")
var impact:=IMPACT.new(self)
var wounds:=preload("res://r25/u1_wounds.gd").new()

func _ready() -> void:
	add_mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	z_index=5
	rng.seed=7
	add_child(ribbon)
	E.hit.connect(_hit)
	E.blocked.connect(func(a):_spark(a,1.1,.8,.0))
	E.died.connect(_died)
	E.stepped.connect(func(a):puff(a,Vector2.ZERO,1,.35))
	E.pillar_broken.connect(func(a):
		burst(a,Vector2.ZERO,"stone",26,1.6)
		puff(a,Vector2.ZERO,12,1.5))
	E.bell_broken.connect(func(a):
		burst(a,Vector2.ZERO,"bronze",22,2.0)
		puff(a,Vector2.ZERO,8,1.2))
	E.bell_hit.connect(func(a):burst(a,Vector2.ZERO,"bronze",5,1.4))

func _ensure_ribbon() -> void:
	if not ribbon.material:
		ribbon.texture=load(SLASH)
		ribbon.material=ShaderMaterial.new()
		ribbon.material.shader=load(RIBBON)
		refresh_ribbon()

func enter(r:Node2D) -> void:
	wounds.clear()
	ribbon.hide()
	if r.id!="village":_ensure_ribbon()
	for q in items:q.n.queue_free()
	items.clear()
	marks.clear()
	_ground_tells.clear()
	_impact_points.clear()
	_impact_time=0.0
	room=r
	if below.get_parent():below.get_parent().remove_child(below)
	r.ground.add_child(below)

var _battle_textures:Dictionary={}
func _pic(tex:Variant,add:bool,parent:Node=self) -> Sprite2D:
	if tex is String:
		if not _battle_textures.has(tex):_battle_textures[tex]=load(tex)
		tex=_battle_textures[tex]
	var s:=Sprite2D.new()
	s.texture=tex
	if add:s.material=add_mat
	parent.add_child(s)
	return s

func _hit(at:Vector2,from:Vector2,stuff:String,level:int,_count:int) -> void:
	if items.size()>=164 and _count<=0:return
	if items.size()>=222:return
	var dir:=at-from
	if _count<=0:
		burst(at,dir.normalized(),stuff,2,.75)
		return
	burst(at,dir.normalized(),stuff,9 if level>1 else 4,1.0 if level>1 else .7)
	if _impact_points.size()>=4:return
	for p in _impact_points:
		if p.distance_squared_to(at)<1.44:return
	if _impact_points.is_empty():_impact_time=.12
	_impact_points.append(at)
	_spark(at,.84 if level>1 else .62,.85,dir.angle())
	if ab_primary!="" and ab_power>0.05:
		ability_hit(at,ab_primary,ab_power*(1.25 if level>1 else 0.9))
		if ab_accent!="" and level>1:ability_hit(at+Vector2(rng.randf_range(-.3,.3),rng.randf_range(-.2,.2)),ab_accent,ab_power*.55)

func set_ability(primary_name:String,accent_name:String,power:float,bright:=0.85) -> void:
	ab_primary=primary_name
	ab_accent=accent_name
	ab_power=power
	vfx_bright=clampf(bright,0.25,1.35)
	refresh_ribbon()

var style_tone:=Color(.86,.93,1)
func refresh_ribbon() -> void:
	if not ribbon.material:return
	var active:bool=AB_COL.has(ab_primary) and ab_power>.05
	var c:Color=AB_COL[ab_primary] if active else style_tone
	ribbon.material.set_shader_parameter("tone",Vector3(c.r,c.g,c.b))
	ribbon.material.set_shader_parameter("power",clampf((.58+ab_power*.52)*vfx_bright,.2,1.35) if active else 0.0)

func ability_hit(at:Vector2,ab:String,pwr:=1.0) -> void:
	if not AB_TEX.has(ab) or room==null or items.size()>=128:return
	var m:float=room.metre(at)
	var b:=clampf(vfx_bright,0.25,1.35)
	var cnt:=2 if pwr>.7 else 1
	for k in cnt:
		var s:=_pic(AB_TEX[ab],false)
		s.position=room.to_px(at,.75+k*.18)+Vector2(rng.randf_range(-18,18),rng.randf_range(-12,12))
		var sc:=(.62+.42*clampf(pwr,0.3,1.2))*m/220.0
		s.scale=Vector2.ONE*sc
		s.modulate=AB_COL[ab].lerp(Color.WHITE,.48)
		s.modulate.a=clampf(.88*b,.3,1.0)
		items.append({"n":s,"t":0.0,"life":.42 if ab=="electric" else .65,"kind":"abfx","ab":ab,"p":at,"sc":sc,"rot0":rng.randf()*TAU,"v":Vector2(rng.randf_range(-1.2,1.2),rng.randf_range(-1.2,1.2)),"b":b})
	var glow:=_pic(GLOW,false,below)
	glow.position=room.to_px(at)
	glow.scale=Vector2(2.85,1.76)*m/float(GLOW.get_width())
	glow.modulate=AB_COL[ab]
	var energy:=clampf(.68*pwr*b,.16,.85)
	glow.modulate.a=energy
	items.append({"n":glow,"kind":"stain","t":0.0,"life":.44,"b":energy})
	if ab=="fire":lick(at,1.42*b)
	if ab=="poison":
		var st:=_pic(AB_TEX.poison,false,below)
		st.position=room.to_px(at)
		st.scale=Vector2(1.1,.72)*m/230.0
		st.modulate=Color(.72,.24,.95,.55*b)
		items.append({"n":st,"t":0.0,"life":1.6,"kind":"stain","b":.55*b})
	elif ab=="ice":
		var st:=_pic(AB_TEX.ice,true,below)
		st.position=room.to_px(at)
		st.scale=Vector2(1.15,.76)*m/230.0
		st.modulate=Color(.48,.92,1.0,.62*b)
		items.append({"n":st,"t":0.0,"life":1.2,"kind":"stain","b":.62*b})

func ability_aura_tick(at:Vector2,dt:float) -> void:
	if ab_primary=="" or ab_power<=0.15 or room==null or not AB_TEX.has(ab_primary):return
	_aura_t+=dt
	var step_s:=maxf(.12,.30-ab_power*.12)
	if _aura_t<step_s:return
	_aura_t=0.0
	var m:float=room.metre(at)
	var b:=clampf(vfx_bright,0.25,1.35)
	var off:=Vector2(rng.randf_range(-.45,.45),rng.randf_range(-.25,.25))
	var s:=_pic(AB_TEX[ab_primary],ab_primary!="shadow",below if ab_primary=="ice" else self)
	s.position=room.to_px(at+off,.15 if ab_primary=="ice" else rng.randf_range(.35,1.35))
	var sc:=(.28+.18*clampf(ab_power,0.2,1.2))*m/240.0
	s.scale=Vector2.ONE*sc
	s.modulate=Color(1,1,1,clampf(.58*b,.22,.78))
	items.append({"n":s,"t":0.0,"life":.55 if ab_primary=="electric" else .85,"kind":"abfx","ab":ab_primary,"p":at+off,"sc":sc,"rot0":rng.randf()*TAU,"v":Vector2(rng.randf_range(-.4,.4),rng.randf_range(-.3,.3)),"b":.58*b})

func reveal_pillar(at:Vector2,col:Color,wide:=1.4,life:=1.1) -> void:
	if room==null:return
	var m:float=room.metre(at)
	var b:=_pic(BEAM,true)
	b.position=room.to_px(at,2.2)
	b.scale=Vector2(wide*m/160.0,5.6*m/512.0)
	b.modulate=col
	items.append({"n":b,"t":0.0,"life":life,"kind":"pillar","col":col})
	pool(at,life,col,wide*1.1)

func bone_spear(from:Vector2,dir:Vector2) -> void:
	if room==null:return
	var s:=_pic(AB_TEX.fire,true)
	s.modulate=Color(1.0,.46,.18)
	items.append({"n":s,"t":0.0,"life":.65,"kind":"wave","p":from+dir*.5,"d":dir})

func _spark(at:Vector2,size:float,up:float,ang:float) -> void:
	var m:float=room.metre(at)
	var s:=_pic(HIT,true)
	if AB_COL.has(ab_primary):s.modulate=AB_COL[ab_primary]
	s.modulate.a=clampf(vfx_bright*.68,.16,.78)
	s.hframes=4
	s.vframes=2
	s.position=room.to_px(at,up)
	s.rotation=-ang+rng.randf_range(-.3,.3)
	s.scale=Vector2.ONE*size*2.0*m/256.0
	items.append({"n":s,"t":0.0,"life":.24,"kind":"flip","count":8})

func burst(at:Vector2,dir:Vector2,stuff:String,n:int,force:float,high:=0.0) -> void:
	if items.size()>=120:return
	if items.size()>=50:n=mini(n,2)
	var m:float=room.metre(at)
	for k in n:
		var s:=_pic(SHARDS,false)
		s.hframes=8
		s.vframes=9
		var row:=rng.randi_range(0,5) if stuff=="stone" else rng.randi_range(6,8)
		var a:=(dir if dir.length()>.1 else Vector2.from_angle(rng.randf()*TAU)).rotated(rng.randf_range(-.95,.95))
		s.modulate=Color(.60,.64,.78)      # 比地板暗，落地就淡掉
		s.scale=Vector2.ONE*m*rng.randf_range(.16,.46)/96.0
		items.append({"n":s,"t":0.0,"life":rng.randf_range(.55,1.05),"kind":"chip","p":at,"z":rng.randf_range(.4,1.1+high),"v":a*rng.randf_range(1.2,5.2)*force,"vz":rng.randf_range(1.0,4.6)*force,"row":row,"r":rng.randf()*8,"spin":rng.randf_range(9,22)})

func _died(at:Vector2,_kind:String,stuff:String,from:Vector2) -> void:
	burst(at,(at-from).normalized(),stuff,14,1.25)
	puff(at,Vector2.ZERO,3,.8)

func crumble(at:Vector2) -> void:
	var p:Vector2=at+Vector2(rng.randf_range(-1.9,1.9),rng.randf_range(-.6,.4))
	burst(p,Vector2.ZERO,"stone",3,.8)
	puff(p,Vector2.ZERO,2,1.7)

func puff(at:Vector2,dir:Vector2,n:int,size:float) -> void:
	if items.size()>=155:return
	if items.size()>=72:n=mini(n,1)
	for k in n:
		var s:=_pic(DUST,false,below)
		s.hframes=4
		s.vframes=4
		s.modulate=Color(.62,.68,.88,.55)
		s.rotation=rng.randf_range(-.6,.6)
		items.append({"n":s,"t":-.02*k,"life":rng.randf_range(.5,.85),"kind":"dust","p":at,"v":(dir if dir.length()>.1 else Vector2.from_angle(rng.randf()*TAU)).rotated(rng.randf_range(-.8,.8))*rng.randf_range(.4,1.9)*size,"m":size})

func number(at:Vector2,amount:int,gold:bool,critical:=false) -> void:
	if not damage_numbers:return
	var live:=items.filter(func(q):return q.kind=="num")
	if live.size()>=3:live[0].t=9.0
	var hold:=Node2D.new()
	add_child(hold)
	var x:=0.0
	var txt:=str(amount)
	for ch in txt:
		var s:=Sprite2D.new()
		s.texture=load("res://art/ui/num_%s%s.png"%["g" if gold else "s",ch])
		s.position.x=x
		hold.add_child(s)
		x+=62
	for c in hold.get_children():c.position.x-=(x-62)*.5
	if critical:
		var label:=Label.new()
		label.text="暴擊"
		label.add_theme_font_override("font",preload("res://fonts/serif.ttf"))
		label.add_theme_font_size_override("font_size",54)
		label.add_theme_color_override("font_color",Color(1,.79,.39))
		label.add_theme_constant_override("outline_size",9)
		label.add_theme_color_override("font_outline_color",Color(.18,.025,.01))
		hold.add_child(label)
		label.position=Vector2(-x*.5-118,-42)
	var side:float=1.0 if at.x>=hero.spot.x else -1.0
	var badge:=118.0 if critical else 0.0
	var origin:Vector2=room.to_px(at,2.0)+Vector2(side*room.metre(at)*.65,0)
	items.append({"n":hold,"t":0.0,"life":.8,"kind":"num","from":origin,"side":side,"badge":badge,"width":x+40+badge,"k":.61 if critical else .45 if gold else .34})

func _avoid_tells(q:Dictionary,at:Vector2,scale_k:float) -> void:
	if not _warning_ready:
		_warning_ready=true
		_warning_areas.clear()
		var m:float=room.metre(hero.spot)
		_warning_areas.append(Rect2(hero.position-Vector2(.77,1.85)*m,Vector2(1.54,2.05)*m))
		for f in hero.foes:
			if not f.alive or not f.state in ["tell","ready","strike","charge","slam","sweep"]:continue
			var body:Sprite2D=f.look.body
			_warning_areas.append((body.global_transform*body.get_rect()).grow(4.0))
		for warning in _ground_tells:
			if warning.t<warning.delay:_warning_areas.append(warning.zone)
	var cam:=get_viewport().get_camera_2d()
	if not cam:
		q.n.position=at
		return
	var view:=get_viewport_rect().size/cam.zoom
	var center:=cam.position
	var size:=Vector2(q.width,130)*scale_k
	var offset:=Vector2(q.badge*scale_k*.5,0)
	var extent:Vector2=(view*Vector2(.455,.292)-size*.5).max(Vector2.ZERO)
	var pos:Vector2=at-offset
	var dx:float=q.side*maxf(size.x,view.x*.18)
	var dy:=maxf(size.y+6.0,view.y*.17)
	for delta in [Vector2.ZERO,Vector2(dx,0),Vector2(-dx,0),Vector2(0,-dy),Vector2(dx,-dy),Vector2(-dx,-dy),Vector2(dx*2,0),Vector2(-dx*2,0),Vector2(0,-dy*2.0),Vector2(dx,-dy*2.0),Vector2(-dx,-dy*2.0)]:
		var p:Vector2=(pos+delta).clamp(center-extent,center+extent)
		var box:=Rect2(p-size*.5,size)
		var busy:=false
		var edge:Vector2=(p-center).abs()+size*.5
		if edge.x>view.x*.21 and p.y+size.y*.5>center.y+view.y*.105:continue
		var corner:Vector2=(p+size*.5-center)*cam.zoom+get_viewport_rect().size*.5
		if corner.x>get_viewport_rect().size.x-460 and corner.y>get_viewport_rect().size.y-422:continue
		if p.y-size.y*.5<center.y-view.y*.29:continue
		for r in _warning_areas:
			if box.intersects(r):
				busy=true
				break
		if busy:continue
		for other in _numbers:
			if box.intersects(other):
				busy=true
				break
		if busy:continue
		_numbers.append(box)
		q.from+=p-pos
		q.n.position=p+offset
		q.n.visible=true
		return
	q.n.visible=false

func boss_warning(at:Vector2,size:float,delay:float) -> void:
	crack(at,size,delay)
	items.back()["boss_warning"]=true

func cancel_boss_warning() -> void:
	for i in range(items.size()-1,-1,-1):
		var q:Dictionary=items[i]
		if q.get("boss_warning",false) and q.t<q.delay:
			q.n.hide()
			q.t=q.life

func crack(at:Vector2,size:float,delay:float) -> void:
	var s:=_pic(CRACK,false,below)
	s.material=ShaderMaterial.new()
	s.material.shader=load(CRACK_SHADER)
	s.rotation=0
	var m:float=room.metre(at)
	s.position=room.to_px(at)
	s.scale=Vector2.ONE*size*2.2*m/768.0      # 俯角已經算在圖裡
	var area:=Vector2(1.05,.81)*size*m
	items.append({"n":s,"t":0.0,"life":delay+2.6,"kind":"crack","delay":delay,"zone":Rect2(s.position-area,area*2.0)})
	_ground_tells.append(items.back())

func slam(at:Vector2,size:float) -> void:
	burst(at,Vector2.ZERO,"stone",18,1.7)
	puff(at,Vector2.ZERO,14,size*.55)

func beam(at:Vector2,legend:bool,icon:="",tier_num:=3,ability:="") -> Node2D:
	var hold:=Node2D.new()
	hold.position=room.to_px(at)+Vector2(0,2)
	room.stage.add_child(hold)
	var m:float=room.metre(at)
	var tcol:=Color(.72,.84,1,.58)
	if tier_num>=7:tcol=Color(.95,.74,.24,.95)      # 暗金專屬巨型光柱
	elif tier_num==6 or legend:tcol=Color(1,.58,.18,.86)
	elif tier_num==5:tcol=Color(.78,.44,1,.78)
	elif tier_num==4:tcol=Color(.98,.84,.32,.68)
	var ac:Color=AB_COL.get(ability,tcol)
	if tier_num>=4 or legend:
		var b:=_pic(BEAM,true,hold)
		b.modulate=tcol.lerp(ac,.35) if ability!="" else tcol
		var bw:=1.85 if tier_num>=7 else 1.35 if tier_num>=6 else .95
		var bh:=6.2 if tier_num>=7 else 4.8 if tier_num>=6 else 3.6
		b.scale=Vector2(bw*m/160.0,bh*m/512.0)
		b.position=Vector2(0,-bh*.46*m)
	var g:=_pic(GLOW,true,hold)
	g.modulate=Color(ac.r,ac.g,ac.b,.72 if tier_num>=6 else .45 if tier_num>=4 else .18)
	g.scale=Vector2(3.2 if tier_num>=7 else 2.5,2.0 if tier_num>=7 else 1.6)*m/128.0
	if ability!="" and AB_TEX.has(ability) and tier_num>=4:
		var sig:=_pic(AB_TEX[ability],ability!="shadow",hold)
		sig.scale=Vector2.ONE*(.58 if tier_num>=6 else .42)*m/180.0
		sig.position=Vector2(0,-.88*m)
		sig.modulate=Color(1,1,1,.85)
	if icon!="" and ResourceLoader.exists(icon):
		var it:=_pic(load(icon),false,hold)
		it.scale=Vector2.ONE*1.15*m/192.0
		it.position=Vector2(0,-.42*m)
	return hold

func wave(at:Vector2,dir:Vector2) -> void:
	var s:=_pic(BLADE,true)
	if AB_COL.has(ab_primary):s.modulate=AB_COL[ab_primary]
	items.append({"n":s,"t":0.0,"life":.75,"kind":"wave","p":at+dir*1.0,"d":dir})

func wave_at(at:Vector2) -> void:
	_spark(at,1.0,.9,rng.randf()*TAU)

func lick(at:Vector2,size:=1.0) -> void:
	var m:float=room.metre(at)
	var s:=_pic(FIRE,true)
	s.hframes=8
	s.vframes=6
	s.scale=Vector2.ONE*m*.75*size/232.0
	items.append({"n":s,"t":0.0,"life":.55,"kind":"lick","p":at+Vector2(rng.randf_range(-.25,.25),.05),"f":rng.randi()%40})

func pool(at:Vector2,life:float,tone:=Color(1,.36,.10),size:=1.0) -> void:
	var wet:=tone==Color(1,.36,.10)      # 燒的是油：底下一灘深色，亮的石板上也看得出範圍
	if wet:
		var d:=_pic(GLOW,false,below)
		d.position=room.to_px(at)
		d.scale=Vector2(1.0,.72)*3.0*size*room.metre(at)/GLOW.get_width()
		items.append({"n":d,"t":0.0,"life":life,"kind":"wet"})
	var pale:=tone.r>.9 and tone.g>.9 and tone.b>.6
	var s:=_pic(GLOW,not pale,below)
	s.position=room.to_px(at)
	s.scale=Vector2(1.0,.72)*4.2*size*room.metre(at)/GLOW.get_width()
	items.append({"n":s,"t":0.0,"life":life,"kind":"pool","tone":tone,"alpha":clampf(.48*vfx_bright,.18,.58) if pale else 1.0})

var needle:Sprite2D
func compass(at:Vector2,to:Vector2) -> void:
	if to==Vector2.ZERO:
		if needle:needle.visible=false
		return
	if needle==null:
		needle=_pic(GLOW,true)
		needle.modulate=Color(.55,.80,1.0)
	needle.visible=to.length()>1.5
	needle.position=room.to_px(at+to.normalized()*1.1,.6)
	needle.scale=Vector2.ONE*.45*room.metre(at)/GLOW.get_width()

func mend(at:Vector2) -> void:
	pool(at,.7,Color(.35,1,.55),.7)

func ring(at:Vector2,far:float) -> void:
	for i in 14:
		var d:=Vector2.from_angle(TAU*i/14.0+rng.randf()*.2)
		puff(at+d*far*.35,d*2.4,1,.9)
	pool(at,.5,Color(.35,.55,1.0),far/1.9)

func bolt(at:Vector2) -> void:
	var m:float=room.metre(at)
	var s:=_pic(BEAM,true)
	s.position=room.to_px(at,2.4)
	s.scale=Vector2(.55*m/160.0,5.2*m/512.0)
	items.append({"n":s,"t":0.0,"life":.20,"kind":"bolt"})
	_spark(at,1.3,.6,.0)

func lob(from:Vector2,at:Vector2,then:Callable) -> void:
	var s:=_pic(GLOW,true)
	s.modulate=Color(1,.55,.18)
	items.append({"n":s,"t":0.0,"life":.62,"kind":"lob","a":from,"p":at,"then":then})

func ember(from:Vector2,who:Node2D,then:Callable) -> void:
	var s:=_pic(GLOW,true)
	s.modulate=Color(1,.62,.25)
	items.append({"n":s,"t":0.0,"life":.26,"kind":"ember","a":from,"who":who,"then":then})

func arc(from:Vector2,to:Vector2,tone:=Color(1,.83,.03),delay:=0.0) -> void:
	var a:Vector2=room.to_px(from,.85)
	var b:Vector2=room.to_px(to,.85)
	var d:=b-a
	if d.length()<4.0:return
	var s:=_pic(AB_TEX.electric,false)
	s.position=(a+b)*.5
	s.rotation=d.angle()
	s.scale=Vector2(d.length()*1.19,clampf(d.length()*.72,110,176))/256.0
	s.visible=false
	s.z_index=2
	s.modulate=tone
	items.append({"n":s,"t":-delay,"life":.42,"kind":"arc","tone":tone,"target":to,"spark":false})

func soul_orb(from:Vector2,who:Node2D,then:Callable) -> void:
	var s:=_pic(GLOW,true)
	s.modulate=Color(.42,1.0,.76)
	items.append({"n":s,"t":0.0,"life":.28,"kind":"ember","a":room.to_px(from,.95),"who":who,"then":then})

func tick(dt:float) -> void:
	if _impact_time>0:
		_impact_time=maxf(0,_impact_time-dt)
		if _impact_time<=0:_impact_points.clear()
	_blade(dt)
	_warning_ready=false
	_numbers.clear()
	wounds.tick(self,hero,dt,_numbers)
	for j in range(_ground_tells.size()-1,-1,-1):
		if _ground_tells[j].t>=_ground_tells[j].delay:_ground_tells.remove_at(j)
	var face:Vector2=room.to_px(hero.spot,1.15)
	var safe:=pow(float(room.metre(hero.spot))*1.04,2)
	for i in range(items.size()-1,-1,-1):
		var q:Dictionary=items[i]
		q.t+=dt
		var n:Node2D=q.n
		var u:=clampf(q.t/q.life,0,1)
		if u>=1:
			n.queue_free()
			items.remove_at(i)
			if q.has("then"):q.then.call()
			continue
		match q.kind:
			"u1":IMPACT.advance(q,u,vfx_bright)
			"flip":n.frame=mini(int(u*q.count),q.count-1)
			"chip":
				if q.z>0 or q.vz>0:
					q.vz-=12*dt
					q.z+=q.vz*dt
					q.p=room.keep_inside(q.p+q.v*dt,.05)
					q.r+=q.spin*dt
					if q.z<=0:
						q.z=0
						q.vz=-q.vz*.32 if q.vz<-1.4 else 0.0
						q.v*=.45
						q.spin*=.5
				n.position=room.to_px(q.p,q.z)
				n.frame=q.row*8+int(q.r)%8
				var opacity:=.14 if n.position.distance_squared_to(face)<safe else .84
				n.modulate=Color(1,1,1,opacity*clampf((1-u)*4,0,1))
			"dust":
				n.visible=q.t>=0
				q.p+=q.v*dt*(1-u)
				n.position=room.to_px(q.p,.12+u*.35)
				n.frame=mini(int(u*16),15)
				n.scale=Vector2.ONE*q.m*room.metre(q.p)*(1.1+u*1.3)/128.0
			"num":
				var k:float=q.k*room.frame_height/720.0
				var s:float=k*(1.0+.45*maxf(0,1-u*6))
				_avoid_tells(q,q.from+Vector2(0,-100*(1-pow(1-u,3)))*k,s)
				n.scale=Vector2.ONE*s
				n.modulate.a=clampf((1-u)*4,0,1)
			"lick":
				n.position=room.to_px(q.p,.75)
				n.frame=(int(q.f)+int(q.t*24))%48
				n.modulate.a=sin(PI*u)
			"pool":n.modulate=Color(q.tone.r,q.tone.g,q.tone.b,q.alpha*smoothstep(0,.08,u)*(1-smoothstep(.8,1,u))*(.95+.10*sin(q.t*13)))
			"wet":n.modulate=Color(.05,.025,.015,.85*smoothstep(0,.06,u)*(1-smoothstep(.85,1,u)))
			"bolt":n.modulate=Color(.75,.88,1,1.0-u*u)
			"arc":
				n.visible=q.t>=0
				if n.visible and not q.spark:
					q.spark=true
					ability_hit(q.target,"electric",.8)
				n.scale.y=absf(n.scale.y)*(-1.0 if int(q.t*24)%2 else 1.0)
				n.modulate.a=clampf(vfx_bright*1.3,.28,1.0)*(1.0-smoothstep(.45,1.0,u))
			"pillar":n.modulate=Color(q.col.r,q.col.g,q.col.b,smoothstep(0,.12,u)*(1.0-u*u))
			"stain":n.modulate.a=q.b*(1.0-smoothstep(.5,1.0,u))
			"abfx":
				var ab:String=q.ab
				var fade:=smoothstep(0,.12,u)*(1.0-smoothstep(.55,1.0,u))
				if ab=="poison":
					n.position.y-=26.0*dt
					n.scale=Vector2.ONE*q.sc*(.85+.45*u)
				elif ab=="electric":
					n.rotation=q.rot0+sin(q.t*55.0)*.35
					n.scale=Vector2.ONE*q.sc*(1.15-.35*u)
				elif ab=="fire":
					n.position.y-=48.0*dt
					n.position.x+=sin(q.t*20.0+q.rot0)*18.0*dt
					n.scale=Vector2.ONE*q.sc*(.9+.35*sin(u*PI))
				elif ab=="ice":
					n.rotation=q.rot0+u*1.1
					n.scale=Vector2.ONE*q.sc*(.75+.55*smoothstep(0,.35,u))
				elif ab=="blood":
					var beat:=1.0+.28*absf(sin(q.t*12.0))
					n.scale=Vector2.ONE*q.sc*beat
				elif ab=="shadow":
					n.rotation=q.rot0+u*3.2
					n.position.y-=18.0*dt
					n.scale=Vector2.ONE*q.sc*(.8+.5*u)
				else:
					n.rotation=q.rot0+u*.5
					n.position.y-=32.0*dt
					n.scale=Vector2.ONE*q.sc*(.85+.45*sin(u*PI))
				n.modulate.a=q.b*fade
			"lob":
				n.position=q.a.lerp(room.to_px(q.p),u)+Vector2(0,-1.5*room.metre(q.p)*sin(PI*u))
				n.scale=Vector2.ONE*(.55+.1*sin(u*40))
			"ember":
				var to:Vector2=room.to_px(q.who.spot,.8) if is_instance_valid(q.who) else q.a
				n.position=q.a.lerp(to,u)+Vector2(0,-60*sin(PI*u))
				n.scale=Vector2.ONE*(.9+.4*sin(u*30))*.45
			"crack":
				var g:=clampf(q.t/maxf(.001,q.delay),0,1)
				n.material.set_shader_parameter("grow",minf(1,.22+g*1.4))
				n.material.set_shader_parameter("heat",.66+.58*g if q.t<q.delay else maxf(0,1-(q.t-q.delay)*1.6))
				n.material.set_shader_parameter("dim",clampf((q.life-q.t)/1.2,0,1))
			"wave":
				q.p+=q.d*11.0*dt
				if room.keep_inside(q.p,.2).distance_to(q.p)>.05:q.t=q.life
				var m:float=room.metre(q.p)
				n.position=room.to_px(q.p,.7)
				n.rotation=(room.to_px(q.p+q.d*.3,.7)-n.position).angle()
				n.scale=Vector2.ONE*2.3*m/512.0*(.75+.35*u)
				n.modulate.a=1-u*u

func _blade(dt:float) -> void:
	var job:String=hero.class_id if hero else "vanguard"
	var duration:float=.20 if job=="vanguard" else (.24 if job=="necromancer" else .145)
	for m in marks:m[2]+=dt
	while marks.size() and marks[0][2]>duration:marks.pop_front()
	var live:=0.0
	if hero and hero.attacking() and hero.look.worn("weapon")!="":
		if hero.act.begins_with("cast_") and hero.moves[hero.act].has("land"):
			var contact:float=hero.moves[hero.act].land
			var offset:float=hero.act_t-contact
			var lead:=minf(.22,contact)
			live=smoothstep(-lead,-lead*.30,offset)*(1.0-smoothstep(.03,.16,offset))
		for h in hero.moves[hero.act].hit:
			var d:float=hero.act_t-float(h)
			if hero.act=="skill":live=clampf(minf((d+.30)/.10,(.16-d)/.10),0,1)
			elif d>-.13 and d<.11:live=maxf(live,1.0-absf(d+.01)/.13)
	if dt<=0:return
	if live>0 or marks.size():
		var tip:Vector2=hero.look.point("weapon_tip")
		var chest:Vector2=hero.look.point("chest")
		if marks.size() and chest.distance_squared_to(marks[-1][4])>pow(room.metre(hero.spot)*1.42,2):marks.clear()
		marks.append([hero.look.point("weapon_root"),tip,0.0,live,chest])
	while marks.size() and marks[-1][3]<=0 and (marks.size()<2 or marks[-2][3]<=0):marks.pop_back()
	ribbon.visible=marks.size()>=3
	if not ribbon.visible:return
	_ensure_ribbon()
	var P:=PackedVector2Array()
	var U:=PackedVector2Array()
	var C:=PackedColorArray()
	var I:=PackedInt32Array()
	if ab_power<=.05 or not AB_COL.has(ab_primary):
		var hue:Color=IMPACT.FEEL[job][6].lerp(style_tone,.24)
		ribbon.material.set_shader_parameter("tone",Vector3(hue.r,hue.g,hue.b))
	_stroke(P,U,C,duration,job)
	ribbon.visible=P.size()>=4
	if not ribbon.visible:return
	for k in P.size()/2-1:I.append_array([k*2,k*2+1,k*2+2,k*2+1,k*2+3,k*2+2])
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=P
	a[Mesh.ARRAY_TEX_UV]=U
	a[Mesh.ARRAY_COLOR]=C
	a[Mesh.ARRAY_INDEX]=I
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	ribbon.mesh=mesh

func _stroke(P:PackedVector2Array,U:PackedVector2Array,C:PackedColorArray,duration:float,job:String) -> void:
	var n:=marks.size()
	var k:=Vector2(1,1.0/.72)      # 俯角把圓壓扁了，先還原再算
	var mid:=Vector2.ZERO
	for m in marks:mid+=m[4]
	mid/=n
	var ang:=PackedFloat32Array()
	var rad:=PackedFloat32Array()
	for m in marks:
		var v:Vector2=(m[1]-mid)*k
		ang.append(v.angle() if ang.is_empty() else ang[-1]+angle_difference(ang[-1],v.angle()))
		rad.append(v.length())
	var a0:=ang[0]
	var span:=ang[-1]-a0
	if absf(span)<.12:return
	var S:=[0.0,0.0,0.0,0.0,0.0]
	var Y:=[0.0,0.0,0.0]
	var least:=INF
	var most:=0.0
	for i in n:
		var u:=(ang[i]-a0)/span
		var p:=1.0
		for j in 5:
			S[j]+=p
			if j<3:Y[j]+=rad[i]*p
			p*=u
		least=minf(least,rad[i])
		most=maxf(most,rad[i])
	var M:=Basis(Vector3(S[0]+.01,S[1],S[2]),Vector3(S[1],S[2]+.01,S[3]),Vector3(S[2],S[3],S[4]+.01))
	var c:=M.inverse()*Vector3(Y[0],Y[1],Y[2])
	var steps:=clampi(int(absf(span)*14),14,96)
	var at:=0
	for i in steps+1:
		var u:=i/float(steps)
		var th:=a0+span*u
		while at<n-2 and absf(ang[at+1]-a0)<absf(th-a0):at+=1      # 這個角度大約是哪一刻揮到的
		var t:=clampf((th-ang[at])/(ang[at+1]-ang[at]),0,1) if absf(ang[at+1]-ang[at])>.0001 else 0.0
		var x:=clampf(1.0-lerpf(marks[at][2],marks[at+1][2],t)/duration,0,1)
		var r:=clampf(c.x+c.y*u+c.z*u*u,least*.9,most*1.08)
		var dir:=Vector2.from_angle(th)
		P.append(mid+dir*r*1.04/k)
		var root_ratio:float=.58 if job=="vanguard" else (.72 if job=="necromancer" else .82)
		P.append(mid+dir*r*root_ratio/k)
		U.append(Vector2(x,0))
		U.append(Vector2(x,1))
		var on:=lerpf(marks[at][3],marks[at+1][3],t)*smoothstep(0,.16,x)*(.62 if absf(span)>4.0 else 1.0)      # 轉整圈時自己疊自己，壓暗才看得到筆觸
		C.append(Color(1,1,1,on))
		C.append(Color(1,1,1,on))
