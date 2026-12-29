extends Node2D
const VIEW:=preload("res://scripts/actors/sheet_view.gd")
static var book:Dictionary={}
static var tell_k:=1.0      # 怪的預備動作拉長幾倍（裝備效果）
var room:Node2D
var kind:="hound"
var data:Dictionary
var spot:=Vector2.ZERO
var radius:=.4
var near_sq:=0.0
var spent_impact:=false  # 密集怪群的撞擊傳遞一次，避免連鎖反彈
var hp:=1.0
var hp_max:=1.0
var alive:=true
var gone:=0.0
var state:="idle"
var t:=0.0
var rest:=1.0
var push:=Vector2.ZERO
var flash:=0.0
var face:=Vector2.LEFT
var goal:=Vector2.ZERO
var may:=false              # 輪到我出手
var close_in:=false
var stun:=0.0
var scale_hp:=1.0
var slow:=0.0
var shrine_speed:=1.0
var dash:=Vector2.ZERO
var slow_t:=0.0
var _last:=0.0
var look:=VIEW.new()

const R11_AFFIX := preload("res://scripts/r11_affixes/elite_particles.gd")
var r11_fx: R11_AFFIX
var r11_peer: Node2D
var roster_patch: Callable
var tier_patch: Callable
var encounter61:RefCounted

func equip_affix(id: String, peer: Node2D = null) -> void:
	if not r11_fx:
		r11_fx = R11_AFFIX.new()
		add_child(r11_fx)
	r11_peer = peer
	look.body.self_modulate.a = 1.0
	if id.is_empty() or not r11_fx.configure(id):
		r11_fx.clear()
		r11_peer = null

func pulse_affix() -> void:
	if r11_fx:
		r11_fx.pulse()

func _r11_draw(dt: float) -> void:
	var height_px := float(look.book.tall) * float(look.book.ppm) * absf(look.body.scale.y)
	r11_fx.position = look.body.position
	var endpoint := Vector2.INF
	if is_instance_valid(r11_peer) and r11_peer.is_inside_tree():
		var peer_view = r11_peer.get("look")
		if is_instance_valid(peer_view) and peer_view.has_method("point") and r11_peer.get("alive") == true:
			var chest: Vector2 = peer_view.point("lamp") + peer_view.body.position
			endpoint = r11_fx.to_local(r11_peer.to_global(chest))
	var alpha := r11_fx.tick(dt, height_px, state == "tell", look.fade, endpoint)
	look.body.self_modulate.a = alpha if alive else 1.0

func setup(owner_room:Node2D,at:Vector2,which:String) -> void:
	if book.is_empty():book=JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json"))
	room=owner_room
	kind=which
	data=book[which]
	var local:Dictionary=data.get("rooms",{}).get(room.id,{})
	if not local.is_empty():data=data.merged(local,true)
	if roster_patch.is_valid():roster_patch.call(self)
	if tier_patch.is_valid():data=tier_patch.call(data)
	spot=at
	radius=data.radius
	hp=float(data.hp)*scale_hp
	hp_max=hp
	add_child(look)
	look.open(data.art,room,radius,VIEW.Framing.MOB)
	look.size_k=randf_range(.94,1.06)*float(data.get("scale",1.0))
	if data.has("tone"):look.tone=float(data.tone)
	t=randf()*3
	rest=randf_range(.6,1.8)
	face=Vector2.from_angle(randf()*TAU)
	if data.has("elite_affix"):equip_affix(str(data.elite_affix))
	tick(0.0,spot+face,false)

func chill(k:float,s:float) -> void:
	slow=maxf(slow if slow_t>0 else 0.0,k)
	slow_t=maxf(slow_t,s)

func hurt(amount:float,from:Vector2,level:int) -> bool:
	if not alive:return false
	var dir:=(from-spot).normalized()
	if data.get("block",false) and stun<=0 and state!="strike" and face.dot(dir)>.35 and level<2:
		E.blocked.emit(spot)
		if r11_fx and r11_fx.kind=="shield":pulse_affix()
		push=-dir*1.2
		flash=.4
		return false
	if data.has("back") and face.dot(dir)<-.2:amount*=float(data.back)      # 殼背後弱
	hp-=amount
	flash=1.0
	push=-dir*(2.2 if level<2 else 7.0)
	if hp<=0:
		alive=false
		push=-dir*(8.0 if level<2 else 13.0)
		_go("death")
		E.died.emit(spot,kind,data.stuff,from)
	elif kind=="hound" or (encounter61 and encounter61.flee>0.) or (level>1 and (encounter61 or kind not in ["heap","crab"])):
		_go("hurt")
		rest=maxf(rest,.7)
	return true

func _go(s:String) -> void:
	if encounter61:
		if s in ["hurt","death"]:encounter61.cancel()
		elif s=="strike":E.struck.emit(kind,spot)
	if kind.begins_with("r9_") and s in ["hurt","death"]:
		dash=Vector2.ZERO
		if has_meta("bite"):remove_meta("bite")
	state=s
	t=0

func visible_to_player(pad:Vector2) -> bool:
	var cam:=get_viewport().get_camera_2d()
	if not cam:return true
	var size:=get_viewport_rect().size
	var center:=position+look.body.position-Vector2(0,look.idle_px*absf(look.body.scale.y)*.5)
	var p:Vector2=(center-cam.position)*cam.zoom+size*.5
	if not Rect2(pad+Vector2(25,42),size-pad*2-Vector2(50,84)).has_point(p):return false
	if p.y<130 and absf(p.x-size.x*.5)<96:return false
	if p.x<pad.x+286 and p.y>size.y-286:return false
	if p.x>size.x-pad.x-428 and p.y>size.y-pad.y-412:return false
	return true

func tick(dt:float,target:Vector2,awake:bool) -> void:
	t+=dt
	rest-=dt
	stun=maxf(0,stun-dt)
	slow_t=maxf(0,slow_t-dt)
	var icy:=Color(.62,.84,1.25) if slow_t>0 else Color.WHITE
	look.body.modulate=Color(icy.r,icy.g,icy.b,look.body.modulate.a)
	flash=maxf(0,flash-dt*7)
	if push.length()>.05:
		spot=room.keep_inside(spot+push*dt,radius)
		push*=exp(-dt*9)
	var gap:=target-spot
	if alive:
		if encounter61 and encounter61.step(self,dt,awake):
			pass
		elif state in ["idle","walk"]:
			if awake and stun<=0:
				face=gap.normalized()
				var to:=goal-spot
				if gap.length()<=float(data.get("leap",data.reach)) and rest<=0 and may:
					_go("tell")
					E.tell.emit(kind,spot)
					if encounter61:encounter61.warn(self,data.tell*tell_k)
				elif to.length()>.18 and (close_in or gap.length()>data.reach*.8):
					state="walk"
					spot=room.keep_inside(spot+to.normalized()*data.speed*shrine_speed*(1.0-slow if slow_t>0 else 1.0)*dt,radius)
				else:state="idle"
			else:state="idle"
		elif state=="tell" and t>=data.tell*tell_k:
			_go("strike")
			if r11_fx and r11_fx.kind!="shield":pulse_affix()
			if data.has("ram"):dash=face*float(data.ram)
			if data.has("leap"):push=face*clampf(gap.length()-.7,.5,2.8)*9.0      # 撲到隊長面前剛好落地
			E.struck.emit(kind,spot)
			set_meta("bite",true)
		elif state=="strike" and dash!=Vector2.ZERO and t<.85:      # 直線衝，停不下來，撞到牆才停
			var to_:=spot+dash*dt
			spot=room.map.nav.slide(spot,to_-spot,radius) if room.plane.parallel else room.keep_inside(to_,radius)
			if spot.distance_to(to_)>.05:dash=Vector2.ZERO
		elif state=="strike" and t>=(.42 if kind=="hound" else .62):
			dash=Vector2.ZERO
			_go("idle")
			rest=data.rest+randf()*.8
		elif state=="hurt" and t>=.26:_go("idle")
	else:gone+=dt
	_draw_me()
	if r11_fx:_r11_draw(dt)

func _draw_me() -> void:
	var step_:=get_process_delta_time() if false else t-_last if t>=_last else t
	_last=t
	if look.clip!=state:look.play(state)
	if encounter61 and state=="tell":look.rate=look.length("tell")/encounter61.delay
	look.hot=.36+.64*smoothstep(0,1,t/float(data.tell)) if state=="tell" else 0.0
	look.fade=clampf(((1.05 if kind=="hound" else 1.7)-gone)*2.2,0,1) if not alive else 1.0
	if encounter61 and state=="tell":look.fade=encounter61.opacity()
	look.alive=1.0 if alive else 0.0
	look.flash(flash)
	if data.has("lift"):look.lift=float(data.lift)*(1.0-clampf(gone*3.0,0,1))
	look.place(spot,face,step_)
	position=look.position
	look.position=Vector2.ZERO
	if encounter61 and encounter61.shell:encounter61.fit_shell(self)
