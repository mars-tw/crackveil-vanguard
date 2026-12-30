extends "res://scripts/room/room.gd"
const ATLAS:=preload("res://r21/atlas.gd")
const QUEST:=preload("res://r13/events.gd")
const BOX:=preload("res://r13/relics.gd")
const TONES:=["adcaff","c0bbef","9fc4d5","88d6bf","7ed1dc","ffac72","efe1fc","aeabff","acf1ff","ffd490"]
var map:=preload("res://r21/world.gd").new()
var atlas:=ATLAS.new()
var game:Node2D
var groups:={}
var tasks:={}
var boxes:={}
var next_card:=0
var weather:Color
var lamp:Sprite2D
var next_mark:=1
var patrol_clock:=0.
var patrols:={}
var residents:=preload("res://r23/residents.gd").new()
var _opening_trap:=-1
var check_distance:=0.
var turns:=preload("res://r23/turns.gd").new()
var following:=false
var lamplight:=preload("res://r23/lamplight.gd").new()
var _next_group:=-1
var _arriving:={}
var _arriving_group:=-1
var _read_at:=Vector2.INF
var goal:=0
var _last_zone:=-1
var _nav_wait:=0.0
var locks26:=preload("res://r26/field_link.gd").new()

func open_field(g:Node2D,s:Dictionary) -> void:
	game=g
	add_child(map)
	map.loader=ART.tex
	map.request.connect(encounter)
	map.camp_reached.connect(rest)
	map.travel.connect(travel)
	map.entered_zone.connect(zone)
	var level:int=g.run_n
	var key_id:=str(level)
	if not g.keep.has("routes23"):g.keep.routes23={}
	if s.is_empty():
		var route_seed:int=g.dice.randi()
		var previous:=int(g.keep.routes23.get(key_id,-1))
		if not g.voyage.run.is_empty():
			route_seed=int(g.voyage.run.seed)
			if g.voyage.run.weekly:previous=-1
		var variant:=map.setup(level,route_seed,previous)
		g.keep.routes23[key_id]=variant
	else:
		map.restore(s)
		patrols=s.get("patrols23",{}).duplicate()
		patrol_clock=clampf(float(s.get("patrol_clock23",0.)),0.,23.)
		if map.in_village:map.return_from_village()
		next_card=int(s.get("cards23",0))
		next_mark=int(s.get("mark23",1))
		_load_tasks(s.get("tasks23",{}))
	ground.free()
	stage.free()
	air.free()
	sky.free()
	sky=map.land.vista
	ground=map.ground
	stage=map.stage
	air=map.air
	plane.size=map.size
	plane.parallel=true
	plane.origin=map.origin
	var home:Dictionary=map.route.nodes[int(map.route.boss)]
	id=home.room
	meta={"px_per_m":40,"enter":[map.player.x,map.player.y],"boss":home.at,"occ":{},"lamps":[],
		"cam":{"pitch":asin(.725)},"seal":home.at,"walk":[-2000,2000,-2000,2000]}
	for c:Dictionary in home.columns:meta.occ[c.name]={"foot":c.at,"r":c.r}
	var dir:="res://art/rooms/%s/"%id
	moon=ART.tex(dir+"moon.png")
	pano=ART.tex(dir+"pano.png")
	moon_rect=Rect2(map.from_px(Vector2(0,map.size.y)),map.size/Vector2(40,29))
	weather=Color.from_string(TONES[level-1],Color.WHITE)
	key=Color.WHITE.lerp(weather,.32)
	add_mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	lamp=Sprite2D.new()
	lamp.texture=GLOW
	lamp.material=add_mat
	ground.add_child(lamp)
	for c in map.route.camps:
		var fire:=map.point(c)
		_fire(fire,1.18)
	map.land.stream(Rect2(map.to_px(map.player)-Vector2(780,500),Vector2(1560,1000)))
	for n:Dictionary in map.route.nodes:
		if n.id<map.route.boss and n.kind in ["pack","mini"]:
			goal+=int(n.energy24)
	goal=maxi(1,ceili(goal*.89))
	g.ui.add_child(atlas)
	atlas.setup(map)
	atlas.destination.connect(jump)
	map.changed.connect(atlas.refresh)
	atlas.expanded_changed.connect(_expanded)
	_refresh_lights(map.player)
	locks26.bind(self,s)
	_prepare_foes(map.player,true)
	if s.is_empty():residents.stage(self,map.player)
	game.r24.table._pool(game.wardrobe.active_job,game.run_n)

func _prepare_foes(p:Vector2,initial:=false) -> void:
	if not initial and p.distance_squared_to(_read_at)<36:return
	_read_at=p
	var nearest:=60.*60.
	var index:=-1
	for n:Dictionary in map.route.nodes:
		if not n.has("pack24") or map.done.has(int(n.id)) or map.pending.has(int(n.id)):continue
		var dist:=p.distance_squared_to(map.point(n))
		if dist<nearest:
			index=int(n.id)
			nearest=dist
	if _arriving_group>=0 and (p.distance_squared_to(map.point(map.route.nodes[_arriving_group]))>3600. or not game.coming.any(func(q):return q.size()>4 and q[4]==_arriving_group)):
		_arriving.clear()
		_arriving_group=-1
	if index==_next_group:return
	if _next_group>=0 and map.pending.has(_next_group) and p.distance_squared_to(map.point(map.route.nodes[_next_group]))<=3600.:
		_arriving=warmup.held.duplicate()
		_arriving_group=_next_group
	_next_group=index
	warmup.queue.clear()
	if index>=0:
		var folders:={}
		for entry:Dictionary in map.route.nodes[index].pack24:
			var k:String=entry.foe
			var d:Dictionary=game.FOE.book[k]
			var folder:String=d.get("rooms",{}).get(id,{}).get("art",d.art)
			if game.packs24.SKINS.has(entry.spec.unit):folder="res://art/monsters/"+str(entry.spec.unit)
			if folders.has(folder):continue
			folders[folder]=true
			var path:=folder+"/sheet.json"
			var view:=preload("res://scripts/actors/sheet_view.gd")
			if not view.books.has(folder):view.books[folder]=JSON.parse_string(FileAccess.get_file_as_string(path))
			for page in view.books[folder].pages:warmup._add(folder+"/"+page)
			Ears.prepare_foe(k,folder)
	for path in warmup.held.keys():
		if path not in warmup.queue:warmup.held.erase(path)
		else:warmup.queue.erase(path)
	if initial:
		for page in warmup.queue:warmup.held[page]=ART.tex(page)
		warmup.queue.clear()

func _exit_tree() -> void:
	if not warmup.inflight.is_empty():ResourceLoader.load_threaded_get(warmup.inflight)
	if is_instance_valid(atlas):atlas.queue_free()

func _expanded(open:bool) -> void:
	if open:
		game.r25.cancel()
		following=false
	game.trail.expanded=open
	game.ui.stick=Vector2.ZERO
	game.ui.stick_id=-99
	for finger in game.ui.hot.keys():game.ui._cancel_touch(finger)

func _refresh_lights(p:Vector2) -> void:
	meta.lamps.clear()
	for l:Dictionary in map.land._lights.get(map.here,[]):
		var c:=Color.from_string(l.tone,Color.WHITE)
		meta.lamps.append({"at":[l.at[0],l.at[1],2.4],"range":6.4,"energy":2.5,"color":[c.r,c.g,c.b],"flicker":true})
	for at in fires:
		if p.distance_squared_to(at)<256:
			meta.lamps.append({"at":[at.x,at.y,1.6],"range":5.6,"energy":3.5,"color":[1,.5,.2],"flicker":true})

func light_at(px:Vector2) -> Color:
	var p:=map.from_px(px)
	var c:=key*.32
	for l:Dictionary in meta.lamps:
		var d:=p.distance_squared_to(Vector2(l.at[0],l.at[1]))
		c+=Color(l.color[0],l.color[1],l.color[2])*(.28/(1.+d*.18))
	return c

func ambient_at(p:Vector2) -> PackedVector3Array:
	var c:=light_at(to_px(p))
	var v:=Vector3(c.r,c.g,c.b)*.64
	return PackedVector3Array([v,v,v*1.28,v*.51,v*1.06,v*.91])

func carry(at:Vector2,far:float,power:float) -> void:
	lamp_at=at
	lamp.position=to_px(at)
	lamp.scale=Vector2(194,125)*far/GLOW.get_size()
	lamp.modulate=Color(1,.55,.23,power*(.23+.02*sin(clock*9.1)))

func keep_inside(p:Vector2,r:float) -> Vector2:
	return map.nav.nearest(p,r)

func blocked(p:Vector2,grow:=0.0) -> bool:
	return not map.nav.contains(p,grow)

func snap_pillar(n:String) -> void:
	map.break_column(n)
	parts.erase(n)

func door_at() -> Vector2:
	return map.point(map.route.nodes[int(map.route.boss)])

func door_step() -> Vector2:
	return door_at()

# 跟技能自動瞄準一樣，只考慮近身、清醒的對手。每幀只找一次。
func _clear_sightlines(who:Vector2,dt:float) -> void:
	var hero_px:=to_px(who)
	var enemy_px:=Vector2.INF
	var nearest:=36.0
	if game.boss and game.boss.alive:
		var gap:=who.distance_squared_to(game.boss.spot)
		if gap<nearest:
			nearest=gap
			enemy_px=to_px(game.boss.spot)
	for foe in game.foes:
		if not foe.alive or not foe.get_meta("awake",true):continue
		var gap:=who.distance_squared_to(foe.spot)
		if gap<nearest:
			nearest=gap
			enemy_px=to_px(foe.spot)
	for k in map.land.live:
		for item in map.land.live[k]:
			if item.get_meta("foot23",false):
				_fade_cover(item,item.position,hero_px,enemy_px,dt)
	# 門的原點在圖中央，腳點在 panel。只淡化門體，保留指示字與碎片格。
	if is_instance_valid(locks26.door_sprite) and locks26.door_sprite.visible:
		_fade_cover(locks26.door_sprite,locks26.panel.position,hero_px,enemy_px,dt)

func _fade_cover(sprite:Sprite2D,foot:Vector2,hero_px:Vector2,enemy_px:Vector2,dt:float) -> void:
	if not sprite.texture:return
	var span:=sprite.texture.get_size()*sprite.scale.abs()
	var bounds:=Rect2(foot-Vector2(span.x*.42,span.y),Vector2(span.x*.84,span.y))
	var covered:=bounds.has_point(hero_px) or bounds.has_point(enemy_px)
	sprite.modulate.a=move_toward(sprite.modulate.a,.32 if covered else 1.,dt*5.)

func tick(dt:float,eye:Vector2,who:Vector2) -> void:
	clock+=dt
	dark=move_toward(dark,dark_to,dt*1.6)
	map.modulate=Color.WHITE.lerp(Color(.38,.41,.55),dark)
	for f in flames:f.frame=(int(clock*24)+int(f.get_meta("seed")))%48
	atlas.visible=game.ui.page=="" and not game.hero.dead() and not game.won and game.fade_to>0
	if game.hero.dead() or game.fade_to<1 or game.won:return
	var old:=map.here
	map.tick(who,eye,get_viewport_rect().size/game.cam.zoom)
	_prepare_foes(who)
	if map.land._textures.inflight.is_empty() or not warmup.inflight.is_empty():warmup.pump()
	if old!=map.here:_refresh_lights(who)
	if map.here>=0 and map.here<int(map.route.boss) and map.visited.has(map.here):
		next_mark=maxi(next_mark,map.here+1)
	_clear_sightlines(who,dt)
	if game.mode=="room" and dt>0:
		for k in tasks.keys():
			var q:RefCounted=tasks[k]
			_task(k,q.tick(dt,game.wardrobe.purse,who.distance_to(map.point(map.route.nodes[k]))<4.6))
		locks26.tick(self,dt)
		if next_card<game.plan.rooms.size() and game.ui.page=="" and local_count()==0 and game.loot.is_empty() and not game.owed and map.energy>=int((next_card+1)*84./game.plan.rooms.size()):
			var d:Dictionary=game.plan.rooms[next_card]
			game.step_i=next_card
			next_card+=1
			game.trail.took_loot=false
			game.owed=d.has("loot") or d.get("cards",false)
			if d.has("loot"):game._drop(d.loot,who+Vector2(1,0))
			elif game.owed:game._offer()

func local_count() -> int:
	return residents.local_count(self)

func placed63(f:Node2D) -> void:
	residents.placed(self,f)
	lamplight.hold_guard(self,f)

func admit63() -> void:
	residents.admit(self)

func on_alert63() -> void:
	E.place.emit(id,"battle")

func sleep_far(dt:float) -> void:
	residents.update(self,dt)
	check_distance-=dt
	if check_distance>0:return
	check_distance=.35
	for f in game.foes.duplicate():
		if f==game.boss or not f.alive or f.spot.distance_squared_to(game.hero.spot)<=residents.SLEEP_RADIUS*residents.SLEEP_RADIUS:continue
		if game.journey.quest.special(f):continue
		if f.has_meta("keeper26"):
			locks26.save_live()
			locks26.active.erase(f.get_meta("keeper26"))
		elif not f.has_meta("r24_echo") and not f.has_meta("r11_minion"):
			var spec:Dictionary=f.get_meta("spec23",{}).duplicate(true)
			spec.rest_hp=[f.hp,f.hp_max]
			game.coming.append([f.kind,f.spot,"home" if f.has_meta("resident63") else "field",game.clock,int(f.get_meta("point23",-1)),spec])
		game.foes.erase(f)
		f.queue_free()

func zone(index:int,title:String) -> void:
	weather=Color.from_string(TONES[game.run_n-1],Color.WHITE)
	key=Color.WHITE.lerp(weather,[.24,.38,.30][index])
	if index!=_last_zone and not game.first.quiet(game):game.fervor.message(title,1.65)
	_last_zone=index

func rest(_id:int,at:Vector2) -> void:
	following=false
	game.fire.spot=at
	game.fire.near_fire=true
	game.fire._rest(game)

func travel(to:String,_stone:int,_state:Dictionary) -> void:
	if to=="village":
		game.trail.home_from_fire(game)
		if game.trail.active:map.in_village=false

func _queue_foe(k:int,kind:String,at:Vector2,spec:Dictionary={}) -> void:
	groups[k]=int(groups.get(k,0))+1
	var standing:bool=map.route.nodes[k].kind in residents.STAND
	var delay:=0. if standing else minf(.50,float(groups[k]-1)*.030)
	game.coming.append([kind,at,"home" if standing else "field",game.clock+delay,k,spec])

func encounter(n:Dictionary) -> void:
	var k:=int(n.id)
	match n.kind:
		"boss":
			if game.owed or not game.loot.is_empty():
				map.release_point(k)
				map._encountering=-1
				return
			game._field_boss()
		"pack","mini":
			for q in n.group:_queue_foe(k,q.foe,Vector2(q.at[0],q.at[1]),q.get("spec",{}))
		"elite":
			if k!=_opening_trap:
				map.release_point(k)
				return
			var group:=residents.trap_group(self,n)
			if group.is_empty():
				map.release_point(k)
				game.fervor.message("先退開一點，再啟動陷阱。",1.5)
				return
			lamplight.ignite(self,k)
			for q in group:_queue_foe(k,q.foe,Vector2(q.at[0],q.at[1]),q.spec)
			map.land.invalidate(k)
			map.changed.emit()
			following=false
			E.place.emit(id,"battle")
			E.ui.emit("card_pick")
			if lamplight.until<=clock:
				game.fx.reveal_pillar(map.point(n),Color(1.,.32,.12),1.55,.6)
				game.fervor.message("陷阱開了，先躲開菁英的第一擊！",1.8)
			game.trail.interrupt(game)
		"event":
			var q:=QUEST.new(n.event,map.seed_value+k)
			tasks[k]=q
			_task(k,q._result())
		"chest","vault":
			var box:=BOX.new(map.seed_value+k)
			boxes[k]=box
			_box(k,box.use(n.loot))

func _reinforce(k:int,wave:Dictionary) -> void:
	for kind in wave:
		for i in int(wave[kind]):
			var a:=float(groups.get(k,0))*2.4
			_queue_foe(k,kind,keep_inside(map.point(map.route.nodes[k])+Vector2.from_angle(a)*3.7,.6))

func _box(k:int,out:Dictionary) -> void:
	_reinforce(k,out.spawn)
	if out.loot.is_empty():
		game.fervor.message(out.text,1.8)
		return
	boxes.erase(k)
	_reward(k,int(out.loot.gold),int(out.loot.sand))

func _reward(k:int,gold:int,sand:int) -> void:
	if not map.resolve(k):return
	if map.route.nodes[k].kind in ["chest","vault"]:game.r24.roll_at(game,"chest",map.point(map.route.nodes[k]))
	game.wardrobe.purse.gold+=gold
	game.wardrobe.purse.sand+=sand
	game.run_gold+=gold
	game.run_sand+=sand
	game.energy.bonus_count+=1
	game.fx.reveal_pillar(map.point(map.route.nodes[k]),Color(1,.7,.28),1.2,1.2)
	if k==lamplight.cache_id(map) and lamplight.can_light(map):
		game.fx.reveal_pillar(game.hero.spot,Color(.27,1.,.91),1.5,1.4)
	game.fervor.message("金幣＋%d　鍛砂＋%d"%[gold,sand],2.1)
	E.ui.emit("card_pick")
	game.trail.interrupt(game)

func _task(k:int,out:Dictionary) -> void:
	if not out.spawn.is_empty():_reinforce(k,out.spawn)
	if out.status in ["won","failed","skipped"]:
		tasks.erase(k)
		map.resolve(k)
		game.run_gold+=int(out.delta.gold)
		game.run_sand+=int(out.delta.sand)
		if out.status=="won":
			game.energy.amount=mini(game.energy.goal,game.energy.amount+ceili(goal*.06))
			game.energy.bonus_count+=1
			game.fx.reveal_pillar(map.point(map.route.nodes[k]),Color(.4,1,.84),1.5,1.2)
		game.fervor.message(out.text,2.4)
		game.trail.interrupt(game)

func hint() -> String:
	if game.mode!="room":return ""
	if residents.trap(self)>=0:return "開啟怪物陷阱"
	if tasks.has(map.here) and map.player.distance_to(map.point(map.route.nodes[map.here]))<4.6:
		var v:Dictionary=tasks[map.here].view()
		if v.options.size():return v.options[0].label
		return ""
	var text:=map.action_hint()
	if text=="打開寶箱" and map.here==lamplight.cache_id(map) and lamplight.can_light(map):
		return "開箱取鎮魂燈"
	if text=="領取寶庫藏品" and map.here>=0 and map.route.nodes[map.here].get("loot","")=="c04":
		return "開啟守箱陷阱"
	return text

func chest_at(screen:Vector2) -> int:
	if not map.below() or map.here<0 or game.mode!="room" or game.won or game.hero.dead():return -1
	var id:int=map.here
	if id not in [lamplight.cache_id(map),lamplight.den_id(map)+1]:return -1
	if map.action_hint()!="打開寶箱" or map.pending.has(id) or map.done.has(id):return -1
	var n:Dictionary=map.route.nodes[id]
	if n.kind!="chest" or n.get("loot","") not in ["c01","c03"]:return -1
	var pos:=map.point(n)
	if map.nav._hit(game.hero.spot,pos-game.hero.spot,.05).x<1.:return -1
	var foot:Vector2=game.to_screen(to_px(pos))
	var scale_px:float=game.cam.zoom.x
	var area:=Vector2(116,112)*scale_px
	return id if Rect2(foot-Vector2(area.x*.5,area.y*.84),area).has_point(screen) else -1

func jump(id_:int) -> void:
	if game.mode!="room" or game.hero.dead() or not map.jump_to(id_):return
	var p:=map.player
	following=false
	game.hero.spot=p
	game.hero.position=to_px(p)
	game.hero.speed=0
	game.ui.stick=Vector2.ZERO
	game.cam.position=game._eye()
	game.fx.reveal_pillar(p,Color(.2,.68,1.),1.5,1.)
	_refresh_lights(p)
	_prepare_foes(p)
	residents.stage(self,p)
	map.land.stream(Rect2(game.cam.position-get_viewport_rect().size/game.cam.zoom*.5,get_viewport_rect().size/game.cam.zoom))
	game.fervor.message("地下迷宮" if map.below() else "回到地面" if id_==int(map.route.stairs) else "已抵達傳送石",1.6)
	game.trail.interrupt(game)

func interact(option:=0) -> void:
	if game.mode!="room" or game.hero.dead() or game.won or game.trail.restoring:return
	var trap_id:=residents.trap(self)
	if trap_id>=0:
		if option==0:
			_opening_trap=trap_id
			map._issue(trap_id)
			_opening_trap=-1
		return
	if map.transfer_id()>=0:
		jump(map.transfer_id())
		return
	if map.action_hint()=="選擇傳送地點":
		atlas.set_expanded(true)
		return
	var k:=map.here
	if tasks.has(k):
		var v:Dictionary=tasks[k].view()
		if option<v.options.size():
			var out:Dictionary=tasks[k].act(v.options[option].id,game.wardrobe.purse)
			if out.phase==v.phase:game.fervor.message(out.text,2.)
			_task(k,out)
		return
	if map.near_camp>=0 and not game.fire.ready_to_travel:
		game.fire._rest(game)
		if not game.fire.ready_to_travel:return
	var msg:=map.action_hint()
	if not map.interact():
		if msg!="":game.fervor.message(msg,1.6)
	elif not map.in_village:
		if msg in ["拿取寶庫鑰匙","用鑰匙開門","啟動傳送石"]:
			game.trail.interrupt(game)
			game.fervor.message({"拿取寶庫鑰匙":"拿到鑰匙了，去找上鎖的門","用鑰匙開門":"寶庫開了","啟動傳送石":"已啟動。靠近石碑，打開地圖互傳"}[msg],2.)

func defeat(f:Node2D) -> void:
	if locks26.defeat(self,f):return
	var k:=int(f.get_meta("point23",-1))
	if not groups.has(k):return
	groups[k]-=1
	if groups[k]<=0:groups.erase(k)
	if boxes.has(k):_box(k,boxes[k].curse_kill())
	elif tasks.has(k):_task(k,tasks[k].act("kill",game.wardrobe.purse))
	elif not groups.has(k) and map.pending.has(k):
		if map.route.nodes[k].kind=="mini":_reward(k,48+game.run_n*5,3)
		else:map.resolve(k)
		game.seals+=1
		game._record14("rooms")
		game._record14("seal")
		game.hero.hp=minf(game.hero.hp_max,game.hero.hp+game.hero.hp_max*.095)
		game.fervor.message("這區清乾淨了　回復生命",1.4)
		E.place.emit(id,"explore")

func snapshot() -> Dictionary:
	locks26.save_live()
	var s:=map.snapshot()
	s.player=[game.hero.spot.x,game.hero.spot.y]
	s.energy=game.energy.percent()
	s.cards23=next_card
	s.patrols23=patrols.duplicate()
	s.patrol_clock23=patrol_clock
	s.mark23=next_mark
	s.tasks23={}
	for k in tasks:
		var q:RefCounted=tasks[k]
		s.tasks23[str(k)]=[q._phase,q._remaining,q._hits,q._time,q._held,q._roll]
	return s

func _load_tasks(saved:Dictionary) -> void:
	for key_id in saved:
		var k:=int(key_id)
		var q:=QUEST.new(map.route.nodes[k].event,map.seed_value+k)
		var row:Array=saved[key_id]
		q._phase=row[0]
		q._node=q._states[q._phase]
		q._remaining=int(row[1])
		q._hits=int(row[2])
		q._time=float(row[3])
		q._held=float(row[4])
		q._roll=int(row[5])
		tasks[k]=q
		map.pending[k]=true

func resume_foe(k:int) -> void:
	if k<0:return
	map.pending[k]=true
	groups[k]=int(groups.get(k,0))+1
	var n:Dictionary=map.route.nodes[k]
	if n.kind in ["chest","vault"]:
		if not boxes.has(k):
			boxes[k]=BOX.new(map.seed_value+k)
			boxes[k].use(n.loot)
		boxes[k]._guards=groups[k]

func steer(f:Node2D) -> void:
	if float(f.get_meta("turn23",0.))>clock:
		if f.has_meta("via23"):
			f.goal=f.get_meta("via23")
			f.may=false
		return
	f.set_meta("turn23",clock+.25)
	if f.has_meta("via23"):f.remove_meta("via23")
	if map.nav._hit(f.spot,f.goal-f.spot,f.radius).x>=1:return
	var dir:Vector2=f.spot.direction_to(f.goal)
	var best:=-INF
	var step:Vector2=f.spot
	for a in [.52,-.52,1.05,-1.05,1.57,-1.57,2.1,-2.1]:
		var v:=dir.rotated(a)*2.8
		var q:Vector2=f.spot+v*maxf(0,map.nav._hit(f.spot,v,f.radius).x-.02)
		var rank:=q.distance_to(f.spot)-q.distance_to(f.goal)
		if map.nav._hit(q,f.goal-q,f.radius).x>=1:rank+=5
		if rank>best:
			step=q
			best=rank
	f.set_meta("via23",step)
	f.goal=step
	f.may=false

func navigate(e:RefCounted) -> void:
	if game.boss or game.hero.dead() or not e.target.is_finite():
		lamplight.hide_path()
		following=false
		return
	if lamplight.at_goal(self):
		lamplight.hide_path()
		e.target=Vector2.INF
		following=false
		return
	var p:Vector2=game.hero.spot
	e.target=turns.turn(map,p,e.target,game.hero.radius,clock)
	lamplight.illuminate(self,e.target)
	if not e.target.is_finite():
		following=false
		return
	if following:
		e.hint="帶路中，推搖桿接手"
	elif game.run_n==1 and game.kills==0 and p.distance_to(e.target)>5.:
		e.hint="點箭頭帶路，靠近怪物自動打"

func follow_input(stick:Vector2) -> Vector2:
	if not following:return stick
	var target:Vector2=game.energy.target
	if not stick.is_zero_approx() or game.ui.stick_id!=-99 or game.ui.page!="" or game.boss or not target.is_finite() or game.fire.portal.left>0:
		following=false
		return stick
	if game.hero.spot.distance_squared_to(target)<.64:
		following=false
		return stick
	for f in game.foes:
		if f.alive and f.spot.distance_squared_to(game.hero.spot)<12.25 and map.nav._hit(game.hero.spot,f.spot-game.hero.spot,.05).x>=1.:
			following=false
			return stick
	return game.hero.spot.direction_to(target)

func guide(e:RefCounted,_dt:float) -> void:
	locks26.guide(self,e)
