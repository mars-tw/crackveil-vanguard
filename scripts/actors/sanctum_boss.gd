extends "res://scripts/actors/boss.gd"
## 各首領沿用原生逐格動作，警示落點與命中位置共用同一組座標。
const SHAPES:={
	"heap":["heap_hound",1.54,1.28,.85,.46],
	"crab":["capital_crab",2.02,1.46,1.06,.56],
	"bearer":["bell_bearer",2.10,1.24,1.28,.63],
	"crow":["oil_crow",2.25,1.05,.98,.56],
	"puppet":["lamp_puppet",1.82,1.22,1.15,.67],
}
var style:String
var wind:float
var duration:float
var origin:Vector2
var marks:Array[Vector2]=[]
var reach:float
var impacts:=0

func setup(owner_room:Node2D,at:Vector2) -> void:
	var spec:Array=SHAPES[style]
	kind=style
	radius=spec[2]
	wind=spec[3]
	duration=spec[4]
	room=owner_room
	spot=at
	add_child(look)
	look.open("res://art/monsters/"+str(spec[0]),room,radius,VIEW.Framing.BOSS)
	look.size_k=spec[1]
	look.tone=1.23
	look.play("idle")
	tick(0.0,null)

func wake() -> void:
	_go("rise","tell",look.length("tell")/.95)
	E.boss_phase.emit(1)

func hurt(amount:float,from:Vector2,level:int) -> bool:
	var accepted:=super.hurt(amount,from,level)
	if accepted and not alive:look.play("death")
	return accepted

func _prepare(gap:Vector2) -> void:
	origin=spot
	face=gap.normalized()
	count+=1
	marks.clear()
	impacts=0
	var target:Vector2=room.keep_inside(spot+gap.limit_length(6.5),radius)
	match style:
		"heap":
			# 蓄力後沿直線撲向鎖定點，可引至柱子。
			marks.append(room.keep_inside(target+face*.7,radius))
			reach=1.95
		"crab":
			# 橫移側鉗，兩側有傷害，鉗心留安全縫。
			for side in [-1,1]:marks.append(room.keep_inside(target+face.orthogonal()*1.85*side,.6))
			reach=1.52
		"bearer":
			# 敲鐘震波由近至遠，第二階段多一擊。
			for i in range(2 if phase==1 else 3):marks.append(room.keep_inside(spot+face*(1.85+2.15*i),.7))
			reach=1.75
		"crow":
			# 從空中俯衝，越過隊長後回身。
			marks.append(target)
			reach=2.15
		"puppet":
			# 星槍封住斜向退路。
			marks.append(target)
			for i in range(3):
				marks.append(room.keep_inside(target+Vector2.from_angle(count*.73+TAU*i/3.0)*3.1,.5))
			reach=1.35
	_go("tell","tell",look.length("tell")/wind)
	E.tell.emit("oni",spot)
	for i in marks.size():crack.emit(marks[i],reach,_hit_time(i)+wind)

func _hit_time(i:int) -> float:
	return duration*(.72 if style in ["heap","crow"] else .32)+(.16*i if style=="bearer" else .0)

func _advance(hero:Node2D) -> void:
	var u:=clampf(t/duration,0,1)
	if style in ["heap","crow"]:
		spot=room.keep_inside(origin.lerp(marks[0],smoothstep(0,.74,u)),radius)
		if style=="heap":
			for name_ in ["col0","col1","col2","col3"]:
				if not room.parts.has(name_) or not room.parts[name_].visible:continue
				var foot:Array=room.meta.occ[name_].foot
				if spot.distance_to(Vector2(foot[0],foot[1]))<2.1:
					ram.emit(name_)
					_go("stun","hurt")
					return
	while impacts<marks.size() and t>=_hit_time(impacts):
		var p:=marks[impacts]
		smash.emit(p,reach)
		if style=="crab" and hero.spot.distance_to(p)<reach and not hero.safe():hero.slide(face*1.1)
		impacts+=1
	if t>=duration:_rest(1.45 if style!="crow" else 1.1)

func tick(dt:float,hero:Node2D) -> void:
	t+=dt
	rest-=dt
	flash=maxf(0,flash-dt*8)
	var gap:Vector2=hero.spot-spot if hero else Vector2.DOWN
	match state:
		"rise","roar":
			if t>=.95:_rest(.4)
		"idle","walk":
			if hero and not hero.dead():
				face=gap.normalized()
				if rest<=0 and gap.length()<6.55:_prepare(gap)
				elif gap.length()>3.0 or style in ["crab","puppet","crow"]:
					if state!="walk":_go("walk","walk")
					var side:=1.0 if count%2==0 else -1.0
					var v:=face*2.65
					if gap.length()<5.3:v=face.orthogonal()*side*2.3 if style=="crab" else -face*1.6 if style=="puppet" else face.rotated(side*1.35)*3.2 if style=="crow" else face*1.75
					spot=room.keep_inside(spot+v*dt,radius)
				elif state!="idle":_go("idle","idle")
		"tell":
			if t>=wind:_go("charge","strike",look.length("strike")/duration)
		"charge":_advance(hero)
		"stun":
			if t>=2.0:_rest(.5)
	look.hot=smoothstep(0,wind,t) if state=="tell" else .0
	look.lift=(.85+.24*sin(t*3.8) if state!="charge" else 1.25*(1.0-smoothstep(.0,.7,t/duration))) if style=="crow" and alive else .0
	look.flash(flash*.28)
	look.fade=1.0 if alive else 1.0-smoothstep(9.0,10.5,t)
	look.shown=0.0 if alive else 1.0
	gild=maxf(.35 if gild>0 else 0.0,gild-dt*.35)
	look.gild=gild
	look.alive=1.0 if alive else maxf(0,1-t*2)
	look.place(spot,face,dt)
	position=look.position
	look.position=Vector2.ZERO
