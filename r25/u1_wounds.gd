extends RefCounted
const IMPACT:=preload("res://r25/u1_impact.gd")
const LIMIT:=4
var pool:Array[Dictionary]=[]

func clear() -> void:
	for cell in pool:
		cell.actor=null
		cell.frame.hide()

func _cell(host:Node2D) -> Dictionary:
	var frame:=Sprite2D.new()
	frame.texture=load("res://art/ui/hp_frame.png")
	frame.z_index=2
	host.add_child(frame)
	var cell:={"frame":frame,"actor":null}
	for key in ["trace","fill"]:
		var bar:=Sprite2D.new()
		bar.texture=load("res://art/ui/hp_fill.png")
		bar.centered=false
		bar.position=Vector2(-180,-12)
		bar.region_enabled=true
		frame.add_child(bar)
		cell[key]=bar
	pool.append(cell)
	return cell

func _marked(host:Node2D,actor:Node2D,old:float,job:String) -> void:
	var pick:Dictionary={}
	for cell in pool:
		if is_instance_valid(cell.actor) and cell.actor==actor:
			pick=cell
			break
		if not is_instance_valid(cell.actor):
			pick=cell
	if pick.is_empty():
		if pool.size()<LIMIT:pick=_cell(host)
		else:
			pick=pool[0]
			for cell in pool:
				if cell.age>pick.age:pick=cell
			if pick.age<.07:return
	var rest:=clampf(old/float(actor.hp_max),0.,1.)
	if is_instance_valid(pick.actor) and pick.actor==actor:rest=maxf(rest,pick.last)
	pick.actor=actor
	pick.last=rest
	pick.age=0.
	pick.wait={"vanguard":.15,"necromancer":.22,"storm":.095}[job]
	var pigment:Color=IMPACT.FEEL[job][6]
	pick.trace.modulate=Color(pigment.r*1.52,pigment.g*3.45,pigment.b*3.45)

func tick(host:Node2D,hero:Node2D,dt:float,zones:Array[Rect2]) -> void:
	if not is_instance_valid(hero):return
	for foe in hero.foes:
		if not is_instance_valid(foe) or not foe.alive or not foe.has_method("visible_to_player"):continue
		if foe.flash<=0.0 and not foe.has_meta("u1_vital"):continue
		var old:float=foe.get_meta("u1_vital",foe.hp_max)
		if old==foe.hp:continue
		foe.set_meta("u1_vital",foe.hp)
		if old>foe.hp and foe.flash>0:_marked(host,foe,old,hero.class_id)
	if pool.is_empty():return
	var cam:=host.get_viewport().get_camera_2d()
	if not cam:return
	var screen:=host.get_viewport_rect().size
	var size:=Vector2(69,9)/cam.zoom
	for cell in pool:
		cell.frame.hide()
		var f:Node2D=cell.actor if is_instance_valid(cell.actor) else null
		if not f:continue
		cell.age+=dt
		if not f.alive or cell.age>=1.18 or hero.dead():
			cell.actor=null
			continue
		var hp:=clampf(float(f.hp)/maxf(.01,f.hp_max),0.,1.)
		if cell.age>cell.wait:cell.last=move_toward(cell.last,hp,dt*2.8)
		var body:Sprite2D=f.look.body
		if not body.is_visible_in_tree() or f.state in ["tell","strike"]:continue
		var center:Vector2=f.position+body.position-Vector2(0,f.look.idle_px*absf(body.scale.y)+1.3*size.y)
		var p:Vector2=(center-cam.position)*cam.zoom+screen*.5
		if p.y<108 or p.x<42 or p.x>screen.x-42 or p.y>screen.y-108:continue
		if p.x<300 and p.y>screen.y-286 or p.x>screen.x-435 and p.y>screen.y-396:continue
		var bounds:=Rect2(center-size*.5,size).grow(2./cam.zoom.x)
		var blocked:=false
		for alert in host._ground_tells:
			if alert.t<alert.delay and alert.zone.intersects(bounds):
				blocked=true
				break
		for z in zones:
			if z.intersects(bounds):
				blocked=true
				break
		if blocked:continue
		zones.append(bounds)
		cell.fill.region_rect=Rect2(0,0,360*hp,24)
		cell.trace.region_rect=Rect2(0,0,360*maxf(hp,cell.last),24)
		cell.frame.position=center
		cell.frame.scale=size/Vector2(420,41)
		cell.frame.modulate.a=1.0-smoothstep(.86,1.18,cell.age)
		cell.frame.show()
