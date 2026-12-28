extends Node2D
## 只繪製真人物骨架；衣著、尾擺與武器取自目前角色。休息時仍播放 stand。
const LOOK=preload("res://scripts/actors/avatar.gd")
var actor:=LOOK.new()
var view:=SubViewport.new()
var sprite:=Sprite2D.new()
var facing:=Vector2.DOWN
var yaw:=0.0
var busy:=0.0
var impact:=0.0
var skill:=false
var combo:=0
var live:Node2D

func create(options:Dictionary,armed:bool) -> void:
	var shadow:=Sprite2D.new()
	shadow.texture=load("res://art/fx/glow.png")
	shadow.scale=Vector2(54,23)/shadow.texture.get_size()
	shadow.modulate=Color(.025,.013,.04,.96)
	add_child(shadow)
	live=options.get("live_look")
	if live:
		sprite.texture=live.view.get_texture()
		add_child(sprite)
		actor.free()
		view.free()
		return
	view.size=Vector2i(288,288)
	view.own_world_3d=true
	view.transparent_bg=true
	view.gui_disable_input=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.mesh_lod_threshold=0
	add_child(view)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=4.1
	view.add_child(cam)
	cam.look_at_from_position(Vector3(0,6.0,7.8),Vector3(0,.78,0))
	for q in [[Vector3(-3,5,5),Color("fff0c9"),1.82],[Vector3(3,4,-4),Color("a9dcff"),3.0]]:
		var sun:=DirectionalLight3D.new()
		sun.light_energy=q[2]
		sun.light_color=q[1]
		view.add_child(sun)
		sun.look_at_from_position(q[0],Vector3.ZERO)
	view.add_child(actor)
	actor.shared={"amb":PackedVector3Array([Vector3(.35,.35,.45),Vector3(.4,.35,.3),Vector3(.44,.48,.55),Vector3(.18,.16,.15),Vector3(.3,.29,.25),Vector3(.18,.24,.35)]),
		"pano_tex":load("res://art/rooms/village/pano.png"),"moon_on":0.0,"rim":2.25,"rim_col":Vector3(.58,.89,1.15),"amb_power":1.35}
	actor.base_path=options.get("body",LOOK.BASE)
	actor.build()
	var kit:Array=options.get("wear",[])
	if kit.is_empty():
		var classes:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
		kit=classes.vanguard.own.values()
		kit.append("w_base37" if armed else "w_t1_a")
	for id in kit:actor.equip(id)
	actor.play("stand",0.0)
	sprite.texture=view.get_texture()
	sprite.scale=Vector2.ONE*(4.1*32.1/view.size.y)
	sprite.position.y=-.78*.832*32.1
	add_child(sprite)

func strike(dir:Vector2,spin:bool) -> void:
	facing=dir.normalized()
	skill=spin
	busy=1.31 if spin else .83
	impact=.36 if spin else .14
	if live:return
	actor.play("skill" if spin else ("atk1" if combo%2==0 else "atk2"),.065,1.4 if spin else 1.6)
	combo+=1

func advance(dt:float,velocity:Vector2) -> bool:
	var hit:=false
	if busy>0:
		busy-=dt
		if impact>0:
			impact-=dt
			hit=impact<=0
	elif velocity.length()>1:
		facing=velocity.normalized()
		if live:live.play("run",clampf(velocity.length()/124.0,.7,1.36),.13)
		else:actor.play("run",.13,clampf(velocity.length()/124.0,.7,1.36))
	elif live:live.play("stand",1.0,.16)
	else:actor.play("stand",.16)
	if live:
		live.place(Vector2.ZERO,Vector2(facing.x,-facing.y),dt,false,velocity.length()/27.7)
		sprite.scale=Vector2.ONE*live.reach*24.0/float(live.view.size.x)
		sprite.position.y=-live.lift*24
		return hit
	yaw=lerp_angle(yaw,atan2(facing.x,facing.y),1-exp(-dt*(38.0 if busy>0 else 17.0)))
	actor.rotation.y=yaw
	actor.tick(dt)
	return hit
