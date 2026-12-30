extends RefCounted
const Gates := preload("res://r26/gates.gd")
const Combat := preload("res://r26/combat.gd")
const KEEPER_STAGE := 32.0 # 與街區可見前的載入距離一致，保留 40 公尺回收緩衝。
const KEEPER_ALERT := 8.0
var combat := Combat.new()
var keys: RefCounted
var active := {}
var panel: Node2D
var slots := []
var door_sprite: Sprite2D
var count_text: Label
var last_have := -1
var nav_goal := Vector2.INF
var nav_node := -1
var nav_label := ""
var nav_floor := 0
var nav_text := ""
var _from := -1
var _steps := {}
var _dist := {}
var _parents := {}
var _recheck := 0.0
var _was_open := false
var _was_unlocked := false
var eclipse_hint := false
var rumours := ["舊市打烊了，還有人在換燈芯。","城牆上有人沿著壁畫巡夜。","鐘樓下的石頭，敲起來有兩種聲音。"]

func bind(field, saved: Dictionary) -> void:
	var g = field.game
	var w = field.map
	keys = Gates.new(g.keep,g.home_lamp)
	eclipse_hint = int(w.route.stage)==3 and g.rift_tier>=2 and not g.daily_mode
	var request = keys.state.get("challenge",false)
	var replay: bool = saved.is_empty() and (request == true if request is bool else int(request)==int(w.route.stage))
	if not keys.begin(w.route,w.seed_value,replay,g.voyage.run):
		push_error("R26 無法安排守鑰者")
		return
	if replay and g.voyage.run.is_empty(): keys.state.erase("challenge")
	if saved.get("legacy_boss26",false): keys.gate.bypass = true
	for spec in keys.gate.specs:
		if spec.taken: continue
		var site: Dictionary = w.route.nodes[int(spec.node)]
		var origin: Vector2 = w.point(site)
		spec.at = [origin.x,origin.y]
		spec.zone = w.route.zones[int(site.zone)]
		if spec.has("pos"):
			var pos := Vector2(spec.pos[0],spec.pos[1])
			if not pos.is_finite() or pos.x>float(w.route.depth_x) or not w.nav.contains(pos,.1) or w._locate(pos)==int(w.route.boss):
				spec.erase("pos")
	keys.charge(int(w.energy))
	w.set_meta("chapter26",self)
	_mount(w)
	_sync(w)

func _mount(w) -> void:
	panel = Node2D.new()
	w.stage.add_child(panel)
	var mark: Array = w.route.boss_gate
	panel.position = w.to_px(Vector2(mark[0],mark[1]))
	door_sprite = Sprite2D.new()
	panel.add_child(door_sprite)
	door_sprite.position.y = -113
	door_sprite.scale = Vector2.ONE*0.50
	var n: int = keys.door().need
	for i in n:
		var shard := Sprite2D.new()
		shard.texture = w.tex("res://r26/art/shard.png")
		shard.scale = Vector2.ONE*0.098
		shard.position = Vector2((i-(n-1)*.5)*48,-105)
		panel.add_child(shard)
		slots.append(shard)
	count_text = Label.new()
	count_text.position = Vector2(-140,-188)
	count_text.size = Vector2(280,40)
	count_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_text.add_theme_font_override("font",w.font_face())
	count_text.add_theme_font_size_override("font_size",25)
	count_text.add_theme_constant_override("outline_size",7)
	count_text.add_theme_color_override("font_outline_color",Color("180f18"))
	panel.add_child(count_text)

func _sync(w) -> void:
	var d: Dictionary = keys.door()
	if d.have == last_have: return
	last_have = d.have
	door_sprite.texture = w.tex("res://r26/art/gate_open.png" if d.ready else "res://r26/art/gate_closed.png")
	for i in slots.size():
		slots[i].visible = not d.ready
		slots[i].modulate = Color.WHITE if i < d.have else Color(.26,.33,.44,.9)
	count_text.text = "王門已開" if d.ready else "王門碎片還差 %d 塊" % d.missing
	w.boss_ready = d.ready
	w._rebuild()
	w.land.invalidate(int(w.route.boss))
	w.changed.emit()

func _keeper_site(w, hero:Vector2, site:Vector2) -> Vector2:
	var safe:Vector2=w.nav.nearest(site,1.28)
	if safe.distance_squared_to(hero)>=16.:return safe
	var direction := hero.direction_to(safe)
	if direction.is_zero_approx():direction=Vector2.UP
	for dist in [4.8,3.5,2.7,2.3]:
		for n in 16:
			var candidate:Vector2=hero+direction.rotated(n*TAU/16.)*dist
			if w.nav.contains(candidate,1.28) and w.nav._hit(hero,candidate-hero,.1).x>=1.:
				return candidate
	return safe

func _engage(w, hero:Vector2, f:Node2D) -> void:
	if not f.alive:return
	var delta:Vector2=hero-f.spot
	if w.below() or delta.length_squared()>16.*16.:
		f.set_meta("awake",false)
		f.may=false
	elif not f.get_meta("awake",false) and (delta.length_squared()<=KEEPER_ALERT*KEEPER_ALERT or f.hp<f.hp_max):
		if w.nav._hit(f.spot,delta,.05).x>=1.:
			f.set_meta("awake",true)
			f.rest=maxf(f.rest,1.35)

func tick(field,dt: float) -> void:
	var w = field.map
	var g = field.game
	if g.mode != "room" or dt <= 0 or g.hero.dead() or g.trail.restoring: return
	_recheck -= dt
	if _recheck<=0. and not w.below():
		_recheck = .75
		_reconcile(field)
	var pct: int = g.energy.percent()
	if w.energy != pct: w.set_energy(pct)
	var fresh: Array = keys.charge(pct)
	for spec in keys.living():
		if active.has(spec.id) and is_instance_valid(active[spec.id]) and not active[spec.id].is_queued_for_deletion():
			_engage(w,g.hero.spot,active[spec.id])
			continue
		var pos := Vector2(spec.at[0],spec.at[1])
		if spec.has("pos"): pos = Vector2(spec.pos[0],spec.pos[1])
		if w.below() or pos.distance_squared_to(g.hero.spot)>KEEPER_STAGE*KEEPER_STAGE:continue
		if not spec.has("pos"):pos=_keeper_site(w,g.hero.spot,pos)
		g._spawn([spec.kind,field.keep_inside(pos,1.28),"field",g.clock,-1])
		var f = g.foes.back()
		combat.attach(g,f,spec)
		f.set_meta("keeper26",spec.id)
		if spec.has("health"): f.hp = clampf(float(spec.health),.01,f.hp_max)
		f.set_meta("awake",false)
		_engage(w,g.hero.spot,f)
		active[spec.id] = f
	if not fresh.is_empty():
		var guard: Dictionary = fresh[0]
		g.fervor.message("%s現身了，點箭頭去%s。"%[guard.name,guard.zone],2.0)
		g.trail.interrupt(g)
		w.changed.emit()

func save_live() -> void:
	for spec in keys.living():
		if active.has(spec.id):
			var f = active[spec.id]
			if is_instance_valid(f):
				spec.health = maxf(.01,f.hp)
				spec.pos = [f.spot.x,f.spot.y]

func defeat(field,f) -> bool:
	if not f.has_meta("keeper26"): return false
	var uid := str(f.get_meta("keeper26"))
	if keys.defeated(uid):
		active.erase(uid)
		_sync(field.map)
		var d: Dictionary = keys.door()
		var g = field.game
		if keys.level==3 and g.rift_tier>=2 and not g.daily_mode and d.have==1 and f.kind=="r9_e03_monk":
			g.eclipse_ready=true
			g.fervor.message("第一塊王門碎片到手。月亮怎麼不見了？",2.6)
		else:
			g.fervor.message("碎片湊齊，王門開了！" if d.ready else "拿到王門碎片，還差 %d 塊。" % d.missing,2.)
		field.game.trail.interrupt(field.game)
	return true

func _reconcile(field) -> void:
	var w = field.map
	var g = field.game
	if keys.gate.bypass or g.energy.goal<=0: return
	var complete := true
	var found := false
	for k in range(1,int(w.route.boss)):
		if w.route.nodes[k].kind not in ["pack","mini"]: continue
		found = true
		if w.done.has(k): continue
		complete = false
		if not w.pending.has(k): continue
		var live := false
		for f in g.foes:
			if int(f.get_meta("point23",-1))==k and (f.alive or not f.has_meta("counted")):
				live = true
				break
		if not live:
			for q in g.coming:
				if q.size()>4 and int(q[4])==k:
					live = true
					break
		if not live:
			field.groups.erase(k)
			w.release_point(k)
			if w._encountering==k: w._encountering=-1
	if complete and found:
		var threshold := int(keys.gate.specs.back().threshold)
		if g.energy.percent()<threshold:
			g.energy.amount = maxi(g.energy.amount,ceili(g.energy.goal*threshold*.01))

func _routes(w, origin: int) -> void:
	if _from==origin and _was_open==w.boss_ready and _was_unlocked==w.unlocked: return
	_from = origin
	_was_open = w.boss_ready
	_was_unlocked = w.unlocked
	_steps.clear()
	_dist.clear()
	_parents.clear()
	var queue := [origin]
	_dist[origin] = 0
	_steps[origin] = origin
	var cursor := 0
	while cursor<queue.size():
		var k: int = queue[cursor]
		cursor+=1
		for id in w._neighbors[k]:
			if _dist.has(id): continue
			if id==int(w.route.vault) and not w.unlocked: continue
			if id==int(w.route.boss) and not w.boss_ready: continue
			_steps[id] = id if k==origin else _steps[k]
			_parents[id] = k
			_dist[id] = _dist[k]+1
			queue.append(id)

func guidance_path() -> Array:
	if not nav_goal.is_finite() or not _dist.has(nav_node): return []
	var path: Array = [nav_node]
	var k := nav_node
	while k!=_from:
		if not _parents.has(k): return []
		k = _parents[k]
		path.push_front(k)
	return path

func _goal(w,e,node:int,label:String,text:String,at:=Vector2.INF) -> void:
	var p: Vector2 = w.point(w.route.nodes[node]) if not at.is_finite() else at
	if at.is_finite() and (node<0 or p.distance_squared_to(w.center(w.route.nodes[node]))>225.):
		node=w._locate(p)
	var changed := node!=nav_node or label!=nav_label
	nav_goal=p
	nav_node=node
	nav_label=label
	nav_text=text
	e.hint=text
	var hop: int = _steps.get(node,node)
	e.target = p if hop==node else w.center(w.route.nodes[hop])
	if changed: w.changed.emit()

func _mob(field,k:int) -> Vector2:
	var g = field.game
	var hero:Vector2=g.hero.spot
	var spot:=Vector2.INF
	var best:=INF
	for f in g.foes:
		if not f.alive or int(f.get_meta("point23",-1))!=k: continue
		var d:float=hero.distance_squared_to(f.spot)
		if d<best:
			spot=f.spot
			best=d
	if spot.is_finite():return spot
	for q in g.coming:
		if q.size()>4 and int(q[4])==k:
			var d:float=hero.distance_squared_to(q[1])
			if d<best:
				spot=q[1]
				best=d
	return spot

func _underground(field,e) -> void:
	var w = field.map
	var light:RefCounted=field.lamplight
	var nest:int=light.den_id(w)
	var action: String=w.action_hint()
	if not w.done.has(nest):
		var active_nest:bool=w.pending.has(nest)
		var near:bool=not active_nest and field.residents.trap(field)==nest
		if not active_nest and not light.has_light(w):
			var cache:int=light.cache_id(w)
			var guide:="先取鎮魂燈，開陷阱時能定住敵人"
			if w.here==cache and action=="打開寶箱":guide="點木箱，取出鎮魂燈"
			elif near:guide="直接開陷阱，或跟箭頭先取燈"
			_goal(w,e,cache,"鎮魂燈",guide)
			return
		var text := "打倒巢裡的精英" if active_nest else "跟著藍火走，到紅圈開陷阱"
		if near:text="點「開啟怪物陷阱」，燈會定住敵人"
		if active_nest and light.until>field.clock:
			text="鎮魂燈定住敵人，趁現在攻擊！"
		_goal(w,e,nest,"精英巢",text,_mob(field,nest) if active_nest else Vector2.INF)
	elif not w.done.has(nest+1):
		var guarded: bool=w.pending.has(nest+1)
		var text := "打倒寶箱守衛" if guarded else "巢穴清空了，去開金箱拿鍛砂"
		if not guarded and w.here==nest+1 and action=="打開寶箱":text="點金箱拿金幣和鍛砂"
		_goal(w,e,nest+1,"巢後寶箱",text,_mob(field,nest+1) if guarded else Vector2.INF)
	else:
		_goal(w,e,nest+3,"地面出口","到光門，點「穿過光門回地面」")

func guide(field,e) -> void:
	var g = field.game
	var w = field.map
	var p:Vector2=g.hero.spot
	var d:Dictionary=keys.door()
	keys.hints.guide(e,keys.level,d)
	nav_floor=int(w.below())
	var origin:int=w._source
	if origin<0 or int(w.route.nodes[origin].get("below",false))!=nav_floor:
		origin=w._locate(p)
	_routes(w,origin)
	if g.boss:
		_goal(w,e,int(w.route.boss),"首領","躲開預警，打倒首領。",g.boss.spot)
		e.target=Vector2.INF
		return
	if not g.loot.is_empty() and int(g.loot.at.x>float(w.route.depth_x))==nav_floor:
		_goal(w,e,-1,"裝備","撿起裝備，再繼續前進。",g.loot.at)
		return
	if nav_floor==1:
		_underground(field,e)
		return
	for f in g.journey.quest.actors.values():
		if is_instance_valid(f) and f.alive and f.has_meta("hidden26"):
			_goal(w,e,-1,"隱藏王","打倒隱藏王，暫停可回村",f.spot)
			return
	if field.tasks.has(w.here) and p.distance_to(w.point(w.route.nodes[w.here]))<4.6:
		_goal(w,e,int(w.here),"事件",field.tasks[w.here].view().text)
		e.target=Vector2.INF
		return
	if d.ready:
		_goal(w,e,int(w.route.boss),"王門","王門已開，點箭頭前往首領")
		return
	var guard := {}
	var where:=Vector2.INF
	var best:=INF
	for spec in keys.living():
		var loc:Array=spec.get("pos",spec.at)
		var pos:=Vector2(loc[0],loc[1])
		var actor=active.get(spec.id)
		if is_instance_valid(actor) and actor.alive: pos=actor.spot
		var score:float=p.distance_squared_to(pos)
		if score<best:
			best=score
			where=pos
			guard=spec
	var prefix:="王門碎片 %d／%d　"%[d.have,d.need]
	if not guard.is_empty():
		var target:="打倒%s"%str(guard.name)
		if best>144.:target="%s找%s"%[guard.zone,guard.name]
		_goal(w,e,int(guard.node),guard.name,prefix+target,where)
		return
	var pick:=-1
	var score:=INF
	for k in range(1,int(w.route.boss)):
		if w.route.nodes[k].kind not in ["pack","mini"] or w.done.has(k) or not _dist.has(k):continue
		var cost:float=float(_dist[k])*1000.+p.distance_to(w.point(w.route.nodes[k]))
		if cost<score:
			score=cost
			pick=k
	if pick<0:
		nav_goal=Vector2.INF
		nav_node=-1
		nav_label=""
		nav_text=prefix+"等待守鑰者現身"
		e.hint=nav_text
		return
	var at:=_mob(field,pick) if w.pending.has(pick) else Vector2.INF
	var goal:="打怪 %d%%／%d%%"%[g.energy.percent(),d.next]
	if w.action_hint() in ["拿取寶庫鑰匙","用鑰匙開門","先找寶庫鑰匙"]:
		goal="寶庫鑰匙不開王門"
	_goal(w,e,pick,"怪群",prefix+goal,at)
	if at.is_finite() and p.distance_squared_to(at)<5.0 and e.idle<5.0:e.target=Vector2.INF

func status() -> String:
	return keys.hints.status(keys.door())

func objective() -> String:
	return nav_text if nav_text!="" else keys.hints.objective(keys.level,keys.door())

func rumour() -> String:
	if keys.hints.mode() == "關" or keys.level > rumours.size(): return "走過的路會亮起來。"
	if eclipse_hint and keys.door().have==0:
		return "傳聞　送行人若第一個倒下，鐘樓上就看不見月亮了。"
	return "傳聞　" + rumours[keys.level-1]
