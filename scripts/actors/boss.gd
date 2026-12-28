extends Node2D
## 蒼月石鬼的規則。三個階段：砸地、橫掃；撞柱；砸地連兩下、胸口裂開。每招至少 0.8 秒預備，第一次砸地 1.2 秒。
signal crack(at:Vector2,size:float,delay:float)
signal smash(at:Vector2,size:float)
signal stomp(at:Vector2)
signal ram(n:String)
const VIEW:=preload("res://scripts/actors/sheet_view.gd")
const HP:=2400.0
var room:Node2D
var look:=VIEW.new()
var spot:=Vector2.ZERO
var radius:=1.45
var data:={"stuff":"stone"}
var kind:="oni"
var hp:=HP
var hp_max:=HP
var alive:=true
var face:=Vector2(0,-1)
var state:="wait"
var t:=0.0
var rest:=1.6
var phase:=1
var first:=true
var again:=false
var aim_at:=Vector2.ZERO
var dash:=Vector2.ZERO
var flash:=0.0
var count:=0
var hit_done:=false
var stun:=0.0
var gild:=0.0      # 掉寶的金光
var slow_t:=0.0
var push:=Vector2.ZERO
var seen:=Vector2(0,-1)      # 身體現在朝哪；出手時不轉

func setup(owner_room:Node2D,at:Vector2) -> void:
	room=owner_room
	spot=at
	add_child(look)
	look.open("res://art/monsters/moon_oni",room,radius,VIEW.Framing.BOSS)
	look.tone=1.25
	look.play("rise",.0001)
	tick(0.0,null)

func wake() -> void:
	state="rise"
	t=0
	look.play("rise",1.0,0)
	E.boss_phase.emit(1)

func hurt(amount:float,_from:Vector2,_level:int) -> bool:
	if not alive or state in ["wait","rise"]:return false
	if phase==3 or state=="stun":amount*=1.6 if state=="stun" else 1.35
	hp-=amount
	flash=1.0
	if hp<=0:
		alive=false
		state="down"
		t=0
		look.play("down")
		E.boss_down.emit(spot)
	elif hp<hp_max*(.65 if phase==1 else .30) and phase<3:
		phase+=1
		E.boss_phase.emit(phase)
		_go("roar","hurt")
	return true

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
	var turn:=3.0
	var gap:Vector2=hero.spot-spot if hero else Vector2.DOWN
	match state:
		"rise":
			if t>=2.9:_go("idle","idle")
		"idle","walk":
			face=gap.normalized()
			if hero and hero.dead():
				if state!="idle":_go("idle","idle")
			elif rest<=0 and gap.length()<4.2+(3.0 if phase>1 else 0.0):_choose(gap)
			elif gap.length()>2.7:
				if state!="walk":_go("walk","walk")
				# 一步一頓：抬腳時往前移，落地那一刻震地
				var beat:=fmod(t,1.0)
				spot=room.keep_inside(spot+face*(3.6 if beat>.22 and beat<.74 else .25)*dt,radius)
				if beat>=.74 and beat-dt<.74:stomp.emit(spot+face*.8)
			elif state!="idle":_go("idle","idle")
		"slam":
			var pace:=1.0 if first else 1.22
			var hit:=1.24/pace
			turn=2.2 if t<.5 else 0.0
			hot=smoothstep(.1,hit,t)*(1-smoothstep(hit,hit+.3,t))
			if not has_meta("mark"):
				set_meta("mark",true)
				crack.emit(spot+face*1.9,3.5 if phase<3 else 4.0,hit)
			if t>=hit and not hit_done:
				hit_done=true
				remove_meta("mark")
				smash.emit(spot+face*1.9,3.1 if phase<3 else 3.6)
				E.struck.emit("oni",spot)
			if t>=(hit+.45 if phase==3 and not again else 2.2/pace):
				first=false
				if phase==3 and not again:
					again=true
					face=gap.normalized()
					_go("slam","slam",1.22)
					E.tell.emit("oni",spot)
				else:
					again=false
					_rest(1.5)
		"sweep":
			turn=2.0 if t<.5 else 0.0
			hot=smoothstep(.1,1.0,t)*(1-smoothstep(1.0,1.3,t))
			if t>=1.03 and not hit_done:
				hit_done=true
				E.struck.emit("oni",spot)
				if gap.length()<4.1 and gap.normalized().dot(face)>-.15:hero.hurt(18,spot)
			if t>=2.0:_rest(1.3)
		"ready":
			turn=4.0 if t<.6 else 0.0
			hot=smoothstep(0,.9,t)
			if t<.6:face=gap.normalized()
			if t>=.95:
				dash=face
				_go("charge","charge",1.3)
		"charge":
			turn=0
			hot=.6
			var was:=spot
			spot+=dash*8.2*dt
			if not hit_done and gap.length()<2.1 and hero:
				hit_done=true
				hero.hurt(24,spot)
				hero.slide(dash.orthogonal()*signf(dash.cross(gap)+.01)*1.0)
			for n in ["col0","col1","col2","col3"]:
				if not room.parts.has(n) or not room.parts[n].visible:continue
				var o:Array=room.meta.occ[n].foot
				if spot.distance_to(Vector2(o[0],o[1]))<2.1:
					ram.emit(n)
					spot=was
					stun=2.0
					_go("stun","stun")
					return tick(0.0,hero)
			var inside:Vector2=room.keep_inside(spot,radius)
			if inside.distance_to(spot)>.02 or t>1.5:
				spot=inside
				_rest(1.4)
		"stun":
			stun=maxf(0,2.0-t)
			turn=0
			if t>=2.0:_rest(.9)
		"roar":
			hot=1.0-smoothstep(.3,.9,t)
			if t>=.9:_rest(.5)
		"down":turn=0
	if turn>0:seen=seen.slerp(face,1-exp(-dt*turn)).normalized() if seen.dot(face)>-.99 else face
	look.hot=hot
	look.flash(flash*.28)      # 牠佔畫面大，閃滿會整片白
	look.fade=1.0 if alive else 1.0-smoothstep(9.0,10.5,t)
	look.shown=0.0 if alive else 1.0
	gild=maxf(.35 if gild>0 else 0.0,gild-dt*.35)
	look.gild=gild
	look.alive=1.0 if alive else maxf(0,1-t*2)
	look.place(spot,seen,dt)
	position=look.position
	look.position=Vector2.ZERO

func _rest(s:float) -> void:
	rest=s*(1.0 if phase<3 else .75)
	_go("idle","idle")

func _choose(gap:Vector2) -> void:
	count+=1
	E.tell.emit("oni",spot)
	if phase>1 and (gap.length()>4.0 or count%3==0):_go("ready","ready")
	elif count%2==1 or first:_go("slam","slam",1.0 if first else 1.22)
	else:_go("sweep","sweep")

