extends RefCounted
## 每趟只抽一次。正式局由 start() 呼叫，教學、每日挑戰、指定測試沿用原計畫。
const Field:=preload("res://r13/field.gd")
const Chamber:=preload("res://r13/chamber.gd")
var routes:=preload("res://r13/routes.gd").new()
var trip:Dictionary={}
var field:RefCounted
var game:Node2D
var buffs:Dictionary={}
var escort:=PackedVector2Array()
var vault:Node2D
var panel:Control
var title:Label
var detail:Label
var actions:Dictionary={}
var held:Dictionary={}
var current:=""
var stamp:=""
var guard:=0.0
var previous_view:=Vector2.ZERO
var previous_phase:=""
var next_notice:=""
var shooter:WeakRef
var book_open:=false
var inspected:=""
var clear_wait:=.45

func reading() -> bool:
	return book_open and field!=null and game.ui.page=="" and game.fade_to>=1.0

func prepare(g:Node2D) -> void:
	trip={}
	if g.daily_mode or g.stepped or g.bot or not g.force.is_empty() or g._query("run")!="":return
	if g.run_n<=3 and g.home_lamp<g.run_n and g.points.level<100 and not g.keep.has("from_old"):return
	route(g,routes.next_run(g.plan))

func route(g:Node2D,result:Dictionary) -> void:
	var original:Array=g.plan.rooms
	trip=result
	g.plan=trip.run
	for i in trip.rooms.size():
		var source:int=trip.rooms[i].source_index
		g.plan.rooms[i].source_index=source
		g.plan.rooms[i].waves=original[source].waves


func mix(i:int,base:Array) -> Array:
	var rolled:Array=trip.rooms[i].waves
	var original:Array=game.plan.rooms[i].waves
	var out:=base.duplicate(true)
	for j in out.size():
		var next:Dictionary=out[j].duplicate()
		var valid:=true
		for key in routes.rules.monsters:
			var count:=int(next.get(key,0))+int(rolled[j].get(key,0))-int(original[j].get(key,0))
			if count<0:
				valid=false
				break
			if count>0:next[key]=count
			else:next.erase(key)
		if valid:out[j]=next
	return out

func mount(g:Node2D,i:int) -> void:
	if trip.is_empty() or i>=trip.rooms.size():return
	game=g
	var card:Dictionary=trip.rooms[i]
	var layout:=routes.layout(card,game.room.meta)
	field=Field.new(card,int(trip.seed)^((i+1)*7919))
	field.mount(game.room.stage,layout.spots,game.room.to_px,game.room.metre)
	game.hero.outing=self
	game.ui.outing=self
	buffs=field.relics.stats()
	previous_phase=field.event.view().phase
	if card.event=="escort" and field.spots.has("event"):_plot_escort()
	if not layout.skipped.is_empty():print("本房放不下的場景物 ",layout.skipped)

func release_room() -> void:
	if not field:return
	game.hero.outing=null
	game.ui.outing=null
	game.growth.drop("r13:")
	_hide()
	_leave_vault()
	field.dispose()
	field=null
	book_open=false
	inspected=""
	clear_wait=.45
	escort.clear()
	guard=0.0
	next_notice=""
	game=null


## 只記遊戲資料，不保存 Sprite、RefCounted 或敵人的暫時 instance_id。
func camp_state() -> Dictionary:
	if not field:return {}
	var event:RefCounted=field.event
	var door:RefCounted=field.secret
	var relic:RefCounted=field.relics
	var drops:=[]
	for d in field.drops.values():
		drops.append([d.spot.x,d.spot.y,d.type,d.amount])
	# 破壞物的掉落晚三格才出現。這裡補記尚未散出的數量，避免切到背景就消失。
	for key in field.bursts:
		var b:Dictionary=field.bursts[key]
		if b.paid:continue
		var p:Vector2=field.spots[key]
		for kind in ["gold","sand"]:
			if int(b.loot.get(kind,0))>0:drops.append([p.x,p.y,kind,b.loot[kind]])
	return {"health":field.health.duplicate(),"drops":drops,"used":field.used.duplicate(),
		"elapsed":relic._elapsed.duplicate(),"guards":relic._guards,
		"event":{"phase":event._phase,"left":event._remaining,"hits":event._hits,
			"time":event._time,"held":event._held,"roll":event._roll},
		"door":{"status":door._status,"lock":door._lock,"notch":door._notch,"heat":door._heat,
			"used":door._used.duplicate(),"done":door._done}}

static func _number(n:Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n))

static func valid_camp_state(s:Dictionary,card:Dictionary,catalog:Dictionary) -> bool:
	if s.is_empty():return true
	if card.is_empty() or not _number(s.get("guards")) or s.guards<0:return false
	for key in ["event","door","health","used","elapsed"]:
		if not s.get(key) is Dictionary:return false
	if not s.get("drops") is Array:return false
	for item in s.drops:
		if not item is Array or item.size()!=4 or item[2] not in ["gold","sand"]:return false
		if not _number(item[0]) or not _number(item[1]) or not _number(item[3]) or item[3]<=0:return false
	for key in s.health:
		if key not in card.props or not _number(s.health[key]):return false
	for key in s.elapsed:
		if key!=card.shrine or not _number(s.elapsed[key]):return false
	var e:Dictionary=s.event
	if not e.get("phase") is String:return false
	if e.phase!="skipped" and not catalog.events[card.event].states.has(e.phase):return false
	for key in ["left","hits","time","held","roll"]:
		if not _number(e.get(key)):return false
	var d:Dictionary=s.door
	var locks:Dictionary=catalog.doors[card.door]
	if not d.get("done") is bool or not d.get("used") is Array or not locks.locks.has(d.get("lock")):return false
	if d.get("status") not in ["hidden","open","inside","cleared"]:return false
	if d.used.size()>locks.props.size() or not _number(d.get("heat")) or not _number(d.get("notch")):return false
	for key in d.used:
		if key not in locks.props:return false
	if not d.done and locks.goal=="sequence" and d.used.size()>=locks.order.size():return false
	return true

func restore_camp_state(s:Dictionary) -> void:
	if not field or s.is_empty():return
	for key in field.health:
		field.health[key]=clampi(int(s.health.get(key,field.health[key])),0,int(field.health[key]))
		if field.health[key]==0:field.sprites[key].hide()
	for row in s.drops:
		var at:=Vector2(row[0],row[1])
		var kind:String=row[2]
		# scatter 會在原點加上左右偏移，存檔位置則已是掉落落點。
		field.scatter(at-Vector2(-.22 if kind=="gold" else .22,-.14),{kind:int(row[3])})
	var relic:RefCounted=field.relics
	for key in ["shrine","chest"]:
		if not s.used.has(key):continue
		field.used[key]=true
		relic._used[field.card[key]]=true
		if not field.sprites.has(key):continue
		if key=="chest":
			field._set_art(field.sprites[key],field.card.chest+"_open",1.04*game.room.metre(field.spots[key]),true)
		else:field.sprites[key].self_modulate=Color(.48,.51,.58)
	if s.elapsed.has(field.card.shrine):
		relic._elapsed[field.card.shrine]=float(s.elapsed[field.card.shrine])
		_refresh_buffs()
	relic._guards=int(s.guards)
	if relic._guards>0:relic._cursed=field.card.chest
	var e:RefCounted=field.event
	e._phase=s.event.phase
	e._node=e._states.get(e._phase,{"status":"skipped","text":"你離開了。"})
	e._remaining=int(s.event.left)
	e._time=float(s.event.time)
	e._held=float(s.event.held)
	e._hits=int(s.event.hits)
	e._roll=int(s.event.roll)
	previous_phase=e._phase
	if field.sprites.has("event"):
		if e.view().status in ["won","failed","skipped"]:field.sprites.event.modulate=Color(.62,.62,.67)
		if not escort.is_empty():
			field.spots.event=escort[0].lerp(escort[1],e.view().progress)
			field.sprites.event.position=game.room.to_px(field.spots.event)
	var door:RefCounted=field.secret
	door._done=s.door.done
	# 存在密室裡時回到門口，保留解謎進度。已領過的密室不提供第二次開門。
	door._status="cleared" if door._done else ("open" if s.door.status=="inside" else s.door.status)
	door._lock=s.door.lock
	door._used=s.door.used.duplicate()
	door._heat=int(s.door.heat)
	door._notch=int(s.door.notch)
	if door._status!="hidden" and field.sprites.has("door"):
		field._set_art(field.sprites.door,field.card.door+"_open",2.03*game.room.metre(field.spots.door))

func _plot_escort() -> void:
	# 自起點找可達的最長直線，沿途每 0.2 公尺都檢查碰撞，避免燈車穿牆。
	var origin:Vector2=field.spots.event
	var best:=0
	var end:=origin
	for i in 16:
		var dir:=Vector2.from_angle(TAU*i/16.0)
		for j in range(1,31):
			var at:=origin+dir*j*.2
			if at.distance_to(game.room.keep_inside(at,.55))>.01:break
			if j>best:
				best=j
				end=at
	escort=PackedVector2Array([origin,end])

func _refresh_buffs() -> void:
	var updated:Dictionary=field.relics.stats()
	if buffs.seconds.is_empty()!=updated.seconds.is_empty():
		if updated.seconds.is_empty():game.growth.drop("r13:")
		else:
			game.growth.put("r13:blessing",{"atk.speed":["x",updated.attack_speed],"run":["x",updated.move_speed]})
	buffs=updated

func _pulse(p:Dictionary) -> void:
	var hero:Node2D=game.hero
	if hero.dead():return
	if p.heal>0:hero.hp=minf(hero.hp_max,hero.hp+p.heal)
	if p.lightning==0 and p.fire==0:return
	var nearest:Node2D
	var best:=INF
	for f in game.foes:
		if not f.alive:continue
		var distance:float=f.spot.distance_to(hero.spot)
		if p.fire>0 and distance<3.0:
			game.fx.lick(f.spot,1.5)
			f.hurt(p.fire,hero.spot,1)
		if distance<best:
			best=distance
			nearest=f
	if p.lightning>0 and nearest:
		game.fx.arc(hero.spot,nearest.spot)
		nearest.hurt(p.lightning,hero.spot,2)

func _income(delta:Dictionary) -> void:
	# 實際餘額由 Field 一次入帳。這裡只增記本趟所得，不把消費再扣一次。
	var gold:=maxi(0,int(delta.get("gold",0)))
	var sand:=maxi(0,int(delta.get("sand",0)))
	if gold+sand==0:return
	game.run_gold+=gold
	game.run_sand+=sand
	E.ui.emit("coin")

func _spawn(source:String,wave:Dictionary) -> void:
	var i:=0
	for key in wave:
		for j in int(wave[key]):
			var p:Vector2=field.spots[source]+Vector2.from_angle(2.4*i)*2.45
			game._spawn([key,game.room.keep_inside(p,.55),"field",game.clock+.16*i])
			game.foes.back().set_meta("r13_source",source)
			i+=1

func _event(out:Dictionary) -> void:
	if out.is_empty():return
	_income(out.delta)
	_spawn("event",out.spawn)
	if not escort.is_empty():
		field.spots.event=escort[0].lerp(escort[1],out.progress)
		field.sprites.event.position=game.room.to_px(field.spots.event)
	if previous_phase!=out.phase:
		previous_phase=out.phase
		if out.status in ["won","failed","skipped"]:
			field.sprites.event.modulate=Color(.62,.62,.67)
			next_notice=out.text
		elif out.phase=="hot":
			field.sprites.event.modulate=Color(1.6,.76,.32)
		elif not field.nearby("event",game.hero.spot):next_notice=out.text
	elif out.text.begins_with("金幣不夠") or out.text.begins_with("鍛砂不夠"):
		next_notice=out.text

func defeated(f:Node2D) -> void:
	var source:=str(f.get_meta("r13_source"))
	var result:Dictionary=field.defeated(source,f.get_instance_id(),game.wardrobe.purse)
	if source=="event":_event(result)
	elif result.get("ok",false):
		if source=="chest" and not result.get("loot",{}).is_empty():Ears.extra.play("chest",str(field.card.chest),"cleared")
		next_notice=result.text

## 遠攻發射後敵人可能已經移動或離場。保留原有落點判定，只在命中當下讀取來源。
func launch(f:Node2D) -> void:
	var start:int=game.fx.items.size()
	game.r11.after_tick(game,f)
	for i in range(start,game.fx.items.size()):
		var item:Dictionary=game.fx.items[i]
		if item.kind=="lob":
			item.then=_impact.bind(weakref(f),item.then)

func _impact(source:WeakRef,hit:Callable) -> void:
	shooter=source
	hit.call()
	shooter=null

func hurt(from:Vector2,loss:float,origin:WeakRef) -> void:
	_event(field.encounter("hurt",game.hero.spot,game.wardrobe.purse))
	if buffs.thorns<=0:return
	var owner:WeakRef=origin if origin else shooter
	if owner:
		var enemy:Node2D=owner.get_ref()
		if enemy and enemy.alive:enemy.hurt(loss*float(buffs.thorns),game.hero.spot,2)
		return
	for f in game.foes:
		if f.alive and f.spot.is_equal_approx(from):
			f.hurt(loss*float(buffs.thorns),game.hero.spot,2)
			break

func aim(at:Vector2,stick:Vector2) -> Vector2:
	for id in field.health:
		if field.health[id]<=0:continue
		var gap:Vector2=field.spots[id]-at
		if gap.length()<=1.35 and (stick.length()<.12 or absf(stick.angle_to(gap))<.95):
			return gap.normalized() if not gap.is_zero_approx() else Vector2.DOWN
	return Vector2.ZERO

func strike(at:Vector2,dir:Vector2,m:Dictionary) -> void:
	var hits:Array=field.strike(at,dir,m.range,m.cone,maxi(1,int(m.level)))
	for hit in hits:
		if hit.broken:E.ui.emit("ui_tap")

func cue(id:String,_origin:Vector2,at:Vector2,_seconds:float) -> void:
	if not field:return
	if id=="bolt":area(at,1.65,2)
	if id=="corrosion":
		for i in range(1,7):game.after(.5*i,area.bind(at,1.9,1))

func area(at:Vector2,radius:float,level:int) -> void:
	if not field or game.hero.dead():return
	for id in field.health:
		if field.health[id]>0 and at.distance_to(field.spots[id])<=radius:field.hit(id,level)

func tick(dt:float) -> void:
	if not field:return
	guard=maxf(0,guard-dt)
	if reading():
		# 只跑面板防連點計時和旋轉後的版面，不推進房間事件、傷害或掉落。
		_prompt()
		return
	if vault:
		var info:Dictionary=field.secret.view()
		info.name=info.room_name
		_show("door",info)
		return
	if dt>0 and not game.hero.dead():

		if not game.done_room or not game.coming.is_empty() or game.alive()>0:
			clear_wait=.45
		else:clear_wait=maxf(0,clear_wait-dt)
		var out:Dictionary=field.advance(dt,game.hero.spot,game.wardrobe.purse)
		if not buffs.seconds.is_empty():_refresh_buffs()
		if out.has("pulse"):_pulse(out.pulse)
		if out.has("event"):_event(out.event)
		if not field.drops.is_empty():_income(field.collect(game.hero.spot,game.wardrobe.purse))
	_prompt()

func _prompt() -> void:
	var ui:CanvasLayer=game.ui
	if game.hero.dead() or ui.page!="" or game.fade_to<1.0:
		book_open=false
		inspected=""
		_hide()
		return
	var best:=INF
	var slot:=""
	for key in field.card.path:
		if field.used.has(key) or not field.nearby(key,game.hero.spot):continue
		if key=="event" and field.event.view().status not in ["ready","active"]:continue
		if key=="door" and field.secret.view().status=="cleared":continue
		var distance:float=field.spots[key].distance_to(game.hero.spot)
		if distance<best:
			best=distance
			slot=key
	if inspected!=slot:inspected=""
	if slot=="":
		book_open=false
		_hide()
		if next_notice!="":
			ui.say("",next_notice,2.0)
			next_notice=""
		return
	var info:Dictionary
	var short:bool=clear_wait>0 and inspected!=slot and not book_open
	match slot:
		"event":
			info=field.event.view()
			if info.id=="archive" and not book_open:
				_short_prompt(ui,slot,"read_archive","翻開書頁")
				return
			if short and info.status=="ready":
				_short_prompt(ui,slot,"inspect",info.name)
				return
			if info.seconds>0:info.name+="　%d 秒"%ceili(info.seconds)
			info.options.append({"id":"skip","label":"略過"})
		"door":
			info=field.secret.view()
			if short:
				_short_prompt(ui,slot,"inspect",info.name)
				return
		_:
			info=field.relics.info(field.card[slot])
			if short:
				# 神龕仍能在交戰時按一下就祈福。詛咒寶箱須先看到風險再開。
				if slot=="shrine":_short_prompt(ui,slot,"use",info.name+"・祈福")
				else:_short_prompt(ui,slot,"inspect",info.name)
				return
			info.options=[{"id":"use","label":"開寶箱" if slot=="chest" else "祈福"}]
	_show(slot,info)
	ui.parts.who.modulate.a=0
	ui.parts.line.modulate.a=0

func _short_prompt(ui:CanvasLayer,slot:String,action:String,label:String) -> void:
	var view:Vector2=ui.view
	var code:="hint:"+slot+":"+action
	if stamp==code and previous_view==view:return
	_hide()
	current=slot
	stamp=code
	previous_view=view
	guard=.16
	panel=ui.pic("btn_side",ui.root,Vector2(242,66))
	(panel as TextureRect).stretch_mode=TextureRect.STRETCH_SCALE
	ui.put(panel,Vector2(view.x*.5-24,view.y-78))
	ui.put(ui.word(label,panel,22,ui.serif,ui.GOLD),panel.size*.5-Vector2(0,2))
	actions[action]=Rect2(panel.position,panel.size)

func _hide() -> void:
	if panel:
		panel.hide()
		panel.queue_free()
		panel=null
	actions.clear()
	held.clear()
	current=""
	stamp=""

func _show(slot:String,info:Dictionary) -> void:
	var ui:CanvasLayer=game.ui
	var code:=slot+str(info.get("phase",""))+str(info.options)
	var view:Vector2=ui.view
	if code!=stamp or previous_view!=view:
		_hide()
		guard=.16
		stamp=code
		previous_view=view
		current=slot
		if vault:
			vault.position=view*.5-Vector2(640,360)
			var bg:Sprite2D=vault.get_child(0)
			bg.scale=Vector2.ONE*maxf(maxf(1416.0,view.x)/bg.texture.get_width(),maxf(940.0,view.y+12)/bg.texture.get_height())
		# 固定留出兩側搖桿、技能及閃避區域。選項使用既有真實按鈕圖。
		var width:=minf(676.0,view.x-ui.pad.x*2.0-660.0)
		var center:=Vector2(view.x*.5-24,view.y-82)
		var base:=center-Vector2(width*.5,73)
		panel=ui.plate("panel",ui.root,Vector2(width,146),23.0)
		panel.position=base
		title=ui.word("",panel,20,ui.serif,ui.GOLD)
		detail=ui.word("",panel,18,ui.sans,ui.CREAM)
		detail.position=Vector2(13,32)
		detail.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		detail.size=Vector2(width-26,48)
		var count:int=info.options.size()
		var span:=minf(230.0,(width-26)/maxi(1,count))
		for i in count:
			var opt:Dictionary=info.options[i]
			var at:=Vector2(width*.5+(i-(count-1)*.5)*span,108)
			var button:TextureRect=ui.pic("btn_main" if i==0 else "btn_side",panel,Vector2(span-6,60))
			button.stretch_mode=TextureRect.STRETCH_SCALE
			ui.put(button,at)
			var label:Label=ui.word(opt.label,panel,19,ui.sans,Color(.2,.11,.03) if i==0 else ui.CREAM)
			ui.put(label,at-Vector2(0,2))
			actions[opt.id]=Rect2(base+button.position,button.size)
	if next_notice!="":
		game.ui.tip("gem_on",next_notice)
		next_notice=""
	if title.text!=info.name:
		title.text=info.name
		title.size=title.get_minimum_size()
		ui.put(title,Vector2(panel.size.x*.5,21))
	if detail.text!=info.text:detail.text=info.text

func _leave_vault() -> void:
	if not vault:return
	vault.close_room()
	vault.queue_free()
	vault=null
	game.ui.hud.show()
	game.ui.stick=Vector2.ZERO
	game.ui.stick_id=-99

func _act(action:String) -> void:
	var at:Vector2=game.hero.spot
	if not vault and not field.nearby(current,at):return
	guard=.18
	if action=="inspect":
		inspected=current
		_prompt()
		return
	match current:
		"event":
			if action=="read_archive" and field.card.event=="archive":
				book_open=true
				game.ui.stick=Vector2.ZERO
				game.ui.stick_id=-99
				for b in game.ui.hot.values():game.ui._down(b,false)
				game.ui.hot.clear()
				_prompt()
				return
			book_open=false
			_event(field.encounter(action,at,game.wardrobe.purse))
		"door":
			var info:Dictionary=field.door(action,at,game.wardrobe.purse)
			if info.is_empty():return
			_income(info.loot)
			if info.status=="inside":
				if not vault:
					_hide()
					game.ui.stick=Vector2.ZERO
					game.ui.stick_id=-99
					game.ui.hot.clear()
					game.ui.hud.hide()
					vault=Chamber.new()
					game.ui.root.add_child(vault)
					vault.show_room(field,game.ui.sans,load("res://art/fx/glow.png"))
				vault.refresh(info)
				info.name=info.room_name
				_show("door",info)
				return
			_leave_vault()
		"chest","shrine":
			var out:Dictionary=field.activate(current,at)
			if out.get("ok",false):
				Ears.extra.play(current,str(field.card[current]),"activate")
				next_notice=field.relics.info(field.card[current]).name if clear_wait>0 else out.text
				_refresh_buffs()
				_spawn(current,out.spawn)
	_prompt()

func _target(p:Vector2) -> String:
	for key in actions:
		if actions[key].has_point(p):return key
	return vault.item_at(vault.to_local(p)) if vault else ""

func press(p:Vector2,id:int) -> bool:
	if not panel or game.ui.page!="":return false
	var action:=_target(p)
	if action=="":return vault!=null or reading()
	if guard<=0:held[id]=action
	return true

func release(p:Vector2,id:int) -> bool:
	if not held.has(id):return vault!=null or reading()
	var action:String=held[id]
	held.erase(id)
	if game.ui.page=="" and guard<=0 and _target(p)==action:
		E.ui.emit("ui_tap")
		_act(action)
	return true
