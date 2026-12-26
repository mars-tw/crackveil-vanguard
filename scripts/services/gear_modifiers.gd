extends "res://scripts/services/gear_status.gd"

# A swing owns one context from its impact frame through the last target.
# Extra hits bypass this dispatcher and use Enemy.take_damage with crit off.
var target_pairs := {}
var marks := {}
var first_boss_hits := {}
var last_swing := {}
var recent_strikes := []

func start(manager: Node, loadout: Dictionary, snapshot := {}) -> void:
	super.start(manager,loadout,snapshot)
	target_pairs.clear()
	marks.clear()
	last_swing.clear()
	first_boss_hits.clear()
	recent_strikes.clear()
	if snapshot is Dictionary and snapshot.get("sources")==sources:
		first_boss_hits = snapshot.get("first_boss_hits",{}).duplicate()
		recent_strikes = snapshot.get("recent_strikes",[]).duplicate()

func snapshot() -> Dictionary:
	var row := super.snapshot()
	if not row.is_empty():
		row.first_boss_hits = first_boss_hits.duplicate()
		row.recent_strikes = recent_strikes.duplicate()
	return row

func _target_id(target:Node) -> String:
	return str(target.get_instance_id()) + "/" + str(target.get("spawn_token"))

func _active(foe:Node) -> bool:
	return is_instance_valid(foe) and foe.get("is_active")==true and float(foe.hp)>0.0

func _special(foe:Node) -> bool:
	return foe.get("is_boss")==true or foe.get("is_elite")==true

func _near(point: Vector2, radius: float, avoid: Node = null) -> Array:
	var targets := []
	for foe in gm.get_node("/root/EntityFactory").get_enemies_in_radius(point,radius):
		if foe != avoid and _active(foe) and point.distance_squared_to(foe.global_position)<=radius*radius:
			targets.append(foe)
	targets.sort_custom(func(a,b):return point.distance_squared_to(a.global_position)<point.distance_squared_to(b.global_position))
	return targets

func _extra_hit(foe:Node, amount:float, key:String, origin:Vector2) -> void:
	if not _active(foe) or amount<=0 or extra or not gm.game_running or gm.stage_victory_pending:
		return
	extra=true
	var dealt := float(foe.take_damage(amount,origin))
	if dealt>0:
		gm.record_weapon_damage(hero,"armory_"+key,dealt,"",foe)
	extra=false

func _splash(point:Vector2,radius:float,limit:int,amount:float,key:String,omit:Node=null) -> void:
	var targets := _near(point,radius,omit)
	for i in mini(limit,targets.size()):
		_extra_hit(targets[i],amount,key,point)

func _tick_pending() -> void:
	for i in range(pending.size()-1,-1,-1):
		var row: Dictionary = pending[i]
		if now<row.time:
			continue
		if row.kind=="field":
			_splash(row.at,145,3,row.damage,"set_06:4")
			row.ticks-=1
			if row.ticks>0:
				row.time+=1.0
				continue
		else:
			var foe: Node = row.ref.get_ref()
			if _active(foe) and _target_id(foe)==row.token:
				_extra_hit(foe,row.damage,"leg_24",hero.global_position)
		pending.remove_at(i)

func _mark(key:String, foe:Node, duration:float) -> void:
	marks[key]={"ref":weakref(foe),"token":_target_id(foe),"end":now+duration}

func marked(key:String) -> Node:
	if not marks.has(key) or marks[key].end<=now:
		return null
	var foe: Node = marks[key].ref.get_ref()
	return foe if _active(foe) and _target_id(foe)==marks[key].token else null

func _pair(foe:Node, spirit:int) -> void:
	var token := _target_id(foe)
	var row: Dictionary = target_pairs.get(token,{})
	var other := int(row.get("spirit",-1))!=spirit
	var age := now-float(row.get("at",-10.0))
	target_pairs[token]={"at":now,"spirit":spirit}
	if target_pairs.size()>48:
		for k in target_pairs.keys():
			if target_pairs[k].at<now-3.0:
				target_pairs.erase(k)
	if other and age<=2.0 and proc("leg_02",8):
		_mark("leg_02",foe,4.0)
	if other and age<=3.0 and proc("set_03:4",5):
		_splash(foe.global_position,140,4,float(flags.last_spirit)*0.70,"set_03:4")

func seal_rate() -> float:
	if not enabled:
		return 1.0
	return 1.0 + 0.01*minf(CAPS.seal_speed,2*v("base32")+v("aff19")+3*v("u10")+(25 if live("uniq_07") else 0))

func seal_tick(index:int,point:Vector2,radius:float,delta:float) -> void:
	if not enabled:
		return
	if index!=seal_number or now-last_seal_time>maxf(0.1,delta*1.5):
		seal_seconds=0
	seal_number=index
	seal_point=point
	last_seal_time=now
	seal_seconds+=delta
	var scope := str(index)
	if limited("leg_10",scope):
		for member in members():
			if member!=hero:
				shield(member,member.max_hp*0.08,4)
	if limited("word03",scope):
		for member in members():
			if member.global_position.distance_to(point)<=radius:
				shield(member,24,5)
	if seal_seconds>=1.0 and limited("leg_33",scope):
		timers.leg_33=now+5
		flags.seal_area=[point,radius]
	if seal_seconds>=2.0 and limited("set_04:4",scope):
		flags.heal_spirits=[]
		flags.ready_spirits=mini(5,path.shades.size()) if is_instance_valid(path) else 0

func seal_done(index:int,point:Vector2) -> void:
	if not enabled or index<0 or index>2 or once.has("seal"+str(index)):
		return
	once["seal"+str(index)]=true
	last_seal_time=-100
	seal_seconds=0
	timers.erase("uniq_07")
	heal(hero,5*v("base22")+v("aff20"))
	replenish(12*v("u11"))
	for member in members():
		if member!=hero: heal(member,6*v("d11"))
		if effects.has("set_02:4"): heal(member,member.max_hp*0.06)
	if proc("set_02:4",0): timers["set_02:4"]=now+6
	if proc("a11",0): timers.a11=now+6
	if proc("leg_31",0): timers.leg_31=now+10
	if proc("leg_35",0): timers.leg_35=now+6
	if proc("word04",0): _splash(point,220,6,48,"word04")

func incoming(member: Node, amount: float, kind: String, attacker: Node, origin: Vector2) -> float:
	if not enabled or amount<=0:
		return amount
	var reduction := 0.0
	var flat := 0.0
	if member==hero:
		if hp_ratio()<0.30: reduction+=3*v("d04")
		if effects.has("d10") and inside_seal(): reduction+=2*v("d10")
		if kind=="melee":
			reduction+=v("aff13")
			if hero.channel_active: reduction+=2*v("d02")
			if moving: reduction+=v("d15")
		if kind=="projectile":
			reduction+=v("base34")+v("aff14")+2*v("d13")
		if formation()=="wedge" and origin!=Vector2.ZERO and hero.get_facing_direction().dot(origin-hero.global_position)>0:
			reduction+=2*v("d23")
		var boss: bool = is_instance_valid(attacker) and attacker.get("is_boss")==true
		if boss or kind=="boss_skill":
			if kind!="melee": reduction+=2*v("d05")
			var key := "%s/%s/%d" % [str(gm.selected_stage_id),str(gm.special_mode),int(gm.boss_kills_total)]
			if not first_boss_hits.has(key):
				first_boss_hits[key]=true
				flat+=12*v("d20")
			if kind!="melee" and not first_boss_hits.has(key+"/skill"):
				first_boss_hits[key+"/skill"]=true
				flat+=6*v("base09")
		elif is_instance_valid(attacker) and attacker.get("is_elite")==true:
			reduction+=2*v("d14")
		elif is_instance_valid(attacker):
			reduction+=2*v("d19")
			if kind in ["melee","projectile"]: reduction+=v("base11")
	elif formation()=="ring":
		reduction+=2*v("d09")
	elif formation()=="scatter" and kind in ["area","boss_skill"]:
		reduction+=2*v("d16")
	return maxf(0.0,amount*(1.0-minf(CAPS.reduction,reduction)*0.01)-flat)

func hurt(before:float,kind:String,attacker:Node) -> void:
	if not enabled or not is_instance_valid(hero) or hero.current_hp>=before:
		return
	safe_since=now
	if hero.current_hp<=0:
		return
	if kind=="melee" and _active(attacker) and proc("uniq_02",3):
		_extra_hit(attacker,minf(80,hero.max_hp*0.12),"uniq_02",hero.global_position)
	if kind in ["melee","projectile","boss_skill"] and effects.has("leg_12"):
		timers.leg_12=now+4
	if before>=hero.max_hp*0.40 and hp_ratio()<0.40:
		if armed and is_instance_valid(path) and not path.shades.is_empty() and proc("leg_11",18):
			shield(hero,hero.max_hp*minf(0.12,path.shades.size()*0.03),4)
			armed=false
		if limited("d22"): shield(hero,16*v("d22"),4)
	if gm.boss_active and before>=hero.max_hp*0.35 and hp_ratio()<0.35 and limited("word05"):
		heal(hero,hero.max_hp*0.10)
		shield(hero,30,3)

func party_bonus(member:bool) -> float:
	if not enabled:
		return 0.0
	var n := 4*v("a11") if live("a11") else 0.0
	if member:
		if hp_ratio()>0.80: n+=2*v("base23")
		if live("set_02:4"): n+=18
		match formation():
			"wedge": n+=v("aff07")
			"ring": n+=2*v("a09")
			"scatter": n+=3*v("a16")
	else:
		n+=minf(3.0,0.5*v("a24")*followers)
	return minf(CAPS.damage,n)

func enemy_bonus(foe: Node) -> float:
	var bonus := 4*v("a04") if foe.max_hp>0 and foe.hp<foe.max_hp*0.30 else 0.0
	if v("line_ember")>0 and foe.max_hp>0 and foe.hp<foe.max_hp*.30:
		bonus+=10
	if foe.get("is_boss")==true:
		bonus+=v("aff06")+3*v("a05")-12*v("uniq_08")
	elif foe.get("is_elite")==true:
		bonus+=v("aff05")+4*v("a14")
		if effects.has("a10") and inside_seal(): bonus+=5*v("a10")
	return bonus

func basic_range() -> float:
	return 1.20 if live("set_01:4") and counts.get("rush",0)>0 else 1.0

func interrupt_spin() -> void:
	counts.spin=0

func begin(kind:String,index:=0,forward:=Vector2.RIGHT) -> Dictionary:
	var hit := {"kind":kind,"index":index,"seen":{},"hits":0,"kills":0,"bonus":0.0,"radius":1.0,
		"serial":sequence(),"direction":forward,"critical":0.0,"power":0.0,"base":0.0,"special":false}
	match kind:
		"basic":
			hit.bonus = v("base13")+v("aff01")+2*v("a01")-12*v("uniq_11")
			if v("line_dawn")>=2 and hp_ratio()>=.8:hit.bonus+=8
			if index==2: hit.bonus+=3*v("base01")
			if live("dash_basic"): hit.bonus+=4*v("a03")
			if hp_ratio()>0.80: hit.bonus+=3*v("a07")
			if hero.temporary_shield_hp>0: hit.bonus+=4*v("a08")
			if moving: hit.bonus+=3*v("a15")
			if now-safe_since>=5.0: hit.bonus+=4*v("a20")
			if live("leg_25"): hit.bonus+=16
			if live("set_02:4"): hit.bonus+=18
			if basic_range()>1.0:
				hit.radius=1.20
				counts.rush-=1
				if index==2: hit.bonus+=30
			hit.critical=v("a19")+v("aff04")
			hit.power=4*v("a22")+2*v("base30")
			if live("uniq_03") and counts.get("risk",0)>0:
				hit.critical+=18
				counts.risk-=1
			if index==0: last_swing.clear()
		"spin":
			hit.bonus=v("base31")+v("aff02")+3*v("a02")-18*v("uniq_01")
			if v("line_jade")>=2 and moving:hit.bonus+=10
			if use("leg_16"): hit.radius+=0.20
			if use("leg_31"):
				hit.bonus+=35
				hit.radius+=0.15
			if now-safe_since>=5.0 and proc("uniq_12",8): hit.bonus+=40
		"draw":
			hit.bonus=5*v("a06")
			if use("dash_draw"): hit.bonus+=4*v("base14")
			if use("dodge"):
				hit.bonus+=8*v("a12")
				hit.counter=effects.has("word06")
			hit.rush=use("boss_draw")
		"mark":
			hit.bonus=3*v("base27")+4*v("a18")+(32 if flags.get("marked",false) else 0)
		"pet","spirit":
			hit.bonus=v("aff08")+3*v("a21")
			if kind=="spirit":
				hit.bonus+=2*v("base02")
				if live("leg_29"): hit.bonus+=15
				if live("leg_20") and index<5 and not flags.dash_spirits.has(index):
					flags.dash_spirits.append(index)
					hit.bonus+=20
		"storm":
			hit.first_range=1.25 if live("leg_21") else 1.0
			hit.jump=1.0+0.04*v("base04")+(0.20 if live("set_05:2") else 0.0)
			hit.extra_range=70.0 if live("word17") else 0.0
			hit.extra_jumps=int(live("word17"))+int(live("leg_30"))
			hit.wind=walked>=2.0
			hit.sealed=live("leg_33")
			hit.charged=0
	return hit

func _bonus(hit:Dictionary,foe:Node,token:String,slow:bool) -> float:
	var value := float(hit.bonus)
	if hit.kind not in ["pet","spirit"]:
		value+=enemy_bonus(foe)
	match hit.kind:
		"basic":
			if foe.get("is_elite")==true: value+=3*v("base08")
			if slow:
				value+=3*v("base26")
				var local := "slow/"+token
				if effects.has("uniq_05") and ready(local):
					value+=30
					cooldowns[local]=now+2.0
			if formation()=="wedge" and hit.direction.dot(foe.global_position-hero.global_position)>0: value+=3*v("a23")
			if hit.hits==0 and use("uniq_01"): value+=50
			if hit.index==2 and last_swing.get(token)==2 and trigger_once("leg_13",hit.serial,3): value+=30
		"draw":
			if hit.hits==0: value+=v("aff03")
		"spirit":
			if marked("leg_02")==foe: value+=18
			if marked("set_03:2")==foe: value+=12
			if marked("leg_08")==foe: value+=15
			if marked("word13")==foe: value+=20
			if effects.has("leg_23") and foe.hp<foe.max_hp*0.30:
				recent_strikes=recent_strikes.filter(func(t):return now-float(t)<1.0)
				if recent_strikes.size()<2:
					value+=35
					recent_strikes.append(now)
		"storm":
			if hit.hits==0:
				value+=3*v("base03")
				if use("leg_09"): value+=25
				if live("standing_arc") and proc("set_06:2",4): value+=15
				for key in ["standing_arc","leg_21","word17","leg_30","set_05:2","leg_33"]:
					timers.erase(key)
			elif hit.hits<=2:
				value+=20*v("leg_15")
			if hit.sealed and hit.charged<4 and foe.global_position.distance_to(flags.seal_area[0])<=flags.seal_area[1]:
				value+=25
				hit.charged+=1
	return value

func strike(hit:Dictionary,foe:Node,base:float,origin:Vector2) -> float:
	if not enabled:
		return float(foe.take_damage(base,origin))
	if extra or not _active(foe) or base<=0.0 or hit.get("done",false):
		return 0.0
	var token := _target_id(foe)
	if hit.seen.has(token): return 0.0
	hit.seen[token]=true
	var slow := foe.has_method("has_status_effect") and bool(foe.has_status_effect("slow"))
	var bonus := _bonus(hit,foe,token,slow)
	crit_chance=minf(CAPS.crit,float(hit.critical))*0.01
	crit_power=float(hit.power)*0.01
	var total := minf(CAPS.damage,bonus + party_bonus(false))
	var actual := float(foe.take_damage(base*(1.0+total*0.01),origin))
	crit_chance=0
	crit_power=0
	if actual<=0: return 0.0
	var critical: bool = foe.get("last_hit_critical")==true
	var killed: bool = foe.hp<=0
	var special := _special(foe)
	hit.special=hit.special or special
	hit.hits+=1
	hit.kills+=int(killed)
	if hit.hits==1:
		hit.first=foe
		hit.at=foe.global_position
		hit.base=base
		hit.actual=actual
		hit.boss=foe.get("is_boss")==true
	hit.last=foe
	match hit.kind:
		"basic":
			if hit.index==0: last_swing[token]=1
			if hit.index==1 and last_swing.get(token)==1: last_swing[token]=2
			if critical and proc("u19",5): timers.u19=now+2
			if killed and proc("u04",3): replenish(3*v("u04"))
			if hit.hits==1:
				if proc("uniq_01",4): timers.uniq_01=now+2
				if live("leg_19") and proc("leg_19",5):
					timers.erase("leg_19")
					reduce_spin(0.6)
					walked=0.0
				if use("dodge_heal"): heal(hero,hero.max_hp*0.03)
			if not killed and special:
				if proc("set_03:2",5): _mark("set_03:2",foe,4)
				if foe.get("is_boss")==true and proc("leg_08",8): _mark("leg_08",foe,4)
		"draw":
			if hit.hits==1:
				if proc("d06",5): shield(hero,7*v("d06"),2)
				if hit.get("counter",false) and proc("word06",8):
					_extra_hit(foe,minf(100,actual*0.40),"word06",origin)
				if proc("word07",4): _splash(hit.at,140,4,28,"word07",foe)
			if hit.rush and foe.get("is_boss")==true and trigger_once("word09",hit.serial,8):
				_extra_hit(foe,90,"word09",origin)
				replenish(16)
		"spirit":
			_spirit_hit(foe,hit,base,killed,special)
		"pet":
			companion_hit()
		"storm":
			if hit.hits==1:
				if critical and proc("leg_09",6): timers.leg_09=now+5
				if use("leg_12") and proc("leg_12",10): heal(hero,hero.max_hp*0.05)
				if special and proc("word16",4): _extra_hit(foe,38,"word16",origin)
			if slow and trigger_once("leg_18",hit.serial,4): hero.dash_cooldown_timer=maxf(0.0,hero.dash_cooldown_timer-0.5)
			if special and trigger_once("leg_03",hit.serial,5): _splash(foe.global_position,180,2,hit.base*0.40,"leg_03",foe)
	return actual

func companion_hit() -> void:
	if enabled and proc("d21",6): heal(hero,2*v("d21"))

func _nth(key:String,n:int,duration:float) -> bool:
	if not effects.has(key) or not ready(key): return false
	counts[key]=int(counts.get(key,0))+1
	if counts[key]<n: return false
	counts[key]=0
	return proc(key,duration)

func _spirit_hit(foe:Node,hit:Dictionary,base:float,killed:bool,special:bool) -> void:
	companion_hit()
	if _nth("word11",4,5): heal(hero,6)
	if _nth("leg_05",6,6):
		if _active(foe): foe.apply_status_effect("slow",2.0,0.25)
		var count := 0
		for target in _near(hit.at,135,foe):
			if _special(target): continue
			target.apply_status_effect("slow",2.0,0.25)
			count+=1
			if count==2: break
	if special and not killed and proc("word13",9): _mark("word13",foe,5)
	if now-last_seal_time<0.1 and seal_number>=0 and limited("word14",str(seal_number)):
		shield(hero,minf(40.0,8.0*path.shades.size()) if is_instance_valid(path) else 8.0,6)
	if hit.index<int(flags.get("ready_spirits",0)) and hit.index not in flags.heal_spirits:
		flags.heal_spirits.append(hit.index)
		if _active(foe): foe.apply_status_effect("slow",2.0,0.25)
		heal(hero,hero.max_hp*0.01)
	if killed:
		if proc("leg_17",6):
			var ally := lowest()
			if is_instance_valid(ally): heal(ally,ally.max_hp*0.06)
		if proc("set_04:2",5): timers["set_04:2"]=now+3
		if not special and proc("word12",4): _splash(hit.at,120,4,24,"word12",foe)
	if effects.has("leg_02") or effects.has("set_03:4"):
		flags.last_spirit=base
		_pair(foe,hit.index)
	if _nth("leg_32",9,5):
		_extra_hit(foe,base*0.8,"leg_32",hero.global_position)
	if proc("leg_26",4): _splash(hit.at,140,2,base*0.35,"leg_26",foe)

func finish(hit:Dictionary) -> void:
	if not enabled or hit.get("done",false):
		return
	hit.done=true
	var n := int(hit.hits)
	if hit.kind=="spin" and n==0: interrupt_spin()
	if n==0: return
	match hit.kind:
		"basic":
			if hit.index==2:
				if proc("set_01:2",3): reduce_spin(0.4)
				if proc("leg_28",3) and is_instance_valid(path):
					path.next_mark = maxf(gm.elapsed_time,path.next_mark-0.5)
				if proc("leg_01",4):
					var count := 0
					for foe in _near(hero.global_position,340):
						var offset: Vector2 = foe.global_position-hero.global_position
						if offset.dot(hit.direction)<0 or absf(offset.cross(hit.direction))>30: continue
						_extra_hit(foe,hit.base*0.45,"leg_01",hero.global_position)
						count+=1
						if count==4: break
				last_swing.clear()
		"spin":
			counts.spin=int(counts.get("spin",0))+1
			if counts.spin%3==0:
				if proc("base15",5): replenish(2)
				if proc("word08",7): shield(hero,18,3)
			if n>=3:
				if proc("word01",6): heal(hero,4)
				if proc("set_01:4",8):
					timers["set_01:4"]=now+5
					counts.rush=3
			if hit.kills>=3 and proc("leg_07",7): heal(hero,hero.max_hp*0.04)
			if proc("leg_14",7): timers.leg_14=now+3
			if hit.special and proc("leg_22",7): shield(hero,hero.max_hp*0.08,3)
			if proc("uniq_09",6): heal(hero,hero.max_hp*0.015*mini(4,n))
		"storm":
			if n>=3 and proc("word15",4): replenish(10)
			if n>=4:
				if proc("leg_06",6): shield(hero,hero.max_hp*0.07,3)
				if proc("set_05:4",5): _extra_hit(hit.first,hit.base*0.55,"set_05:4",hit.last.global_position)
			if hit.wind and proc("leg_36",8):
				heal(hero,hero.max_hp*0.01*mini(4,n))
				walked=0.0
			if not _special(hit.last) and _active(hit.last) and proc("leg_27",3):
				hit.last.apply_status_effect("slow",2.0,0.35)
			if n==1:
				if proc("leg_24",4):
					pending.append({"kind":"arc","time":now+0.5,"ref":weakref(hit.first),"token":_target_id(hit.first),"damage":hit.base*0.45})
				if proc("set_06:4",7):
					pending.append({"kind":"field","time":now+1,"ticks":3,"at":hit.at,"damage":hit.base*0.2})
				if hit.boss and proc("word18",6):
					_extra_hit(hit.first,minf(120.0,hit.actual*0.8),"word18",hero.global_position)
					shield(hero,12,3)
