extends "res://scripts/services/gear_rules.gd"

# Mutable effects live for one sortie, not on inventory instances. Timers use
# simulation time; opening a panel or suspending the app cannot advance them.
var gm: Node
var hero: Node
var effects := {}
var sources := {}
var enabled := false
var now := 0.0
var cooldowns := {}
var timers := {}
var counts := {}
var fired := {}
var events := {}
var once := {}
var serial := 0
var flags := {}
var moving := false
var walked := 0.0
var idle := 0.0
var safe_since := 0.0
var armed := true
var followers := 0
var seal_number := -1
var seal_seconds := 0.0
var last_seal_time := -100.0
var seal_point := Vector2.ZERO
var last_shields := {}
var extra := false
var crit_chance := 0.0
var crit_power := 0.0
var resumed_path := {}
var pending := []
var path: Node

func setup(manager: Node, progress: Node, snapshot: Dictionary = {}) -> void:
	var items := {}
	var selected := {}
	var armory = progress.get("armory")
	if armory != null:
		items = armory.equipped()
		selected = {"words":armory.active_words(),"legendary":armory.active_legendary()}
	start(manager,aggregate(items,str(progress.captain_path),selected),snapshot)

func start(manager: Node, loadout: Dictionary, snapshot := {}) -> void:
	gm = manager
	hero = gm.player
	path = null
	effects = loadout.effects
	sources = loadout.sources
	enabled = not effects.is_empty() and is_instance_valid(hero)
	crit_chance = 0.0
	crit_power = 0.0
	extra = false
	moving = false
	# Only restore the state that belonged to this exact item combination.
	var saved: Dictionary = snapshot if snapshot is Dictionary and snapshot.get("sources") == sources else {}
	for key in ["cooldowns","timers","counts","fired","events","once","flags","last_shields","resumed_path"]:
		var value: Variant = saved.get(key)
		set(key,value.duplicate(true) if value is Dictionary else {})
	pending = []
	for row in saved.get("fields",[]):
		if row is Dictionary and row.get("kind")=="field" and row.get("at") is Vector2:
			pending.append(row.duplicate())
	now = float(saved.get("clock",0.0))
	safe_since = float(saved.get("safe_since",now))
	serial = int(saved.get("serial",0))
	armed = saved.get("armed",true)
	walked = 0.0
	idle = 0.0
	seal_number = -1
	seal_seconds = 0.0
	last_seal_time = -100.0
	followers = maxi(0,members().size()-1) if enabled else 0
	if not enabled:
		return
	if not timers.has("_regen"):
		timers._regen = now + 8.0
	if hero.get("channel_energy") != null:
		hero.channel_energy = clampf(float(saved.get("energy",capacity())),0,capacity())
		hero.active_ability_cooldown_timer = float(saved.get("pulse_cd",0))
		hero.dash_cooldown_timer = float(saved.get("dash_cd",0))
		hero.auto_cleave_cooldown_timer = float(saved.get("basic_cd",0))
		hero.channel_cooldown_timer = float(saved.get("spin_cd",0))
	for member in members():
		var shield = last_shields.get(member.hero_id)
		if shield is Array and shield.size()==2 and member.get("temporary_shield_timer")!=null:
			member.temporary_shield_hp = maxf(0,shield[0])
			member.temporary_shield_timer = maxf(0,shield[1])

func bind_path(actor: Node) -> void:
	path = actor
	if not enabled or resumed_path.is_empty():
		return
	for key in ["next_cast","next_mark","next_ward","next_slash"]:
		if resumed_path.has(key):
			actor.set(key,gm.elapsed_time + maxf(0.0,resumed_path[key]))
	var remaining: Array = resumed_path.get("summons",[])
	for i in mini(remaining.size(),actor.cooldowns.size()):
		actor.cooldowns[i]=float(remaining[i])

func snapshot() -> Dictionary:
	if not enabled or not is_instance_valid(hero):
		return {}
	var shields := {}
	for member in members():
		if member.temporary_shield_timer > 0.0:
			shields[member.hero_id]=[member.temporary_shield_hp,member.temporary_shield_timer]
	var ticks := {}
	if is_instance_valid(path):
		for key in ["next_cast","next_mark","next_ward","next_slash"]:
			ticks[key] = maxf(0,float(path.get(key))-gm.elapsed_time)
		ticks.summons = path.cooldowns.duplicate()
	var fields := []
	for row in pending:
		if row.kind == "field":
			fields.append(row.duplicate())
	return {"clock":now,"safe_since":safe_since,"serial":serial,"armed":armed,
		"sources":sources.duplicate(true),"cooldowns":cooldowns.duplicate(),"timers":timers.duplicate(),
		"counts":counts.duplicate(),"events":events.duplicate(),"once":once.duplicate(),"fired":fired.duplicate(),
		"flags":flags.duplicate(true),"last_shields":shields,"resumed_path":ticks,"fields":fields,
		"energy":hero.channel_energy,"pulse_cd":hero.active_ability_cooldown_timer,
		"dash_cd":hero.dash_cooldown_timer,"basic_cd":hero.auto_cleave_cooldown_timer,"spin_cd":hero.channel_cooldown_timer}

func v(key:String) -> float:
	return float(effects.get(key,0.0))

func live(key:String) -> bool:
	return float(timers.get(key,-1.0))>now

func use(key:String) -> bool:
	if not live(key):
		return false
	timers.erase(key)
	return true

func ready(key:String) -> bool:
	return now >= float(cooldowns.get(key,0.0))

func trigger_once(key:String, event_id:int, duration:float = 0.0) -> bool:
	if not enabled or extra or not effects.has(key) or events.get(key)==event_id or not ready(key):
		return false
	events[key] = event_id
	cooldowns[key] = now + duration
	fired[key] = int(fired.get(key,0))+1
	return true

func sequence() -> int:
	serial += 1
	return serial

func proc(key:String, duration:float) -> bool:
	return trigger_once(key,sequence(),duration)

func limited(key:String, scope:String = "run") -> bool:
	var slot := key+"@"+scope
	if once.has(slot) or not proc(key,0.0):
		return false
	once[slot] = true
	return true

func members() -> Array:
	if is_instance_valid(gm) and is_instance_valid(gm.squad_manager) and gm.squad_manager.has_method("get_members"):
		return gm.squad_manager.get_members().filter(func(a):return is_instance_valid(a) and a.is_alive)
	return [hero] if is_instance_valid(hero) else []

func formation() -> String:
	return str(gm.squad_manager.get_formation_id()) if is_instance_valid(gm.squad_manager) else ""

func lowest() -> Node:
	var target: Node
	for unit in members():
		if unit != hero and (target==null or unit.current_hp/unit.max_hp < target.current_hp/target.max_hp):
			target = unit
	return target

func hp_ratio() -> float:
	return float(hero.current_hp)/maxf(1.0,float(hero.max_hp))

func relay() -> Node:
	return gm.tactical_director.get("relay") if is_instance_valid(gm.tactical_director) else null

func inside_seal() -> bool:
	var r := relay()
	return is_instance_valid(r) and r.is_open() and not r.completed and hero.global_position.distance_to(r.anchor)<=r.CAPTAIN_RADIUS

func capacity() -> float:
	return 180.0+3.0*v("base25")+v("aff21")+4.0*v("u01")

func replenish(value:float) -> void:
	if value>0.0 and hero.is_alive:
		hero.channel_energy = minf(capacity(),hero.channel_energy+value)

func heal(target:Node, amount:float) -> void:
	if is_instance_valid(target) and target.is_alive and amount>0.0:
		target.heal(amount)

func shield(target:Node, amount:float, duration:float) -> void:
	if is_instance_valid(target) and target.is_alive and amount>0.0:
		target.add_temporary_shield(amount,duration)

func flat_hp() -> float:
	return v("aff09")+5*v("base07")+8*v("base10")+8*v("d01")+minf(12.0,2*v("d24")*followers)

func healing_multiplier() -> float:
	return 1.0 + (2*v("base28")+v("aff10"))*0.01

func shield_multiplier() -> float:
	return 1.0 + (3*v("base24")+5*v("d08")-20*v("uniq_12"))*0.01

func regen() -> float:
	return v("aff22")+2*v("u02")

func speed(leader:bool) -> float:
	if not enabled:
		return 1.0
	var bonus := 5*v("u09") if live("u09") else 0.0
	if leader:
		bonus += v("base19")+v("aff15")+2*v("u15")-8*v("uniq_02")
		if hp_ratio()<0.4:
			bonus += 3*v("base17")+5*v("u22")
		if gm.boss_active:
			bonus += 3*v("u05")
		if effects.has("uniq_07") and not inside_seal():
			bonus -= 10.0
		if live("dash_walk"): bonus += 6*v("u03")
		if live("base20"): bonus += 4
		if live("uniq_06"): bonus += 25
		if live("leg_34"): bonus += 18
		if live("set_04:2"): bonus += 12
		if live("u14"): bonus += 8*v("u14")
		if live("word02"): bonus += 12
	return 1.0+minf(CAPS.move_speed,bonus)*0.01

func pickup(radius:float, leader:bool) -> float:
	if not enabled:
		return radius
	var value := radius+8*v("base16")+10*v("u07")
	if leader:
		value += v("aff17")
		if live("u19"): value += 30*v("u19")
		if live("word02"): value += 60
	if formation()=="scatter": value += 18*v("u16")
	return value * (1.0-0.25*v("uniq_06"))

func attack_rate(member:bool) -> float:
	if not enabled:
		return 1.0
	var bonus := 2*v("a13") if member else 0.0
	if live("a17"): bonus += 4*v("a17")
	if live("word10"): bonus += 15
	return 1.0+minf(CAPS.attack_speed,bonus)*0.01

func member_range() -> float:
	return 1.0+0.01*(v("aff18")+4*v("u13")+(4*v("base35") if formation()=="scatter" else 0.0))

func companion_range(spirit:bool) -> float:
	return 1.0+0.05*(v("u21")+(v("base06") if spirit else 0.0))

func cooldown(kind:String, value:float) -> float:
	if not enabled:
		return value
	var reduction := 0.0
	var floor_time := 0.5
	match kind:
		"dash":
			reduction = v("aff16")+2*v("u20")
			value += v("uniq_04")*0.6
			floor_time = 1.0
		"formation":
			reduction = 2*v("base18")+v("aff24")
			floor_time = 1.0
		"draw":
			reduction = 3*v("u06")
			value += v("uniq_09")*0.5
		"mark":
			reduction = v("aff23")+3*v("u18")
			value *= 1.0+0.25*v("uniq_10")
			floor_time = 0.6
		"spirit":
			reduction = (15 if live("leg_14") else 0)+(20 if live("leg_35") else 0)
	return maxf(floor_time,value*(1.0-minf(CAPS.cooldown,reduction)*0.01))

func tick(delta:float) -> void:
	if not enabled or not is_instance_valid(hero) or not hero.is_alive:
		return
	now += delta
	moving = hero.velocity.length_squared()>4.0
	walked = walked+delta if moving and hero.dash_active_timer<=0.0 else 0.0
	idle = 0.0 if moving else idle+delta
	if moving:
		flags.erase("stationary_shield")
	if walked>=3.0 and proc("base36",8):
		shield(hero,4,2)
	if walked>=2.0 and effects.has("leg_19"):
		timers.leg_19 = now+1.0
	if idle>=2.0 and not flags.has("stationary_shield") and proc("uniq_04",10):
		shield(hero,hero.max_hp*0.15,4)
		flags.stationary_shield = true
	if idle>=1.5 and effects.has("set_06:2"):
		timers.standing_arc = now+1
	if hp_ratio()<0.5 and proc("uniq_03",16):
		timers.uniq_03 = now+6
		counts.risk = 5
	if hp_ratio()>0.60:
		armed = true
	if not live("_regen") and proc("d07",8):
		heal(hero,2*v("d07"))
	if effects.has("d24"):
		var n := maxi(0,members().size()-1)
		if n!=followers:
			var old := flat_hp()
			followers=n
			var diff := flat_hp()-old
			hero.max_hp=maxf(1.0,hero.max_hp+diff)
			# The next squad refresh subtracts the flat bonus that is already
			# present, including followers who joined since the last refresh.
			hero.set_meta("armory_hp_flat",float(hero.get_meta("armory_hp_flat",0.0))+diff)
			hero.current_hp=minf(hero.max_hp,hero.current_hp)
	if effects.has("uniq_07") and inside_seal() and limited("uniq_07",str(relay().step)):
		timers.uniq_07 = now+4.0
	if not pending.is_empty():
		_tick_pending()
	if int(now)!=int(now-delta):
		for key in timers.keys():
			if not live(key): timers.erase(key)
		for key in cooldowns.keys():
			if ready(key): cooldowns.erase(key)

func _tick_pending() -> void:
	pass

func on_dodge() -> void:
	if not enabled:
		return
	timers.dodge = now+4.0
	if proc("u12",6) and is_instance_valid(gm.squad_manager):
		gm.squad_manager.formation_cooldown = maxf(0,gm.squad_manager.formation_cooldown-0.5*v("u12"))
	if proc("leg_34",8):
		timers.leg_34 = now+2
		timers.dodge_heal = now+2

func on_dash_end() -> void:
	if not enabled:
		return
	if proc("word02",6):
		timers.word02=now+3
	timers.dash_walk = now+1
	timers.dash_basic = now+2
	timers.dash_draw = now+2
	timers.boss_draw = now+3
	if proc("d03",5):
		shield(hero,5*v("d03"),2)
	for entry in [["base20",4.0,1.5],["leg_16",5.0,2.0],["leg_20",6.0,3.0],["leg_21",4.0,2.0],["uniq_06",4.0,2.0],["set_05:2",5.0,3.0]]:
		if proc(entry[0],entry[1]):
			timers[entry[0]]=now+entry[2]
			if entry[0]=="leg_20":
				flags.dash_spirits = []

func on_shield_end(actor:Node) -> void:
	if enabled and actor==hero and proc("u08",6):
		replenish(4*v("u08"))

func on_formation(id:String) -> void:
	if not enabled:
		return
	if proc("aff11",8): shield(hero,v("aff11"),2)
	if proc("set_02:2",7):
		var ally := lowest()
		if is_instance_valid(ally): shield(ally,ally.max_hp*0.08,3)
	if id=="ring":
		if proc("base12",8): shield(hero,6,2)
		if proc("leg_04",9): shield(hero,hero.max_hp*0.10,3)
		if proc("u09",8): timers.u09=now+3
	if id=="scatter" and proc("leg_30",8): timers.leg_30=now+4
	if id=="wedge" and proc("u23",8): hero.dash_cooldown_timer=maxf(0,hero.dash_cooldown_timer-0.3*v("u23"))
	if proc("word17",8): timers.word17=now+5
	if effects.has("word10") and inside_seal() and limited("word10",str(relay().step)):
		timers.word10=now+6

func on_recruit() -> void:
	if enabled and limited("u24"):
		replenish(20*v("u24"))

func on_loot(item:Dictionary) -> void:
	if not enabled:
		return
	if item.get("rarity",0)>=2 and limited("leg_29"):
		timers.leg_29=now+12
	if item.get("mark",-1)>=0 and limited("uniq_11"):
		flags.marked=true

func on_mark() -> void:
	if not enabled:
		return
	if proc("base33",5): replenish(3)
	if proc("d18",8): heal(hero,3*v("d18"))
	if proc("uniq_10",4): reduce_spin(0.8)

func reduce_spin(amount:float) -> void:
	hero.active_ability_cooldown_timer=maxf(0,hero.active_ability_cooldown_timer-amount)

func on_elite() -> void:
	if not enabled or extra:
		return
	if proc("u14",6): timers.u14=now+3
	if proc("uniq_08",12):
		for member in members():
			heal(member,member.max_hp*0.08)

func on_combo(previous:int, current:int) -> void:
	if not enabled or extra:
		return
	if previous<15 and current>=15:
		if proc("base29",8): replenish(4)
		if proc("leg_25",10): timers.leg_25=now+4
	if previous<20 and current>=20:
		if proc("a17",10): timers.a17=now+4
		if proc("d17",10): shield(hero,8*v("d17"),3)
