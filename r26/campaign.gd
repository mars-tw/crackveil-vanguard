extends RefCounted
const Gates := preload("res://r26/gates.gd")
const Explore := preload("res://r26/exploration.gd")
const Story := preload("res://r26/story.gd")
const Hell := preload("res://r26/hell.gd")
const Street := preload("res://r26/secret_street.gd")
const Combat := preload("res://r26/combat.gd")
const DRESS := preload("res://r26/cosmetics.gd")
var keys: RefCounted
var explore: RefCounted
var hell: RefCounted
var street: RefCounted
var story: RefCounted
var state: Dictionary
var purse: Dictionary
var save: Callable
var combat := Combat.new()
var actors := {}
var _gate_art: Sprite2D
var _serial := 0

func _init(keep: Dictionary, wallet: Dictionary, commit: Callable, old_lamps:=0) -> void:
	keys = Gates.new(keep,old_lamps)
	state = keys.state
	purse = wallet
	save = commit
	explore = Explore.new(state)
	story = Story.new(state)
	hell = Hell.new(state)
	street = Street.new(state)
	hell.save = commit
	street.save = commit

func bind_field(field) -> void:
	keys = field.locks26.keys
	assert(is_same(state,keys.state))
	hell.field_gate={"stage":keys.level,"run":keys.gate.run}
	actors.clear()
	explore.mount(field)
	field.locks26.rumours = []
	for i in range(1,11):
		var lines: Array = explore.puzzles.rumours(i)
		field.locks26.rumours.append(lines[0] if not lines.is_empty() else "茶館裡今天很安靜。")

func village(haven) -> void:
	if is_instance_valid(_gate_art): _gate_art.queue_free()
	var entry: Dictionary = hell.corner()
	if entry.is_empty(): return
	_gate_art = Sprite2D.new()
	_gate_art.texture = load(entry.texture)
	_gate_art.offset = Vector2(0,-220)
	_gate_art.position = Vector2(entry.at[0],entry.at[1])
	_gate_art.scale = Vector2.ONE*.25
	haven.row.add_child(_gate_art)

func inspect_gate(feet: Vector2) -> Dictionary:
	var entry: Dictionary = hell.corner()
	if entry.is_empty() or not feet.is_finite(): return {}
	if feet.distance_to(Vector2(entry.at[0],entry.at[1]))>70: return {}
	return entry

func _restore(dest: Dictionary, previous: Dictionary) -> void:
	dest.clear()
	dest.merge(previous)

func _failed() -> Dictionary:
	return {"ok":false,"applied":false,"text":"沒存成功，先留在這裡。"}

func buy_clue(id: String, in_village: bool) -> Dictionary:
	var h: Dictionary = state.hints.duplicate(true)
	var money: Dictionary = purse.duplicate()
	var result: Dictionary = explore.puzzles.buy(id,purse,in_village)
	if result.get("paid",0)>0 and (not save.is_valid() or save.call()!=true):
		_restore(purse,money)
		_restore(state.hints,h)
		return _failed()
	return result

func confirm_story(id: String, token: int) -> Dictionary:
	var old: Dictionary = state.story.duplicate(true)
	var items: Dictionary = state.items.duplicate()
	var money: Dictionary = purse.duplicate()
	var out: Dictionary = story.confirm(id,token,purse)
	if out.get("applied",false) and (not save.is_valid() or save.call()!=true):
		_restore(state.story,old)
		_restore(state.items,items)
		_restore(purse,money)
		return _failed()
	return out

func nearby() -> Dictionary:
	return explore.inspect()

func _apply(result: Dictionary, before: Dictionary) -> Dictionary:
	if result.is_empty(): return {}
	if not save.is_valid() or save.call()!=true:
		for k in before:
			if k=="street_open":
				if before[k]==null: state.erase(k)
				else: state[k] = before[k]
			else: _restore(state[k],before[k])
		return _failed()
	explore.refresh_props()
	return result

func _backup() -> Dictionary:
	var old := {"street_open":state.get("street_open")}
	for k in ["puzzles","hints","items","skins","titles","hidden"]:
		old[k] = state[k].duplicate(true)
	return old

func press(g, label: String) -> Dictionary:
	var id: String = explore.close
	if id.is_empty() or g.mode!="room" or g.hero.dead(): return {}
	if g.hero.spot.distance_to(explore.sites[id].at)>2.4: return {}
	var before := _backup()
	var out: Dictionary = explore.press(label)
	if out.get("exit")=="street":
		if not street.enter(explore.level): return _failed()
		return {"exit":"street","room":street.view()}
	if out.get("exit")=="hidden":
		if not state.hell.active.is_empty():return {"text":"先回村完成地獄之門的挑戰。"}
		var spec: Dictionary = hell.hidden(explore.level,explore.puzzles.revealed(explore.level))
		if spec.is_empty():return {"text":"這次探險已經找過牠了。"}
		if actors.has(spec.id):return {"text":"牠就在附近。"}
		var p: Vector2 = explore.sites[id].end
		var pos: Array = state.get("encounter",{}).get(spec.id,[])
		if pos.size()==3:
			p = Vector2(pos[0],pos[1])
			spec.health = pos[2]
		_spawn(g,spec,p,"hidden26")
		return {"encounter":spec.name}
	out = _apply(out,before)
	if out.get("fx")=="fire": g.fx.lick(explore.sites[id].at,1.6)
	return out

func attack(g, impact: Vector2) -> Dictionary:
	if explore.level not in [3,5] or g.mode!="room": return {}
	if explore.level==3 and impact.distance_to(explore.sites.wall.at)>2.4: return {}
	if explore.level==5 and not is_instance_valid(explore.guide_animal): return {}
	_serial += 1
	var before := _backup()
	var out: Dictionary = explore.strike(impact,"%d/%d"%[g.kills,_serial])
	if out.get("fx")=="stone": g.fx.burst(impact,Vector2.UP,"stone",5,.7)
	return _apply(out,before)

func skill(g, element: String, impact: Vector2) -> Dictionary:
	if g.mode!="room" or explore.level!=6 or element!="fire": return {}
	var before := _backup()
	var out: Dictionary = _apply(explore.spell(impact,element),before)
	if out.get("fx")=="fire": g.fx.lick(explore.sites.ember.at,1.6)
	return out

func ordinary_death(serial: int) -> Dictionary:
	if explore.level not in [1,3,4] or explore.puzzles.complete("pages"): return {}
	if state.puzzles.get("pages",{}).get("drops",{}).get(str(explore.level),[]).size()>=3:return {}
	var before := _backup()
	var item: Dictionary = explore.puzzles.drop(explore.level,"%s/%d"%[keys.gate.run,serial])
	return _apply(item,before)

func _spawn(g,spec: Dictionary,p: Vector2,tag: String) -> void:
	if actors.has(spec.id) and is_instance_valid(actors[spec.id]): return
	g._spawn([spec.kind,g.room.keep_inside(p,1.28),"field",g.clock,-1])
	var f = g.foes.back()
	f.set_meta(tag,spec.id)
	combat.attach(g,f,spec)
	if spec.has("health"): f.hp = clampf(float(spec.health),.01,f.hp_max)
	actors[spec.id] = f

func resume_hidden(g) -> void:
	if not actors.is_empty() or not state.has("encounter") or not state.encounter is Dictionary: return
	var uid: String = hell._hidden_id(keys.level)
	if not state.encounter.has(uid): return
	var row: Array = state.encounter[uid]
	if row.size()!=3 or float(row[2])<=0.: return
	var spec: Dictionary = hell.hidden(keys.level,explore.puzzles.revealed(keys.level))
	if spec.is_empty() or spec.id!=uid:return
	var pos:=Vector2(row[0],row[1])
	if not pos.is_finite() or pos.x>float(g.room.map.route.depth_x):return
	spec.health=row[2]
	_spawn(g,spec,pos,"hidden26")

func save_hidden() -> void:
	for uid in actors:
		var f = actors[uid]
		if is_instance_valid(f) and f.has_meta("hidden26") and f.alive:
			state.encounter = {uid:[f.spot.x,f.spot.y,maxf(.01,f.hp)]}

func enter_hell_room(g) -> void:
	var room: Dictionary = hell.view()
	if room.is_empty(): return
	g.hero.hp = minf(g.hero.hp_max,float(room.hp))
	for spec in room.enemies: _spawn(g,spec,Vector2(spec.at[0],spec.at[1]),"hell26")

func hell_frame(g,dt: float,checkpoint:=false) -> Dictionary:
	var health := {}
	for uid in actors:
		var f = actors[uid]
		if is_instance_valid(f) and f.alive and f.has_meta("hell26"): health[uid] = f.hp
	return hell.tick(dt,g.hero.hp,health,checkpoint)

static func special(f) -> bool:
	return f.has_meta("hidden26") or f.has_meta("street26") or f.has_meta("hell26")

func on_death(f) -> Dictionary:
	if f.alive: return {}
	if f.has_meta("street26"):
		if not street.on_death(f): return _failed()
		return street.view()
	var uid := str(f.get_meta("hidden26",f.get_meta("hell26","")))
	if actors.get(uid)!=f: return {}
	var out: Dictionary
	if f.has_meta("hidden26"):
		var old: Dictionary = state.get("encounter",{})
		state.erase("encounter")
		out = hell.defeat_hidden(uid)
		if not out.ok: state.encounter = old
	else:
		out = hell.defeat(uid)
	if out.get("ok",false):
		actors.erase(uid)
		explore.refresh_props()
	return out
