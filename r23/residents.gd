extends RefCounted
const STAGE_RADIUS := 45.0
const DRAW_RADIUS := 32.0
const SLEEP_RADIUS := 40.0
const ALERT_RADIUS := 7.6
const DISENGAGE := 15.5
const TRAP_REACH := 3.2
const STAND := ["pack", "mini"]
var _next_scan := 0.
var _last_scan := Vector2.INF
var _last_position := Vector2.INF
var _next_stage := 0.
var _wake_clock := 0.
var _last_count := -1
var _empty_here := false

func stage(room:Node2D,p:Vector2) -> void:
	var g:Node2D=room.game
	if g.mode!="room" or g.trail.restoring or g.hero.dead() or g.won:return
	if p.distance_squared_to(_last_position)<2.25 and g.clock<_next_stage:return
	_next_stage=g.clock+1.
	_last_position=p
	var w:Node2D=room.map
	var below:bool=p.x>w.route.depth_x
	for n:Dictionary in w.route.nodes:
		if n.kind not in STAND or n.get("below",false)!=below:continue
		var k:=int(n.id)
		if w.done.has(k) or w.pending.has(k):continue
		if w.point(n).distance_squared_to(p)<=STAGE_RADIUS*STAGE_RADIUS:
			w._issue(k)

func placed(room:Node2D,f:Node2D) -> void:
	if not f.has_meta("point23"):return
	var k:=int(f.get_meta("point23"))
	if room.map.route.nodes[k].kind not in STAND:return
	f.set_meta("resident63",true)
	f.set_meta("awake",false)
	f.set_meta("wait",room.game.clock)
	f.may=false

func _on_floor(point:Vector2,below:bool,depth:float) -> bool:
	return (point.x>depth)==below

func admit(room:Node2D) -> void:
	var g:Node2D=room.game
	var w:Node2D=room.map
	var p:Vector2=g.hero.spot
	if _empty_here and _last_count==g.coming.size() and p.distance_squared_to(_last_scan)<1. and g.clock<_next_scan:return
	_last_scan=p
	_last_count=g.coming.size()
	_next_scan=g.clock+.12
	var best:=INF
	var pick:=-1
	var below:bool=p.x>w.route.depth_x
	var depth:=float(w.route.depth_x)
	var urgent:=false
	for i in g.coming.size():
		var q:Array=g.coming[i]
		if not _on_floor(q[1],below,depth):continue
		if float(q[3])>g.clock:
			_next_scan=minf(_next_scan,float(q[3]))
			continue
		var distance:=p.distance_squared_to(q[1])
		if distance>DRAW_RADIUS*DRAW_RADIUS:continue
		var k:=int(q[4]) if q.size()>4 else -1
		var trigger:bool=k>=0 and w.route.nodes[k].kind not in STAND
		if trigger and not urgent:
			urgent=true
			best=INF
		if trigger==urgent and distance<best:
			best=distance
			pick=i
	_empty_here=pick<0
	if pick<0:return
	g._spawn(g.coming.pop_at(pick))

func update(room:Node2D,dt:float) -> void:
	var g:Node2D=room.game
	var p:Vector2=g.hero.spot
	stage(room,p)
	_wake_clock-=dt
	if _wake_clock>0.:return
	_wake_clock=.075
	var chasing:=0
	var street:int=g.packs24.STREET_CAP
	var plaza:int=g.packs24.CAP
	var sleepers:=[]
	for f in g.foes:
		if f==g.boss or not f.alive:continue
		var dist:float=p.distance_squared_to(f.spot)
		if f.has_meta("resident63"):
			if dist>DISENGAGE*DISENGAGE and f.state in ["idle","walk"]:
				f.set_meta("awake",false)
				f.may=false
			if not f.get_meta("awake",false):
				if dist<=ALERT_RADIUS*ALERT_RADIUS or (f.hp<f.hp_max and dist<=DISENGAGE*DISENGAGE):
					f.near_sq=dist
					sleepers.append(f)
				continue
		if dist<=DISENGAGE*DISENGAGE:chasing+=1
	if sleepers.is_empty():return
	sleepers.sort_custom(func(a,b):return a.near_sq<b.near_sq)
	var engaged:=false
	for f:Node2D in sleepers:
		var n:Dictionary=room.map.route.nodes[int(f.get_meta("point23"))]
		if chasing>=(plaza if n.has("slots") else street):continue
		if room.map.nav._hit(f.spot,p-f.spot,.05).x<1.:continue
		f.set_meta("awake",true)
		f.rest=maxf(f.rest,.28)
		chasing+=1
		engaged=true
	if engaged:
		room.on_alert63()

func local_count(room:Node2D) -> int:
	var p:Vector2=room.game.hero.spot
	var count:=0
	for f in room.game.foes:
		if not f.alive or (f.has_meta("guard63") and not f.get_meta("awake",false)):continue
		var d:float=f.spot.distance_squared_to(p)
		if d>=1225.:continue
		if f.get_meta("awake",true) or (d<=ALERT_RADIUS*ALERT_RADIUS and room.map.nav._hit(p,f.spot-p,.05).x>=1.):
			count+=1
	for q in room.game.coming:
		if q.size()>5 and q[5] is Dictionary and q[5].has("guard63"):continue
		var k:=int(q[4]) if q.size()>4 else -1
		var stand:bool=k>=0 and room.map.route.nodes[k].kind in STAND
		var d:=p.distance_squared_to(q[1])
		if d<1225. and (not stand or (d<=ALERT_RADIUS*ALERT_RADIUS and room.map.nav._hit(p,q[1]-p,.05).x>=1.)):count+=1
	return count

func trap(room:Node2D) -> int:
	var w:Node2D=room.map
	var k:=int(w.here)
	if k<0 or w.in_village or w.done.has(k) or w.pending.has(k):return -1
	var n:Dictionary=w.route.nodes[k]
	if n.kind!="elite":return -1
	var p:Vector2=room.game.hero.spot
	var delta:Vector2=w.point(n)-p
	if delta.length_squared()>TRAP_REACH*TRAP_REACH or w.nav._hit(p,delta,.05).x<1.:return -1
	return k

func trap_group(room:Node2D,n:Dictionary) -> Array:
	var taken:=PackedVector2Array()
	var center:Vector2=room.map.point(n)
	var group:Array=n.group
	for ring in [2.6,4.25,5.9,7.55,9.2,10.85]:
		var slots:=floori(TAU*float(ring)/1.58)
		for i in slots:
			var at:Vector2=center+Vector2.from_angle(i*TAU/slots+ring*.37)*ring
			if at.distance_squared_to(room.game.hero.spot)<2.25*2.25 or not room.map._slot_free(at,taken):continue
			if room.map.nav._hit(center,at-center,.05).x<1.:continue
			taken.append(at)
			if taken.size()>=group.size():break
		if taken.size()>=group.size():break
	if taken.size()<group.size():return []
	for i in group.size():
		var at:=taken[i]
		group[i].at=[at.x,at.y]
	return group
