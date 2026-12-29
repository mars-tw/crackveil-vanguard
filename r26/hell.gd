extends RefCounted
const SECOND_LIMIT := 180.0
const PITY := 6
const CHANCE := 12
const COST := ["反流沙","無聲鈴","逆時針","灰燼門方"]
const BODIES := ["r9_e02_rhino","r9_e01_mantis","r9_e03_monk","r9_e03_monk"]
const SECRET := {2:["牽沙人",1,0],5:["沉井娘",0,1],8:["漏刻師",2,2]}
const CLOAK := "餘燼披風"
const THREAD := "熔心絲"
const ROOMS := {
	22:["投炭口","ruin"],21:["西風箱","court2"],23:["東風箱","court2"],
	16:["左爐","forge"],18:["右爐","forge"],
	11:["卸鐵台","ruin"],12:["冷卻池","sunken"],13:["提鎚台","ruin"],
	7:["裁縫間","forge"],2:["熔心室","forge_boss"]
}
const WAVES := {
	16:[["爐邊扛柴工",0],["撥火手",1]],
	18:[["偷炭客",1],["看火人",2]],
	7:[["折針匠",2],["磨剪師",1],["砧板老闆",0]],
	2:[["爐心裁縫",3]]
}
const SPAWNS := [[-3.0,1.5],[3.0,1.5],[0.0,2.3]]
var state: Dictionary
var save: Callable
var _issued := {}
var _elapsed := 0.0

func _init(data: Dictionary) -> void:
	state = data
	state.merge({"items":{},"skins":{},"hell":{}})
	state.hell.merge({"pity":{},"claimed":{},"serial":0,"active":{},"wins":0})

func _error(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

func _write(next: Dictionary, delta := {}, unlock := false) -> bool:
	if not save.is_valid(): return false
	var previous: Dictionary = state.hell
	var before := {}
	for k in delta:
		before[k] = state.items.get(k)
		if int(state.items.get(k,0)) + int(delta[k]) < 0: return false
	var old_skin = state.skins.get(CLOAK)
	state.hell = next
	for k in delta:
		state.items[k] = int(state.items.get(k,0)) + int(delta[k])
	if unlock: state.skins[CLOAK] = true
	if save.call() == true:
		_elapsed = 0.0
		return true
	state.hell = previous
	for k in before:
		if before[k] == null: state.items.erase(k)
		else: state.items[k] = before[k]
	if unlock:
		if old_skin == null: state.skins.erase(CLOAK)
		else: state.skins[CLOAK] = old_skin
	return false

func _spec(uid: String, title: String, skill: int, role: String, scale_hp: float) -> Dictionary:
	return {"id":uid,"name":title,"kind":BODIES[skill],"skill":skill,"role":role,"hp_scale":scale_hp}

var field_gate:Dictionary={}

func _hidden_id(stage: int) -> String:
	var token := str(field_gate.run) if field_gate.get("stage",0)==stage else str(state.get("gates",{}).get(str(stage),{}).get("run",""))
	return "" if token.is_empty() else "hidden/%d/%s" % [stage,token]

func hidden(stage: int, solved: bool) -> Dictionary:
	if not solved or not SECRET.has(stage) or not state.hell.active.is_empty(): return {}
	var uid := _hidden_id(stage)
	if uid.is_empty() or state.hell.claimed.has(uid): return {}
	_issued[uid] = stage
	var record: Array = SECRET[stage]
	return _spec(uid,record[0],record[1],"隱藏王",6.5)

func progress() -> Array:
	var rows := []
	for stage in SECRET:
		var item: String = COST[SECRET[stage][2]]
		var misses := int(state.hell.pity.get(str(stage),0))
		rows.append({"stage":stage,"item":item,"have":int(state.items.get(item,0)),
			"misses":misses,"chance":CHANCE,"guarantee":PITY,"remaining":PITY-misses,
			"text":"%s　持有 %d 件，最多再打 %d 次必掉。" % [item,int(state.items.get(item,0)),PITY-misses]})
	return rows

func defeat_hidden(uid: String) -> Dictionary:
	var stage := int(_issued.get(uid,0))
	if stage == 0 or uid != _hidden_id(stage) or state.hell.claimed.has(uid) or not state.hell.active.is_empty():
		return _error("這場已結算或已離場。")
	var key := str(stage)
	var misses := int(state.hell.pity.get(key,0))
	var rng := RandomNumberGenerator.new()
	rng.seed = uid.hash()
	var guaranteed := misses + 1 >= PITY
	var hit := guaranteed or rng.randi_range(1,100) <= CHANCE
	var loot := {}
	var item: String = COST[SECRET[stage][2]]
	if hit: loot[item] = 1
	var next: Dictionary = state.hell.duplicate(true)
	next.claimed[uid] = true
	next.pity[key] = 0 if hit else misses+1
	if not _write(next,loot): return _error("沒存成功，這場還沒結算。")
	_issued.erase(uid)
	return {"ok":true,"loot":loot,"guaranteed":guaranteed,"progress":progress(),
		"text":"拿到%s！" % item if hit else "差一點！最多再打 %d 次就有%s。" % [PITY-misses-1,item]}

func corner() -> Dictionary:
	var resume: bool = not state.hell.active.is_empty()
	if not resume and not state.get("passed",{}).get("5",false): return {}
	var ready := true
	for item in COST:
		if int(state.items.get(item,0)) < 1: ready = false
	var confirm := "開門會用掉反流沙、無聲鈴、逆時針和灰燼門方各一份。\n限時 180 秒。倒下或超時不退還。要開嗎？"
	if resume: confirm = "門還開著，剩 %d 秒。繼續挑戰，這次不扣道具。" % ceili(state.hell.active.seconds)
	return {"at":[1323,756],"texture":"res://r26/art/hell_open.png" if resume else "res://r26/art/hell_broken.png",
		"ready":ready or resume,"resume":resume,"progress":progress(),"recipe":int(state.items.get(COST[3],0)),
		"confirm":confirm,"name":"地獄之門" if resume else "缺了一角的門"}

func open(confirmed: bool, hero_hp: float) -> Dictionary:
	if not state.hell.active.is_empty(): return view()
	var sign := corner()
	if sign.is_empty() or not sign.ready: return _error("還少了點東西。")
	if not confirmed or hero_hp <= 0.0 or not is_finite(hero_hp): return _error("沒有開門。")
	var delta := {}
	for item in COST: delta[item] = -1
	var next: Dictionary = state.hell.duplicate(true)
	next.serial = int(next.serial)+1
	next.active = {"run":"hell/%d" % next.serial,"cell":22,"visited":{"22":true},"cleared":{},
		"seconds":SECOND_LIMIT,"hp":hero_hp,"enemies":[]}
	if not _write(next,delta): return _error("沒存成功，門沒開，道具都還在。")
	return view()

func _exits(a: Dictionary) -> Array:
	if not a.enemies.is_empty(): return []
	var here := int(a.cell)
	var exits := []
	for dest in [here-5,here+5,here-1,here+1]:
		if not ROOMS.has(dest): continue
		if absi(here-dest) == 1 and absi(here%5-dest%5) != 1: continue
		if dest == 7 and not (a.cleared.has("16") and a.cleared.has("18")): continue
		exits.append(dest)
	return exits

func view() -> Dictionary:
	var a: Dictionary = state.hell.active
	if a.is_empty(): return {}
	var cell := int(a.cell)
	var result: Dictionary = a.duplicate(true)
	result.ok = true
	result.title = ROOMS[cell][0]
	result.room = ROOMS[cell][1]
	result.exits = _exits(a)
	result.tiles = []
	for key in a.visited: result.tiles.append(int(key))
	var left:bool=a.cleared.has("16")
	var right:bool=a.cleared.has("18")
	var count:=int(left)+int(right)
	result.goal = "點路口選路，熄滅兩座爐火"
	if count==1:result.goal="到%s熄火"%("右爐" if left else "左爐")
	elif count==2:result.goal="北門開了，找爐心裁縫"
	if not a.enemies.is_empty():
		if cell==2:result.goal="打倒爐心裁縫"
		elif cell==7:result.goal="清掉精英開門，還有 %d 名"%a.enemies.size()
		else:result.goal="打倒爐邊精英，還有 %d 名"%a.enemies.size()
	result.furnaces=count
	return result

func move_to(cell: int) -> Dictionary:
	var a: Dictionary = state.hell.active
	if a.is_empty() or not _exits(a).has(cell): return _error("這邊還過不去。")
	var next: Dictionary = state.hell.duplicate()
	var n: Dictionary = a.duplicate(true)
	next.active = n
	n.cell = cell
	n.visited[str(cell)] = true
	if WAVES.has(cell) and not n.cleared.has(str(cell)):
		for i in WAVES[cell].size():
			var record: Array = WAVES[cell][i]
			var uid := "%s/%d/%d" % [n.run,cell,i]
			var enemy := _spec(uid,record[0],record[1],"地獄之主" if cell==2 else "灰爐精英",14.0 if cell==2 else 4.8)
			enemy.at = [-1.36,4.51] if cell==2 else SPAWNS[i].duplicate()
			n.enemies.append(enemy)
	if not _write(next): return _error("沒存成功，還在原地。")
	return view()

func _end(outcome: String) -> Dictionary:
	var next: Dictionary = state.hell.duplicate()
	var won := outcome=="won"
	var reward := {}
	var result := {"ok":true,"return_to":"village","outcome":outcome,"run":next.active.run,"loot":reward}
	if won:
		reward[THREAD] = 3
		if not state.skins.get(CLOAK,false): result.skin = CLOAK
		next.wins = int(next.wins)+1
	next.active = {}
	if not _write(next,reward,won): return _error("結算還沒存好，請重試。")
	return result

func defeat(uid: String) -> Dictionary:
	var a: Dictionary = state.hell.active
	if a.is_empty(): return _error("門已經關了。")
	for i in a.enemies.size():
		if a.enemies[i].id != uid: continue
		if int(a.cell)==2: return _end("won")
		var next: Dictionary = state.hell.duplicate()
		var n: Dictionary = a.duplicate(true)
		next.active = n
		n.enemies.remove_at(i)
		if n.enemies.is_empty(): n.cleared[str(int(n.cell))] = true
		if not _write(next): return _error("擊倒紀錄還沒存好，請重試。")
		return view()
	return _error("這隻已經倒了。")

func tick(dt: float, hero_hp: float, health: Dictionary = {}, force_save := false) -> Dictionary:
	var a: Dictionary = state.hell.active
	if a.is_empty(): return {}
	if not is_finite(dt) or dt < 0 or not is_finite(hero_hp): return _error("時間或血量不正確。")
	if dt >= float(a.seconds): return _end("timeout")
	if hero_hp <= 0: return _end("fallen")
	var checkpoint := force_save or _elapsed+dt >= 5.0
	var n: Dictionary = a.duplicate(true) if checkpoint else a
	n.seconds = float(a.seconds)-dt
	n.hp = hero_hp
	for enemy in n.enemies:
		if health.has(enemy.id):
			var hp := float(health[enemy.id])
			if hp > 0.0 and is_finite(hp): enemy.health = hp
	if checkpoint:
		var next: Dictionary = state.hell.duplicate()
		next.active = n
		if not _write(next): return _error("進度還沒存好，請先暫停並重試。")
	else: _elapsed += dt
	return {"ok":true,"seconds":n.seconds,"hp":n.hp}
