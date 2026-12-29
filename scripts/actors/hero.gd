extends Node2D
signal strike(at:Vector2,dir:Vector2,move:Dictionary,name:String)
var SPEED:=4.6
var class_id:="vanguard"
var job:Dictionary={}         # data/classes.json 的一筆：身體、動作組、招式、按鍵都從這裡來
var room:Node2D
var look:Node2D             # actor_view.gd 的一種，照職業資料決定是 3D 還是 2D 分層
var moves:Dictionary={}
var spot:=Vector2.ZERO
var radius:=.42
var facing:=Vector2(0,-1)
var act:=""
var act_t:=0.0
var act_n:=0
var act_dir:=Vector2.DOWN
var combo:=0
var combo_t:=0.0
var queued:=false
var spell_buffered:=false
var counter_guard:=0.0
var counter_action:Callable
var moving:=false
var speed:=0.0
var hp:=100.0
var outing:RefCounted
var hp_max:float:
	get:return power.val("hp",float(job.get("hp",100))) if power else 100.0
var perks:RefCounted
var slow_k:=0.0
var slow_t:=0.0
var boss_hit:=1.0             # 打王時的倍率，由場景設定
var sharp:=false             # 閃避後第一刀必暴擊
var cool:={"skill":0.0,"dodge":0.0}
var rolls:=1
var power:RefCounted            # growth.gd：裝備、配點、強化卡全部加總成招式調整
var showing:=false
var fatal_handler:Callable
var auto:=true
var flash:=0.0
var foes:Array=[]
var things:Array=[]      # 砍得到的東西（大鐘、冷燈），公尺座標。旁邊沒怪才輪到它們
var stride:=0.0
var idle_t:=0.0
const WEAPON:=preload("res://scripts/actors/weapon_feel.gd")
var weapon_family:="blade"
var feel:Array=WEAPON.FEEL.blade
var act_rate:=1.0
var motion:=preload("res://r25/u1_motion.gd").new()

func wield(key:String) -> void:
	weapon_family=WEAPON.family(key,class_id)
	feel=WEAPON.FEEL[weapon_family]

func setup(owner_room:Node2D,at:Vector2) -> void:
	room=owner_room
	spot=at
	var all_jobs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	class_id=class_id if all_jobs.has(class_id) else "vanguard"
	job=all_jobs[class_id]
	moves=JSON.parse_string(FileAccess.get_file_as_string(job.moves))
	SPEED=float(job.speed)
	look=load(job.view).new()
	look.job=job
	add_child(look)
	look.setup(room,self)

func set_class(id:String) -> void:
	motion.reset()
	var all_jobs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	class_id=id if all_jobs.has(id) else "vanguard"
	job=all_jobs[class_id]
	moves=JSON.parse_string(FileAccess.get_file_as_string(job.moves))
	SPEED=float(job.speed)
	act=""
	queued=false
	combo_t=0.0
	var adapter:="res://art/r3/adapter/class_view.gd"
	if look and (job.view==adapter or look.has_method("sync_combo")):
		load(adapter).switch_view(self)
	elif look:look.apply_job(job)
	hp=minf(hp,hp_max)

func enter(r:Node2D,at:Vector2,face:Vector2) -> void:
	motion.reset()
	room=r
	counter_guard=0.0
	counter_action=Callable()
	spot=at
	facing=face
	act=""
	queued=false
	combo_t=0.0
	combo=0
	speed=0
	look.enter(r)
	look.yaw=atan2(face.x,-face.y)

func attacking() -> bool:
	return act in ["atk1","atk2","atk3","skill"] or act.begins_with("cast_")

func busy() -> bool:
	return act!="" and act_t<float(moves[act].free)

func dead() -> bool:
	return act=="fall"

func safe() -> bool:
	return act=="dodge" and act_t<.46+(power.val("dodge.safe",0) if power else 0.0)

func _begin(name_:String,dir:Vector2,blend:=.10) -> void:
	motion.reset()
	act=name_
	act_t=0
	act_n=0
	if dir.length()>.01:
		act_dir=dir.normalized()
		facing=act_dir
	queued=false
	act_rate=1.0
	if name_.begins_with("atk"):
		act_rate=float(feel[0][int(name_.right(1))-1])*power.val(name_+".speed",1.0)
		blend=minf(blend,.085/act_rate)
	elif name_=="skill" or name_.begins_with("cast_"):act_rate=maxf(.2,power.val("skill.speed",1.0))
	look.play(moves[name_].clip,moves[name_].speed*act_rate,blend)
	if name_ in ["atk1","atk2","atk3","skill","dodge"]:E.swing.emit(name_,spot)

func attack(dir:=Vector2.ZERO) -> void:
	if dead():return
	if busy():
		if act.begins_with("atk") and not spell_buffered and act_t>=float(moves[act].hit[0])*.45:queued=true
		return
	if combo_t<=0:combo=0
	_begin(job.combo[combo%job.combo.size()],dir if dir.length()>.01 else facing,.09)
	combo+=1
	combo_t=1.5

func skill(dir:=Vector2.ZERO) -> bool:
	if dead() or cool.skill>0 or (busy() and act in ["dodge","skill","hurt"]):return false
	cool.skill=power.val("skill.cool",moves.skill.cool)
	_begin("skill",dir if dir.length()>.1 else facing,.10)
	return true

func dodge(dir:=Vector2.ZERO) -> bool:
	if dead() or act=="dodge" and busy():return false
	if cool.dodge>0:
		if rolls<=0:return false
		rolls-=1
	else:
		rolls=int(power.val("dodge.charges",0))
		cool.dodge=power.val("dodge.cool",moves.dodge.cool)
	sharp=power.val("dodge.crit",0)>0
	_begin("dodge",dir if dir.length()>.01 else facing,.07)
	return true

func chill(k:float,s:float) -> void:
	slow_k=k
	slow_t=s

var last_source:=""
var hazard_hit:=false
var last_far:=false

func hurt(amount:float,from:Vector2,origin:WeakRef=null,source:="") -> void:
	if dead() or safe() or has_meta("after_win"):return
	if outing and outing.buffs.invincible:return
	if amount>0 and counter_guard>0 and counter_action.is_valid():
		counter_guard=0.0
		counter_action.call(from)
		return
	var before:=hp
	amount*=power.val("take",1.0)
	if boss_hit>1.0:amount*=boss_hit
	if perks:amount=perks.soak(amount)
	hp=maxf(0,hp-amount)
	if before>hp:
		hazard_hit=source!=""
		last_source=source
		last_far=false
		var attacker:Variant=origin.get_ref() if origin else null
		if attacker and is_instance_valid(attacker) and "data" in attacker:
			last_source=str(attacker.data.get("name",source))
			last_far=attacker.data.has("far")
		if outing:outing.hurt(from,before-hp,origin)
	flash=1.0
	E.hero_hurt.emit(spot)
	if hp<=0:
		if fatal_handler.is_valid() and fatal_handler.call():return
		_begin("fall",Vector2.ZERO,.10)
		E.hero_down.emit()
	elif not attacking():
		_begin("hurt",Vector2.ZERO,.05)
		slide((spot-from).normalized()*.18)

func fresh() -> void:
	motion.reset()
	hp=hp_max
	counter_guard=0.0
	counter_action=Callable()
	spell_buffered=false
	slow_t=0
	act=""
	act_t=0
	combo=0
	queued=false
	sharp=false
	for k in cool:cool[k]=0.0
	look.play("stand",1.0,0.0)

func rise() -> void:
	hp=hp_max
	_begin("rise",Vector2.ZERO,.15)

func slide(d:Vector2) -> void:
	spot=room.map.nav.slide(spot,d,radius) if room.plane.parallel else room.keep_inside(spot+d,radius)

func cooked(name_:String) -> Dictionary:
	var m:Dictionary=moves[name_].duplicate()
	for k in ["range","power","cone"]:m[k]=power.val(name_+"."+k,m.get(k,0))
	m.wave=power.val(name_+".wave",0)>0
	m.quake=power.val(name_+".quake",0)>0
	m.crit=1.0 if sharp and name_!="skill" else power.val("crit",.05)
	if name_!="skill":sharp=false
	return m

func tick(dt:float,stick:Vector2) -> void:
	flash=maxf(0,flash-dt*6)
	counter_guard=maxf(0,counter_guard-dt)
	combo_t=maxf(0,combo_t-dt)
	slow_t=maxf(0,slow_t-dt)
	for k in cool:cool[k]=maxf(0,cool[k]-dt*power.val("cool.rate",1.0))
	if act!="":
		var a:Dictionary=moves[act]
		var was:=act_t
		act_t+=dt*act_rate
		var n:int=a.hit.size()+(int(power.val(act+".strikes",0)) if a.hit.size() else 0)
		while act_n<n and act_t>=(float(a.hit[act_n]) if act_n<a.hit.size() else float(a.hit[0])+.22*(act_n-a.hit.size()+1)):
			strike.emit(spot,act_dir,cooked(act),act)
			act_n+=1
		if act=="dodge":slide(act_dir*float(a.push)*power.val("dodge.push",1.0)*maxf(0,1.0-act_t/float(a.free))*1.9*dt)
		elif not act.begins_with("cast_"): # 施法位移按命中時間與碰撞處理，不能再疊一次原動作的位移。
			var s:Vector2=look.step(a.clip,was*float(a.speed),act_t*float(a.speed))
			var k:float=power.val(act+".move",1.0) if s.x>0 and act!="skill" else 1.0
			slide(act_dir*s.x*k+Vector2(-act_dir.y,act_dir.x)*s.y)
		if act in ["skill","cast_whirlwind"] and stick.length()>.3:
			act_dir=act_dir.slerp(stick.normalized(),1-exp(-dt*3.0)).normalized()
			facing=act_dir
			if power.val("skill.move",0)>0:slide(stick*SPEED*dt)
		var link:=float(a.chain)
		if act=="atk3":link=minf(link,maxf(float(a.free),float(a.hit[0])+.26))
		if act.begins_with("atk") and not spell_buffered and act_t>=link and (queued or aim(stick)!=Vector2.ZERO):
			queued=false
			act=""
			attack(aim(stick))
		elif act_t>=float(a.free) and not dead():
			if act.begins_with("cast_") or stick.length()>.15 or act_t>=look.length(a.clip)/float(a.speed)-.12:act=""
	if dt>0 and act=="" and stick.length()>.12:
		var to:=aim(stick)
		if to!=Vector2.ZERO:attack(to)
	var ran:=moving
	moving=stick.length()>.12 and act==""
	if ran and not moving and act=="" and speed>3.0:_begin("stop",Vector2.ZERO,.07)
	var want:=0.0
	if moving:
		want=SPEED*(room.map.speed_multiplier() if room.plane.parallel else 1.)*(1.0-(slow_k if slow_t>0 else 0.0))*power.val("run",1.0)*clampf(stick.length()*1.15,.45,1.0)
		facing=stick.normalized()
	speed=lerpf(speed,want,1-exp(-dt*(16 if want>speed else 22)))
	if moving or act=="stop":slide(facing*speed*dt)
	if dt>0 and act in ["","stop"] and not moving:
		var d:=aim(Vector2.ZERO)
		if d!=Vector2.ZERO:attack(d)
	if act=="":
		if moving:look.play("run",speed/look.run_clip,.13)
		else:look.play("stand",1.0,.20)
	if moving:
		stride+=speed*dt
		if stride>2.1:
			stride=0
			E.stepped.emit(spot)
	look.guard=1.0 if counter_guard>0 else (.55 if attacking() else .92)
	look.flash(flash)
	motion.reset()
	look.place(spot,facing,dt,act!="",speed,act in ["dodge","fall","rise"] or showing)
	if act=="cast_r25":
		motion.pose(look,moves[act],act_t)
	if act=="cast_leap":
		var t:=clampf(act_t/float(moves[act].land),0.0,1.0)
		look.body.position.y-=room.metre(spot)*3.4*t*(1.0-t)
	position=look.position
	look.position=Vector2.ZERO

func aim(stick:Vector2) -> Vector2:
	if not auto or spell_buffered or dead():return Vector2.ZERO
	var best:=INF
	var out:=Vector2.ZERO
	var ar:float=float(job.get("aim_range",2.0))
	for f in foes:
		if not is_instance_valid(f) or not f.alive or f.state in ["wait","rise"]:continue
		var gap:Vector2=f.spot-spot
		if gap.length()>=minf(ar+.18,float(moves.atk1.range)) + maxf(0.0,f.radius-.5):continue
		if gap.is_zero_approx():return facing
		var score:=gap.length()
		if stick.length()>.12:
			score=absf(stick.angle_to(gap))
			if score>deg_to_rad(70):continue
		if score<best:
			best=score
			out=gap.normalized()
	if out!=Vector2.ZERO:return out
	for p:Vector2 in things:
		var gap:=p-spot
		if gap.length()<2.5 and (stick.length()<.12 or absf(stick.angle_to(gap))<deg_to_rad(70)):return gap.normalized()
	if "map" in room and is_instance_valid(room.map):return room.map.land.aim(spot,stick)
	return outing.aim(spot,stick) if outing else out
