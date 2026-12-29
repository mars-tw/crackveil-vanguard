extends CanvasLayer
signal route(key:String,npc:String)
const Roads=preload("res://r22/lanes.gd")
const Field=preload("res://r22/meadow.gd")
const Talk=preload("res://r22/dialog.gd")
const People="res://r14/data/village.json"
const ART="res://r22/art/"
const RANGE:=70.0
var nav:=Roads.new()
var hud:=preload("res://r22/panel.gd").new()
var hero:=preload("res://r22/captain.gd").new()
var chain:=preload("res://r22/chain.gd").new()
var story:=Talk.new()
var meadow:Node2D
var map:=Node2D.new()
var ground:=Sprite2D.new()
var row:=Node2D.new()
var lamp:=ShaderMaterial.new()
var moonlight:ShaderMaterial
var state:Dictionary
var purse:Dictionary
var options:Dictionary
var people:Dictionary={}
var tags:Dictionary={}
var commit:Callable
var clears:=0
var phase:=0
var phase_name:=""
var near:=""
var axis:=Vector2.ZERO
var walk:=PackedVector2Array()
var touch:=-9
var origin:=Vector2.ZERO
var target:=""
var stamp:=0.0
var dirty:=""
var leaving:=false
var dormant:=0.0
var ready_now:=false
var hint:=""
var current_task:Dictionary={}
var spring_used:=false
var cam_ratio:=.144

func enter(data:Dictionary,wallet:Dictionary,cleared:int,veteran:bool,store:Callable,settings:Dictionary) -> void:
	layer=16
	state=data
	purse=wallet
	options=settings
	commit=store
	story.host=self
	state.merge({"step":6 if veteran else 0,"hp":100.0,"max_hp":100.0,"kills":0,
		"armed":false,"blade":false,"field":false,"chain":{},"potions":3,"down":[],"pos":[],"spun":false})
	state.step=clampi(int(state.step),0,6)
	state.max_hp=maxf(1.0,float(state.max_hp))
	state.hp=clampf(float(state.hp),1,state.max_hp)
	state.potions=clampi(int(state.potions),0,3)
	state.kills=clampi(int(state.kills),0,5)
	var removed:Array=[]
	for id in state.down:
		if int(id) in range(5) and not removed.has(int(id)):removed.append(int(id))
	state.down=removed if removed.size()==state.kills else range(state.kills)
	if state.step==2 and state.kills==5:state.step=3
	chain.setup(state.chain,cleared)
	clears=cleared
	phase=2 if cleared>=6 else 1 if cleared>=3 else 0
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(People))
	phase_name="歸家宴" if clears>=10 else book.phases[phase].name
	for p in book.villagers:
		if p.after<=cleared or (state.step>=5 and p.id in ["traveler","collector"]):people[p.id]=p
	if state.step<5:
		people.erase("officer")
		people.elder=book.villagers.filter(func(p):return p.id=="collector")[0]
	add_child(map)
	map.add_child(ground)
	ground.centered=false
	lamp.shader=preload("res://r22/village_light.gdshader")
	lamp.set_shader_parameter("phase",float(phase))
	map.add_child(row)
	row.y_sort_enabled=true
	row.add_child(hero)
	hero.create(options,state.armed)
	add_child(hud)
	hud.z_index=12
	hud.setup(self)
	get_viewport().size_changed.connect(_layout)
	_layout()
	var pos:=Vector2(805,787) if state.step<5 else Vector2(907,568)
	if state.pos is Array and state.pos.size()==2:pos=Vector2(float(state.pos[0]),float(state.pos[1])).clamp(Vector2.ZERO,Roads.SIZE)
	scene(state.field and state.step in [2,3],pos)
	ready_now=true
	if state.step==0:hud.intro(0)
	else:hud.update(0.0)
	_animate(0)

func _layout() -> void:
	var size:=get_viewport().get_visible_rect().size
	var ratio:=size.x/size.y
	cam_ratio=.137 if ratio<1.6 else .144 if ratio<1.95 else .14
	var factor:=.72 if options.get("camera",1)==0 else 1.09 if options.get("camera",1)==2 else .82
	map.scale=Vector2.ONE*maxf(size.x/Roads.SIZE.x,size.y*cam_ratio*factor/45.0)
	hud.adjust(size,options.get("safe",Vector2.ZERO))
	camera()

func camera() -> void:
	var screen:=get_viewport().get_visible_rect().size
	var offset:=screen*Vector2(.5,.545)-hero.position*map.scale
	map.position=offset.clamp((screen-Roads.SIZE*map.scale).min(Vector2.ZERO),Vector2.ZERO)

func scene(outside:bool,pos:Vector2) -> void:
	halt()
	hud.tip_time=0
	near=""
	spring_used=false
	state.field=outside
	if is_instance_valid(meadow):
		row.remove_child(meadow)
		meadow.queue_free()
		meadow=null
	for child in row.get_children():
		if child!=hero:
			row.remove_child(child)
			child.queue_free()
	tags.clear()
	var village_art:String=["winter.png","haven.webp","lantern.png"][phase]
	var scene_file:=ART+("meadow.webp" if outside else village_art)
	if OS.is_debug_build() and not ResourceLoader.exists(scene_file):
		ground.texture=ImageTexture.create_from_image(Image.load_from_file(scene_file))
	else:ground.texture=load(scene_file)
	ground.scale=Roads.SIZE/ground.texture.get_size()
	if outside and moonlight==null:
		moonlight=ShaderMaterial.new()
		moonlight.shader=load("res://r22/meadow_light.gdshader")
		moonlight.set_shader_parameter("clouds",load("res://art/fx/clouds.webp"))
	ground.material=moonlight if outside else lamp
	nav.open(outside)
	hero.position=Vector2(nav.snap(pos))*Roads.CELL
	if outside:
		meadow=Field.new()
		row.add_child(meadow)
		meadow.y_sort_enabled=true
		meadow.setup(self)
		_station("home",Field.HOME)
	else:
		for id in people:_station(id,Roads.FEET[id])
		for id in ["spring","portal","board","gate"]:_station(id,Roads.FEET[id])
	refresh()
	camera()
	_focus()

func _station(id:String,at:Vector2) -> void:
	var pivot:=Node2D.new()
	pivot.position=at
	row.add_child(pivot)
	var idle:Sprite2D
	if id in people:
		var shade:=Sprite2D.new()
		shade.texture=load("res://art/fx/glow.png")
		shade.modulate=Color(.03,.01,.06,.91)
		shade.scale=Vector2(54,22)/shade.texture.get_size()
		pivot.add_child(shade)
		idle=Sprite2D.new()
		idle.texture=load(people[id].idle)
		idle.modulate=Color(1.19,1.16,1.12)
		idle.hframes=4
		idle.vframes=2
		idle.offset=Vector2(0,-92)
		idle.scale=Vector2.ONE*.247
		pivot.add_child(idle)
	var height:=73 if idle else 40
	var text:=hud.label(pivot,Roads.NAMES[id],Rect2(-110,-height,220,42),27,hud.LIGHT)
	if id=="portal" and options.has("back_stage"):
		text.text="返回第 %d 關"%options.back_stage
	text.scale=Vector2.ONE*.48
	text.position.x=-52.8
	text.z_index=4
	var mark:=hud.label(pivot,"",Rect2(-42,-height-27,84,65),53,hud.WARM)
	mark.position.x=-21
	mark.scale=Vector2.ONE*.5
	mark.z_index=5
	tags[id]={"at":at,"idle":idle,"name":text,"mark":mark,"elapsed":float(tags.size()*87),"frame":0}

func refresh_day() -> void:
	if ready_now:refresh()

func refresh() -> void:
	current_task=chain.row()
	lamp.set_shader_parameter("unlocked",state.step>=5)
	for id in tags:
		var symbol:=""
		if id=="elder":symbol="？" if state.step==3 else "！" if state.step==1 else ""
		if id=="smith" and state.step==4:symbol="！"
		if state.step>=5 and current_task.get("npc","")==id:
			symbol="！" if current_task.status=="available" else "？" if current_task.status=="ready" else ""
		if symbol=="" and state.step>=6 and id in people:symbol=options.get("markers",{}).get(id,"")
		if state.step>=6 and id==story.BELLS.current(self).get("npc",""):symbol="！"
		tags[id].mark.text=symbol
		tags[id].mark.add_theme_color_override("font_color",hud.AQUA if symbol=="？" else hud.WARM)
	hint=chain.tracker()

func _animate(dt:float) -> void:
	for id in tags:
		var tag:Dictionary=tags[id]
		var p:Vector2=(map.position+tag.at*map.scale)/hud.scale
		var baseline:=p.y-(64 if tag.idle else 31)*map.scale.y/hud.scale.y
		var upper:=baseline-(68 if tag.mark.text!="" else 22)
		var visible_name:bool=hud.page=="" and p.x>=86 and p.x<=hud.size.x-86 and upper>hud.safe.y+6 and baseline<hud.size.y-hud.safe.y-44
		if visible_name:
			if p.x<625+hud.safe.x and upper<hud.safe.y+104:visible_name=false
			if p.x<355+hud.safe.x and upper<hud.safe.y+151:visible_name=false
			if p.x>hud.size.x-hud.safe.x-315 and upper<hud.safe.y+152:visible_name=false
			if baseline>hud.size.y-hud.safe.y-235 and (p.x<305 or p.x>hud.size.x-332):visible_name=false
			if hud.banner.visible and not hud.banner.text.is_empty() and Rect2(hud.banner.position,hud.banner.size).intersects(Rect2(p.x-69,upper,138,baseline-upper+34)):visible_name=false
			if id=="gate" and state.step!=2:visible_name=false
			if id=="home" and baseline<hud.safe.y+95:visible_name=false
		tag.name.visible=visible_name or not hud.visible
		tag.mark.visible=tag.name.visible
		if tag.idle==null:continue
		tag.elapsed+=dt*1000.0
		var timing:Array=people[id].timing
		while tag.elapsed>=timing[tag.frame]:
			tag.elapsed-=timing[tag.frame]
			tag.frame=(tag.frame+1)%8
		tag.idle.frame=tag.frame

func _notification(what:int) -> void:
	if not ready_now or leaving:return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		halt()
		if dirty=="" and state.step>0:persist("save")
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and dirty=="":
		if hud.page=="intro":action("skip")
		elif hud.page!="":action("close")
		else:action("quick")

func persist(reason:String) -> bool:
	state.pos=[hero.position.x,hero.position.y]
	stamp=0
	if commit.is_valid() and not commit.call(reason):
		dirty=reason
		hud.dialog("存檔","進度還沒存好","請確認手機還有空間。這筆會原樣重存。",[["retry","重試存檔"]])
		return false
	dirty=""
	if reason!="save":hud.save_time=1.9
	return true

func sound(key:String) -> void:
	var cb:Callable=options.get("sound",Callable())
	if cb.is_valid():cb.call(key)

func notice(line:String) -> void:
	hud.tip_time=3.0
	hud.toast.text=line

func halt() -> void:
	target=""
	touch=-9
	axis=Vector2.ZERO
	walk.clear()

func destination(id:String) -> Vector2:
	if id=="dog" and meadow:
		var d:Dictionary=meadow.closest()
		if not d.is_empty():return d.foot.position
	if tags.has(id):
		var at:Vector2=tags[id].at
		match id:
			"gate":return at-Vector2(0,18)
			"board":return at+Vector2(46,-39)
			"merchant":return at+Vector2(30,13)
			"jeweler":return at+Vector2(-24,1)
			"keeper","innkeeper":return at-Vector2(38,-6)
			"elder":return at+Vector2(-40,19)
			"officer","smith":return at+Vector2(41,4)
			"appraiser":return at+Vector2(38,-22)
			_:return at+Vector2(0,36)
	return hero.position

func go_to(id:String,quick:=false) -> void:
	if not tags.has(id) and id!="dog":return
	halt()
	var end:=destination(id)
	if quick and state.step>=5 and not meadow:
		hero.position=Vector2(nav.snap(end))*Roads.CELL
		camera()
		_focus()
		if id!="spring":persist("visit")
		return
	target=id
	walk=nav.path(hero.position,end)

func _focus() -> void:
	near=""
	var low:=RANGE
	for id in tags:
		if id=="gate" and state.step!=2:continue
		var dist:=hero.position.distance_to(tags[id].at)
		if dist<low:
			near=id
			low=dist
	for id in tags:
		tags[id].name.add_theme_color_override("font_color",hud.AQUA if near==id else hud.WARM if id==goal() else hud.LIGHT)
	if not meadow and options.has("gate26") and hero.position.distance_to(options.gate26)<=70.:near="ruins26"
	if near=="spring" and not spring_used:
		spring_used=true
		story.supply()
	elif near!="spring":spring_used=false

func _motion(dt:float) -> Vector2:
	var before:=hero.position
	if hero.busy>0:return Vector2.ZERO
	var remain:=dt*120.0
	if axis.length()>.12:
		var d:=axis*Vector2(1,.78)*remain
		hero.position=nav.slide(hero.position,d)
	else:
		while not walk.is_empty() and remain>.0:
			var next:=walk[0]
			var length:=hero.position.distance_to(next)
			if length<=remain:
				walk.remove_at(0)
				hero.position=next
			else:hero.position=hero.position.move_toward(next,remain)
			remain-=length
		if target=="dog" and is_instance_valid(meadow):
			var dog:Dictionary=meadow.closest()
			if dog.is_empty() or hero.position.distance_to(dog.foot.position)<47:halt()
		if walk.is_empty():target=""
	if hero.position!=before:
		dormant=0.0
		stamp+=dt
		_focus()
		camera()
		if stamp>=4.0 and dirty=="":persist("save")
	return (hero.position-before)/maxf(dt,.001)

func _process(dt:float) -> void:
	if ready_now and not leaving:advance(minf(dt,.05))

func advance(dt:float) -> void:
	dormant+=dt
	if hud.page=="":
		var route:=target
		var velocity:=_motion(dt)
		if meadow:meadow.advance(dt,velocity)
		else:hero.advance(dt,velocity)
		if route!="" and route!="dog" and target=="" and near==route and dirty=="" and not leaving and hud.page=="":
			story.visit(route)
	else:hero.advance(dt,Vector2.ZERO)
	hud.update(dt)
	_animate(dt)

func _input(event:InputEvent) -> void:
	if not ready_now or touch==-9:return
	var idx:=-1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:idx=event.index
	elif event is not InputEventMouseMotion and event is not InputEventMouseButton:return
	if idx!=touch:return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		axis=((event.position-origin)/(hud.scale.x*63.0)).limit_length(1)
	elif not event.pressed:
		axis=Vector2.ZERO
		touch=-9
	get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent) -> void:
	if not ready_now or leaving or hud.page!="" or dirty!="":return
	if not ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index==1)):return
	if touch!=-9:return
	var pos:Vector2=event.position
	get_viewport().set_input_as_handled()
	halt()
	if pos.x<hud.scale.x*(hud.safe.x+290) and pos.y>hud.scale.y*(hud.size.y-hud.safe.y-288):
		origin=pos
		touch=event.index if event is InputEventScreenTouch else -1
		return
	var pixel:Vector2=(pos-map.position)/map.scale
	for id in tags:
		var at:Vector2=tags[id].at
		if id=="gate" and state.step!=2:continue
		if Rect2(at-Vector2(39,78),Vector2(78,95)).has_point(pixel):
			if hero.position.distance_to(at)<RANGE:story.visit(id)
			else:go_to(id)
			return
	walk=nav.path(hero.position,pixel)

func goal() -> String:
	if meadow:return "home" if state.step==3 else "dog"
	match int(state.step):
		0,1,3:return "elder"
		2:return "gate"
		4:return "smith"
		5:return "portal"
	if current_task.is_empty():return "innkeeper"
	return current_task.npc if current_task.status in ["available","ready"] else "portal"

func tracker() -> String:
	match int(state.step):
		0,1:return "找長老蒲伯　點這裡帶路"
		2:return ("打倒石犬　%d/5　點這裡帶路" if meadow else "去村外打 5 隻石犬　%d/5")%state.kills
		3:return "點這裡回村領劍" if meadow else "找蒲伯領舊堡衛劍"
		4:return "找鐵匠剛鐵，換上新劍"
		5:return "穿過傳送門，前往第 1 關"
	return hint

func use_text(id:String) -> String:
	if id=="ruins26":return "查看殘門"
	if id=="spring":return "補給存檔"
	if id=="elder":return "交任務" if state.step==3 else "跟蒲伯說話"
	if id=="smith" and state.step==4:return "請教鐵匠"
	if id=="gate":return "出村"
	if id=="portal":
		if options.has("back_stage"):return "回到原地" if options.town_gate else "繼續冒險"
		return "進傳送門" if state.step>=5 else "查看傳送門"
	if id in people:return "找"+str(people[id].name)
	return Roads.NAMES[id]

func cue() -> String:
	if target!="":return "推搖桿可改方向"
	if state.step==1 and near!="elder":return "推左邊搖桿，或點左上帶路"
	if meadow and state.step==2 and dormant<5.0:
		if state.kills==0:return "靠近石犬就會自動打"
		if not state.spun:return "靠近石犬，按旋斬"
	if goal()==near:return ""
	if dormant<4 and state.step>=6:return ""
	var d:=destination(goal())-hero.position
	var direction:String=["東","東南","南","西南","西","西北","北","東北"][posmod(roundi(d.angle()/(PI/4.0)),8)]
	return "往"+direction+"走　點左上任務帶路"

func action(id:String) -> void:
	if leaving or (dirty!="" and id!="retry"):return
	sound("click")
	if id=="use" and near=="ruins26":options.side26.call("gate")
	else:story.act(id)
	hud.update(0)
	_animate(0)
