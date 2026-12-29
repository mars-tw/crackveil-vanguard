extends RefCounted
const HOLD:=2.5
var until:=-1.0
var _lights:Array[Sprite2D]=[]
var _trail:Node2D

static func cache_id(w:Node2D) -> int:
	return int(w.route.under)+6

static func den_id(w:Node2D) -> int:
	return int(w.route.under)+4

static func can_light(w:Node2D) -> bool:
	var den:=den_id(w)
	return not w.done.has(den) and not w.pending.has(den)

static func has_light(w:Node2D) -> bool:
	return w.done.has(cache_id(w))

func ignite(field:Node2D,k:int) -> void:
	var w:Node2D=field.map
	if k!=den_id(w) or not w.below() or not has_light(w):return
	until=field.clock+HOLD
	var at:Vector2=w.point(w.route.nodes[k])
	field.game.fx.reveal_pillar(at,Color(.15,.64,.77),1.46,HOLD)
	field.game.fx.ring(at,4.8)

func hold_guard(field:Node2D,foe:Node2D) -> void:
	var left:float=until-field.clock
	if left<=0.0 or int(foe.get_meta("point23",-1))!=den_id(field.map):return
	foe.stun=maxf(foe.stun,left)
	foe.rest=maxf(foe.rest,left)
	foe.chill(.85,left)
	field.game.fx.reveal_pillar(foe.spot,Color(.16,.65,.82),.52,minf(.72,left))

func on_guard_duty(w:Node2D) -> bool:
	return w.below() and w.pending.has(den_id(w))

func at_goal(field:Node2D) -> bool:
	var w:Node2D=field.map
	if not w.below():return false
	if on_guard_duty(w):
		var at:Vector2=field.locks26.nav_goal
		return at.is_finite() and w.player.distance_squared_to(at)<36.
	if w.here!=field.locks26.nav_node:return false
	if w.here==den_id(w):return field.residents.trap(field)==w.here
	return w.action_hint() in ["打開寶箱","穿過光門回地面"]

func hide_path() -> void:
	if is_instance_valid(_trail):_trail.hide()

func illuminate(field:Node2D,target:Vector2) -> void:
	var w:Node2D=field.map
	if not w.below() or not target.is_finite() or not has_light(w) or not can_light(w) \
			or field.locks26.nav_node!=den_id(w) or field.game.ui.page!="" or field.game.trail.expanded:
		hide_path()
		return
	var p:Vector2=field.game.hero.spot
	var delta:=target-p
	var reach:=minf(delta.length()-.4,6.8)
	if reach<2.4:
		hide_path()
		return
	var axis:=delta.normalized()
	if w.nav._hit(p,axis*reach,field.game.hero.radius).x<1.:
		hide_path()
		return
	if not is_instance_valid(_trail):
		_trail=Node2D.new()
		_trail.name="LampRoute"
		w.ground.add_child(_trail)
		_lights.clear()
		for i in 3:
			var sprite:=Sprite2D.new()
			sprite.texture=field.FLAME
			sprite.hframes=8
			sprite.vframes=6
			sprite.material=field.add_mat
			_trail.add_child(sprite)
			_lights.append(sprite)
	_trail.show()
	var strength:=clampf(field.game.fx.vfx_bright,.3,1.)
	for i in _lights.size():
		var particle:=_lights[i]
		var t:float=fposmod(field.clock*.72+i/3.,1.)
		var pulse:=sin(t*PI)
		particle.frame=(int(field.clock*24.)+i*13)%48
		particle.position=w.to_px(p+axis*lerpf(1.35,reach,t),.24+pulse*.16)
		particle.scale=Vector2.ONE*(.18+.05*pulse)
		particle.modulate=Color(.18,1.25,2.8,pulse*strength)

func progress(w:Node2D) -> String:
	var den:=den_id(w)
	if w.done.has(den+1):return "寶箱已開　從光門離開"
	if w.done.has(den):return "巢穴已清　去開金箱"
	if w.pending.has(den):return "陷阱已開　清掉守衛"
	if has_light(w):return "鎮魂燈已亮　定住敵人"
	return "岔路有燈　也能直闖"
