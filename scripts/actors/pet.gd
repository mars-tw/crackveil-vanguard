extends Node2D
## 出門的那隻戰寵。不打人也不會被打；沒事跟在腳邊，地上有東西就去叼回來，隊長倒下就守著。
const SHEET:=preload("res://scripts/actors/sheet_view.gd")
var look:Node2D
var spot:=Vector2.ZERO
var face:=Vector2(1,0)
var room:Node2D
var quick:=5.6
var fetched:=0
var fly:=0.0
var goal:Dictionary={}
var cleared:=false
var cheer:=false

func setup(owner_room:Node2D,at:Vector2,folder:String,info:Dictionary) -> void:
	room=owner_room
	spot=at
	look=SHEET.new()
	add_child(look)
	look.open(folder,room,float(info.get("radius",.3)))
	fly=float(info.get("fly",0))
	look.lift=fly

func move(dt:float,to:Vector2,stop:float,arrival:="idle") -> void:
	var g:=to-spot
	if g.length()<=stop:
		if look.clip!=arrival:look.play(arrival)
		if arrival=="guard":
			face=Vector2.RIGHT
			look.lift=move_toward(look.lift,0.0,dt*3)
	elif dt>0:
		var v:=quick*clampf(g.length()/2.2,.45,1.7)
		if absf(g.x)>.15:face=g.normalized()
		spot=room.keep_inside(spot+g.normalized()*minf(g.length(),v*dt),.25)
		look.play("walk",clampf(v/quick,.6,1.5))
	look.place(spot,face,dt)

## 第四格嘴碰到東西才交給 _collect。若隊長先撿走了，不能再給一次。
func _fetch(dt:float) -> void:
	var clip:Dictionary=look.book.clips.fetch
	var phase:float=(look.t+dt)*float(clip.fps)
	look.lift=fly*clampf((absf(phase-3.0)-1.0)*.5,0,1)
	look.place(spot,face,dt)
	if look.frame_i>=int(clip.contact_frame) and not goal.is_empty():
		if is_instance_valid(goal.n) and not goal.n.is_queued_for_deletion():
			goal.pet=true
			goal.n.hide()
			fetched+=1
		goal={}

func tick(dt:float,hero:Node2D,drops:Array,calm:bool,clear_room:=false) -> void:
	z_index=1 if spot.y<hero.spot.y else 0
	if spot.distance_to(hero.spot)>11.0:
		spot=room.keep_inside(hero.spot-hero.facing,.25)
		goal={}
		look.play("idle")
		look.lift=fly
	if clear_room and not cleared:cheer=true
	cleared=clear_room
	if hero.dead():
		goal={}
		cheer=false
		var guard_at:Vector2=room.keep_inside(hero.spot+Vector2(-.75,-.25),.25)
		move(dt,guard_at,.12,"guard")
		return
	if look.clip=="guard":cheer=true
	if look.clip=="fetch" and look.t<look.length("fetch"):
		_fetch(dt)
		return
	look.lift=fly
	if cheer:
		look.play("happy")
		cheer=false
	if look.clip=="happy" and look.t<look.length("happy"):
		look.place(spot,face,dt)
		return
	var near:Variant=null
	if not calm:
		for q in drops:
			if q.t<.8 or q.has("pet") or q.p.distance_to(hero.spot)>7.0:continue
			if near==null or spot.distance_to(q.p)<spot.distance_to(near.p):near=q
	if near!=null:
		if spot.distance_to(near.p)<=.35:
			goal=near
			look.play("fetch")
			_fetch(dt)
		else:move(dt,near.p,.35)
		return
	var side:=-1.0 if hero.facing.x>=0 else 1.0
	move(dt,room.keep_inside(hero.spot+Vector2(side*1.05,-.35),.25),.45 if look.clip=="idle" else .2)
