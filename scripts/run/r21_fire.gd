extends RefCounted
## 每間一般房設一處補給點。營火的逐格動畫獨立於機關火盆，不參加點燈和熄燈判定。
const CAP:=3
const REACH:=2.45
const BEACON:="res://r13/art/beacon.webp"
var potions:=CAP
var spot:=Vector2.INF
var near_fire:=false
var ready_to_travel:=false
var saved_left:=0.0
var _room_id:=0
var _at_gate:=false
var _camp:Node2D
var _flame:Sprite2D
var _glow:Sprite2D
var _cooldown:=0.0
var portal:=preload("res://r23/portal.gd").new()

func saved(_g:Node2D) -> void:
	saved_left=1.35

func unlocked(g:Node2D) -> bool:
	return not g.intro.running and not g.intro.pending(g)

func _pick(g:Node2D,gate:bool) -> Vector2:
	var r:Node2D=g.room
	var entry:=Vector2(r.meta.enter[0],r.meta.enter[1])
	var door:Vector2=r.door_step()
	var center:=door if gate else entry.lerp(door,.48 if g.step_i==0 else .62)
	var best:=Vector2.ZERO
	var score:=INF
	# 地圖包含回程房，出口可能位於底部、左上或右側。優先找左邊空地，避開柱子與門檻。
	for x in [-2.1,-1.65,-2.65,1.9,2.4,-1.2,0.0]:
		for y in [-.8,.65,0.0,-1.7,1.7]:
			var p:Vector2=r.keep_inside(center+Vector2(x,y),.64)
			var d:=p.distance_to(door)
			var feet:Vector2=r.to_px(p)
			var door_px:Vector2=r.to_px(door)
			var v:=p.distance_to(center+Vector2(-2.1,-.8))
			if d<1.8 or p.distance_to(entry)<2.8:v+=30
			if r.blocked(p,.46):v+=10
			if gate:
				v+=absf(d-2.18)*3.0
				if feet.x>door_px.x-42:v+=4
			if r.meta.get("seal") is Array and p.distance_to(Vector2(r.meta.seal[0],r.meta.seal[1]))<1.45:v+=8
			for f:Vector2 in r.fires:
				if p.distance_to(f)<1.5:v+=5
			if v<score:
				score=v
				best=p
	return best

func _place(g:Node2D,gate:bool) -> void:
	if is_instance_valid(_camp):
		_camp.hide()
		_camp.queue_free()
	var r:Node2D=g.room
	_room_id=r.get_instance_id()
	_at_gate=gate
	spot=_pick(g,gate)
	near_fire=false
	ready_to_travel=false
	var m:float=r.metre(spot)
	_camp=Node2D.new()
	_camp.name="Campfire"
	_camp.position=r.to_px(spot)
	r.stage.add_child(_camp)
	_glow=Sprite2D.new()
	_glow.texture=r.GLOW
	_glow.material=r.add_mat
	_glow.scale=Vector2(3.7,2.2)*m/_glow.texture.get_width()
	_glow.modulate=Color(1,.46,.12,.57)
	_camp.add_child(_glow)
	var brazier:=Sprite2D.new()
	brazier.texture=load(BEACON)
	brazier.scale=Vector2.ONE*1.44*m/brazier.texture.get_height()
	brazier.position=Vector2(0,-m*.67)
	_camp.add_child(brazier)
	_flame=Sprite2D.new()
	_flame.texture=r.FLAME
	_flame.hframes=8
	_flame.vframes=6
	_flame.position=Vector2(0,-1.43*m)
	_flame.scale=Vector2.ONE*m*1.50/232.0
	_flame.material=r.add_mat
	_camp.add_child(_flame)

func _rest(g:Node2D) -> void:
	potions=CAP
	g.hero.hp=g.hero.hp_max
	g.fx.mend(g.hero.spot)
	E.ui.emit("card_pick")
	# 存在火旁可走的位置。門口的自動換房半徑是 1.25 公尺，不把重生點放在門檻。
	var place:Vector2=g.hero.spot
	if place.distance_to(g.room.door_step())<1.65:place=spot
	ready_to_travel=g.trail.checkpoint(g,g.step_i,place)
	if ready_to_travel:
		saved(g)
		g.fervor.message("營火補給　生命和藥水已補滿",1.65)
	else:
		g.fervor.message("已補滿，進度還沒存好",2.0)

func tick(g:Node2D,dt:float) -> void:
	portal.tick(g,dt)
	saved_left=maxf(0,saved_left-dt)
	_cooldown=maxf(0,_cooldown-dt)
	if g.journey.inside() or g.mode!="room" or g.daily_mode or not unlocked(g):
		spot=Vector2.INF
		near_fire=false
		ready_to_travel=false
		_room_id=0
		return
	if is_instance_valid(g.trail.field):
		var m:Node2D=g.room.map
		var nearest:int=m.nearest_camp(g.hero.spot)
		spot=m.point(m.route.nodes[nearest]) if nearest>=0 else Vector2.INF
		near_fire=m.near_camp>=0
		if not near_fire:ready_to_travel=false
		return
	var gate:bool=g.step_i==g.plan.rooms.size()-1 or g.energy.percent()>=100
	if _room_id!=g.room.get_instance_id() or gate!=_at_gate:_place(g,gate)
	_flame.frame=int(g.clock*24.0)%48
	_glow.modulate.a=.56+.09*sin(g.clock*9.0)
	var dist:float=g.hero.spot.distance_to(spot)
	_camp.modulate.a=clampf(.43+dist*.50,.43,1.0)
	if dist>REACH+.4:
		near_fire=false
		ready_to_travel=false
	if dt<=0 or g.ui.page!="" or g.hero.dead() or g.fade<.92 or g.fade_to<1 or g.won:return
	if dist<=REACH and not near_fire:
		near_fire=true
		_rest(g)

func press(g:Node2D,id:String) -> bool:
	if id=="r23_portal":
		if unlocked(g):portal.press(g)
		return true
	if id not in ["r21_drink","r21_camp","r21_spring"]:return false
	if not unlocked(g) or g.fade_to<1 or g.ad_on:return true
	if id=="r21_spring":
		if g.mode=="village" and g.ui.page=="home":
			potions=CAP
			g.hero.hp=g.hero.hp_max
			g.fx.mend(g.hero.spot)
			var ok:=true
			if g.keep.has("return21") and g.keep.return21.get("now") is Dictionary:
				g.keep.return21.now.bottles=CAP
				g.keep.return21.now.hp=g.hero.hp_max
				ok=g._save()
			g.ui.tip("res://art/hero/icons/jade_flask.png","噴泉已補滿生命和 3 瓶藥水" if ok else "已補滿，進度還沒存好",true)
			E.ui.emit("card_pick")
		return true
	if g.mode not in ["room","boss"] or g.hero.dead() or g.ui.page!="" or g.won:return true
	if id=="r21_camp":
		if is_instance_valid(g.trail.field):
			g.room.interact()
			return true
		if g.mode=="room" and near_fire and g.hero.spot.distance_to(spot)<=REACH+.4:
			if not ready_to_travel:_rest(g)
			if ready_to_travel:g.trail.home_from_fire(g)
		return true
	if _cooldown>0:
		g.fervor.message("藥水還要 %.1f 秒。"%(ceilf(_cooldown*10.0)*0.1),1.2)
		return true
	if potions<=0 or g.hero.hp>=g.hero.hp_max:
		g.fervor.message("到營火旁補藥水" if potions<=0 else "生命已滿",1.3)
		return true
	var before:float=g.hero.hp
	g.hero.hp=minf(g.hero.hp_max,before+g.hero.hp_max*.45)
	potions-=1
	_cooldown=.5
	g.fx.mend(g.hero.spot)
	g.fervor.message("生命＋%d　還有 %d 瓶藥水"%[ceili(g.hero.hp-before),potions],1.4)
	E.ui.emit("card_pick")
	g.trail.interrupt(g)
	return true
