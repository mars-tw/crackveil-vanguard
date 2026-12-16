extends Node
# Run with a separate test profile. Do not modify the user's progress.
const RELAY := preload("res://scripts/arena/beacon_relay.gd")
const JOYSTICK := preload("res://scripts/ui/virtual_joystick.gd")
var failures := 0

class TestLeader:
	extends Node2D
	var is_alive := true
	var shield := 0.0
	func add_temporary_shield(amount: float, seconds: float) -> void:
		if seconds == 18.0:
			shield = amount

class TestSquad:
	extends Node
	func get_member_count() -> int:
		return 1

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",detail)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	MetaProgress.save_path = "user://relay-unit-" + str(Time.get_ticks_usec()) + ".cfg"
	MetaProgress.beacon_routes = 0
	MetaProgress.shards = 0
	MetaProgress.lifetime_shards = 0
	MetaProgress.upgrades = {}
	var menu = load("res://scenes/ui/MainMenu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	for dim in [Vector2i(320,568),Vector2i(390,844),Vector2i(568,320),Vector2i(844,390),Vector2i(768,1024),Vector2i(1366,600)]:
		get_window().content_scale_size = dim
		get_window().size = dim
		await get_tree().process_frame
		for expanded in [false,true]:
			menu.expanded_modes = expanded
			menu._apply_responsive_layout()
			for n in 4:
				await get_tree().process_frame
			check(menu.quick_hub_grid.visible == expanded, "extra menu")
			check(menu.feature_strip.visible == expanded, "feature strip")
			check(menu.beacon_progress.visible != expanded, "goal")
			check(menu.start_button.is_visible_in_tree(), "start")
			var viewport: Vector2 = get_viewport().get_visible_rect().size
			var rects: Array[Rect2] = []
			for button in menu.menu_box.find_children("*","Button",true,false):
				if not button.is_visible_in_tree():
					continue
				var bounds: Rect2 = button.get_global_rect()
				check(bounds.size.y >= 43.9 and bounds.size.x >= 43.9,"touch size "+str(dim)+button.name+str(bounds))
				check(bounds.position.y >= -1 and bounds.end.y <= viewport.y+1 and bounds.position.x >= -1 and bounds.end.x <= viewport.x+1, "clipped "+str(dim)+button.name+str(bounds)+str(viewport))
				for rect in rects:
					check(not bounds.intersects(rect),"overlap "+str(dim)+button.name)
				rects.append(bounds)
			print("menu ",dim, " viewport ",viewport," expanded ",expanded," controls ",rects.size())
	menu._on_beacon_progress()
	await get_tree().process_frame
	check(menu.active_panel_id == "beacons" and menu.side_panel.visible, "beacon details")
	menu._close_side_panel()
	menu.queue_free()
	await get_tree().process_frame
	GameManager.game_running = true
	GameManager.is_game_over = false
	var stick := JOYSTICK.new()
	add_child(stick)
	var finger := InputEventScreenTouch.new()
	finger.index=1
	finger.position=Vector2(3,4)
	finger.pressed=true
	stick._gui_input(finger)
	check(stick.direction == Vector2.ZERO,"touch at edge did not drift")
	var move := InputEventScreenDrag.new()
	move.index=2
	move.position=Vector2(130,4)
	stick._gui_input(move)
	check(stick.direction == Vector2.ZERO,"other finger")
	move.index=1
	stick._gui_input(move)
	check(stick.direction.x>0.95,"drag")
	finger.canceled=true
	stick._gui_input(finger)
	check(stick.direction == Vector2.ZERO and stick.active_touch_index == -1,"cancel release")
	stick.queue_free()
	var actor := TestLeader.new()
	var squad := TestSquad.new()
	add_child(actor)
	add_child(squad)
	GameManager.squad_manager = squad
	for i in 3:
		var relay := RELAY.new()
		add_child(relay)
		relay.begin(actor.position,i)
		relay.collect(0,actor)
		check(relay.step == 0, "no distant collection")
		actor.position=relay.targets[0]
		relay.collect(0,actor)
		check(relay.step == 1 and relay.targets.size()==2,"fork")
		actor.position=relay.targets[i%2]
		relay.collect(i%2,actor)
		check(relay.picked == i%2 and relay.step==2, "choice")
		check(actor.shield==35.0 if i%2==0 else GameManager.temporary_squad_damage_timer==18.0,"buff")
		actor.position=relay.targets[0]
		relay.collect(0,actor)
		relay.collect(0,actor)
		check(relay.satisfied and MetaProgress.shards==18*(i+1),"one reward")
		check(MetaProgress.complete_beacon_route(i)==0, "no duplicate credit")
		relay.queue_free()
	MetaProgress.load_progress()
	check(MetaProgress.beacon_routes==7 and MetaProgress.shards==54,"reload")
	check(MetaProgress.buy_upgrade("echo_vitality") and MetaProgress.shards==36,"upgrade")
	GameManager.squad_manager=null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MetaProgress.save_path))
	var arena = load("res://scenes/arena/Arena.tscn").instantiate()
	GameManager.run_mode="campaign"
	GameManager.special_mode=""
	add_child(arena)
	await get_tree().process_frame
	var mission = arena.get_node_or_null("BeaconRelay")
	check(mission != null and GameManager.game_running, "real arena attached")
	if mission != null:
		mission._process(5.0)
		check(mission.started and mission.targets.size()==1, "mission spawned")
		if mission.started:
			GameManager.player.global_position=mission.targets[0]
			mission._process(0.1)
			check(mission.step==1 and mission.targets.size()==2, "real leader contact")
			if mission.step==1:
				GameManager.player.global_position=mission.targets[0]
				mission._process(0.1)
				check(GameManager.player.temporary_shield_hp>0, "real shield")
				var wallet:=GameManager.gold
				GameManager.player.global_position=mission.targets[0]
				mission._process(0.1)
				check(mission.satisfied and GameManager.gold==wallet+25, "repeat course in real arena")
	arena.queue_free()
	await get_tree().process_frame
	print("RELAY failures=",failures)
	get_tree().quit(1 if failures else 0)
