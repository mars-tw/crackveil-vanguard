extends RefCounted
## 與角色一起原子存檔。中斷讀最近戰況，死亡只取已點燃的營火。
var expanded:=false
var field:Node2D
var active:=false
var took_loot:=false
var restoring:=false
var anchor:Dictionary={}
var timer:=0.0
var stage_id:=-1
var _town_gate:=false
var _parked_boss:Dictionary={}
# 已走過的房間各存最後一次狀態。營火只決定重生位置，不回滾背包、怪群或已領物品。
var _rooms:Dictionary={}
const LOCAL_KEYS:=["room","step","wave","foes","done","owed","seal","bonus","cold","guard",
	"hp_bell","took_loot","loot","side","drops","carrying","seal_t"]

func start(g:Node2D) -> void:
	active=not g.daily_mode and not g.intro.running and g.force.is_empty()
	restoring=false
	_town_gate=false
	_parked_boss={}
	g.fire.portal.clear()
	anchor={}
	_rooms={}
	took_loot=false
	timer=0
	stage_id=g.run_n
	if active:g.keep.erase("return21")

func _xy(p:Vector2) -> Array:
	return [p.x,p.y]

func _pos(p:Array) -> Vector2:
	return Vector2(p[0],p[1])

func _capture(g:Node2D) -> Dictionary:
	if g.journey.quest:g.journey.quest.save_hidden()
	var foes:=[]
	var group_ids:=[]
	var specs:=[]
	var delays:=[]
	for f in g.foes:
		if f.has_meta("r24_echo") or f.has_meta("r11_minion"):continue
		if f==g.boss or g.journey.quest.special(f) or f.has_meta("keeper26") or not f.alive and f.has_meta("counted"):continue

		group_ids.append(int(f.get_meta("point23",-1)))
		specs.append(f.get_meta("spec23",{}).duplicate(true))
		delays.append(maxf(0.,float(f.get_meta("wait",0.))-g.clock))
		foes.append([f.kind,_xy(f.spot),maxf(.01,f.hp),f.hp_max,bool(f.get_meta("awake",true)),str(f.get_meta("r13_source",""))])
	for q in g.coming:
		group_ids.append(int(q[4]) if q.size()>4 else -1)
		specs.append(q[5].duplicate(true) if q.size()>5 and q[5] is Dictionary else {})
		delays.append(maxf(0.,float(q[3])-g.clock))
		foes.append([q[0],_xy(q[1]),-1,-1,q[2]!="home",""])
	var drops:=[]
	for d in g.drops:drops.append([d.what,_xy(d.p),d.amount])
	var cards:={}
	for id in g.growth.sources:
		if str(id).begins_with("card:"):cards[id]=g.growth.sources[id]
	var loot:={}
	if g.loot.has("id"):loot={"id":g.loot.id,"p":_xy(g.loot.at)}
	var cd:={}
	if g.spells:
		for slot in g.spells.cooldown:cd[str(slot)]=float(g.spells.cooldown[slot])
	var result:={"map":{"stage":g.run_n,"energy":g.energy.percent()},"step":g.step_i,"room":g.room.id,
		"job":g.active_class,"p":_xy(g.hero.spot),"hp":g.hero.hp,"bottles":g.fire.potions,"cards":cards,
		"wave":g.wave_n,"foes":foes,"done":g.done_room,"owed":g.owed,"seal":g.seal_on,"bonus":g.energy.side_done,
		"amount":g.energy.amount,"goal":g.energy.goal,"boxes":g.energy.bonus_count,"cold":g.room.cold.duplicate(),
		"clock":g.time_used,"seals":g.seals,"hp_bell":g.bell_hp,"guard":g.guard_t,"kills":g.kills,
		"gold":g.run_gold,"sand":g.run_sand,"revived":g.ad_revived,"boost":g.boost_active,"hidden":g.eclipse_ready,
		"fallen":g.fallen,"loot":loot,"cd":cd,"serial":g.camp.serial,"tier":g.camp.tier,"trip":g.outing.trip,
		"side":g.outing.camp_state(),"drops":drops,"carrying":g.carrying,"seal_t":g.seal_t,
		"took_loot":took_loot,"combo":g.fervor.best,"won":g.won,"version":1}
	result.r25=g.r25.battle.snapshot()
	if is_instance_valid(field):
		result.map=field.snapshot()
		result.group_ids=group_ids
		result.specs23=specs
		result.delays23=delays
		result.portal23=_town_gate
		if not _parked_boss.is_empty():result.parked23=_parked_boss
	if g.boss:result.boss={"hp":g.boss.hp,"max":g.boss.hp_max,"p":_xy(g.boss.spot),"phase":g.boss.phase,"waves":g.boss_summoned.duplicate()}
	return result

func _store(g:Node2D,s:Dictionary) -> void:
	g.keep.return21={"map":s.map,"now":s,"fire":anchor,"rooms":_rooms.duplicate(true)}

func _remember(s:Dictionary) -> void:
	var local:={}
	for key in LOCAL_KEYS:
		if s.has(key):local[key]=s[key]
	_rooms[str(int(s.step))]=local

func depart(g:Node2D,next_step:int) -> void:
	if not active or restoring or next_step<=g.step_i or g.mode!="room" or stage_id!=g.run_n:return
	_remember(_capture(g))

func arrive(g:Node2D) -> void:
	if not active or restoring or g.mode!="room" or stage_id!=g.run_n:return
	var local:Dictionary=_rooms.get(str(g.step_i),{})
	if not local.is_empty():_restore_room(g,local)

func destination(g:Node2D,full:bool) -> int:
	if not full:return g.step_i+1
	if active and stage_id==g.run_n:
		# 在後面的房間集滿能量卻倒下時，先接回未領裝備或牌，不能讓王門吞掉它。
		for i in range(g.step_i+1,g.plan.rooms.size()):
			var state:Dictionary=_rooms.get(str(i),{})
			if state.get("owed",false) or not state.get("loot",{}).is_empty():return i
	return g.plan.rooms.size()

func before_save(g:Node2D) -> void:
	if active and not restoring and not g.daily_mode and g.mode in ["room","boss"] and not g.hero.dead() and not g.paid_win and g.step_i>=0 and not g.next.is_valid():
		_store(g,_capture(g))

func tick(g:Node2D,dt:float) -> void:
	if not active or restoring or g.mode not in ["room","boss"] or g.hero.dead() or g.next.is_valid():return
	timer+=dt
	if timer<3.0:return
	timer=0
	g._save()

func checkpoint(g:Node2D,id:int,spot:Vector2) -> bool:
	if not active or restoring or g.step_i!=id or (not is_instance_valid(field) and (not g.loot.is_empty() or g.owed)) or g.ui.page!="" or g.hero.dead() or g.next.is_valid():return false
	var before:=anchor
	var previous:Variant=g.keep.get("return21")
	anchor=_capture(g)
	anchor.p=_xy(spot)
	anchor.bottles=3
	anchor.hp=g.hero.hp_max
	if not g._save():
		anchor=before
		if previous is Dictionary:g.keep.return21=previous
		else:g.keep.erase("return21")
		return false
	timer=0.0
	g.fire.saved(g)
	return true

func home_from_fire(g:Node2D,town_gate:=false) -> void:
	if not active or g.next.is_valid() or g.hero.dead() or g.ui.page!="":return
	g.fire.portal.clear()
	var old:Variant=g.keep.get("return21")
	_town_gate=town_gate
	var ok:bool=g._save()
	_town_gate=false
	if not ok:
		if old is Dictionary:g.keep.return21=old
		else:g.keep.erase("return21")
		g.ui.tip("gem_on","還沒存好，請稍後再試。")
		return
	g.fire.saved(g)
	active=false
	g.go(g.village.bind(false))

func interrupt(g:Node2D) -> void:
	if active and not g.hero.dead() and not restoring and g._save():g.fire.saved(g)

func death(g:Node2D) -> bool:
	if not active:return false
	g.fire.portal.clear()
	active=false
	if anchor.is_empty() and not is_instance_valid(field):
		g.keep.erase("return21")
		g._save()
		return false
	# 保留本趟最新擊殺、資源、卡片與事件。只換回營火所在房間的狀態與位置。
	var resume:=_capture(g)
	if is_instance_valid(field):
		# 第一座營火之前也保留當趟。只移動玩家，不復原戰利品、已擊倒目標和機關。
		if resume.has("boss") and not resume.won:
			resume.parked23=resume.boss
			resume.erase("boss")
		var spawn:Vector2=field.map.center(field.map.route.nodes[0])
		resume.p=_xy(spawn) if anchor.is_empty() else anchor.p
		resume.map.player=resume.p
		resume.map.village=false
		resume.map.source=0 if anchor.is_empty() else anchor.map.checkpoint
		resume.map.near_camp=-1
		resume.hp=g.hero.hp_max
		resume.bottles=3
		resume.cd={}
		resume.r25={}
		_store(g,resume)
		if not g._save():g.ui.tip("gem_on","進度還沒存好，回村時會再試。",true)
		return true
	if g.mode=="room":_remember(resume)
	var room_state:Dictionary=_rooms.get(str(int(anchor.step)),anchor)
	for key in LOCAL_KEYS:
		if room_state.has(key):resume[key]=room_state[key]
		else:resume.erase(key)
	resume.erase("boss")
	resume.won=false
	resume.p=anchor.p
	resume.hp=g.hero.hp_max
	resume.bottles=3
	resume.cd={}
	resume.r25={}
	if g.mode=="boss":
		resume.amount=resume.goal
		resume.map.energy=100
	_store(g,resume)
	g._save()
	return true

func _number(n:Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n))

func _index(n:Variant,maximum:int) -> bool:
	return _number(n) and n>=0 and n<=maximum and n==floorf(float(n))

func _point(p:Variant) -> bool:
	return p is Array and p.size()==2 and _number(p[0]) and _number(p[1])

func _boss_valid(b:Variant) -> bool:
	if not b is Dictionary or not _point(b.get("p")):return false
	if not _number(b.get("hp")) or not _index(b.get("phase"),3):return false
	if b.has("max") and (not _number(b.max) or b.max<=0):return false
	if b.has("waves"):
		if not b.waves is Array or b.waves.size()!=2 or not b.waves[0] is bool or not b.waves[1] is bool:return false
	return true

func _table(path:String) -> Dictionary:
	var table:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://"+path+".json"))
	return table if table is Dictionary else {}

# 讀檔只認目前仍存在的房型和來源索引。劇情、首領和掉落規則一律用本版資料重建。
func _itinerary(base:Dictionary,trip:Dictionary,catalog:Dictionary) -> Dictionary:
	if trip.is_empty():return base
	if not trip.get("run") is Dictionary or not trip.get("rooms") is Array or not _number(trip.get("seed")):return {}
	if not trip.run.get("rooms") is Array or trip.rooms.size()!=base.rooms.size() or trip.run.rooms.size()!=trip.rooms.size():return {}
	if not trip.run.get("final") is Dictionary or trip.run.final.get("room")!=base.final.room:return {}
	var plan:=base.duplicate(true)
	var used:={}
	for i in trip.rooms.size():
		var card:Variant=trip.rooms[i]
		if not card is Dictionary or not _index(card.get("source_index"),base.rooms.size()-1):return {}
		var from:=int(card.source_index)
		if used.has(from):return {}
		used[from]=true
		var row:Dictionary=base.rooms[from].duplicate(true)
		if card.get("room")!=row.room or not trip.run.rooms[i] is Dictionary or trip.run.rooms[i].get("room")!=row.room:return {}
		if not catalog.events.has(card.get("event")) or not catalog.doors.has(card.get("door")):return {}
		if not catalog.relics.has(card.get("chest")) or not catalog.relics.has(card.get("shrine")):return {}
		if not catalog.relics[card.chest].has("gold") or not catalog.relics[card.shrine].has("duration"):return {}
		for key in ["path","side","props","waves"]:
			if not card.get(key) is Array:return {}
		if card.path.size()!=4 or card.side.size()!=4 or card.waves.size()!=row.waves.size():return {}
		for key in ["event","shrine","chest","door"]:
			if key not in card.path:return {}
		for side in card.side:
			if not _number(side):return {}
		for prop in card.props:
			if not catalog.props.has(prop):return {}
		for j in card.waves.size():
			var wave:Variant=card.waves[j]
			if not wave is Dictionary or wave.get("at")!=row.waves[j].at:return {}
			for key in wave:
				if key!="at" and (not catalog.foes.has(key) or not _index(wave[key],256)):return {}
		row.source_index=from
		for key in ["loot","cards"]:
			row.erase(key)
			if base.rooms[i].has(key):row[key]=base.rooms[i][key]
		plan.rooms[i]=row
	return plan

func _room_valid(g:Node2D,s:Dictionary,plan:Dictionary,trip:Dictionary,catalog:Dictionary) -> bool:
	if not _index(s.get("step"),plan.rooms.size()):return false
	var step:=int(s.step)
	var large:bool=s.get("map",{}).get("revision",0)==2
	var is_boss:bool=s.has("boss") if large else step==plan.rooms.size()
	if large and (step>=plan.rooms.size() or not _valid_field(s,catalog)):return false
	var target:Dictionary=plan.final if is_boss or large else plan.rooms[step]
	if s.get("room")!=target.room:return false
	for key in ["done","owed","seal","bonus"]:
		if not s.get(key) is bool:return false
	if not s.get("took_loot",false) is bool or not s.get("cold") is Array:return false
	for key in ["wave","hp_bell","guard"]:
		if not _number(s.get(key)):return false
	if not large and not is_boss and not _index(s.wave,target.waves.size()):return false
	if not s.get("foes") is Array or not s.get("loot") is Dictionary:return false
	if not s.get("side",{}) is Dictionary or not s.get("drops",[]) is Array:return false
	if not _number(s.get("carrying",0)) or not _number(s.get("seal_t",0)):return false
	if is_boss:
		if not _boss_valid(s.get("boss")):return false
	elif s.has("boss") or s.get("won",false):return false
	if s.has("parked23") and (is_boss or not large or not _boss_valid(s.parked23)):return false
	if not s.loot.is_empty() and (not g.wardrobe.items.has(s.loot.get("id")) or not _point(s.loot.get("p"))):return false
	for item in s.get("drops",[]):
		if not item is Array or item.size()!=3 or item[0] not in ["gold","sand","scroll"]:return false
		if not _point(item[1]) or not _number(item[2]) or item[2]<=0:return false
	for row in s.foes:
		if not row is Array or row.size() not in [5,6] or not _point(row[1]) or not row[4] is bool:return false
		if not catalog.foes.get(row[0]) is Dictionary or not catalog.foes[row[0]].has("art"):return false
		if not _number(row[2]) or not _number(row[3]):return false
		if row.size()==6 and row[5] not in ["","event","chest"]:return false
	var card:Dictionary={} if is_boss or trip.is_empty() else trip.rooms[step]
	return g.outing.valid_camp_state(s.get("side",{}),card,catalog)

func _snapshot_valid(g:Node2D,s:Dictionary,plan:Dictionary,catalog:Dictionary) -> bool:
	if s.get("version")!=1 or not s.get("map") is Dictionary or not g.jobs.has(s.get("job")):return false
	if not _point(s.get("p")) or not s.get("cards") is Dictionary or not s.get("cd") is Dictionary:return false
	for k in ["goal","amount","hp","bottles","seals","clock","kills","gold","sand","serial","tier","combo","fallen","boxes"]:
		if not _number(s.get(k)):return false
	for key in ["revived","boost","hidden","won"]:
		if not s.get(key) is bool:return false
	if s.goal<1 or s.amount<0 or s.amount>s.goal or s.tier<1 or not _index(s.tier,10):return false
	for key in s.cd:
		if str(key) not in ["1","2","3","4","5"] or not _number(s.cd[key]):return false
	for key in s.cards:
		if not key is String or not key.begins_with("card:") or not g.cards.has(key.substr(5)):return false
	return _room_valid(g,s,plan,s.trip,catalog)

func _validated_plan(g:Node2D,saved:Dictionary) -> Dictionary:
	if not saved.get("now") is Dictionary or not saved.get("fire",{}) is Dictionary or not saved.get("rooms",{}) is Dictionary:return {}
	var s:Dictionary=saved.now
	if not s.get("map") is Dictionary or not s.get("trip") is Dictionary:return {}
	if not _index(s.map.get("stage"),g.RUNS.size()) or s.map.stage<1:return {}
	# 不開啟已經結算過的旅程。普通關的出發序號必須仍屬於目前角色。
	var growth:Dictionary=g.keep.get("r15",{})
	var run:Variant=growth.get("run",{})
	if not run is Dictionary or s.get("serial")!=run.get("id") or s.get("serial")!=g.camp.j.next_id(growth):return {}
	if s.get("tier")!=run.get("tier"):return {}
	var catalog:={"foes":_table("data/foes"),"events":_table("r13/events"),"doors":_table("r13/secrets"),
		"props":_table("r13/props"),"relics":_table("r13/relics")}
	catalog.foes.merge(_table("data/r11/foes"),true)
	var base:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(g.RUNS[int(s.map.stage)-1]))
	var plan:=_itinerary(base,s.trip,catalog)
	if plan.is_empty() or not _snapshot_valid(g,s,plan,catalog):return {}
	var fire:Dictionary=saved.get("fire",{})
	if not fire.is_empty():
		if not fire.get("map") is Dictionary or fire.map.get("stage")!=s.map.stage:return {}
		if fire.get("job")!=s.job or fire.get("serial")!=s.serial or fire.get("trip")!=s.trip:return {}
		if not _snapshot_valid(g,fire,plan,catalog) or fire.step>=plan.rooms.size():return {}
	for key in saved.get("rooms",{}):
		var state:Variant=saved.rooms[key]
		if not state is Dictionary or not _room_valid(g,state,plan,s.trip,catalog):return {}
		if str(int(state.step))!=key or state.step>=plan.rooms.size():return {}
	return plan

func press(g:Node2D,id:String) -> bool:
	if id not in ["r21_abandon","r21_return"]:return false
	if g.mode!="village" or g.next.is_valid() or g.save_locked or not g.keep.has("return21"):return true
	var saved:Variant=g.keep.return21
	if id=="r21_abandon":
		if g.ui.page!="r21_confirm":return true
		g.keep.erase("return21")
		if not g._save():
			g.keep.return21=saved
			g.ui.tip("gem_on","還沒存好，保留原來的進度。",true)
		g.ui.open("home")
		return true
	var plan:Dictionary=_validated_plan(g,saved) if saved is Dictionary else {}
	if plan.is_empty():
		g.ui.tip("gem_on","這份進度無法讀取，已保留原檔。",true)
		return true
	var s:Dictionary=saved.now
	stage_id=int(s.map.stage)
	g.run_n=stage_id
	g.plan=plan
	restoring=true
	active=false
	anchor=saved.get("fire",{})
	_rooms=saved.get("rooms",{}).duplicate(true)
	# 同一職業續戰時保留現有裝備模型，避免重建還在畫面上的材質。
	if g.active_class!=str(s.job):g.switch_class(str(s.job),false)
	else:
		g._refresh_skills()
		g.r25.sync()
	g.ui.front.start_trip(g)
	g.daily_mode=false
	g.ad_revived=s.revived
	g.ad_doubled=false
	g.paid_win=false
	g.boost_active=s.boost
	g.eclipse_ready=s.hidden
	g.camp.serial=int(s.serial)
	g.camp.tier=int(s.tier)
	g.camp.defeat_pending=false
	g.outing.trip=s.trip
	g.growth.drop("card:")
	for k in s.cards:g.growth.put(k,g.cards[k.substr(5)].mods)
	g.hero.fresh()
	g.perks.fresh()
	g.fervor.reset()
	g.first.begin(g)
	g.go(_resume.bind(g,s))
	return true

func _resume(g:Node2D,s:Dictionary) -> void:
	var large:bool=s.map.get("revision")==2
	_parked_boss=s.get("parked23",{})
	if large:
		if s.has("boss") and not g.keep.get("r26",{}).get("gates",{}).has(str(int(s.map.stage))):s.map.legacy_boss26=true
		g._enter_field(s.map)
		g.step_i=int(s.step)
		if s.has("boss"):
			g.room.map.pending[int(g.room.map.route.boss)]=true
			g._field_boss()
	else:g._enter(int(s.step))
	g.time_used=float(s.clock)
	g.kills=int(s.kills)
	g.first._last_kills=g.kills
	g.seals=int(s.seals)
	g.run_gold=int(s.gold)
	g.run_sand=int(s.sand)
	g.fallen=int(s.fallen)
	g.fervor.best=int(s.combo)
	g.fire.potions=clampi(int(s.bottles),0,3)
	g.hero.spot=g.room.keep_inside(g.room.map.player if large else _pos(s.p),g.hero.radius)
	g.hero.position=g.room.to_px(g.hero.spot)
	g.hero.hp=clampf(float(s.hp),1,g.hero.hp_max)
	g.energy.goal=maxi(1,int(s.goal))
	g.energy.amount=clampi(int(s.amount),0,g.energy.goal)
	g.energy.side_done=s.bonus
	g.energy.bonus_count=int(s.boxes)
	g.energy.flash=0
	g.hero.cool.skill=0
	g.spells.cooldown.clear()
	for k in s.cd:g.spells.cooldown[int(k)]=float(s.cd[k])
	g.r25.resume(s.get("r25",{}))
	_restore_room(g,s)
	g._camera(0)
	g.cam.position=g._eye()
	g.ui.layout()
	active=true
	restoring=false
	timer=0
	if large and s.get("portal23",false):g.fire.portal.arrive(g)
	g.fervor.message("已回到上次的位置",1.55)

func _restore_boss_state(g:Node2D,b:Dictionary) -> void:
	g.boss.spot=g.room.keep_inside(_pos(b.p),g.boss.radius)
	g.boss.hp_max=float(b.get("max",g.boss.hp_max))
	g.boss.hp=clampf(float(b.hp),1.,g.boss.hp_max)
	g.boss.phase=int(b.phase)
	if b.has("waves"):g.boss_summoned=b.waves.duplicate()

# 倒下後先在營火復活。再次踏進王房時，王沿用原來的血量和召喚進度。
func restore_boss(g:Node2D) -> void:
	if _parked_boss.is_empty() or not g.boss:return
	_restore_boss_state(g,_parked_boss)
	_parked_boss={}

func _restore_room(g:Node2D,s:Dictionary) -> void:
	took_loot=s.get("took_loot",false)
	g.energy.side_done=s.bonus
	g.later.clear()
	g.coming.clear()
	for f in g.foes.duplicate():
		if f!=g.boss and not f.has_meta("keeper26"):
			g.foes.erase(f)
			f.queue_free()
	g.wave_n=int(s.wave)
	for i in s.foes.size():
		var q:Array=s.foes[i]
		var large:=is_instance_valid(field)
		var point_id:=int(s.group_ids[i]) if large else -1
		if point_id>=0:field.resume_foe(point_id)
		var source:String=q[5] if q.size()>5 else ""
		var spec:Dictionary=s.specs23[i] if large and s.has("specs23") else {}
		var delay:float=float(s.delays23[i]) if large and s.has("delays23") else 0.
		var spawn:=[str(q[0]),_pos(q[1]),"field" if large or source!="" else "rush" if q[4] else "home",g.clock+delay,point_id,spec]
		if large and q[2]<0:
			g.coming.append(spawn)
			continue
		g._spawn(spawn)
		var f:Node2D=g.foes.back()
		f.set_meta("awake",q[4])
		if source!="":f.set_meta("r13_source",source)
		if q[2]>0:
			f.hp=float(q[2])
			f.hp_max=float(q[3])
		f.stun=.85
	g.outing.restore_camp_state(s.get("side",{}))
	for drop in s.get("drops",[]):
		var what:String=drop[0]
		var path:="res://art/ui/%s.png"%str(g.drops_book.get(what,{}).get("art","coin"))
		var sprite:=Sprite2D.new()
		sprite.texture=load(path if ResourceLoader.exists(path) else "res://art/ui/sand.png")
		sprite.z_index=1
		sprite.position=g.room.to_px(_pos(drop[1]),.12)
		if what=="scroll":sprite.modulate=Color(.76,.92,1.0)
		g.room.stage.add_child(sprite)
		g.drops.append({"n":sprite,"what":what,"p":_pos(drop[1]),"z":.12,"vz":0.0,
			"v":Vector2.ZERO,"t":.61,"amount":int(drop[2])})
	if g.boss:
		var b:Dictionary=s.get("boss",{})
		_restore_boss_state(g,b)
		if s.won:
			g.boss.alive=false
			g.boss.state="down"
			g.won=true
			g.hero.set_meta("after_win",true)
			g.boss.hide()
			if s.loot.is_empty():g._drop(g.plan.final.loot,g.boss.spot)
	else:
		g.carrying=int(s.get("carrying",0))
		g.seal_t=float(s.get("seal_t",0))
		g.bell_hp=int(s.hp_bell)
		g.guard_t=float(s.guard)
		if not is_instance_valid(field) and g.bell_hp<=0 and g.plan.rooms[g.step_i].open=="bell":
			g.hero.things.clear()
			g.room.swap("gong","gong_down")
		if s.seal and not g.seal_on:g._light_seal()
		for i in g.room.cold.duplicate():
			if not i in s.cold:
				g.room.set_fire(i,"warm")
				g.hero.things.erase(g.room.fires[i])
		g.done_room=s.done
		g.owed=s.owed
		if is_instance_valid(field) and g.owed and s.loot.is_empty():
			if g.plan.rooms[g.step_i].get("cards",false):g.after(.35,g._offer)
			else:g._open()
		elif g.done_room and not g.owed:g._open()
		elif g.owed and s.loot.is_empty():
			var d:Dictionary=g.plan.rooms[g.step_i]
			if d.has("loot") and not s.get("took_loot",false):g._drop(d.loot,g.seal_spot())
			elif d.get("cards",false):g.after(.35,g._offer)
			else:g._open()
	if not s.loot.is_empty():
		var key:String=s.loot.id
		var at:=_pos(s.loot.p)
		var tier:int=g.wardrobe.tier_of(key)
		var ab:String=g.wardrobe.ability_of(key)
		var unid:bool=tier>=4 or str(g.wardrobe.items[key].get("set",""))!=""
		g.loot={"id":key,"at":at,"node":g.fx.beam(at,tier>=6,g.wardrobe.icon(key),tier,ab),"legend":tier>=6,"tier_num":tier,"ability":ab,"unid":unid,"t":0.0}

# 只接受本版關卡和動作，舊版房號仍由原驗證流程處理。
func _valid_field(s:Dictionary,catalog:Dictionary) -> bool:
	var m:Dictionary=s.map
	if m.get("schema")!=1 or not _index(m.get("variant"),2) or not _point(m.get("player")):return false
	if not m.get("seed") is String or not str(m.seed).is_valid_int():return false
	var data:=_table("r21/stages/%02d"%int(m.stage))
	if not data.has("routes"):return false
	var route:Dictionary=data.routes[int(m.variant)]
	preload("res://r21/world.gd").prepare_route(route,int(m.seed))
	var max_id:int=route.nodes.size()-1
	if not s.get("foes") is Array or not s.get("group_ids") is Array or s.group_ids.size()!=s.foes.size():return false
	if not s.get("portal23",false) is bool:return false
	for key in ["specs23","delays23"]:
		if s.has(key) and (not s[key] is Array or s[key].size()!=s.foes.size()):return false
	var roster24:=preload("res://r24/packs.gd").new()
	for i in s.get("specs23",[]).size():
		var spec:Variant=s.specs23[i]
		var unit:Variant=s.foes[i]
		if not spec is Dictionary or not unit is Array or unit.is_empty() or not unit[0] is String:return false
		if not roster24.check_spec(spec,unit[0]):return false
	for delay in s.get("delays23",[]):
		if not _number(delay) or delay<0:return false
	for name in ["stone","checkpoint","near_camp","source"]:
		if m.get(name)!=-1 and not _index(m.get(name),max_id):return false
	for name in ["village","unlocked"]:
		if not m.get(name) is bool:return false
	if m.village and (m.stone<0 or route.nodes[int(m.stone)].kind not in ["portal","camp"]):return false
	if not _index(m.get("energy"),100) or not _index(m.get("mark23"),max_id):return false
	if not _index(m.get("cards23"),20) or not m.get("broken") is Array:return false
	for k in m.broken:
		if k not in ["col0","col1","col2","col3"]:return false
	for name in ["seen","visited","done","crossed"]:
		if not m.get(name) is Array:return false
		for v in m[name]:
			if not _index(v,route.edges.size()-1 if name=="crossed" else max_id):return false
	for k in s.group_ids:
		if k!=-1 and not _index(k,max_id):return false
	if not m.get("tasks23") is Dictionary:return false
	for k in m.tasks23:
		if not str(k).is_valid_int() or not _index(int(k),max_id):return false
		var n:Dictionary=route.nodes[int(k)]
		var row:Variant=m.tasks23[k]
		if n.kind!="event" or not row is Array or row.size()!=6 or not catalog.events[n.event].states.has(row[0]):return false
		for j in range(1,6):
			if not _number(row[j]):return false
	return true
