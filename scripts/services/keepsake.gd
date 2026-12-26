extends RefCounted
## Independent, mutually exclusive treasure roll. Neither a pity counter nor
## the player's main reward RNG changes the gold/red distribution.
const CAT:=preload("res://scripts/services/armory_catalog.gd")
const ITEMS:=preload("res://scripts/services/gear_items.gd")
const MONSTER_TOTAL:=2000000
const DRAW_TOTAL:=10000
const DRAW_RED:=1
const DRAW_GOLD:=10
const ODDS:={"normal":[8,1],"elite":[600,60],"boss":[6000,600]}
const LABELS:={"gold":"耀金","red":"赤曜"}
const COLORS:={"gold":"ffd447","red":"ff574f"}
static func draw_grade(roll:int) -> String:
	if roll<0 or roll>=DRAW_TOTAL:return ""
	return "red" if roll<DRAW_RED else "gold" if roll<DRAW_RED+DRAW_GOLD else ""

static func monster_grade(kind:String,roll:int) -> String:
	if not ODDS.has(kind) or roll<0 or roll>=MONSTER_TOTAL:return ""
	var weights:Array=ODDS[kind]
	return "red" if roll<weights[1] else "gold" if roll<weights[0]+weights[1] else ""

static func grade_for_kill(event:String,kind:String) -> String:
	return monster_grade(kind,ITEMS.stream("r108/mob/"+event).randi_range(0,MONSTER_TOTAL-1))

static func stage_prize(inv,s:Dictionary,grade:String,seed_key:String) -> Dictionary:
	if not LABELS.has(grade) or seed_key.is_empty():return {}
	var options:=[]
	for def in CAT.all_items():
		if def.kind==grade and ITEMS.usable(def,inv.meta.captain_path):
			options.append(def.id)
	if options.is_empty():return {}
	var random:=ITEMS.stream("r108/item/"+seed_key)
	var id:String=options[random.randi_range(0,options.size()-1)]
	var item:Dictionary=inv.create_item(s,id,grade,30,seed_key)
	if not item.is_empty():
		item.favorite=true
		for i in mini(2 if grade=="red" else 1,ITEMS.max_sockets(item)):item.sockets.append({})
	return item

static func odds_line(source:String) -> String:
	var weights:Array=ODDS[source]
	return "耀金 %s%%　赤曜 %s%%"%[str(snappedf(float(weights[0])*100.0/MONSTER_TOTAL,.00001)),str(snappedf(float(weights[1])*100.0/MONSTER_TOTAL,.00001))]
