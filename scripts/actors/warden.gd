extends Node2D
## 持燈長的規則。兩面盾、兩盞冷燈：門關著砍不進去，會整個推過來；張開時砍哪一邊就滅哪一盞。
## 兩盞都滅，牠跪下 4 秒，傷害加六成；站起來再點燈，下一段推得更快、會連推兩次、關門時把冷光震到地上。
signal lamp_snuffed
signal crack(at:Vector2,size:float,delay:float)
signal smash(at:Vector2,size:float)
signal stomp(at:Vector2)
signal ram(n:String)
const VIEW:=preload("res://scripts/actors/sheet_view.gd")
const LAMP:=190.0
var room:Node2D
var look:=VIEW.new()
var spot:=Vector2.ZERO
var radius:=1.25
var data:={"stuff":"stone"}
var kind:="warden"
var hp:=2300.0
var hp_max:=2300.0
var alive:=true
var face:=Vector2(0,-1)
var state:="wait"
var t:=0.0
var rest:=1.2
var phase:=1
var lamps:=[LAMP,LAMP]           # 畫面左、右
var dash:=Vector2.ZERO
var flash:=0.0
var count:=0
var pushes:=0
var hit_done:=false
var stun:=0.0
var gild:=0.0      # 掉寶的金光
var slow_t:=0.0
var push:=Vector2.ZERO
var seen:=Vector2(0,-1)

func setup(owner_room:Node2D,at:Vector2) -> void:
	room=owner_room
	spot=at
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json")).warden
	hp=float(d.hp)
	hp_max=hp
	add_child(look)
	look.open(d.art,room,radius,VIEW.Framing.BOSS)
	look.tone=1.95      # 牠本來就黑，站在岩石影子裡要看得見
	look.play("rise",.0001)
	tick(0.0,null)

func wake() -> void:
	_go("rise","rise")
	E.boss_phase.emit(1)

func shut() -> bool:
	return state in ["ready","charge"] or state=="slam" and t>.3 and t<1.6

func hurt(amount:float,from:Vector2,_level:int) -> bool:
	if not alive or state in ["wait","rise"]:return false
	var lit:=lamps.filter(func(v):return v>0).size()
	if lit and shut():      # 門關著：兩盞都亮完全擋住，少一盞擋一半
		E.blocked.emit(spot+(from-spot).normalized()*1.2)
		if lit==2:return false
		amount*=.5
	elif state=="stun":amount*=1.6
	elif lit:
		var i:=0 if from.x<spot.x else 1      # 站哪邊就砍到哪邊的燈
		if lamps[i]<=0:i=1-i
		lamps[i]-=amount
		if lamps[i]<=0:_snuff(i)
	hp-=amount
	flash=1.0
	if hp<=0:
		alive=false
		lamps=[0.0,0.0]
		_go("down","down")
		E.boss_down.emit(spot)
	elif lamps[0]<=0 and lamps[1]<=0 and state!="stun":
		_go("stun","stun")
		E.pillar_broken.emit(spot)
	return true

func _snuff(i:int) -> void:
	lamps[i]=0.0
	E.hit.emit(spot+Vector2(-1.5 if i==0 else 1.5,-.2),spot,"bronze",2,1)
	lamp_snuffed.emit()
	E.bell_broken.emit(spot+Vector2(-1.5 if i==0 else 1.5,-.2))

func _go(s:String,clip:String,speed:=1.0) -> void:
	state=s
	t=0
	hit_done=false
	look.play(clip,speed,.18)

func tick(dt:float,hero:Node2D) -> void:
	t+=dt
	rest-=dt
	flash=maxf(0,flash-dt*8)
	var hot:=0.0
	var turn:=2.6
	var gap:Vector2=hero.spot-spot if hero else Vector2.DOWN
	match state:
		"rise":
			if t>=2.7:_go("idle","idle")
		"idle","walk":
			face=gap.normalized()
			if hero and hero.dead():
				if state!="idle":_go("idle","idle")
			elif rest<=0 and gap.length()<4.3 and (spot.y<2.6 or t>7.0):      # 先走到場中央才開打
				count+=1
				E.tell.emit("warden",spot)
				pushes=1 if phase==1 else 2
				if phase>1 and count%3==0:_go("slam","slam")
				else:_go("ready","ready",1.0 if phase==1 else 1.15)
			elif gap.length()>2.4:
				if state!="walk":_go("walk","walk")
				spot=room.keep_inside(spot+face*(2.3 if spot.y<2.6 else 3.4)*dt,radius)
				if fmod(t,.55)<dt:stomp.emit(spot+face*.6)
			elif state!="idle":_go("idle","idle")
		"ready":      # 關門，看得到牠把自己藏起來，然後推
			var wait_:=1.15 if count==1 else .92 if phase==1 else .80
			turn=5.0 if t<wait_-.25 else 0.0
			hot=smoothstep(.1,wait_,t)
			if t<wait_-.25:face=gap.normalized()
			if t>=wait_:
				dash=face
				_go("charge","charge")
				E.struck.emit("warden",spot)
		"charge":
			turn=0
			hot=.7*(1-smoothstep(.3,.5,t))
			spot=room.keep_inside(spot+dash*maxf(0,11.0*(1.0-t/.55))*dt,radius)
			if t<.42 and not hit_done and gap.length()<2.3 and gap.normalized().dot(dash)>.1 and hero:
				hit_done=true
				if not hero.safe():hero.slide(dash*1.6)
				hero.hurt(16,spot)
			if t>=.55:
				pushes-=1
				if pushes>0:
					face=gap.normalized()
					_go("ready","ready",1.4)
				else:_rest(1.9 if phase==1 else 1.5,"open")
		"slam":      # 關門震地：冷光從腳下裂出去
			turn=2.0 if t<.5 else 0.0
			hot=smoothstep(.2,1.2,t)*(1-smoothstep(1.2,1.5,t))
			if not has_meta("mark"):
				set_meta("mark",true)
				crack.emit(spot+face*1.9,3.6,1.24)
			if t>=1.24 and not hit_done:
				hit_done=true
				remove_meta("mark")
				smash.emit(spot+face*1.9,3.2)
				E.struck.emit("warden",spot)
			if t>=2.1:_rest(1.6)
		"stun":
			stun=maxf(0,4.0-t)
			turn=0
			if t>=4.0:
				phase=mini(3,phase+1)
				lamps=[LAMP,LAMP]
				E.boss_phase.emit(phase)
				_go("rise","rise",1.3)
				t=.7
		"down":turn=0
	if turn>0:seen=seen.slerp(face,1-exp(-dt*turn)).normalized() if seen.dot(face)>-.99 else face
	look.hot=hot
	look.flash(flash*.28)
	look.fade=1.0 if alive else 1.0-smoothstep(9.0,10.5,t)
	look.shown=0.0 if alive else 1.0
	gild=maxf(.35 if gild>0 else 0.0,gild-dt*.35)
	look.gild=gild
	look.alive=1.0 if alive else maxf(0,1-t*2)
	look.snuff=Vector2(lamps[0],lamps[1]) if alive else Vector2.ZERO
	look.place(spot,seen,dt)
	position=look.position
	look.position=Vector2.ZERO

func _rest(s:float,clip:="idle") -> void:
	rest=s
	_go("idle",clip)
