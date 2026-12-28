extends RefCounted

const ATLAS := preload("res://art/r3/fx/impact_r7.png")
const IMPACT := preload("res://r15/art/impact.webp")
const COPPER := Color(1.0,.51,.19)
const ICE := Color(.38,.81,1.0)
const VIOLET := Color(.82,.44,1.0)
const GLOW := preload("res://art/fx/glow.png")
const TEXTURES := {
	"summon": preload("res://art/r3/fx/raise.png"),
	"corrosion": preload("res://art/r3/fx/acid.png"),
	"orb": preload("res://art/r3/fx/ball.png"),
	"blink": preload("res://art/r3/fx/streak.png")
}
const ANCHORS := {
	"summon":Vector2(128,240), "corrosion":Vector2(128,128),
	"orb":Vector2(128,119), "blink":Vector2(7,126)
}
const JADE := Color(.10,.98,.59)
const AMBER := Color(1.0,.60,.12)
var hero:Node2D
var _room:Node2D
var _items:Array[Dictionary] = []
var _bright := .85

func _init(actor:Node2D, skills:RefCounted) -> void:
	hero = actor
	_room = actor.room
	skills.connect("cue",_on_cue)
	if skills.has_signal("landed"):
		skills.connect("landed",_on_landed)

func _on_landed(id:String, foe:Node2D, origin:Vector2, amount:float, _level:int) -> void:
	if id != "bone_spear" or amount <= 0 or not is_instance_valid(foe):
		return
	if is_instance_valid(hero) and is_instance_valid(_room) and hero.room == _room:
		_emit("shards",origin,foe.spot,.19,3)

func _on_cue(id:String, origin:Vector2, end:Vector2, seconds:float) -> void:
	if seconds <= 0 or not is_instance_valid(hero) or not is_instance_valid(hero.room):
		return
	if hero.room != _room:
		clear()
		_room = hero.room
	match id:
		"charge","rampage":
			_emit("blink",origin,end,seconds,-1,true)
			_burst(end,3,COPPER,3.3)
			if id=="rampage":_burst(end,1,AMBER,5.4)
		"leap","quake","cataclysm":
			var size:=5.7 if id=="leap" else (3.0 if id=="quake" else 4.5)
			_burst(end,1,COPPER if id!="cataclysm" else AMBER,size)
			_emit("rubble",origin,end,seconds,15)
			if id=="leap":_burst(end,2,AMBER,4.2)
		"axe":
			_burst(end,0,AMBER,2.2,origin,seconds)
			_emit("wake",origin,end,seconds,-2,true,true)
		"whirlwind":
			_burst(end,2,COPPER,5.8,Vector2.INF,seconds)
			_burst(end,0,AMBER,4.4,Vector2.INF,seconds)
		"shout","counter":
			_burst(end,2,AMBER if id=="shout" else ICE,6.1 if id=="shout" else 2.35,Vector2.INF,seconds)
		"hook":
			_emit("cable",origin,end,seconds,8)
			_burst(end,3,COPPER,1.5)
		"legion","corpse","requiem":
			_burst(end,1 if id=="corpse" else 2,JADE if id!="corpse" else VIOLET,
				{"legion":2.3,"corpse":4.8,"requiem":7.5}[id])
			if id=="legion":_emit("summon",origin,end,seconds,-1,true)
			if id=="corpse":_emit("shards",origin,end,seconds,3)
		"cage","bone_wall":
			var n:=7 if id=="cage" else 6
			for i in n:
				var at:=end+Vector2.from_angle(TAU*i/n)*1.68 if id=="cage" else origin.lerp(end,float(i)/(n-1))
				_emit("rib",origin,at,seconds,0,false,false,.028*i)
		"curse":
			_burst(end,2,VIOLET,2.2)
			_emit("pluck",end,end,seconds,7)
		"thunder_wall":
			_emit("rail",origin,end,seconds,8)
			_emit("contact",origin,end,.36,11,true)
			_emit("contact",end,origin,.36,11,true)
		"static_field":
			_emit("storm_floor",origin,end,seconds,-2,true,true)
			_burst(end,2,ICE,6.2)
		"lance":
			_burst(end,3,ICE,3.4,origin,seconds)
			_emit("chain",origin,end,seconds+.12,8)
		"discharge","overload","tempest":
			_burst(end,2 if id!="overload" else 1,ICE if id!="overload" else AMBER,
				{"discharge":3.75,"overload":6.8,"tempest":8.0}[id],Vector2.INF,seconds)
			_emit("contact",origin,end,seconds,11,true)
		"combo_vanguard","combo_necromancer","combo_storm":
			var tint:Color={"combo_vanguard":AMBER,"combo_necromancer":JADE,"combo_storm":ICE}[id]
			_burst(end,3,tint,3.65)
			_burst(end,2,tint,3.4,Vector2.INF,.58)
		"bone_spear":
			_emit(id,origin,end,seconds,0)
			_emit("wake",origin,end,seconds,-2,true,true)
		"drain":
			_emit("pluck",origin,end,seconds*.63,7,true)
			_emit(id,origin,end,seconds,4)
			_emit("take",origin,end,seconds+.10,7,true,false,seconds*.61)
		"chain":
			# 保留上一跳的短暫餘電，讓玩家看得出順序。傷害時間仍由 ClassSkills 決定。
			_emit(id,origin,end,seconds+.16,8)
			_emit("contact",origin,end,.15,11,true)
		"bolt","storm_bolt":
			_emit("ground_light",origin,end,seconds+.18,-2,true,true)
			_emit("bolt",origin,end,seconds,12)
			_emit("rubble",origin,end,seconds+.15,15,false,false,seconds*.13)
			_burst(end,2,ICE,3.5)
		_:
			if TEXTURES.has(id):
				_emit(id,origin,end,seconds,-1,id in ["summon","blink"],id=="corrosion")

# 六張手勢與衝擊原畫按戰鬥時鐘取樣。停表時連動特效與命中判定一起暫停。
func _burst(at:Vector2,row:int,tint:Color,extent:float,from:=Vector2.INF,life:=.39) -> void:
	if _items.size()>=80:return
	var s:=Sprite2D.new()
	s.texture=IMPACT
	s.hframes=6
	s.vframes=4
	s.material=_room.add_mat
	s.modulate=tint
	_room.air.add_child(s)
	var item:={"id":"burst","sprite":s,"a":at if from==Vector2.INF else from,"b":at,
		"row":row,"size":extent,"life":life,"delay":0.0,"t":0.0}
	_items.append(item)
	_pose(item)


func _emit(id:String, a:Vector2, b:Vector2, life:float, cell:int, additive:=false, floor_layer:=false, delay:=0.0) -> void:
	if _items.size()>=96:return
	var s := Sprite2D.new()
	s.centered = false
	if cell >= 0:
		s.texture = ATLAS
		s.hframes = 4
		s.vframes = 4
		s.frame = cell
	elif cell == -2:
		s.texture = GLOW
		s.offset = -GLOW.get_size()*.5
	else:
		s.texture = TEXTURES[id]
		s.offset = -ANCHORS[id]
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if additive:
		s.material = _room.add_mat
	var layer:Node2D = _room.ground if floor_layer else _room.air
	layer.add_child(s)
	var item := {"id":id,"sprite":s,"a":a,"b":b,"life":life,"delay":delay,"t":0.0}
	_items.append(item)
	_pose(item)

func _drop(s:Sprite2D) -> void:
	if is_instance_valid(s):
		s.hide()
		s.queue_free()

func clear() -> void:
	for item in _items:
		if is_instance_valid(item.sprite):
			_drop(item.sprite)
	_items.clear()

## 先推進舊效果再讓 spells.tick 發射新效果，避免飛行比碰撞早一幀。
func tick(dt:float, brightness:=.85) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(_room) or hero.room != _room or hero.dead():
		clear()
		return
	_bright = clampf(brightness,.25,1.35)
	for i in range(_items.size()-1,-1,-1):
		var item := _items[i]
		item.t += maxf(dt,0.0)
		if not is_instance_valid(item.sprite):
			_items.remove_at(i)
		elif item.t >= item.life-.000001:
			_drop(item.sprite)
			_items.remove_at(i)
		else:
			_pose(item)

func _pose(item:Dictionary) -> void:
	var s:Sprite2D = item.sprite
	s.visible = item.t >= item.delay
	if not s.visible:
		return
	var a:Vector2 = item.a
	var b:Vector2 = item.b
	var u:float = (item.t-item.delay)/(item.life-item.delay)
	var p := a.lerp(b,u)
	var m:float = _room.metre(b)
	var alpha := 1.0-smoothstep(.75,1.0,u)
	match item.id:
		"burst":
			s.frame=int(item.row)*6+clampi(int(u*6),0,5)
			var high:=.82 if item.row!=1 else float(item.size)*.28
			s.position=_room.to_px(p,high)
			s.scale=Vector2.ONE*_room.metre(p)*float(item.size)/160.0
			if a!=b:s.rotation=(_room.to_px(b)-_room.to_px(a)).angle()+(.65 if item.row==3 else 0.0)
		"rib":
			var rise:=smoothstep(0,.075,u)*(1.0-smoothstep(.86,1.0,u))
			s.frame=clampi(int(u*17.0),0,2)
			s.offset=-Vector2(38,130)
			s.rotation=-PI/2
			s.position=_room.to_px(b)
			s.scale=Vector2(1.72*rise,.98)*m/218.0
			alpha=.86
		"storm_floor":
			s.position=_room.to_px(b)
			s.modulate=ICE
			s.scale=Vector2(7.25,5.1)*m/GLOW.get_size()
			alpha=(.28+.13*cos(item.t*TAU*2))*(1.0-smoothstep(.8,1.0,u))
		"cable","rail":
			var d:Vector2=_room.to_px(b,.78)-_room.to_px(a,.78)
			var draw:=1.0 if item.id=="rail" else 1.0-smoothstep(.12,1.0,u)
			s.frame=8+(int(item.t*23)%3)
			s.offset=-Vector2(19,137)
			s.position=_room.to_px(a,.78)
			s.rotation=d.angle()
			s.scale=Vector2(d.length()*draw/220.0,m*(1.4 if item.id=="rail" else .44)/127.0)
			s.modulate=Color(.65,.91,1) if item.id=="rail" else COPPER
		"bone_spear":
			# 三格的矛尖皆在約 (242,133)，和傷害模組使用同一段掃掠進度。
			s.frame = 0 if u < .15 else (1 if u < .46 else 2)
			s.offset = -Vector2(242,133)
			s.position = _room.to_px(p,.87)
			s.rotation = (_room.to_px(b,.87)-_room.to_px(a,.87)).angle()
			var reach := 1.08+1.65*smoothstep(0,.28,u)
			s.scale = Vector2(reach,1.83)*_room.metre(p)/227.0
			alpha = 1.15*(1.0-smoothstep(.94,1.0,u))
		"wake":
			var at := a.lerp(b,maxf(0,u-.11))
			s.position = _room.to_px(at)
			s.rotation = (_room.to_px(b)-_room.to_px(a)).angle()
			s.scale = Vector2(3.05,1.16)*_room.metre(at)/GLOW.get_size()
			s.modulate = JADE
			alpha *= .30
		"shards":
			s.offset = -Vector2(146,135)
			s.position = _room.to_px(b,.87)
			s.rotation = (_room.to_px(b,.87)-_room.to_px(a,.87)).angle()
			s.scale = Vector2.ONE*(.82+1.32*(1.0-pow(1.0-u,3)))*m/216.0
			alpha = .98*(1.0-smoothstep(.18,1.0,u))
		"drain":
			# 魂首沿拋物線回到角色，朝左時翻面，避免頭骨倒置。
			var from_px:Vector2 = _room.to_px(a,.92)
			var to_px:Vector2 = _room.to_px(b,1.05)
			var travel := u*(.55+.45*u)
			var arc := minf(.70*m,from_px.distance_to(to_px)*.18)
			s.position = from_px.lerp(to_px,travel)+Vector2.UP*arc*sin(PI*travel)
			var tangent := to_px-from_px+Vector2.UP*arc*PI*cos(PI*travel)
			var side := -1.0 if tangent.x < 0.0 else 1.0
			s.rotation = (tangent*side).angle()
			s.frame = 4 if u < .25 else (5 if u < .76 else 6)
			s.offset = -Vector2(199,118)
			var length := clampf(from_px.distance_to(to_px)/m*.64,1.02,2.47)
			s.scale = Vector2(side*length,1.93)*m*(.65+.38*sin(PI*u))/219.0
			alpha = 1.12*(1.0-smoothstep(.83,1.0,u))
		"pluck","take":
			var intake:bool = item.id=="take"
			var at := b if intake else a
			s.position = _room.to_px(at,1.05 if intake else .92)
			s.offset = -Vector2(137,120)
			s.scale = Vector2.ONE*_room.metre(at)*(1.60-1.21*u)/213.0
			s.rotation = u*1.76
			alpha = (.80 if intake else .56)*(1.0-smoothstep(.42,1.0,u))
		"chain":
			# 發亮的核心左右端點才是起訖，格子左右仍有透明邊界。
			s.frame = 8 if u < .12 else (9 if u < .29 else 10)
			s.offset = -Vector2(19,137)
			s.position = _room.to_px(a,.92)
			var d:Vector2 = _room.to_px(b,.92)-s.position
			s.rotation = d.angle()
			var breadth := clampf(d.length()*.43,m*.42,m*1.68)
			s.scale = Vector2(maxf(1.0,d.length())/220.0,breadth*(1.20-.66*u)/127.0)
			alpha = 1.18*(1.0-smoothstep(.20,1.0,u))
		"contact":
			s.offset = -Vector2(117,143)
			s.position = _room.to_px(b,.92)
			s.scale = Vector2.ONE*m*(.54+1.23*sqrt(u))/211.0
			alpha = .90*(1.0-smoothstep(.22,1.0,u))
		"bolt":
			s.frame = 12 if u < .14 else (13 if u < .57 else 14)
			s.offset = -Vector2(126,219 if s.frame!=13 else 230)
			s.position = _room.to_px(b)
			var layer:Node2D = _room.air
			var screen := layer.get_global_transform_with_canvas()
			var top := (screen*s.position).y/maxf(.001,screen.y.length())
			s.scale = Vector2(m*2.78*(1.0-.24*u)/184.0,maxf(m*5.2,top+30.0)/191.0)
			alpha = 1.16*(1.0-smoothstep(.50,1.0,u))
		"ground_light":
			s.position = _room.to_px(b)
			s.modulate = AMBER
			s.scale = Vector2(4.60,3.32)*m*(.60+.46*sqrt(u))/GLOW.get_size()
			alpha = .80*(1.0-smoothstep(.15,1.0,u))
		"rubble":
			s.position = _room.to_px(b)
			s.offset = -Vector2(123,209)
			var wave := 1.0-pow(1.0-u,4)
			s.scale = Vector2(.84+2.51*wave,.60+1.50*wave)*m/216.0
			alpha = .94*(1.0-smoothstep(.35,1.0,u))
		"orb":
			s.position = _room.to_px(p,.88)
			s.scale = Vector2.ONE*_room.metre(p)*(1.85+.05*sin(TAU*9*u))/231.0
			alpha = (.44+.45*smoothstep(0.0,.24,u))*(1.0-smoothstep(.94,1.0,u))
		"blink":
			s.position = _room.to_px(a,.96)
			var d:Vector2 = _room.to_px(b,.96)-s.position
			s.rotation = d.angle()
			var breadth := clampf(d.length()*.38,m*.42,m*1.9)
			s.scale = Vector2(maxf(1.0,d.length())/239.0,breadth/124.0)
			alpha = 1.0-smoothstep(.35,1.0,u)
		"corrosion":
			s.position = _room.to_px(b)
			var front:Vector2 = _room.to_px(b+Vector2.DOWN*1.9)
			var back:Vector2 = _room.to_px(b+Vector2.UP*1.9)
			s.scale = Vector2(3.8*m/226.0,front.distance_to(back)/221.0)
			alpha = .52+.18*cos(TAU*item.t/.5)
		"summon":
			s.position = _room.to_px(b)
			s.scale = Vector2(m*1.55/229.0,m*(.65+1.5*u)/231.0)
			alpha = .72*(1.0-smoothstep(.32,1.0,u))
	s.modulate.a = clampf(alpha*_bright,0.0,1.0)
