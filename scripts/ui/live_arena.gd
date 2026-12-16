extends Control
## Local rendering runs at display speed. The server owns movement, cooldowns,
## projectiles, damage, monster AI, revives, and the result.
const Anim := preload("res://scripts/animation/true_animation_library.gd")
# Custom drawing bypasses Label theme lookup. Use the same bundled CJK font
# for both outline and fill, including on iOS devices with no font fallback.
const HUD_FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const States := [&"idle",&"walk",&"attack",&"hurt",&"death"]
const Roles := {0:"hero_captain",1:"hero_rift_sniper",2:"hero_void_weaver",3:"hero_arc_scout",
	10:"enemy_grunt",11:"enemy_fast",12:"enemy_tank",16:"enemy_boss"}
const GOLD := Color("ffdf8c")
const TEAL := Color("62ffdf")
const RED := Color("ff826d")
const NIGHT := Color("101728")
var service
var state: Dictionary={}
var frames: Dictionary={}
var visuals: Dictionary={}
var self_id: String
var direction:=Vector2.ZERO
var stick_id:=-1
var anchor:=Vector2.ZERO
var last_pointer:=Vector2.ZERO
var hold_mouse:=false
var missing_time:=0.0
var since_input:=0.0
var sent_direction:=Vector2.ZERO
var lead:=Vector2.ZERO
var assist_hint:=""
var status:=""
var meter_health:=1.0
var skill_labels:=["衝刺","震波"]
var paint_order:Array=[]
var text_sizes:Dictionary={}
var pending_stop:=false
var dash_tap:=false
var pulse_tap:=false
var ground: Texture2D
var camera:=Vector2(360,240)
var zoom:=1.0
var arena_rect:=Rect2()
var dash_area:=Vector2.ZERO
var pulse_area:=Vector2.ZERO
var reach:=34.0
var me: Array=[]
var _has_frame:=false

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for role in Roles:
		frames[role]=Anim.get_sprite_frames("res://assets/sprites/"+Roles[role]+".png")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	text_sizes.clear()
	var portrait:=size.y>size.x
	reach=clampf(minf(size.x,size.y)*0.095,28.0,46.0)
	var bottom:=reach*2.3
	arena_rect=Rect2(0,0,size.x,maxf(100,size.y-bottom))
	zoom=clampf(minf(size.x/720.0,arena_rect.size.y/480.0),0.78 if portrait else 0.64,1.48)
	if portrait:
		zoom=maxf(zoom,minf(0.90,(arena_rect.size.y-86.0)/480.0))
	pulse_area=Vector2(size.x-reach-5,size.y-reach-6)
	dash_area=pulse_area-Vector2(reach*2.22,0)
	stop_moving()

func take_frame(update: Dictionary) -> void:
	state=update
	missing_time=0.0
	self_id=str(service.profile.id)
	if not ground:
		ground=load("res://assets/art/r36/tile_"+str({"duo":"grass","duel":"stone","raid":"basalt"}[state.mode])+".png")
	var keep:={}
	for a in state.actors:
		var id:=str(a[0])
		var pos:=Vector2(float(a[1]),float(a[2]))
		var v:Dictionary=visuals.get(id,{"pos":pos,"target":pos,"pose":-1,"age":0.0})
		if a[0]==self_id:
			me=a
			if not _has_frame:
				camera=pos
		if int(a[7])!=v.pose:
			v.pose=int(a[7])
			v.age=0.0
		v.a=a
		v.target=pos
		keep[id]=v
	visuals=keep
	paint_order=visuals.values()
	paint_order.sort_custom(func(a,b):return a.target.y<b.target.y)
	assist_hint=""
	if not me.is_empty():
		meter_health=clampf(float(me[3])/maxf(1.0,me[4]),0,1)
		status="生命 %d　傷害 %d" % [me[3],me[11]]
		if me[3]<=0 and me[13]>0:
			status="復甦中 %d 秒" % ceili(float(me[13])/1000.0)
		elif state.mode!="duel":
			var nearest:=INF
			for a in state.actors:
				if int(a[5])<4 and a[13]>0 and a[0]!=self_id:
					nearest=minf(nearest,Vector2(me[1],me[2]).distance_to(Vector2(a[1],a[2])))
			if nearest<INF:
				assist_hint="救援中" if nearest<=92 else "靠近隊友救援"
		for i in 2:
			var ms:=float(me[9+i])
			skill_labels[i]=("%.1f" % (ceilf(ms/100.0)/10.0)) if ms>0 else ("衝刺" if i==0 else "震波")
	_has_frame=true
	queue_redraw()

# Lifting the movement finger must not cancel a pending tap from the other hand.
func _release_stick() -> void:
	stick_id=-1
	hold_mouse=false
	direction=Vector2.ZERO
	anchor=Vector2(reach+14,size.y-reach-12)
	pending_stop=true

func stop_moving() -> void:
	_release_stick()
	sent_direction=Vector2.ZERO
	lead=Vector2.ZERO
	dash_tap=false
	pulse_tap=false
	since_input=1.0

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		stop_moving()
		if is_instance_valid(service):
			service.motion(Vector2.ZERO,false,false)

func _press(id: int,p: Vector2) -> void:
	if p.distance_to(pulse_area)<=reach+3:
		pulse_tap=true
	elif p.distance_to(dash_area)<=reach+3:
		dash_tap=true
	elif stick_id<0 and p.x<=size.x*0.67:
		stick_id=id
		anchor=p
		last_pointer=p
		direction=Vector2.ZERO

func _drag(id: int,p: Vector2) -> void:
	if id!=stick_id:
		return
	last_pointer=p
	var diff:=p-anchor
	var span:=reach*1.15
	if diff.length()>span:
		anchor=p-diff.normalized()*span
	direction=Vector2.ZERO if diff.length()<4.0 else (diff/span).limit_length()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled:
			_press(e.index,e.position)
		elif stick_id==e.index:
			_release_stick()
	elif e is InputEventScreenDrag:
		_drag(e.index,e.position)
	elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press(100,e.position)
			hold_mouse=stick_id==100
		elif stick_id==100:
			_release_stick()
	elif e is InputEventMouseMotion and hold_mouse:
		_drag(100,e.position)
	else:
		return
	accept_event()

func _process(dt: float) -> void:
	if state.is_empty() or not is_instance_valid(service):
		return
	missing_time+=dt
	since_input+=dt
	if Input.is_key_pressed(KEY_SPACE) and not me.is_empty() and me[10]<=0:
		pulse_tap=true
	if Input.is_key_pressed(KEY_SHIFT) and not me.is_empty() and me[9]<=0:
		dash_tap=true
	var keys:=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var desired:=keys.limit_length() if keys!=Vector2.ZERO else direction
	var urgent:=pending_stop or pulse_tap or dash_tap or desired.distance_squared_to(sent_direction)>0.03
	var interval:=0.04 if urgent else (0.085 if desired!=Vector2.ZERO else 0.235)
	if since_input>=interval:
		service.motion(desired,dash_tap,pulse_tap)
		sent_direction=desired
		pending_stop=false
		dash_tap=false
		pulse_tap=false
		since_input=0.0
	var smooth:=1.0-exp(-dt*19.0)
	for v in paint_order:
		v.pos=(v.pos as Vector2).lerp(v.target,smooth)
		v.age+=dt
	if visuals.has(self_id):
		# At most one 100 ms snapshot of visual lead. No hit or position is sent.
		var local_target:=desired*14.8 if missing_time<0.22 and me[3]>0 else Vector2.ZERO
		lead=lead.lerp(local_target,1.0-exp(-dt*25.0))
		camera=_hero_pos(visuals[self_id].pos)
	queue_redraw()

func _hero_pos(pos: Vector2) -> Vector2:
	return (pos+lead).clamp(Vector2(21,32),Vector2(699,460))

func _xy(world: Vector2) -> Vector2:
	var bounds:=arena_rect.size/(2*zoom)
	var center:=Vector2(clampf(camera.x,minf(360,bounds.x),maxf(360,720-bounds.x)),clampf(camera.y,minf(240,bounds.y),maxf(240,480-bounds.y)))
	return arena_rect.get_center()+(world-center)*zoom

func _text(p: Vector2, value: String, px: int, color: Color, width: float) -> void:
	if not text_sizes.has(value):
		if text_sizes.size()>=64:
			text_sizes.clear()
		text_sizes[value]=HUD_FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var measured:=float(text_sizes[value])
	if measured>width:
		px=maxi(11,floori(px*width/measured))
	draw_string_outline(HUD_FONT,p,value,HORIZONTAL_ALIGNMENT_CENTER,width,px,3,NIGHT)
	draw_string(HUD_FONT,p,value,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

func _skill(p: Vector2, label: String, ms: float,color: Color) -> void:
	draw_circle(p,reach,NIGHT)
	draw_arc(p,reach-2,0,TAU,36,color if ms<=0 else Color("68728b"),3,true)
	if ms>0:
		var left:=clampf(ms/(2600.0 if p==dash_area else 5000.0),0.0,1.0)
		draw_arc(p,reach-2,-PI/2,TAU*(1.0-left)-PI/2,28,color,3,true)
	_text(p+Vector2(-reach,6),label,16,color,reach*2)

func _paint_actor(v: Dictionary) -> void:
	var a: Array=v.a
	var kind:=int(a[5])
	var self_hero:bool=a[0]==self_id
	var enemy:bool=kind>=10 or (not self_hero and state.mode=="duel")
	var color:=GOLD if self_hero else RED if enemy else TEAL
	var p:=_xy(_hero_pos(v.pos) if self_hero else v.pos)
	var radius:float=(33 if kind==16 else 16)*zoom
	var padding:=18.0
	if not arena_rect.grow(-padding).has_point(p) and not self_hero and (a[3]>0 or (kind<4 and a[13]>0)):
		var marker:=Vector2(clampf(p.x,10,size.x-10),clampf(p.y,12,arena_rect.end.y-10))
		var vector:=(p-marker).normalized()
		draw_circle(marker,5,color)
		draw_line(marker,marker+vector*8,color,3.0)
	if p.y>arena_rect.end.y+50 or p.x< -60 or p.x>size.x+60:
		return
	if kind<4 and a[13]>0:
		draw_circle(p,92*zoom,Color("5ff9ca24"))
		draw_arc(p,92*zoom,0,TAU,48,TEAL,2,true)
		_text(Vector2(clampf(p.x-40,0,size.x-80),minf(arena_rect.end.y-4,p.y+33)),"復甦 %d 秒" % ceili(float(a[13])/1000),14,TEAL,80)
	draw_circle(p,radius,Color("00000070"))
	if self_hero or kind<4:
		draw_arc(p,radius+2,0,TAU,28,color,2.5,true)
	if a[8]:
		draw_arc(p,radius+7,0,TAU,28,TEAL,3,true)
	var anim: SpriteFrames=frames[kind]
	var action:StringName=States[v.pose]
	var count:=anim.get_frame_count(action)
	var n:=int(float(v.age)*anim.get_animation_speed(action))
	n=n%count if v.pose<2 else mini(n,count-1)
	var texture:=anim.get_frame_texture(action,n)
	var side:=radius*3.7
	draw_set_transform(p,0,Vector2(float(a[6]),1))
	draw_texture_rect(texture,Rect2(-side/2,-side*0.76,side,side),false)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if a[3]>0:
		var bar:=Rect2(p.x-radius-6,p.y-side*0.76-4,2*radius+12,5)
		draw_rect(bar,NIGHT)
		bar.size.x*=float(a[3])/maxf(1,a[4])
		draw_rect(bar,color)
		if self_hero:
			_text(Vector2(clampf(p.x-32,0,size.x-64),maxf(18,bar.position.y-3)),"我",15,GOLD,64)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)
	if not _has_frame or me.is_empty():
		return
	var board:=Rect2(_xy(Vector2.ZERO),Vector2(720,480)*zoom)
	if board.position.y>0:
		draw_texture_rect(ground,arena_rect,true,Color(0.19,0.24,0.32))
	draw_texture_rect(ground,board,true,Color(0.65,0.68,0.76))
	draw_rect(board,Color("91cbe4"),false,2.0)
	for z in state.zones:
		var center:=_xy(Vector2(z[0],z[1]))
		draw_circle(center,z[2]*zoom,Color("ff413e5c"))
		draw_arc(center,z[2]*zoom,0,TAU,32,RED,3,true)
		draw_arc(center,z[2]*zoom*(1.0-float(z[3])/1150),0,TAU,32,GOLD,2,true)
	for actor in paint_order:
		_paint_actor(actor)
	for ball in state.shots:
		var pos:=_xy(Vector2(ball[0],ball[1]))
		draw_circle(pos,7,Color("f8905199"))
		draw_circle(pos,4,GOLD)
	for fx in state.fx:
		draw_arc(_xy(Vector2(fx[0],fx[1])),fx[2]*zoom,0,TAU,44,TEAL if fx[4]=="burst" else RED,5,true)
	draw_rect(Rect2(0,arena_rect.end.y,size.x,size.y-arena_rect.end.y),Color("0b1728ed"))
	var stick:=anchor if stick_id>=0 else Vector2(reach+12,size.y-reach-7)
	draw_circle(stick,reach,Color("132b42d7"))
	draw_arc(stick,reach-2,0,TAU,40,Color("8dd1ee"),2.0,true)
	draw_circle(stick+direction*reach*0.66,reach*0.42,TEAL)
	_skill(pulse_area,skill_labels[1],me[10],GOLD)
	_skill(dash_area,skill_labels[0],me[9],TEAL)
	var readout:="等待重新連線" if missing_time>2.0 else status
	if board.position.y>=42.0:
		var meter:=Rect2(8,8,size.x-16,6)
		draw_rect(meter,Color("25384e"))
		meter.size.x*=meter_health
		draw_rect(meter,TEAL if me[3]>me[4]*0.3 else RED)
		_text(Vector2(0,33),readout,16,Color("fff5df"),size.x)
		var gap:=dash_area.x-reach*3-22
		if gap>=105:
			_text(Vector2(reach*2+15,size.y-reach-6),"左手移動" if assist_hint.is_empty() else "隊友倒下",15,Color.WHITE,gap)
			_text(Vector2(reach*2+15,size.y-reach+15),"靠近自動攻擊" if assist_hint.is_empty() else assist_hint,14,TEAL,gap)
		return
	var space:=dash_area.x-reach*3-22
	if space>114:
		_text(Vector2(reach*2+18,size.y-reach-6),readout,14,Color("fff5df"),space)
		_text(Vector2(reach*2+18,size.y-reach+14),"移動時自動攻擊" if assist_hint.is_empty() else assist_hint,13,TEAL,space)
	else:
		_text(Vector2(0,19),readout,14,Color.WHITE,size.x)
