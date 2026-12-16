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
	print("R98 LIVE test success=",not failed)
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
	for n in 12:
		if not await wait_for(func(): return not a.match_state.get("result","").is_empty() or (a.ready_for_turn() and b.ready_for_turn())):
			return
		if a.match_state.get("result","")!="":
			break
		var sign_id:=int(a.match_state.sign)
		a.move(sign_id)
		b.move((sign_id+1)%3)
	if not await wait_for(func():return a.match_state.get("result","")=="win" and b.match_state.get("result","")=="win"):
		return
	print("LIVE duo won turns=",a.match_state.turn," awards=",a.match_state.awards.size())
	a.api("board/duo",{},"GET")
	if not await wait_for(func(): return not a.busy and a.board.has("rows")):
		return
	var ids := []
	for row in a.board.rows:
		ids.append(row.id)
	failed = a.profile.id not in ids or b.profile.id not in ids
