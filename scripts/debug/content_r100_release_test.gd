extends SceneTree
const MOBILE=preload("res://scripts/services/mobile_tuning.gd")
const PHONE={"mobile_os":false,"ua_mobile":true,"ua_phone":true,"ua_tablet":false,"touch_available":true,"primary_coarse":true,"mouse_available":false}
var fails:Array=[]
var checks:=0
var pressed:=[0,0]
func check(ok:bool,label:String):
	checks+=1
	if not ok:fails.append(label)
func _initialize():
	call_deferred("start")
func frames(n:=4):
	for _i in n:await process_frame
func start():
	if not OS.get_environment("CV_QA_PROFILE").begins_with("r100"):
		quit(2)
		return
	MOBILE.set_device_hints_override_for_tests(PHONE)
	for dims in [Vector2i(320,568),Vector2i(390,844),Vector2i(568,320),Vector2i(844,390),Vector2i(768,1024)]:
		var v:=SubViewport.new()
		v.size=dims
		v.disable_3d=true
		root.add_child(v)
		var lobby=load("res://scripts/ui/online_lobby.gd").new()
		lobby.service.identity_path="user://r100-no-account.dat"
		v.add_child(lobby)
		lobby.service.profile={"id":"guest"}
		lobby.service.peer=WebSocketPeer.new()
		lobby.service.match_state={"mode":"duel","players":[{"id":"guest","online":true},{"id":"player","online":true}],"active":true,"result":"","actors":[["guest",240,150,22,120,0,1,1,0,0,0,100,35,0],["player",250,145,32,120,1,1,1,0,0,0,50,32,0]],"shots":[],"zones":[],"fx":[],"awards":[],"t":7000,"left":83000}
		lobby._open("room")
		await frames(8)
		var arena=lobby.field
		var positions:=[arena.pulse_area,arena.dash_area,Vector2(arena.reach+12,arena.size.y-arena.reach-7)]
		for j in positions.size():
			positions[j]=arena.get_global_transform_with_canvas()*positions[j]
		_finger(v,0,true,positions[0])
		lobby.service.match_state.result="p2"
		lobby._refresh()
		await frames(6)
		pressed=[0,0]
		for i in 2:
			var b:Button=lobby.footer.get_child(i)
			for binding in b.pressed.get_connections():
				b.pressed.disconnect(binding.callable)
			b.pressed.connect(count_action.bind(i))
		check(lobby.result_guard.blocked.has("t0"),"held at result "+str(dims))
		var until:=Time.get_ticks_msec()+1260
		while Time.get_ticks_msec()<until:
			OS.delay_msec(10)
			await process_frame
		_finger(v,0,false,_rect(lobby.footer.get_child(1)).get_center())
		await frames()
		check(pressed==[0,0],"long finger release ignored "+str(dims))
		for point in positions:
			for i in 6:
				_click(v,point)
				await frames(2)
		check(pressed==[0,0],"late taps clear "+str(dims))
		check(not lobby.result_guard.is_active(),"guard released "+str(dims))
		for i in 2:
			_click(v,_rect(lobby.footer.get_child(i)).get_center())
			await frames(2)
		check(pressed==[1,1],"both controls responsive "+str(dims)+" "+str(pressed))
		v.queue_free()
		await frames(4)
	MOBILE.set_device_hints_override_for_tests()
	print("R100 RELEASE checks=",checks," failures=",fails.size()," ",fails)
	quit(0 if fails.is_empty() else 1)
func count_action(i:int):
	pressed[i]+=1

func _rect(control: Control) -> Rect2:
	var xf := control.get_global_transform_with_canvas()
	return Rect2(xf.origin, control.size * xf.get_scale())


## 手機觸控：引擎送出觸控事件，第 0 根手指另外模擬成滑鼠左鍵（按鈕吃的是這個）。
func _finger(view: SubViewport, index: int, down: bool, spot: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = spot
	view.push_input(touch, true)
	if index == 0:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.position = spot
		mouse.global_position = spot
		view.push_input(mouse, true)


func _click(view: Viewport, spot: Vector2) -> void:
	_finger(view, 0, true, spot)
	_finger(view, 0, false, spot)
