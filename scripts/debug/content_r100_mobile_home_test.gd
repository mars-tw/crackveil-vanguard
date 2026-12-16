extends SceneTree
## Runs on isolated saves. Exercises the public mobile menu routes, not the old desktop grid.
const MOBILE=preload("res://scripts/services/mobile_tuning.gd")
const PHONE={"mobile_os":false,"ua_mobile":true,"ua_phone":true,"ua_tablet":false,"touch_available":true,"primary_coarse":true,"mouse_available":false}
const SIZES=[Vector2i(320,568),Vector2i(360,800),Vector2i(390,844),Vector2i(430,932),Vector2i(568,320),Vector2i(667,375),Vector2i(844,390),Vector2i(915,412),Vector2i(768,1024),Vector2i(1024,768)]
var failures:Array=[]
var checks:=0
func verify(ok:bool,note:String):
	checks+=1
	if not ok:failures.append(note)
func _initialize():
	call_deferred("go")
func frames(n:=4):
	for _i in n:await process_frame
func go():
	if not OS.get_environment("CV_QA_PROFILE").begins_with("r100"):
		printerr("Use a dedicated CV_QA_PROFILE starting with r100")
		quit(2)
		return
	var meta=root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r100-menu-test.cfg",true)
	var v:=SubViewport.new()
	v.disable_3d=true
	v.size=SIZES[0]
	root.add_child(v)
	var menu=load("res://scenes/ui/MainMenu.tscn").instantiate()
	v.add_child(menu)
	for dims in SIZES:
		var hint=PHONE.duplicate()
		hint.ua_tablet=mini(dims.x,dims.y)>=700
		hint.ua_phone=not hint.ua_tablet
		MOBILE.set_device_hints_override_for_tests(hint)
		var edge:Dictionary={"top":0.0,"bottom":0.0,"left":0.0,"right":0.0}
		if dims.y>=800 and dims.x<600:edge.merge({"top":55.0,"bottom":34.0},true)
		if dims.x>=800 and dims.y<480:edge.merge({"left":47.0,"right":47.0,"bottom":21.0},true)
		MOBILE.set_safe_area_override_for_tests(edge)
		v.size=dims
		menu._apply_responsive_layout()
		await frames(8)
		var home=menu.mobile_home
		var safe=MOBILE.safe_rect(Vector2(dims))
		verify(home.is_visible_in_tree() and not menu.menu_box.visible,"only one menu "+str(dims))
		var old:Dictionary={}
		for k in home.buttons:
			var b=home.buttons[k]
			if not b.visible:continue
			var box:Rect2=b.get_global_rect()
			verify(safe.grow(0.6).encloses(box),str(dims)+" inside "+k+" "+str(box))
			verify(box.size.x>=44 and box.size.y>=44,str(dims)+" touch "+k)
			for used in old:
				verify(not old[used].intersects(box),str(dims)+" overlaps "+used+" "+k)
			old[k]=box
		var last:=-1.0
		for k in ["tasks","prepare","map","gacha","more"]:
			var b=home.buttons[k]
			verify(b.position.x>last and b.position.y>=home.buttons.start.get_rect().end.y,"dock "+k)
			last=b.position.x
		verify(home.buttons.start.position.x>home.buttons.online.position.x,"primary on right")
		for key in ["tasks","more","settings"]:
			home.buttons[key].pressed.emit()
			await frames(5)
			verify(menu.side_panel.visible and menu.active_panel_id==key,"panel "+key)
			if key=="more":
				var opt=menu.side_content.find_child("QuickAdBtn",true,false)
				verify(opt!=null and opt.text.contains("自選廣告"),"optional ad")
			menu.side_close_button.pressed.emit()
			await frames(3)
			verify(not menu.side_panel.visible and home.buttons.online.get_global_rect()==old.online,"button positions stable")
		if dims==Vector2i(390,844):
			verify(meta.claim_login_gift().get("ok",false),"login gift")
			await frames()
			verify(home.mark>0 and home.goal_key=="tasks","reward first")
			home.buttons.goal.pressed.emit()
			await frames()
			var take=menu.side_content.find_child("Mission_tut_claim_newbie",true,false)
			verify(take!=null and take.text.contains("領取"),"mission button")
			if not take:
				print("HOME failure before claiming ",failures)
				quit(1)
				return
			var before:int=meta.shards
			take.pressed.emit()
			take.pressed.emit()
			await frames(6)
			verify(meta.shards==before+600,"claim only once")
			var pull:Button
			for child in menu.side_content.get_children():
				if child is Button and child.text.begins_with("前往召喚") and child.is_visible_in_tree():
					pull=child
					break
			verify(pull!=null and pull.text.contains("前往召喚"),"next valid destination")
			if pull==null:
				print("HOME failure after claiming ",failures)
				quit(1)
				return
			pull.pressed.emit()
			await frames(5)
			verify(menu.realm_board!=null and menu.realm_board.active_tab=="gacha","mission to gacha")
			menu.side_close_button.pressed.emit()
			await frames(2)
			home.buttons.online.pressed.emit()
			await frames(3)
			var lobby=root.get_node_or_null("OnlineLobby")
			verify(lobby!=null and lobby.page=="entry","online entry")
			if is_instance_valid(lobby):lobby._back()
			await frames(3)
	MOBILE.set_safe_area_override_for_tests({})
	MOBILE.set_device_hints_override_for_tests()
	v.queue_free()
	await frames()
	print("R100 HOME checks=",checks," failures=",failures.size()," ",failures.slice(0,7))
	quit(1 if not failures.is_empty() else 0)
