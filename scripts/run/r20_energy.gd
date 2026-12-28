extends RefCounted
## 能量依這趟實際的路線計算。進門、換房與獎勵物互不綁定。
const SHEET:=preload("res://scripts/actors/sheet_view.gd")
var goal:=1
var amount:=0
var flash:=0.0
var hint:=""
var target:=Vector2.INF
var boss_at:=Vector2.INF
var herald:Node2D
var idle:=0.0
var last:=Vector2.INF
var beam_time:=0.0
var side_done:=false
var bonus_count:=0
var chest:Node2D
var chest_time:=0.0
var reward_message:=""
var reward_time:=0.0

func percent() -> int:
	return mini(100,floori(amount*100.0/goal))

func begin(g:Node2D) -> void:
	var count:=0
	for room in g.plan.rooms:
		for wave in room.waves:
			for k in wave:
				if k!="at" and typeof(wave[k]) in [TYPE_FLOAT,TYPE_INT]:
					count+=int(wave[k])
	goal=maxi(1,ceili(count*.94))
	amount=0
	flash=0
	bonus_count=0
	reward_time=0

func enter(g:Node2D) -> void:
	herald=null
	chest=null
	target=Vector2.INF
	boss_at=Vector2.INF
	hint=""
	idle=0
	last=g.hero.spot
	beam_time=0
	side_done=false
	if g.mode=="boss":amount=goal

func defeat(g:Node2D,f:Node2D) -> void:
	if g.mode!="room" or amount>=goal:return
	var elite:bool=f.kind.begins_with("r9_e") or f.kind.begins_with("r11_e") or f.kind in g.ELITE_MARKS or f.data.has("elite_affix")
	if f.has_meta("r24_rank"):elite=f.get_meta("r24_rank") in ["elite","rare"]
	amount=mini(goal,amount+(3 if elite else 1))
	if elite:g.fervor.message("菁英倒下，獲得三倍能量",1.25)

func _award(g:Node2D,at:Vector2) -> void:
	if side_done:return
	side_done=true
	g.r24.roll_at(g,"chest",at)
	if is_instance_valid(chest):chest.queue_free()
	bonus_count+=1
	var was:=percent()
	amount=mini(goal,amount+maxi(1,ceili(goal*.08)))
	var coins:int=30+g.run_n*5
	g.wardrobe.purse.gold+=coins
	g.run_gold+=coins
	g.wardrobe.purse.scroll+=1
	g.fx.reveal_pillar(at,Color(1,.77,.31),1.5,1.4)
	chest=Sprite2D.new()
	chest.texture=load("res://art/rooms/court/chest.webp")
	chest.position=g.room.to_px(at,.35)
	chest.scale=Vector2.ONE*g.room.metre(at)*1.3/chest.texture.get_width()
	chest.z_index=3
	g.room.stage.add_child(chest)
	chest_time=2.1
	reward_time=2.6
	reward_message="寶箱　金幣＋%d　鑑定卷＋1"%coins
	if was<100:reward_message+="　能量＋%d%%"%(percent()-was)
	E.ui.emit("card_pick")

func _bonus(g:Node2D,d:Dictionary,dt:float) -> void:
	if side_done:return
	var near:float=g.hero.spot.distance_to(g.seal_spot())
	match d.open:
		"guard":
			if near<2.5:g.guard_t+=dt*g.growth.val("seal.speed",1.0)
			if g.guard_t>=minf(5.0,float(d.guard_seconds)):_award(g,g.seal_spot())
		"bell":
			if g.bell_hp<=0:_award(g,Vector2(g.room.meta.bell[0],g.room.meta.bell[1]))
		"cold":
			if g.room.cold.is_empty():_award(g,g.hero.spot)
		"flame":
			g._flame(d,dt)
			if g.seal_t>=.55:_award(g,g.hero.spot)
		"clear":
			if not g.seal_on and g.wave_n>=g.waves.size():g._light_seal()
			if g.seal_on and near<1.9:_award(g,g.seal_spot())

func _arrive(g:Node2D) -> void:
	if is_instance_valid(herald):return
	flash=1.6
	boss_at=g.room.door_step()
	g.coming.clear()
	g.kick=Vector2(0,9)
	g.fx.ring(boss_at,3.2)
	g.fx.pool(boss_at,1.6,Color(1,.54,.20),3.0)
	E.ui.emit("card_pick")
	# 出口顯示同一位王的逐格動作。戰鬥仍進專屬場地，保留柱子與地面機關。
	var profile:Dictionary=g.plan.final
	if g.eclipse_ready and g.run_n==3 and not g.daily_mode:profile=profile.get("eclipse",profile)
	var folder:String=profile.get("guardian",{}).get("folder","")
	if folder=="":folder="res://art/monsters/moon_oni" if profile.get("who","oni")=="oni" else g._foe("warden").art
	herald=SHEET.new()
	g.room.stage.add_child(herald)
	herald.open(folder,g.room,1.2,SHEET.Framing.BOSS)
	herald.play("idle")
	herald.modulate=Color(1,.86,.58,.84)
	if not g.done_room and not g.owed and g.room.shut:g._open()

func advance(g:Node2D,dt:float) -> void:
	var d:Dictionary=g.plan.rooms[g.step_i]
	if not g.done_room:g.time_used+=dt
	_bonus(g,d,dt)
	if is_instance_valid(chest):
		chest_time-=dt
		if chest_time<=0:
			chest.queue_free()
			chest=null
	# 不需碰封印石、守點、敲鐘或搬火。只要有下一波就會自動進場。
	if not g.done_room and amount<goal:
		if g.alive()<=2 and g.wave_n<g.waves.size():
			g.breath+=dt
			if g.breath>.72:
				g.breath=0
				g._wave()
		else:g.breath=0
	if not g.done_room and g.alive()==0 and (g.wave_n>=g.waves.size() or amount>=goal):
		# 隨機房可能替換怪群。全程清空最後一波時，保證不會因少生怪而卡關。
		if g.step_i+1==g.plan.rooms.size() and g.kills>0:amount=goal
		g._sealed(d)
	if amount>=goal:
		_arrive(g)
		herald.place(boss_at,Vector2.UP,dt)
	if (amount>=goal or g.done_room) and not g.owed and g.fade_to>0 and g.loot.is_empty() and g.ui.page=="":
		if g.hero.spot.distance_to(g.room.door_step())<1.25 and flash<.55:
			g.go(g._enter.bind(g.trail.destination(g,amount>=goal)))

func guide(g:Node2D,dt:float) -> void:
	if dt<=0 or g.mode not in ["room","boss"]:return
	flash=maxf(0,flash-dt)
	reward_time=maxf(0,reward_time-dt)
	if last.distance_to(g.hero.spot)>.16:
		last=g.hero.spot
		idle=0
	else:idle+=dt
	target=Vector2.INF
	hint=""
	if is_instance_valid(g.trail.field):
		g.room.guide(self,dt)
		g.room.navigate(self)
		return
	if g.boss:boss_at=g.boss.spot if g.boss.alive else Vector2.INF
	if not g.loot.is_empty():
		target=g.loot.at
		hint="沿箭頭走，撿起發光的裝備"
	elif g.boss:
		if g.boss.alive:
			if g.boss.state=="wait" or g.hero.spot.distance_to(g.boss.spot)>4.5:
				target=g.boss.spot
				hint="靠近王，打倒牠拿裝備"
			elif idle>5:hint="躲開預警，再打王拿裝備"
	elif boss_at!=Vector2.INF:
		target=boss_at
		hint="走進光柱才會開戰，打倒王拿裝備"
	elif g.done_room:
		target=g.room.door_step()
		hint="沿箭頭進門，繼續打怪集能量"
	else:
		var best:=INF
		for f in g.foes:
			if not f.alive:continue
			var dist:float=g.hero.spot.distance_squared_to(f.spot)
			if dist<best:
				best=dist
				target=f.spot
		if best<4.0 and idle<5:target=Vector2.INF
	if g.mode=="room" and not g.done_room and amount<goal and not side_done and g.plan.rooms[g.step_i].open=="flame" and not g.first.quiet(g):
		var d:Dictionary=g.plan.rooms[g.step_i]
		target=g.room.fires[int(d.to if g.carrying>0 else d.from)]
		hint="已取火，送到箭頭處拿寶箱和能量" if g.carrying>0 else "可選　沿箭頭取火，送達多拿能量和寶箱"
		return
	if g.daily_mode and g.mode=="room" and hint=="":hint="今日挑戰　"+str(g.DAILY_RULES[g._today_wd()].name)
	if g.mode=="room" and g.first.quiet(g) and idle>=5 and hint=="" and g.first.hint(g)=="":
		hint="往箭頭走，靠近怪物自動打"
	if g.mode=="room" and not g.first.quiet(g):
		if idle>=5 and target!=Vector2.INF and g.loot.is_empty() and not g.done_room and amount<goal:
			hint="往箭頭走，靠近怪物自動打"
		elif not side_done and (hint=="" or g.done_room and idle<5) and amount<goal and g.loot.is_empty():
			var d:Dictionary=g.plan.rooms[g.step_i]
			var extra:String={"clear":"碰亮石","bell":"敲破鐘","flame":"把火帶到門口","guard":"守石頭 %d 秒"%maxi(1,ceili(5-g.guard_t)),"cold":"打熄藍燈"}.get(d.open,"")
			if extra!="" and (d.open!="clear" or g.seal_on):hint="可選　"+extra+"，多拿能量和寶箱"
		if reward_time>0:hint=reward_message
	if boss_at!=Vector2.INF:
		beam_time-=dt
		if beam_time<=0 and (not g.boss or g.boss.state=="wait"):
			beam_time=.85
			g.fx.reveal_pillar(boss_at,Color(1,.63,.20),2.0,1.3)