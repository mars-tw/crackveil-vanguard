extends RefCounted
## 回城讀秒屬於本次施法，不能存下半次施法。回程座標則跟同一筆戰況一起落盤。
const GATE:="res://r13/art/d04_open.webp"
const SECONDS:=3.0
var left:=0.0
var _gate:Node2D
var _flame:Sprite2D
var _light:Sprite2D
var _game:WeakRef
var _arrival:=0.0

func available(g:Node2D) -> bool:
	return g.trail.active and is_instance_valid(g.trail.field) and g.mode in ["room","boss"] \
		and not (g.daily_mode or g.trail.expanded or g.ad_on or g.next.is_valid() or g.hero.dead() or g.won)

func _show(g:Node2D) -> void:
	var r:Node2D=g.room
	var height:float=r.metre(g.hero.spot)*3.2
	_gate=Node2D.new()
	_gate.name="TownPortal"
	r.stage.add_child(_gate)
	var arch:=Sprite2D.new()
	arch.texture=load(GATE)
	arch.scale=Vector2.ONE*height/arch.texture.get_height()
	arch.position.y=-height*.45
	_gate.add_child(arch)
	_light=Sprite2D.new()
	_light.texture=r.GLOW
	_light.material=r.add_mat
	_light.scale=Vector2(1.45,1.75)*height/_light.texture.get_size()
	_light.position=arch.position
	_gate.add_child(_light)
	_flame=Sprite2D.new()
	_flame.texture=r.FLAME
	_flame.hframes=8
	_flame.vframes=6
	_flame.position.y=-height*.39
	_flame.scale=Vector2.ONE*height*.84/232.
	_flame.material=r.add_mat
	_flame.modulate=Color(.16,.83,3.5,.86)
	_gate.add_child(_flame)
	_paint(g)

func _paint(g:Node2D) -> void:
	var at:Vector2=g.hero.spot
	if _arrival<=0 or _gate.position==Vector2.ZERO:
		_gate.position=g.room.to_px(at+Vector2(0,.52))
	_flame.frame=int(g.clock*24.)%48
	_light.modulate=Color(.09,.49,1.28,.72+.16*sin(g.clock*7.))
	_gate.modulate.a=_arrival if _arrival>0 else .36+.64*(1.-left/SECONDS)

func clear() -> void:
	if E.hero_hurt.is_connected(_interrupted):E.hero_hurt.disconnect(_interrupted)
	_game=null
	left=0
	_arrival=0
	if is_instance_valid(_gate):
		_gate.hide()
		_gate.queue_free()
	_gate=null

func _interrupted(_at:Vector2) -> void:
	var g:Node2D=_game.get_ref() if _game else null
	clear()
	if is_instance_valid(g) and not g.hero.dead():g.fervor.message("被擊中，回城中斷",1.6)

func press(g:Node2D) -> void:
	if not available(g) or g.ui.page!="" or g.fade_to<1:return
	if left>0:
		clear()
		g.fervor.message("已取消回城",1.2)
		return
	clear()
	left=SECONDS
	_game=weakref(g)
	E.hero_hurt.connect(_interrupted)
	_show(g)
	g.fervor.message("3 秒後回村，挨打會中斷",1.9)

func arrive(g:Node2D) -> void:
	clear()
	_arrival=1.
	_show(g)

func tick(g:Node2D,dt:float) -> void:
	if left<=0 and _arrival<=0:return
	if not available(g) or not is_instance_valid(_gate):
		clear()
		return
	if _arrival>0:
		_arrival=maxf(0.,_arrival-dt)
		if _arrival==0:clear()
		else:_paint(g)
		return
	if g.ui.page!="" or dt<=0:return
	left=maxf(0.,left-dt)
	if left>.00001:
		_paint(g)
		return
	clear()
	g.trail.home_from_fire(g,true)
