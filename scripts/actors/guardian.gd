extends "res://scripts/actors/boss.gd"
## 第四至十關。讀取每一招的預警與打擊格，動作、裂紋和實際傷害沿用同一條時間軸。
signal cancel_warning
signal impact_only(point:Vector2,size:float)
const LAMP_HP:=190.0
var profile:Dictionary
var extra_tell:=0.0
var attacks:Array
var move:Dictionary={}
var wind:=0.0
var duration:=0.0
var start:=Vector2.ZERO
var aim:=Vector2.ZERO
var arc:=0
var beats:Array=[]
var cursor:=0
var lamps:=[LAMP_HP,LAMP_HP]
var half_pending:=false
var transformed:=false
var stun_for:=0.0
var turn_time:=0.0

func _go(s:String,clip:String,speed:=1.0) -> void:
	var awake:=clip+"_awake"
	super._go(s,awake if transformed and look.book.clips.has(awake) else clip,speed)

func setup(owner_room:Node2D,at:Vector2) -> void:
	room=owner_room
	spot=at
	attacks=JSON.parse_string(FileAccess.get_file_as_string("res://data/guardian_moves.json"))[profile.get("moves",room.id)]
	radius=float(profile.get("radius",1.36))
	if kind=="warden":
		var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json")).warden
		hp=float(d.hp)
		hp_max=hp
	add_child(look)
	look.open(profile.folder,room,radius,VIEW.Framing.BOSS)
	look.size_k=float(profile.get("scale",1.0))
	look.tone=float(profile.get("tone",1.0))
	look.play("idle")
	tick(0.0,null)

func wake() -> void:
	_go("rise","idle")
	E.boss_phase.emit(1)

func shut() -> bool:
	return kind=="warden" and state in ["tell","charge"] and arc==0

func _interrupt() -> void:
	cancel_warning.emit()
	beats.clear()
	cursor=0

func _change_phase() -> void:
	_interrupt()
	transformed=true
	half_pending=false
	phase=2
	turn_time=maxf(.35,look.length("transform"))
	_go("transform","transform")
	E.boss_phase.emit(2)

func _stagger(seconds:float) -> void:
	_interrupt()
	stun_for=seconds
	_go("stun","hurt",look.length("hurt")/seconds)

func hurt(amount:float,from:Vector2,_level:int) -> bool:
	if not alive or state in ["wait","rise"]:return false
	if state=="stun":
		amount*=1.6
	elif kind=="warden":
		var lit:=int(lamps[0]>0)+int(lamps[1]>0)
		if shut() and lit>0:
			E.blocked.emit(spot+(from-spot).normalized()*1.2)
			if lit==2:return false
			amount*=.5
		elif lit>0:
			var i:=0 if from.x<spot.x else 1
			if lamps[i]<=0:i=1-i
			lamps[i]=maxf(0,lamps[i]-amount)
			if lamps[i]<=0:
				E.hit.emit(spot+Vector2(-1.5 if i==0 else 1.5,-.2),spot,"bronze",2,1)
				E.bell_broken.emit(spot)
	hp-=amount
	flash=1.0
	if hp<=0:
		_interrupt()
		alive=false
		half_pending=false
		lamps=[0,0]
		_go("down","death")
		E.boss_down.emit(spot)
		return true
	if not transformed and hp<=hp_max*.5:half_pending=true
	if kind=="warden" and lamps[0]<=0 and lamps[1]<=0 and state!="stun":
		_stagger(4.0)
		E.pillar_broken.emit(spot)
	elif half_pending and state!="stun":_change_phase()
	return true

func _mark(beat:Dictionary,at:Vector2,size:float) -> void:
	var p:Vector2=room.keep_inside(at,.28)
	beat.zones.append([p,size])
	crack.emit(p,size,wind+beat.at)

func _sweep(beat:Dictionary,facing:Vector2) -> void:
	for i in range(-2,3):_mark(beat,start+facing.rotated(i*.65)*2.15,1.28)

func _choose(gap:Vector2) -> void:
	start=spot
	face=gap.normalized() if gap.length()>.01 else seen
	seen=face
	aim=room.keep_inside(start+gap.limit_length(6.5),.4)
	arc=count%3
	count+=1
	move=attacks[arc]
	wind=float(move.tell_ms)*.001+extra_tell
	duration=float(move.strike_ms)*.001
	var hits:Array=move.get("phase2_hit_ms",move.hit_ms) if transformed else move.hit_ms
	var side:=face.orthogonal()
	beats.clear()
	cursor=0
	_go("tell",move.tell,look.length(move.tell)/wind)
	E.tell.emit("warden" if kind=="warden" else "oni",spot)
	for i in hits.size():
		var beat:={"at":float(hits[i])*.001,"zones":[],"push":0.0}
		var edge:=1.0 if i==0 else -1.0
		match str(profile.get("moves",room.id)):
			"r9_b01_moon":
				if arc==0:_mark(beat,start+face*1.9,3.5)
				elif arc==1:_sweep(beat,face)
				else:
					beat.to=room.keep_inside(aim+face*.8,radius)
					_mark(beat,beat.to,1.95)
			"r9_b02_tower":
				if arc==0:
					beat.to=room.keep_inside(aim,radius)
					_mark(beat,beat.to+face*.6,1.92)
					beat.push=1.1
				elif arc==1:_mark(beat,start+face*1.5,2.85)
				else:_mark(beat,aim+side*(0.0 if i==2 else edge*1.65),1.48)
			"r9_b03_bell":
				if arc==0:
					beat.to=room.keep_inside(aim,radius)
					_mark(beat,beat.to,2.35)
				elif arc==1:_sweep(beat,face)
				else:_mark(beat,start+face*(1.6+i*1.85),1.72)
			"r9_b04_eclipse":
				if arc==0:
					beat.to=room.keep_inside(aim if i==0 else start,radius)
					_mark(beat,beat.to,1.9)
				elif arc==1:_sweep(beat,-face)
				else:_mark(beat,start+face.rotated((i-1)*.52)*3.85,1.52)
			"crystal_boss":
				if arc==0:
					beat.to=room.keep_inside(aim+face*.7,.1)
					_mark(beat,beat.to,1.95)
				elif arc==1:_sweep(beat,-face)
				else:_mark(beat,start+face.rotated((i-1)*.51)*4.1,1.63)
			"sunken_boss":
				if arc==0:
					for sign_ in [-1,1]:_mark(beat,aim+side*1.95*sign_,1.48)
				elif arc==1:
					_mark(beat,start,3.55)
					beat.push=1.45
				else:_mark(beat,start+face*1.45+side*1.85*edge,1.9)
			"forge_boss":
				if arc==0:_mark(beat,start+face*(1.85+2.15*i),1.75)
				elif arc==1:
					_mark(beat,start+face*2.2,1.9)
					beat.push=1.2
				else:_mark(beat,aim+side*edge*1.32,1.8)
			"skyisle_boss":
				if arc==1:
					for j in range(3):_mark(beat,start+face*(1.2+j*1.85)+side*edge*2.1,1.21)
				else:
					beat.to=aim if i==0 else start
					_mark(beat,beat.to,2.0)
			"astro_boss":
				if arc==0:
					_mark(beat,aim,1.26)
					for j in 3:_mark(beat,aim+Vector2.from_angle(count*.73+TAU*j/3.0)*3.15,1.2)
				elif arc==1:
					for j in range(-2,3):_mark(beat,aim+face*j*1.65,1.06)
				else:_mark(beat,aim+face*(1-i)*2.1,1.46)
			"mirror_boss":
				if arc==0:_mark(beat,start+face*2.65,2.35)
				elif arc==1:_sweep(beat,-face)
				else:
					beat.to=aim if i==0 else room.keep_inside(aim-face*2.2+side*2.5,radius)
					_mark(beat,beat.to,1.55)
			"throne_boss":
				if arc==0:
					beat.to=room.keep_inside(start+face*2.0,radius)
					_mark(beat,beat.to+face*1.1,2.05)
					beat.push=1.6
				elif arc==1:_mark(beat,start+face*1.85,3.12)
				else:_mark(beat,start+face*(2.4 if i==2 else 1.1)+side*(0.0 if i==2 else 2.1*edge),1.78)
		beats.append(beat)

func _travel(beat:Dictionary) -> bool:
	var origin:Vector2=start if cursor==0 else beats[cursor-1].to
	var begin:float=0.0 if cursor==0 else beats[cursor-1].at
	var target:Vector2=origin.lerp(beat.to,smoothstep(begin,beat.at,t))
	if room.id=="crystal_boss" or (profile.get("moves","")=="r9_b01_moon" and arc==2):
		for key in ["col0","col1","col2","col3"]:
			if not room.parts.has(key) or not room.parts[key].visible:continue
			var column:Dictionary=room.meta.occ[key]
			var foot:=Vector2(column.foot[0],column.foot[1])
			var near:=Geometry2D.get_closest_point_to_segment(foot,spot,target)
			if near.distance_to(foot)<=radius+float(column.r):
				spot=room.keep_inside(near,radius)
				ram.emit(key)
				_stagger(2.0)
				return false
	spot=room.keep_inside(target,radius)
	return true

func _advance(hero:Node2D) -> void:
	while cursor<beats.size():
		var beat:Dictionary=beats[cursor]
		if beat.has("to") and not _travel(beat):return
		if t<beat.at:return
		# 同一擊的多個標記可相交，但只對玩家計一次傷害。
		var struck:=false
		for zone in beat.zones:
			var p:Vector2=zone[0]
			if not struck and p.distance_to(hero.spot)<zone[1]:
				smash.emit(p,zone[1])
				if beat.push>0 and not hero.safe():hero.slide(face*beat.push)
				struck=true
			else:impact_only.emit(p,zone[1])
		cursor+=1
	if t>=duration:_rest(1.0 if transformed else 1.36)

func tick(dt:float,hero:Node2D) -> void:
	t+=dt
	rest-=dt
	stun=maxf(0.0,stun-dt)
	flash=maxf(0.0,flash-dt*8.0)
	var gap:Vector2=hero.spot-spot if hero else Vector2.ZERO
	match state:
		"rise":
			if t>=.68:_rest(.42)
		"transform":
			if t>=turn_time:_rest(.45)
		"stun":
			if t>=stun_for:
				if kind=="warden":lamps=[LAMP_HP,LAMP_HP]
				if half_pending:_change_phase()
				else:_rest(.65)
		"idle","walk":
			if hero and not hero.dead() and stun<=0:
				if gap.length()>.01:face=gap.normalized()
				if rest<=0 and gap.length()<(4.5 if kind=="warden" else 6.55):_choose(gap)
				elif gap.length()>2.5:
					if state!="walk":_go("walk","walk")
					spot=room.keep_inside(spot+face*dt*(3.2 if transformed else 2.72),radius)
				elif state!="idle":_go("idle","idle")
		"tell":
			if t>=wind:
				var elapsed:=t-wind
				_go("charge",move.strike,look.length(move.strike)/duration)
				t=elapsed
				E.struck.emit("warden" if kind=="warden" else "oni",spot)
				_advance(hero)
		"charge":_advance(hero)
	if state!="charge":seen=seen.slerp(face,1.0-exp(-dt*6.0)).normalized() if seen.dot(face)>-.99 else face
	look.hot=smoothstep(0,wind,t) if state=="tell" else .0
	look.flash(flash*.28)
	look.fade=1.0 if alive else 1.0-smoothstep(9.0,10.5,t)
	look.shown=0.0 if alive else 1.0
	gild=maxf(.35 if gild>0 else 0.0,gild-dt*.35)
	look.gild=gild
	look.alive=1.0 if alive else maxf(0,1-t*2)
	look.snuff=Vector2(lamps[0],lamps[1])
	look.place(spot,seen,dt)
	position=look.position
	look.position=Vector2.ZERO
