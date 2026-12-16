extends Node
## Run explicitly with -- --online-test. Uses only dedicated test identities.
const Session = preload("res://scripts/services/online_session.gd")
var clients: Array = []
var failed := false

func _ready() -> void:
	if not "--online-test" in OS.get_cmdline_user_args():
		get_tree().quit(2)
		return
	for i in 2:
		var client := Session.new()
		client.identity_path = "user://r98-qa-%d.dat" % i
		add_child(client)
		clients.append(client)
	await run_live()
	for client in clients:
		client.detach()
		if client.token != "":
			client.api("me", {}, "DELETE")
			await wait_for(func(): return not client.busy)
			if client.token != "":
				failed = true
	print("R99 LIVE test success=",not failed)
	get_tree().quit(1 if failed else 0)

func wait_for(predicate: Callable) -> bool:
	var timeout := Time.get_ticks_msec()+19000
	while not predicate.call():
		await get_tree().create_timer(0.05).timeout
		if Time.get_ticks_msec() > timeout:
			failed = true
			for c in clients:
				print("LIVE status ",c.error," ws=",c.connecting," op=",c._op)
			return false
	return true

func run_live() -> void:
	for client in clients:
		if client.token == "":
			client.api("enroll")
		else:
			client.api("me",{},"GET")
		if not await wait_for(func(): return not client.busy and client.profile.has("week")):
			return
	print("LIVE two sessions ready")
	var a = clients[0]
	var b = clients[1]
	a.api("rooms/create",{"mode":"duo"})
	if not await wait_for(func(): return not a.match_state.is_empty()):
		return
	b.api("rooms/join",{"code":a.room_code})
	if not await wait_for(func(): return a.match_state.players.size()==2 and a.match_state.players[1].online and b.match_state.has("players")):
		return
	a.start()
	if not await wait_for(func():return a.match_state.get("active",false) and b.match_state.get("active",false)):
		return
	var start_x:=float(a.match_state.actors[0][1])
	var shared:=false
	var seen_damage:=false
	var timeout:=Time.get_ticks_msec()+130000
	while Time.get_ticks_msec()<timeout and a.match_state.get("result","")=="":
		for c in clients:
			var snapshot: Array = c.match_state.get("actors",[])
			var hero: Array=[]
			for unit in snapshot:
				if unit[0]==c.profile.id:
					hero=unit
			if hero.is_empty():
				continue
			var pos:=Vector2(hero[1],hero[2])
			var target:=Vector2.ZERO
			var closest:=10000.0
			for unit in snapshot:
				if int(unit[5])<10 or unit[3]<=0:
					continue
				var diff:=Vector2(unit[1],unit[2])-pos
				if diff.length()<closest:
					closest=diff.length()
					target=diff
				if unit[3]<unit[4]:
					seen_damage=true
			var velocity:=target.normalized() if closest>86 else Vector2.ZERO
			c.motion(velocity,false,closest<115)
		if b.match_state.get("actors",[]).size()>0:
			shared = shared or absf(float(b.match_state.actors[0][1])-start_x)>12
		await get_tree().create_timer(0.10).timeout
	if not await wait_for(func():return a.match_state.get("result","")!="" and b.match_state.get("result","")!=""):
		return
	print("LIVE realtime result=",a.match_state.result," wave=",a.match_state.wave," damage=",seen_damage," shared=",shared," awards=",a.match_state.awards.size())
	failed=not shared or not seen_damage or a.match_state.result!=b.match_state.result or a.match_state.awards.size()!=2 or int(a.match_state.wave)<2
	a.api("board/duo",{},"GET")
	if not await wait_for(func():return not a.busy and a.board.has("rows")):
		return
	var ids: Array=[]
	for row in a.board.rows:
		ids.append(row.id)
	failed = failed or a.profile.id not in ids or b.profile.id not in ids
