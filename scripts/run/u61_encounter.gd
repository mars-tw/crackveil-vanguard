extends RefCounted
const BOOK:={
	1:["r9_m06_scorpion","潛砂蠍",4.4,3.3,1.10,3.5,.20],
	2:["r9_m02_crab","藏金寶箱蟹",2.3,0.,.83,2.1,.10],
	3:["r11_m06","借命司祭",6.2,4.6,1.30,4.8,.19],
	4:["r4_m04_crystal","裂晶蟹",4.3,3.3,1.02,3.2,.46],
	5:["r4_m05_sunken","逆潮夜梟",6.0,4.8,1.14,3.8,.16],
	6:["r11_m16","爆爐椒",2.1,0.,1.16,3.4,.21],
	7:["r4_m07_skyisle","引雷飛羽",6.1,4.9,1.02,3.7,.16],
	8:["r4_m08_astro","換星衛",3.8,2.7,1.10,3.2,.16],
	9:["r4_m09_mirror","鏡霜鴉",6.2,4.3,1.18,3.7,.16],
	10:["r11_m27","縛魂笛手",6.6,4.9,1.32,4.4,.19]
}
const HEAT:=Color(1.,.33,.12)
const AQUA:=Color(.13,.79,1.)
const LINK:=Color(.93,.27,.86)
var stage:=0
var delay:=1.
var start:=Vector2.ZERO
var aim:=Vector2.ZERO
var marks:=PackedVector2Array()
var warnings:Array[Dictionary]=[]
var partner:Node2D
var shell:Sprite2D
var coin:Dictionary={}
var flee:=0.
var dig:=0.
var index:=0
var hit:=false

func setup(f:Node2D,n:int) -> void:
	stage=n
	var info:Array=BOOK[n]
	f.data.name=info[1]
	f.data.reach=info[2]
	f.data.tell=info[4]
	f.data.rest=info[5]
	for key in ["ram","leap","far","block"]:f.data.erase(key)
	if info[3]>0.:f.data.far=info[3]
	f.data.scale=float(f.data.get("scale",1.))*1.1
	f.look.gild=.22
	if stage==2:
		shell=Sprite2D.new()
		shell.texture=preload("res://art/rooms/court/chest.webp")
		shell.self_modulate=Color(4.3,4.,3.45)
		f.look.add_child(shell)
		f.look.gild=.66

func fit_shell(f:Node2D) -> void:
	if shell.get_index()<f.look.body.get_index():f.look.move_child(shell,-1)
	var size:float=absf(f.look.body.scale.y)
	shell.position=f.look.point("lamp")+Vector2(0,-19)*size
	shell.scale=Vector2(signf(f.look.body.scale.x),1.)*size*.85
	shell.modulate.a=f.look.fade*f.look.body.modulate.a

func opacity() -> float:
	return 1.-.82*dig

func cancel() -> void:
	partner=null
	marks.clear()
	for marker in warnings:marker.life=minf(marker.life,marker.t+.06)
	warnings.clear()
	flee=0.
	dig=0.
	coin={}

func _eligible(other:Variant,f:Node2D) -> bool:
	return is_instance_valid(other) and other!=f and other.alive and not other.is_queued_for_deletion() and other.get_meta("r24_rank","")=="normal" and not other.has_meta("r24_echo") and not other.has_meta("keeper26") and not other.has_meta("r26_combat")

func _partner(g:Node2D,f:Node2D) -> Node2D:
	var best:=INF
	var result:Node2D
	for q:Node2D in g.foes:
		if not _eligible(q,f) or q.spot.distance_squared_to(start)>36.:continue
		if f.room.map.nav._hit(start,q.spot-start,.05).x<1.:continue
		var score:float=q.hp/q.hp_max
		if stage==3 and score>=.98:continue
		if stage==8:
			if q.state not in ["idle","walk"] or q.spot.distance_squared_to(start)<2.25:continue
			score=q.spot.distance_squared_to(aim)
			if score>2.25:continue
		if stage==10:
			if q.spot.distance_squared_to(start)<4.:continue
			score=aim.distance_squared_to(Geometry2D.get_closest_point_to_segment(aim,start,q.spot))
		if score<best:
			best=score
			result=q
	return result

func _mark(g:Node2D,p:Vector2,r:float,col:Color,extra:=0.) -> void:
	marks.append(p)
	g.fx.pool(p,delay+float(BOOK[stage][6])+.12+extra,col,r)
	warnings.append(g.fx.items.back())

func warn(f:Node2D,duration:float) -> void:
	cancel()
	var g:Node2D=f.room.game
	delay=maxf(duration,.75)
	index=0
	hit=false
	start=f.spot
	aim=g.hero.spot
	match stage:
		1:
			aim=f.room.map.nav.slide(start,aim-start,f.radius)
			g.fx.puff(start,f.face,4,.95)
			g.fx.crack(aim,1.35,delay+.20)
			_mark(g,aim,1.35,HEAT)
		2:
			g.fx.pool(start,delay,Color(1.,.65,.08),1.)
		3,8,10:
			partner=_partner(g,f)
			if partner:
				var color:=Color(.24,1.,.42) if stage==3 else LINK
				g.fx.arc(start,partner.spot,color)
				if stage==10:
					var count:=ceili(start.distance_to(partner.spot)/.86)
					for j in count+1:
						_mark(g,start.lerp(partner.spot,float(j)/count),.85,color)
					return
				if stage==3:
					_mark(g,partner.spot,1.,color)
					return
				g.fx.pool(start,delay,LINK,.82)
				aim=partner.spot
			_mark(g,aim,1.44,LINK)
		4:
			for angle in [-.52,0.,.52]:
				var v:Vector2=f.face.rotated(angle)*4.6
				var tip:Vector2=start+v*f.room.map.nav._hit(start,v,.08).x
				for part in [.33,.67,1.]:_mark(g,start.lerp(tip,part),.88,HEAT)
		5:
			_mark(g,aim,2.25,AQUA)
			g.fx.arc(aim,start,AQUA)
		6:
			_mark(g,start,2.45,HEAT)
			g.fx.lick(start,1.4)
		7:
			var direction:Vector2=g.hero.facing.normalized() if g.hero.moving else f.face.orthogonal()
			for i in 3:
				_mark(g,aim+direction*i*1.5,1.05,Color(1.,.66,.14),i*.18)
		9:
			var side:Vector2=f.face.orthogonal()*1.12
			for p in [aim-side,aim+side]:_mark(g,p,1.41,AQUA)

func _damage(f:Node2D,g:Node2D,point:Vector2,radius:float) -> bool:
	var h:Node2D=g.hero
	if hit or h.dead() or h.safe() or h.spot.distance_squared_to(point)>radius*radius:return false
	if f.room.map.nav._hit(start,h.spot-start,.06).x<1.:return false
	hit=true
	var hp:float=h.hp
	var far:bool=f.data.has("far")
	h.hurt(f.data.power*g.growth.val("take.far" if far else "take.near",1.),start,weakref(f))
	if h.hp>=hp:return false
	g.effects.was_hurt(f,far)
	return not h.dead()

func _snatch(f:Node2D,g:Node2D) -> void:
	var best:=6.*6.
	for q:Dictionary in g.drops:
		if q.what!="gold" or q.has("pet") or q.z>1.3:continue
		var d:float=q.p.distance_squared_to(f.spot)
		if d>=best or f.room.map.nav._hit(f.spot,q.p-f.spot,.05).x<1.:continue
		best=d
		coin=q
	if coin.is_empty():
		_damage(f,g,start,2.35)
		return
	g.fx.arc(coin.p,f.spot,Color(1.,.68,.10))
	flee=2.5
	f._go("walk")
	f.rest=3.1
	_carry(f)

func _carry(f:Node2D) -> void:
	coin.p=f.spot
	coin.z=1.6
	coin.vz=0.
	coin.v=Vector2.ZERO
	coin.t=.04

func _release(f:Node2D,g:Node2D) -> void:
	match stage:
		1:
			g.fx.slam(aim,1.35)
			_damage(f,g,aim,1.35)
		2:_snatch(f,g)
		3:
			if _eligible(partner,f):
				var given:=minf(f.hp*.18,partner.hp_max-partner.hp)
				if given>0.:
					f.hp-=given
					partner.hp+=given
					g.fx.arc(f.spot,partner.spot,Color(.24,1.,.42))
					g.fx.mend(partner.spot)
			elif partner==null and marks[0]==aim:
				g.fx.ability_hit(aim,"shadow")
				_damage(f,g,aim,1.44)
		4:
			for p in marks:
				g.fx.burst(p,start.direction_to(p),"stone",3,1.2)
				if not hit:_damage(f,g,p,.88)
		5:
			g.fx.arc(aim,start,AQUA)
			g.fx.ability_hit(aim,"ice")
			if _damage(f,g,aim,2.25):
				g.hero.slide((start-g.hero.spot).limit_length(1.55))
		6:
			g.fx.lick(start,2.3)
			g.fx.slam(start,2.45)
			_damage(f,g,start,2.45)
			for q:Node2D in g.foes:
				if _eligible(q,f) and q.spot.distance_squared_to(start)<6. and f.room.map.nav._hit(start,q.spot-start,.05).x>=1.:
					q.hurt(f.data.power*2.,start,2)
			if f.alive:f.hurt(f.hp+1.,start,2)
		7:
			var p:=marks[index]
			g.fx.bolt(p)
			_damage(f,g,p,1.05)
		8:
			if _eligible(partner,f) and partner.state in ["idle","walk"] and partner.spot.distance_to(aim)<1.5 and f.room.map.nav.contains(aim,f.radius) and f.room.map.nav.contains(start,partner.radius):
				partner.spot=start
				f.spot=aim
				g.fx.arc(start,aim,LINK)
				g.fx.puff(start,f.face,3,1.1)
			g.fx.ability_hit(aim,"shadow")
			_damage(f,g,aim,1.44)
		9:
			for p in marks:
				g.fx.ability_hit(p,"ice")
				if _damage(f,g,p,1.41):g.hero.chill(.38,1.65*g.growth.val("slow.time",1.))
		10:
			if marks.size()==1:
				g.fx.ability_hit(aim,"shadow")
				_damage(f,g,aim,1.44)
			elif _eligible(partner,f):
				g.fx.arc(start,marks[-1],LINK)
				for p in marks:
					if _damage(f,g,p,.85):break

func step(f:Node2D,dt:float,awake:bool) -> bool:
	if dt<=0.:return true
	var g:Node2D=f.room.game
	if flee>0.:
		flee-=dt
		if not awake or f.stun>0. or flee<=0. or not is_instance_valid(coin.n) or coin.n.is_queued_for_deletion():
			cancel()
			return false
		f.face=g.hero.spot.direction_to(f.spot)
		var stride:float=4.35*f.shrine_speed*(1.-f.slow if f.slow_t>0 else 1.)*dt
		f.spot=f.room.map.nav.slide(f.spot,f.face*stride,f.radius)
		_carry(f)
		return true
	if f.state not in ["tell","strike"]:return false
	var severed:=stage==10 and marks.size()>1 and not _eligible(partner,f)
	if not awake or f.stun>0. or severed:
		cancel()
		f._go("idle")
		f.rest=.9
		return true
	if f.state=="tell":
		if stage==1:
			var u:float=f.t/delay
			dig=smoothstep(.19,.41,u)*(1.-smoothstep(.80,1.,u))
			if u>.4:
				f.spot=f.room.map.nav.slide(f.spot,(aim-f.spot).limit_length(dt*10.),f.radius)
				if index<floori((u-.4)*6):
					index+=1
					g.fx.puff(f.spot,f.face,2,.75)
		if f.t>=delay:
			index=0
			dig=0.
			f._go("strike")
		return true
	if index<(3 if stage==7 else 1) and f.t>=float(BOOK[stage][6])+index*.18:
		_release(f,g)
		index+=1
	if f.state=="strike" and f.t>=f.look.length("strike"):
		cancel()
		f._go("idle")
		f.rest=f.data.rest
	return true
