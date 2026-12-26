extends RefCounted
## Pure item generation. Never touch the global encounter RNG, the wallet, or disk.
const CAT := preload("res://scripts/services/armory_catalog.gd")
const PROTOTYPES := {
	"captain":["操練長刀","訓練木盾"],
	"necromancer":["引魂短杖","新手魂冊"],
	"storm":["引雷短杖","練習法球"]
}

static func stream(key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	return rng

static func prototype(role: String, slot: String) -> Dictionary:
	if not PROTOTYPES.has(role) or slot not in ["mainhand","offhand"]:
		return {}
	var id := "proto_" + role + "_" + slot
	return {"uid":id,"definition_id":id,"owner":"local","source_event_id":"starter",
		"slot":slot,"role":role,"name":PROTOTYPES[role][int(slot=="offhand")],
		"prototype":true,"tier":"fine","level":1,"rank":0,"favorite":false,
		"bind_scope":"prototype","revision":0,"sockets":[],"affixes":[],"reforged_index":-1}

static func usable(definition: Dictionary, role: String) -> bool:
	return not definition.is_empty() and definition.get("role","") in ["all",role]

static func same_slot(a: String, b: String) -> bool:
	return a==b or (a in ["ring1","ring2"] and b in ["ring1","ring2"])

static func max_sockets(item: Dictionary) -> int:
	if item.get("prototype",false):
		return 0
	var slot := str(CAT.item(str(item.get("definition_id",""))).get("slot",""))
	return mini(int(CAT.slot(slot).get("max",0)), int(CAT.tier(str(item.get("tier",""))).get("holes",0)))

static func affix_value(id: String, roll: int, level: int, rank: int) -> float:
	var rule := CAT.affix(id)
	var value := lerpf(float(rule.min),float(rule.max),clampi(roll,0,100)*0.01)
	var scaled := value * (0.4+0.6*clampi(level,1,30)/30.0) * (1.0+0.04*clampi(rank,0,5))
	return floorf(scaled*100.0+0.50000001)/100.0

static func affix_pool(slot: String, existing: Array) -> Dictionary:
	var groups := {}
	for def in CAT.affixes():
		if slot in def.slots:
			if not groups.has(def.group):
				groups[def.group]=[]
			groups[def.group].append(def.id)
	for entry in existing:
		groups.erase(CAT.affix(str(entry.id)).group)
	return groups

static func choose_affix(pool: Dictionary, rng: RandomNumberGenerator, level: int, rank: int) -> Dictionary:
	var group: String = pool.keys()[rng.randi_range(0,pool.size()-1)]
	var choices: Array = pool[group]
	var id: String = choices[rng.randi_range(0,choices.size()-1)]
	var roll := rng.randi_range(0,100)
	pool.erase(group)
	return {"id":id,"roll":roll,"value":affix_value(id,roll,level,rank)}

static func make_item(uid: String, id: String, tier: String, level: int, event: String, seed_key: String, revision: int) -> Dictionary:
	var def := CAT.item(id)
	var rule := CAT.tier(tier)
	if def.is_empty() or rule.is_empty() or ("base" if tier in ["fine","rare","epic"] else tier)!=def.kind:
		return {}
	level=clampi(level,1,30)
	var rng := stream(seed_key)
	var pool := affix_pool(def.slot,[])
	if pool.size()<int(rule.affixes):
		return {}
	var item := {"uid":uid,"definition_id":id,"owner":"local","source_event_id":event,
		"slot":def.slot,"role":def.role,"name":def.name,"tier":tier,"level":level,"rank":0,
		"prototype":false,"favorite":false,"bind_scope":"account","revision":revision,
		"sockets":[],"affixes":[],"reforged_index":-1}
	for i in int(rule.affixes):
		var aff:=choose_affix(pool,rng,level,0)
		if tier in ["gold","red"]:
			aff.roll=rng.randi_range(80 if tier=="red" else 60,100)
			aff.value=affix_value(aff.id,aff.roll,level,0)
		item.affixes.append(aff)
	return item

static func reforge_choices(item: Dictionary, index: int) -> Array:
	if index<0 or index>=item.affixes.size() or item.reforged_index not in [-1,index]:
		return []
	# Exclude all other occupied groups. Choosing a different affix in the
	# current group remains legal, as does rolling a new value for that affix.
	var keep: Array = item.affixes.duplicate()
	keep.remove_at(index)
	var pool := affix_pool(item.slot,keep)
	var rng := stream("%s/reforge/%d" % [item.uid,item.get("reforges",0)])
	var options := []
	while options.size()<2 and not pool.is_empty():
		var next := choose_affix(pool,rng,item.level,item.rank)
		if item.tier in ["gold","red"]:
			next.roll=rng.randi_range(80 if item.tier=="red" else 60,100)
			next.value=affix_value(next.id,next.roll,item.level,item.rank)
		if next.id==item.affixes[index].id and next.value==item.affixes[index].value:
			continue
		options.append(next)
	return options

static func resolve_word(item: Dictionary, slot: String, role: String) -> String:
	var sockets: Array=item.get("sockets",[])
	if sockets.size()<2:
		return ""
	var seq := []
	for socket in sockets:
		if not socket is Dictionary or not socket.has("id"):
			break
		seq.append(str(socket.id))
	for size in [3,2]:
		if seq.size()<size:
			continue
		var prefix := seq.slice(0,size)
		for recipe in CAT.recipes():
			if recipe.seq==prefix and slot in recipe.slots and usable(recipe,role):
				return str(recipe.id)
	return ""

static func quality(weights: Array, rng: RandomNumberGenerator) -> int:
	var roll := rng.randi_range(0,9999)
	for index in weights.size():
		roll-=int(weights[index])
		if roll<0:
			return index
	return -1
