extends RefCounted
## 房間公尺座標，角色動畫時鐘決定出手。飛行與持續效果一律走戰鬥時鐘。
signal cue(id:String, origin:Vector2, end:Vector2, seconds:float)
signal landed(id:String, foe:Node2D, origin:Vector2, amount:float, level:int)
signal soldier(uid:int, clip:String, at:Vector2, face:Vector2)
signal combo(id:String, at:Vector2)


# 施法使用獨立 act，換槽絕不改變動作或命中幀，也不會觸發普攻傷害。
const MOVES := {
	"charge":["run",16,10,3.2,"dodgeland",1.7],
	"leap":["atk3",25,15,4.0,"land3",1.67],
	"axe":["atk2",17,7,2.6,"land3",1.0],
	"whirlwind":["skill",29,11,5.0,"landskill",1.4],
	"shout":["guard",17,6,7.0,"landskill",1.0],
	"quake":["atk3",23,10,5.5,"dodgeland",1.2],
	"hook":["atk1",16,6,4.3,"dodgeland",1.17],
	"counter":["guard",13,2,4.5,"hurt",.7],
	"rampage":["dodge",30,10,21.0,"land3",1.0],
	"cataclysm":["skill",35,16,24.0,"hurt",.94],
	"bone_spear":["skill_2",21,9,1.8,"land3",1.0],
	"summon":["skill_1",30,16,5.5,"landskill",1.0],
	"corpse":["atk3",22,10,3.0,"dodgeland",1.1],
	"cage":["skill_3",22,10,5.0,"kill",1.3],
	"drain":["skill_4",30,12,6.0,"kill",1.0],
	"curse":["atk2",18,8,4.0,"kill",1.0],
	"corrosion":["skill_3",27,13,4.8,"dodgeland",1.0],
	"bone_wall":["atk1",15,6,5.5,"land3",1.0],
	"legion":["victory",39,19,22.0,"landskill",1.15],
	"requiem":["skill_4",32,16,24.0,"kill",.75],
	"chain":["skill_1",21,8,2.2,"land3",1.0],
	"bolt":["skill_2",30,15,4.2,"landskill",1.0],
	"orb":["skill_3",24,11,3.2,"hurt",1.0],
	"blink":["skill_4",15,6,2.0,"dodgeland",1.0],
	"thunder_wall":["atk2",18,8,5.5,"hurt",1.0],
	"static_field":["skill_3",20,9,5.0,"hurt",1.22],
	"lance":["atk3",24,11,3.5,"land3",1.0],
	"overload":["atk1",15,6,4.4,"dodgeland",1.0],
	"tempest":["victory",38,17,24.0,"landskill",1.18],
	"judgement":["skill_2",36,20,21.0,"landskill",.75]
}
const FPS := 30.0
const TARGETED := {"chain":5.5,"drain":5.0,"hook":6.5,"curse":6.0,"cage":6.0,"judgement":9.0}
var game:Node2D
var hero:Node2D
var cooldown := {}
var army:Array[Dictionary] = []
var _pending := {}
var _effects:Array[Dictionary] = []
var _serial := 0
var _job:String
var _room:Node2D
var direct_calc:Callable
var soldier_limit := 1
var chain_limit := 4
var combo_count := 0
var _clock := 0.0
var _marks := {}
var _remains:Array[Dictionary] = []
var _guard_until := 0.0
var _shout_until := 0.0
var _last_combo := {}
var _talent_until := {}
var _last_regular := ""

func _init(actor:Node2D) -> void:
	hero=actor
	_job=hero.class_id
	_room=hero.room

func _id(slot:int) -> String:
	var slots:Array=hero.job.get("skills",[])
	return str(slots[slot-1]) if slot>=1 and slot<=mini(5,slots.size()) else ""

func duration(slot:int) -> float:
	var id:=_id(slot)
	return maxf(.35,_val("skill.cool",MOVES[id][3])) if MOVES.has(id) else 0.0

func ready(slot:int) -> bool:
	var id:=_id(slot)
	if not MOVES.has(id) or hero.dead() or hero.busy() or hero.class_id!=_job or hero.room!=_room:
		return false
	if not _pending.is_empty() or float(cooldown.get(slot,0.0))>0.0:
		return false
	return id!="summon" or army.size()<clampi(soldier_limit,1,3)

func cast(slot:int, dir:=Vector2.ZERO) -> bool:
	if not ready(slot):return false
	var id:=_id(slot)
	var row:Array=MOVES[id]
	var act:="cast_"+id
	var face:Vector2=dir.normalized() if dir.length()>.1 else hero.facing
	var p:Vector2=hero.spot
	var target:=_near(p,float(TARGETED.get(id,7.0)),face)
	if not target:target=_near(p,float(TARGETED.get(id,7.0)))
	if id in TARGETED and not target:return false
	if id=="corpse" and _corpse(p).is_empty():return false
	if target and id not in ["blink","counter","shout","bone_wall","thunder_wall"]:
		if p.distance_to(target.spot)>.05:face=p.direction_to(target.spot)
	var end:=p
	if id in ["charge","leap","rampage","blink"]:
		var reach:=float({"charge":4.0,"leap":5.0,"rampage":5.8,"blink":3.6}[id])
		if target and id!="blink":
			reach=minf(reach,maxf(.0,p.distance_to(target.spot)-target.radius-hero.radius))
		end=_travel(p,face*reach,hero.radius)
		if id=="blink" and end.is_equal_approx(p):return false
	hero.moves[act]={"clip":row[0],"speed":row[5],"free":row[1]/FPS,"land":row[2]/FPS,"hit":[],"chain":99.0}
	hero.queued=false
	hero._begin(act,face,.07)
	_pending={"clip":act,"slot":slot,"id":id,"face":face,"p":p,"end":end,"target":target,"land":row[2]/FPS}
	return true

func clear(reset_cooldowns:=true) -> void:
	_pending.clear()
	_effects.clear()
	_marks.clear()
	_remains.clear()
	_last_combo.clear()
	_talent_until.clear()
	_guard_until=0
	_shout_until=0
	hero.counter_action=Callable()
	hero.counter_guard=0.0
	if hero.power:hero.power.drop("r20:")
	for s in army:soldier.emit(s.uid,"",s.p,s.face)
	army.clear()
	if reset_cooldowns:
		cooldown.clear()
		_last_regular=""
		hero.cool.skill=0.0
	_job=hero.class_id
	_room=hero.room

func tick(dt:float) -> void:
	if hero.class_id!=_job or hero.room!=_room or hero.dead():
		clear(hero.dead() or hero.class_id!=_job)
		return
	if dt<=0:return
	_clock+=dt
	if _shout_until>0 and _shout_until<=_clock:
		hero.power.drop("r20:shout")
		_shout_until=0.0
	var rate:=maxf(0.0,_val("cool.rate",1.0))
	for slot in cooldown:
		cooldown[slot]=maxf(0.0,cooldown[slot]-dt*rate)
	# 追蹤招式而非位置。調換兩格時減秒跟著原招走，換下去則只由 off_bar 計時。
	if _last_regular!="":
		var active_slot:int=hero.job.skills.find(_last_regular)+1
		if active_slot>=1 and active_slot<=4 and cooldown.has(active_slot):
			cooldown[active_slot]=minf(cooldown[active_slot],hero.cool.skill)
		else:
			_last_regular=""
	for i in range(_effects.size()-1,-1,-1):
		if _step(_effects[i],dt):_effects.remove_at(i)
	for i in range(army.size()-1,-1,-1):
		if _advance(army[i],dt):army.remove_at(i)
	if _job=="necromancer":_collect_remains()
	if _pending.is_empty():return
	if hero.act!=_pending.clip:
		_pending.clear()
		return
	var t:=clampf((hero.act_t+dt*hero.act_rate+.000001)/_pending.land,0.0,1.0)
	var id:String=_pending.id
	if id in ["charge","leap","rampage"]:
		hero.spot=_pending.p.lerp(_pending.end,smoothstep(0.0,1.0,t))
	if t<1.0:return
	var cast_info:=_pending
	_pending={}
	var slot:int=cast_info.slot
	if _id(slot)!=id:return
	_talent_until[id]=_clock+4.0
	if not _launch(id,cast_info):
		_talent_until.erase(id)
		E.ui.emit("ui_no")
		return
	cooldown[slot]=duration(slot)
	if slot<5:
		_last_regular=id
		hero.cool.skill=cooldown[slot]
	if id in ["shout","summon","legion","blink","counter","bone_wall","thunder_wall"]:
		_talent(id)

func _talent(id:String) -> void:

	if not game or float(_talent_until.get(id,-1.0))<_clock:return
	_talent_until.erase(id)
	game.camp.fire(game,MOVES[id][4],{"n":1,"move":"skill"})

func _val(key:String, base:float) -> float:
	return hero.power.val(key,base) if hero.power else base

func _travel(p:Vector2, delta:Vector2, radius:float) -> Vector2:
	var steps:=maxi(1,ceili(delta.length()/.15))
	var end:=p
	for i in range(1,steps+1):
		var sample:=p+delta*float(i)/steps
		if sample.distance_to(_room.keep_inside(sample,radius))>.001:break
		end=sample
	return end

func _near(p:Vector2, reach:float, face:=Vector2.ZERO, omit:={}) -> Node2D:
	var best:Node2D
	var score:=INF
	for f in hero.foes:
		if not is_instance_valid(f) or not f.alive or omit.has(f.get_instance_id()) or f.state in ["wait","rise"]:continue
		var offset:Vector2=f.spot-p
		var distance:=offset.length()
		if distance>reach+f.radius:continue
		var alignment:=1.0 if face==Vector2.ZERO or distance<.4 else offset.normalized().dot(face)
		if alignment>=.5 and distance+2.0*(1.0-alignment)<score:
			best=f
			score=distance+2.0*(1.0-alignment)
	return best

func _group(p:Vector2, reach:float) -> Array:
	var out:=[]
	for f in hero.foes:
		if is_instance_valid(f) and f.alive and p.distance_to(f.spot)<=reach+f.radius:out.append(f)
	return out

func _minion(f:Node2D) -> bool:
	return f.has_method("chill") and (not game or f!=game.boss)

func _mark(f:Node2D,key:String,seconds:float) -> void:
	var uid:=f.get_instance_id()
	if not _marks.has(uid):_marks[uid]={}
	_marks[uid][key]=_clock+seconds

func _has(f:Node2D,key:String) -> bool:
	return float(_marks.get(f.get_instance_id(),{}).get(key,0))>_clock

func _link(name_:String,p:Vector2) -> void:
	if float(_last_combo.get(name_,-2.0))+.65>_clock:return
	_last_combo[name_]=_clock
	combo_count+=1
	cue.emit("combo_"+_job,hero.spot,p,.42)
	combo.emit(name_,p)

func _damage(id:String,f:Node2D,p:Vector2,power:float,level:=1) -> float:
	if not is_instance_valid(f) or not f.alive:return 0.0
	var before:float=f.hp
	var link:=""
	if id=="leap" and _has(f,"rammed"):
		power*=1.7
		link="衝撞接躍擊　重壓"
	elif id=="quake" and _has(f,"hooked"):
		power*=1.7
		link="鉤索接裂地　崩裂"
	elif id=="axe" and _guard_until>_clock:
		power*=1.5
		link="格擋接擲斧　追斬"
	elif id=="bone_spear" and _has(f,"caged"):
		power*=1.8
		link="骨牢接骨矛　碎骨"
	elif id=="drain" and _has(f,"cursed"):
		link="詛咒接吸魂　奪命"
	elif id in ["chain","lance","orb","overload","judgement","thunder_wall"] and _has(f,"wet"):
		power*=1.45
		link="淋濕後電擊　導電"
	if id=="lance" and _has(f,"charged"):
		power*=1.6
		link="電球接雷槍　引爆"
	if not game and _has(f,"cursed"):power*=1.28
	if game:
		power*=game.effects.vuln(f)
		if f==game.boss:power*=_val("vs.boss",1.0)
		elif f.kind=="puppet":power*=_val("vs.lead",1.0)
	var direct:=maxi(1,roundi(power))
	if id not in ["corrosion","summon"] and direct_calc.is_valid():direct=direct_calc.call(direct)
	if not f.hurt(direct,p,level):return 0.0
	var amount:=maxf(0.0,before-maxf(f.hp,0.0))
	if amount<=0:return 0.0
	landed.emit(id,f,p,amount,level)
	if link!="":_link(link,f.spot)
	if id=="lance" and _has(f,"charged"):
		_mark(f,"charged",0)
		cue.emit("discharge",p,f.spot,.33)
		_area("spark",f.spot,1.5,power*.38,1)
	if id!="summon":_talent(id)
	return amount

func _area(id:String,p:Vector2,radius:float,power:float,level:int) -> int:
	var n:=0
	var struck:={}
	for f in _group(p,radius):
		if id=="bolt":struck[f.get_instance_id()]=true
		if _damage(id,f,p,power,level)<=0.0:continue
		n+=1
		if id in ["bolt","tempest"]:_mark(f,"wet",5.0)
		if id=="corrosion":_mark(f,"plague",4.0)
		if id=="static_field":
			_mark(f,"static",4.0)
			if _minion(f):f.chill(.58,1.0)
		if id in ["cataclysm","quake"] and _minion(f):f.stun=maxf(f.stun,1.15)
	if id=="bolt" and n>0:
		_effects.append({"id":"bolt_arc","p":p,"wait":.12,"seen":struck,"power":power*.36})
	return n

func _collect_remains() -> void:
	while not _remains.is_empty() and float(_remains[0].until)<_clock:_remains.pop_front()
	for f in hero.foes:
		if not is_instance_valid(f) or f.alive or f.has_meta("r20_remains"):continue
		f.set_meta("r20_remains",true)
		_remains.append({"p":f.spot,"until":_clock+6.0,"plague":_has(f,"plague")})
		_marks.erase(f.get_instance_id())
		if _remains.size()>12:_remains.pop_front()

func _corpse(p:Vector2) -> Dictionary:
	var best:={}
	var score:=8.0
	for f in _group(p,7.0):
		if _has(f,"plague") and p.distance_to(f.spot)<score:
			score=p.distance_to(f.spot)
			best={"p":f.spot,"target":f,"plague":true}
	for b in _remains:
		var d:=p.distance_to(b.p)
		if d<score and b.until>=_clock:
			score=d
			best=b
	return best

func _summon(p:Vector2,face:Vector2,elite:bool) -> void:
	_serial+=1
	var at:Vector2=_room.keep_inside(p+face*.95,.3)
	army.append({"uid":_serial,"p":at,"face":face,"life":16.0 if elite else 14.0,"extensions":0,
		"clip":"spawn","time":0.0,"force":1.85 if elite else 1.0})
	soldier.emit(_serial,"spawn",at,face)
	cue.emit("legion" if elite else "summon",p,at,21/FPS)

func _launch(id:String,c:Dictionary) -> bool:
	var p:Vector2=hero.spot
	var face:Vector2=c.face
	var power:=_val("skill.power",float(hero.moves.skill.power))
	var width:=clampf(_val("skill.range",3.0)/3.0,.65,1.8)
	var target:Node2D=_near(p,float(TARGETED.get(id,6.0)),face)
	if not target and id in TARGETED:target=_near(p,float(TARGETED[id]))
	if not target and id in TARGETED:return false
	var at:Vector2=target.spot if target else _room.keep_inside(p+face*3.0,.15)
	match id:
		"charge","rampage":
			cue.emit(id,c.p,p+face*.75,.28)
			# 收招檢查衝刺整條路徑，不能穿過牆或把身後怪打中。
			for f in _group(c.p,7.5):
				var hit:=Geometry2D.get_closest_point_to_segment(f.spot,c.p,p+face*.8)
				if f.spot.distance_to(hit)>f.radius+.88*width:continue
				if _damage(id,f,c.p,power*(.68 if id=="charge" else 1.1),2)<=0:continue
				_mark(f,"rammed",4.5)
				if _minion(f):
					f.stun=maxf(f.stun,1.1)
					f.push*=.28
			if id=="rampage":
				_effects.append({"id":id,"wait":.12,"ticks":3,"power":power*.78,"radius":3.45*width})
		"leap":
			cue.emit(id,c.p,p,.44)
			_area(id,p,2.55*width,power,2)
		"axe","bone_spear","orb","lance":
			var reach:=float({"axe":6.5,"bone_spear":8.0,"orb":6.0,"lance":9.5}[id])
			var time:=float({"axe":.44,"bone_spear":.4,"orb":1.2,"lance":.26}[id])
			var coefficient:=float({"axe":.58,"bone_spear":.76,"orb":.95,"lance":1.06}[id])
			var end:=p+face*reach
			_effects.append({"id":id,"p":p,"end":end,"left":time,"seen":{},"power":power*coefficient})
			cue.emit(id,p,end,time)
		"whirlwind":
			var count:=_area(id,p,3.0*width,power*.62,2)
			cue.emit(id,p,p,.31)
			_effects.append({"id":id,"wait":.24,"ticks":2 if _shout_until>_clock else 1,
				"power":power*.6,"radius":3.0*width,"first_hit":count>0})
			if game and game.outing.field:game.outing.area(p,3.0*width,2)
		"shout":
			_shout_until=_clock+4.5
			hero.power.put("r20:shout",{"atk.power":["x",1.25],"skill.power":["x",1.25]})
			cue.emit(id,p,p,.58)
			for f in _group(p,3.4):
				if _damage(id,f,p,power*.32,1)>0 and _minion(f):
					f.push=p.direction_to(f.spot)*6.0
					f.stun=maxf(.5,f.stun)
		"quake":
			for i in 4:
				var center:=p+face*(.85+i*1.28)
				_effects.append({"id":id,"wait":.03+i*.08,"p":center,"power":power*.87,"radius":1.35*width,"step":i})
		"hook":
			var connected:=false
			for f in _group(p,6.5):
				if p.direction_to(f.spot).dot(face)<.58 and f!=target:continue
				var prev:Vector2=f.spot
				if _damage(id,f,p,power*.40,2)<=0:continue
				connected=true
				cue.emit(id,p,prev,.30)
				if _minion(f) and f.alive:
					f.push=Vector2.ZERO
					f.stun=maxf(f.stun,.85)
					var stop:Vector2=p+p.direction_to(prev)*(hero.radius+f.radius+.12)
					_effects.append({"id":id,"f":f,"end":_travel(prev,stop-prev,f.radius),"left":.23})
				_mark(f,"hooked",4.0)
			if not connected:return false
		"counter":
			hero.counter_guard=1.75
			hero.counter_action=_counter
			cue.emit(id,p,p,.45)
		"cataclysm":
			cue.emit(id,p,p,.50)
			_area(id,p,4.0,power*1.4,2)
			for i in 7:
				_effects.append({"id":id,"wait":.18+i*.068,"p":p+Vector2.from_angle(TAU*i/7)*3.8,
					"power":power*1.15,"radius":2.3})
		"summon":
			if army.size()>=clampi(soldier_limit,1,3):return false
			_summon(p,face,false)
		"legion":
			for i in 3:
				if army.size()>=6:break
				_summon(p,face.rotated((i-1)*1.9),true)
			if game:game.fx.pool(p,.65,Color(.13,.68,.32),1.75)
		"corpse":
			var rem:=_corpse(p)
			if rem.is_empty():return false
			if rem.has("target"):_mark(rem.target,"plague",0.0)
			else:_remains.erase(rem)
			cue.emit(id,p,rem.p,.4)
			var n:=_area(id,rem.p,2.65,power*(1.65 if rem.plague else 1.15),2)
			if rem.plague and n>0:_link("瘟疫接屍爆　疫裂",rem.p)
		"cage","curse":
			var n:=0
			for f in _group(at,1.75 if id=="cage" else 2.55):
				if _damage(id,f,p,power*.36,1)<=0:continue
				n+=1
				if id=="cage":
					_mark(f,"caged",3.4)
					if _minion(f):
						f.stun=maxf(f.stun,2.65)
						f.push=Vector2.ZERO
				else:
					_mark(f,"cursed",5.5)
					f.set_meta("vuln",[1.28,game.effects.clock+5.5] if game else [1.28,_clock+5.5])
					cue.emit(id,p,f.spot,.65)
			if n==0:return false
			if id=="cage":cue.emit(id,p,at,2.65)
		"drain":
			var cursed:=_has(target,"cursed")
			var dealt:=_damage(id,target,p,power*.92,2)
			if dealt<=0.0:return false
			hero.hp=minf(hero.hp_max,hero.hp+minf(dealt*.25,hero.hp_max*.14)*(1.65 if cursed else 1.0))
			cue.emit(id,at,p,.32)
		"corrosion","static_field":
			var center:=at if id=="corrosion" else p
			cue.emit(id,p,center,3.0)
			_effects.append({"id":id,"p":center,"wait":.18,"ticks":6,"power":power*(.22 if id=="corrosion" else .15)})
		"bone_wall","thunder_wall":
			var center:Vector2=_room.keep_inside(p+face*1.7,.2)
			var span:=face.orthogonal()*2.4
			var a:=center-span
			var b:=center+span
			cue.emit(id,a,b,3.6)
			_effects.append({"id":id,"a":a,"b":b,"left":3.6,"power":power*.36,"wait":0.0,"normal":face})
		"requiem":
			var n:=0
			for f in _group(p,6.3):
				var factor:=2.65 if f.hp<f.hp_max*.45 else 1.2
				if _damage(id,f,p,power*factor,2)<=0.0:continue
				if n<6:cue.emit("drain",f.spot,p,.45)
				n+=1
			if n==0:return false
			cue.emit(id,p,p,.6)
			hero.hp=minf(hero.hp_max,hero.hp+minf(.32,.06*n)*hero.hp_max)
		"bolt":
			cue.emit(id,p,at,.2)
			_area(id,at,1.65,power*1.24,2)
		"chain":
			var e:={"id":id,"p":p,"seen":{},"power":power*.7,"wait":.09}
			if _jump(e,target):_effects.append(e)
		"blink":
			hero.spot=c.end
			cue.emit(id,p,c.end,.15)
			for e in _effects:
				if e.id!="thunder_wall":continue
				var crossing:Variant=Geometry2D.segment_intersects_segment(p,c.end,e.a,e.b)
				if crossing!=null:
					cue.emit("discharge",c.end,crossing,.4)
					if _area("spark",crossing,3.2,power*1.35,2)>0:_link("穿越雷牆　閃爆",crossing)
		"overload":
			var n:=0
			for f in _group(p,4.0):
				if not _has(f,"static"):continue
				_mark(f,"static",0)
				cue.emit("discharge",p,f.spot,.45)
				n+=_area("spark",f.spot,1.65,power*.54,1)
			if n>0:_link("靜電接過載　連爆",p)
			cue.emit(id,p,p,.5)
			_area(id,p,4.0,power*.88,2)
		"tempest":
			cue.emit(id,p,p,.75)
			_effects.append({"id":id,"wait":.08,"ticks":7,"power":power*.82})
		"judgement":
			for f in _group(p,9.0):
				if f.hp>target.hp:target=f
			_effects.append({"id":id,"f":target,"p":target.spot,"wait":.02,"ticks":4,"power":power*.95})
		_:return false
	return true

func _counter(from:Vector2) -> void:
	if hero.dead() or hero.room!=_room:return
	var p:Vector2=hero.spot
	_guard_until=_clock+4.0
	E.blocked.emit(p)
	var face:=p.direction_to(from) if p!=from else Vector2(hero.facing)
	hero.moves.cast_riposte={"clip":"atk2","speed":1.65,"free":.46,"hit":[],"chain":99.0}
	hero._begin("cast_riposte",face,.04)
	_effects.append({"id":"riposte","wait":.14/hero.act_rate,"power":_val("skill.power",hero.moves.skill.power)*1.5})

func _jump(e:Dictionary,f:Node2D) -> bool:
	var prev:Vector2=e.p
	e.p=f.spot
	e.seen[f.get_instance_id()]=true
	cue.emit("chain",prev,e.p,.09)
	_damage("chain",f,prev,e.power)
	e.power*=.8
	return e.seen.size()<clampi(chain_limit,1,6)

func _extend_soldier(at:Vector2) -> void:
	var next:={}
	for s in army:
		if s.life<=0.0 or s.clip=="death" or s.extensions>=3:continue
		if next.is_empty() or s.life<next.life:next=s
	if next.is_empty():return
	next.extensions+=1
	next.life+=1.5
	cue.emit("drain",at,next.p,.36)
	_link("骨矛命中　骨兵續命",next.p)

func _projectile(e:Dictionary,dt:float) -> bool:
	var prev:Vector2=e.p
	e.p=prev.lerp(e.end,minf(dt/e.left,1.0))
	e.left-=dt
	var radius:=float({"bone_spear":.16,"orb":.95,"axe":.66,"lance":.42}[e.id])
	for f in hero.foes:
		if not is_instance_valid(f) or not f.alive or e.seen.has(f.get_instance_id()):continue
		var contact:=Geometry2D.get_closest_point_to_segment(f.spot,prev,e.p)
		if contact.distance_to(f.spot)>radius+f.radius:continue
		e.seen[f.get_instance_id()]=true
		if _damage(e.id,f,prev,e.power,2)<=0:continue
		if e.id=="bone_spear" and not e.get("linked",false):
			e.linked=true
			_extend_soldier(contact)
		if e.id=="orb":_mark(f,"charged",5.0)
	if e.left>.000001:return false
	if e.id=="axe" and not e.get("back",false):
		e.back=true
		e.end=hero.spot
		e.seen.clear()
		e.left=.37
		cue.emit("axe",e.p,e.end,e.left)
		return false
	return true

func _step(e:Dictionary,dt:float) -> bool:
	match e.id:
		"bone_spear","orb","axe","lance":return _projectile(e,dt)
		"hook":
			if not is_instance_valid(e.f) or not e.f.alive:return true
			e.f.spot=_room.keep_inside(e.f.spot.lerp(e.end,minf(dt/e.left,1.0)),e.f.radius)
			e.left-=dt
			return e.left<=0
		"bone_wall","thunder_wall":
			e.left-=dt
			e.wait-=dt
			for f in hero.foes:
				if not is_instance_valid(f) or not f.alive:continue
				var contact:=Geometry2D.get_closest_point_to_segment(f.spot,e.a,e.b)
				if contact.distance_to(f.spot)>.32+f.radius:continue
				if e.id=="bone_wall":
					if not _minion(f):continue
					var n:Vector2=e.normal if (f.spot-contact).dot(e.normal)>=0 else -e.normal
					f.spot=_room.keep_inside(contact+n*(.33+f.radius),f.radius)
					f.stun=maxf(.15,f.stun)
				elif e.wait<=0:
					cue.emit("chain",e.a,f.spot,.14)
					_damage(e.id,f,contact,e.power,1)
			if e.wait<=0:e.wait+=.38
			return e.left<=0
	e.wait-=dt
	if e.wait>.000001:return false
	match e.id:
		"bolt_arc":
			var target:=_near(e.p,_val("chain.range",3.5),Vector2.ZERO,e.seen)
			if target and _damage("bolt_arc",target,e.p,e.power,2)>0:
				cue.emit("chain",e.p,target.spot,.13)
				_link("落雷命中　跳電追擊",target.spot)
		"chain":
			var f:=_near(e.p,_val("chain.range",3.5),Vector2.ZERO,e.seen)
			if not f or not _jump(e,f):return true
			e.wait+=.09
			return false
		"corrosion","static_field":
			_area(e.id,e.p,1.9 if e.id=="corrosion" else 3.25,e.power,1)
			if e.id=="static_field":cue.emit("discharge",e.p,e.p,.34)
			e.ticks-=1
			e.wait+=.5
			return e.ticks<=0
		"rampage","whirlwind":
			var n:=_area(e.id,hero.spot,e.radius,e.power,2)
			if e.id=="whirlwind" and e.ticks==2 and (n>0 or e.first_hit):_link("戰吼接旋風　追斬",hero.spot)
			cue.emit("whirlwind",hero.spot,hero.spot,.27)
			e.ticks-=1
			e.wait+=.2
			return e.ticks<=0
		"quake","cataclysm":
			cue.emit(e.id,hero.spot,e.p,.38)
			_area(e.id,e.p,e.radius,e.power,2)
		"riposte":
			if hero.act=="cast_riposte":
				_area("counter",hero.spot,2.9,e.power,2)
				cue.emit("whirlwind",hero.spot,hero.spot,.29)
		"tempest","judgement":
			if e.id=="tempest":
				var target:=_near(hero.spot,8.0)
				e.p=target.spot if target else hero.spot
			elif is_instance_valid(e.f) and e.f.alive:e.p=e.f.spot
			cue.emit("storm_bolt",hero.spot,e.p,.24)
			_area(e.id,e.p,2.65 if e.id=="tempest" else 1.55,e.power,2)
			e.ticks-=1
			e.wait+=.42 if e.id=="tempest" else .21
			return e.ticks<=0
	return true

func _animate(s:Dictionary, clip:String) -> void:
	if s.clip != clip:
		s.time = 0.0
		s.clip = clip

# 骨兵先爬起，靠近後才開始揮刀。命中幀重新核對距離，揮空也播完收招。
func _advance(s:Dictionary, dt:float) -> bool:
	var was:float = s.time
	s.time += dt
	s.life -= dt
	if s.life <= 0.0:
		_animate(s,"death")
		if s.time >= 36/FPS:
			soldier.emit(s.uid,"",s.p,s.face)
			return true
	elif s.clip == "spawn" and s.time < 21/FPS:
		return false
	elif s.clip == "attack_1" and was < 24/FPS:
		if was < 11/FPS and s.time >= 11/FPS:
			var f := _near(s.p,1.0,s.face)
			if f:
				_damage("summon",f,s.p,_val("atk1.power",30.0)*_val("army.power",.58)*s.force)
		if s.time >= 24/FPS:
			_animate(s,"idle")
	else:
		var f := _near(s.p,6.4)
		var goal:Vector2 = f.spot if f else hero.spot-hero.facing
		var gap:Vector2 = goal-s.p
		if gap.length() > .01:
			s.face = gap.normalized()
		if f and gap.length() <= f.radius+.84:
			_animate(s,"attack_1")
		elif gap.length() > .12:
			_animate(s,"run")
			s.p = _room.keep_inside(s.p+gap.limit_length(5.5*dt),.3)
		else:
			_animate(s,"idle")
	soldier.emit(s.uid,s.clip,s.p,s.face)
	return false
