extends RefCounted
const Campaign = preload("res://r26/campaign.gd")
const QuestPanel = preload("res://r26/panel.gd")
var g:Node2D
var quest:RefCounted
var screen:Control
var kind:=""
var _host:CanvasLayer
var _street_enemy:Node2D
var _checkpoint:=0.
var _retry:Callable
var _place:=""
var _hint:=""
var _pending:=false

func bind(game:Node2D) -> void:
	g=game
	quest=Campaign.new(g.keep,g.wardrobe.purse,g._save,g.home_lamp)
	var layer:=CanvasLayer.new()
	layer.layer=29
	g.add_child(layer)
	screen=QuestPanel.new()
	layer.add_child(screen)
	screen.setup(g,quest,g.ui.pad+Vector2(24,16))
	screen.dismissed.connect(_release)
	screen.change_room.connect(_transition)

func inside() -> bool:
	return kind!=""

func blocked() -> bool:
	return is_instance_valid(screen) and (screen.visible or _retry.is_valid())

func caption() -> String:
	if kind=="hell":
		var a:Dictionary=quest.state.hell.active
		return "%s　%d 秒　%s　路口可回村"%[_place,ceili(a.get("seconds",0.)),_hint]
	return _place+"　"+_hint

func _lock() -> void:
	g.r25.cancel()
	for index in g.ui.hot.keys():g.ui._cancel_touch(index)
	g.ui.stick=Vector2.ZERO
	g.ui.stick_id=-99
	g.ui.set_process_input(false)
	g.ui.hide()
	g.hero.queued=false
	g._buffered_slot=0
	g.hero.spell_buffered=false

func _release() -> void:
	if _retry.is_valid():
		_retry.call_deferred()
		return
	if is_instance_valid(_host):
		_host.process_mode=Node.PROCESS_MODE_INHERIT
		_host.hud.overlay.show()
		_host.refresh()
		_host=null
	else:
		g.ui.show()
		g.ui.set_process_input(true)
		g.ui.guard_t=.20

func _failed(retry:Callable) -> void:
	_retry=retry
	_lock()
	screen._show("還沒存好","請先確認可用空間。進度留在這裡，按返回也會再試一次。",[["重試存檔",screen.close]])

func village(haven:CanvasLayer) -> void:
	if not is_same(quest.state,g.keep.get("r26")) or not is_same(quest.purse,g.wardrobe.purse):
		quest=Campaign.new(g.keep,g.wardrobe.purse,g._save,g.home_lamp)
		screen.campaign=quest
	if haven.meadow:return
	var gate:Dictionary=quest.hell.corner()
	if not gate.is_empty():
		quest.village(haven)
		haven.options.gate26=Vector2(gate.at[0],gate.at[1])
		haven._focus()
	haven.options.side26=town.bind(haven)
	haven.options.title26=str(g.get_meta("title26",""))

func town(key:String,haven:CanvasLayer) -> void:
	if blocked() or g.mode!="village" or haven.leaving or g.next.is_valid() or g.cloud.busy:return
	haven.halt()
	haven.hud.close()
	if not haven.persist("visit"):return
	_host=haven
	_host.hud.overlay.hide()
	_host.process_mode=Node.PROCESS_MODE_DISABLED
	match key:
		"gate":screen.gate(haven.hero.position)
		"traveler":screen.traveller()
		"collector":_wardrobe()
		"innkeeper":screen.village_story("supper")
		"jeweler":screen.village_story("mend")
		"officer":screen.village_story("manifest")
	if not screen.visible:_release()

func _wardrobe() -> void:
	var pick:Dictionary=quest.state.get("outfit",{})
	var skin:String=pick.get("skin","")
	var title:String=pick.get("title","")
	var stage:int=g.chosen_run if g.chosen_run>0 else g.next_stage()
	var options:=[["換外觀",_cycle.bind("skin",skin,title)],["換稱號",_cycle.bind("title",skin,title)]]
	if quest.state.passed.get(str(stage),false) and not g.keep.has("return21"):
		options.append(["第 %d 關再戰守鑰者"%stage,_replay.bind(stage)])
	screen._show("收藏家的衣櫃","外觀　%s\n稱號　%s\n點一下換下一件。回到原裝就會卸下。"%[skin if skin!="" else "原裝",title if title!="" else "未配戴"],options)

func _replay(stage:int) -> void:
	var old=quest.state.get("challenge")
	if quest.keys.request_challenge(stage) and g._save():
		screen._show("守鑰者","下次進入第 %d 關時，守鑰者會再出現。"%stage,[])
	else:
		if old==null:quest.state.erase("challenge")
		else:quest.state.challenge=old
		screen._show("還沒存好","這次沒有變更。",[])

func _cycle(which:String,skin:String,title:String) -> void:
	var options:Array=[""]
	for k in quest.state.get(which+"s",{}):
		if quest.state[which+"s"][k]:options.append(k)
	if options.size()==1:
		screen._show("還沒找到","有些旅人會把寶貝藏在機關後面。",[["回衣櫃",_wardrobe]])
		return
	var value:String=options[(options.find(skin if which=="skin" else title)+1)%options.size()]
	if not quest.DRESS.select(quest.state,value if which=="skin" else skin,value if which=="title" else title,g._save):
		screen._show("還沒存好","這次沒有變更。",[])
		return
	g._dress()
	if is_instance_valid(_host):_host.options.title26=str(g.get_meta("title26",""))
	_wardrobe()

func field() -> void:
	kind=""
	if not is_same(quest.state,g.keep.get("r26")):
		quest=Campaign.new(g.keep,g.wardrobe.purse,g._save,g.home_lamp)
		screen.campaign=quest
	quest.bind_field(g.room)

func surface() -> bool:
	return is_instance_valid(g.trail.field) and g.mode=="room" and not g.room.map.below()

func note(out:Dictionary) -> void:
	if out.has("text"):g.fervor.message(str(out.text),2.4)

func press(id:String) -> bool:
	if blocked():return true
	if id=="home" and inside():
		_pause_leave()
		return true
	if id!="site26":return false
	if g.next.is_valid() or g.ui.page!="" or g.hero.dead() or _pending:return true
	if inside():
		_lock()
		_routes()
	elif surface() and quest.explore.close!="":
		_lock()
		screen.site()
	return true

func _transition(which:String,_view:Dictionary) -> void:
	if which=="hell":
		if is_instance_valid(_host):
			_host.leaving=true
			g.haven22._route("side26","")
			_host=null
		g.ui.front.start_trip(g)
		g.daily_mode=false
		g.boost_active=false
		g._plan(5)
		g.fire.portal.clear()
		g.hero.fresh()
		g._prepare_magic()
		g.r25.resume()
		g.perks.fresh()
		g.fervor.reset()
		g.outing.trip={}
		g.fire.potions=int(quest.state.hell.active.get("potions",g.fire.potions))
	g.trail.active=false
	kind=which
	_pending=true
	_release()
	g.go(_enter)

func _enter() -> void:
	_pending=false
	var v:Dictionary=quest.street.view() if kind=="street" else quest.hell.view()
	g.mode="room"
	g.step_i=0
	g.hero.auto=true
	g.waves=[]
	g.wave_n=1
	g.bell_hp=0
	quest.actors.clear()
	g._load("crystal" if kind=="street" else v.room)
	g.effects.enter_room()
	g.hero.spot=g.room.keep_inside(Vector2(0,-2.8),g.hero.radius)
	g.hero.position=g.room.to_px(g.hero.spot)
	if kind=="street":
		g.room.street_tile(v.tile)
		_street_enemy=quest.street.spawn(g)
		_checkpoint=0.
	else:
		quest.enter_hell_room(g)
	_update_caption(v)
	g._camera(0.)
	g.cam.position=g._eye()
	g.ui.map21.set_site("路口")
	g.fervor.message(_place,1.6)

func _update_caption(v:Dictionary) -> void:
	if kind=="street":
		_place=v.name
		_hint=v.goal
		if v.phase=="fight":_hint+="，點路口可離開"
	else:
		_place=v.title
		_hint=v.goal

func _routes() -> void:
	var choices:=[]
	if kind=="street":
		var street:Dictionary=quest.street.view()
		for direction in street.exits:
			choices.append(["往"+direction,_walk.bind(direction)])
		var line:="%s　走過 %d／9 處\n%s"%[street.goal,street.visited.size(),street.text]
		screen._show(street.name,line,choices,Callable(),[street.home,_street_exit])
	else:
		var room:Dictionary=quest.hell.view()
		for dest in room.exits:
			var dir:String={-5:"北",5:"南",-1:"西",1:"東"}[int(dest)-int(room.cell)]
			choices.append([dir+"　"+quest.hell.ROOMS[dest][0],_move.bind(dest)])
		var line:="%s　已熄火 %d／2\n剩 %d 秒。回村後可從門口接續，不再扣道具。"%[room.goal,room.furnaces,ceili(room.seconds)]
		screen._show(room.title,line,choices,Callable(),["存檔回村",_pause_leave])

func _street_exit() -> void:
	if not checkpoint():
		_failed(_street_exit)
		return
	_retry=Callable()
	_leave(true)

func _walk(direction:String) -> void:
	if quest.street.move(direction):
		screen.close()
		_pending=true
		g.go(_enter)
	else:screen._show("還沒存好","還在原來的街口。",[])

func _move(cell:int) -> void:
	var result:Dictionary=quest.hell.move_to(cell)
	if not result.get("ok",false):
		screen._show("門沒開",result.reason,[])
		return
	screen.close()
	_pending=true
	g.go(_enter)

func _pause_leave() -> void:
	_retry=Callable()
	if not checkpoint():_failed(_pause_leave)
	elif not _pending:
		_release()
		_leave(false)

func _leave(resume_surface:bool) -> void:
	if kind=="street" and not quest.street.leave():
		screen._show("還沒存好","暫時留在這裡。",[])
		return
	_retry=Callable()
	if screen.visible:screen.close()
	g.ui.clear_page()
	_pending=true
	g.go(_town_return.bind(resume_surface))

func _town_return(resume_surface:bool) -> void:
	kind=""
	_pending=false
	g.ui.map21.set_site("")
	g.village(false)
	if resume_surface and g.keep.has("return21"):
		g.trail.press(g,"r21_return")

func checkpoint() -> bool:
	if _pending:return true
	if kind=="hell":
		var out:Dictionary=quest.hell_frame(g,0.,true)
		if out.has("return_to"):_finish(out)
		return out.get("ok",false)
	if kind=="street" and is_instance_valid(_street_enemy) and _street_enemy.alive:
		return quest.street.checkpoint(_street_enemy.get_meta("street26"),_street_enemy.hp,_street_enemy.spot)
	return true

func _finish(out:Dictionary) -> void:
	_pending=true
	g.go(_conclude.bind(out.outcome))

func _conclude(result:String) -> void:
	_town_return(false)
	_lock()
	var line:String={"won":"爐心裁縫倒下了。帶回熔心絲 3 份，收藏家的衣櫃裡有餘燼披風。","timeout":"爐火熄了，沒趕上。","fallen":"你在門裡倒下了。"}[result]
	screen._show("地獄之門",line,[])

func defeat(f:Node2D) -> void:
	var result:Dictionary=quest.on_death(f)
	if result.is_empty() or not result.get("ok",true):
		_failed(defeat.bind(f))
		return
	if _retry.is_valid():
		_retry=Callable()
		_release()
	f.set_meta("counted",true)
	if result.has("return_to"):_finish(result)
	elif inside():_update_caption(result)
	note(result)

func tick(dt:float) -> void:
	if _pending or g.next.is_valid():return
	if kind=="hell":
		quest.state.hell.active.potions=g.fire.potions
		var out:Dictionary=quest.hell_frame(g,dt)
		if out.has("return_to"):_finish(out)
		elif not out.get("ok",false):_failed(_retry_clock.bind(dt))
	elif kind=="street":
		if g.hero.dead():
			_leave(false)
			return
		_checkpoint+=dt
		if _checkpoint>=5.:
			_checkpoint=0.
			if not checkpoint():_failed(_retry_clock.bind(0.))
	elif surface():
		if not g.trail.restoring:quest.resume_hidden(g)
		quest.explore.tick(g.room,dt)
	g.ui.map21.set_site("路口" if inside() else "調查" if surface() and quest.explore.close!="" else "")

func _retry_clock(dt:float) -> void:
	_retry=Callable()
	_release()
	if kind=="hell":tick(dt)
	elif not checkpoint():_failed(_retry_clock.bind(dt))
