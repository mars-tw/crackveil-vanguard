extends RefCounted

# All rolled percentages are in display units. Only the final multiplier
# converts them to fractions. A source is always a worn item, never a skin.
const CAPS := {"damage":80.0,"attack_speed":35.0,"move_speed":30.0,"crit":25.0,"reduction":45.0,"cooldown":35.0,"seal_speed":25.0}
const RANK_SCALE := [1.0,1.25,1.5]

static func _bind(row: Dictionary, key: String, uid: String, value := 1.0) -> void:
	if not row.sources.has(key):
		row.sources[key] = []
	row.sources[key].append(uid)
	row.effects[key] = float(row.effects.get(key,0.0)) + value

static func _recipe(catalog: Script, ids: Array, slot: String, role: String) -> String:
	for length in [3,2]:
		if ids.size() < length:
			continue
		for word in catalog.recipes():
			if word.role in ["all",role] and slot in word.slots and word.seq == ids.slice(0,length):
				return str(word.id)
	return ""

static func aggregate(equipped: Dictionary, role: String, selection: Dictionary = {}) -> Dictionary:
	var catalog = load("res://scripts/services/armory_catalog.gd")
	var out := {"effects":{}, "sources":{}, "sets":{}, "words":[], "legendary":[]}
	var pieces := {}
	var used := {}
	var definitions := {}
	var rare := false
	for slot in equipped:
		var item: Variant = equipped[slot]
		if not item is Dictionary or item.get("prototype",false):
			continue
		var id := str(item.get("definition_id",""))
		var uid := str(item.get("uid",id))
		var def: Dictionary = catalog.item(id)
		if def.is_empty() or uid.is_empty() or used.has(uid) or definitions.has(id) or def.role not in [role,"all"]:
			continue
		if def.slot != slot and not (def.slot in ["ring1","ring2"] and slot in ["ring1","ring2"]):
			continue
		used[uid] = true
		definitions[id] = true
		# Fixed traits on the R108 IMG pieces use the same stat hooks and
		# caps as rolled affixes. Cosmetic appearances never enter this path.
		for key in def.get("innate",{}):
			_bind(out,key,uid,float(def.innate[key]))
		if def.get("line","")!="":
			_bind(out,"line_"+str(def.line),uid)
		match def.kind:
			"base":
				_bind(out,id,uid)
			"gold","red":
				_bind(out,id,uid)
			"legendary":
				if out.legendary.size()<3 and (not selection.has("legendary") or uid in selection.legendary):
					out.legendary.append(uid)
					_bind(out,id,uid)
			"unique":
				if rare:
					continue
				rare = true
				_bind(out,id,uid)
			"set":
				if not pieces.has(def.set_id):
					pieces[def.set_id] = []
				pieces[def.set_id].append(uid)
		var groups := {}
		for roll in item.get("affixes",[]):
			var aff: Dictionary = catalog.affix(str(roll.id))
			if aff.is_empty() or slot not in aff.slots or groups.has(aff.group):
				continue
			groups[aff.group] = true
			_bind(out,aff.id,uid,float(roll.value))
		var order := []
		var info: Dictionary = catalog.slot(slot)
		var hole := 0
		for rune in item.get("sockets",[]):
			if hole >= int(info.max):
				break
			hole += 1
			var code := str(rune.get("id","")) if rune is Dictionary else ""
			if code.is_empty() or catalog.rune(code).is_empty():
				order.append("")
				continue
			order.append(code)
			var key := str(info.type).left(1)+code.substr(1)
			_bind(out,key,uid,RANK_SCALE[clampi(int(rune.get("rank",1)),1,3)-1])
		if order.size() >= 2 and out.words.size()<2:
			var word := _recipe(catalog,order,slot,role)
			if word!="" and word not in out.words and (not selection.has("words") or word in selection.words):
				out.words.append(word)
				_bind(out,word,uid)
	for set_id in pieces:
		out.sets[set_id] = pieces[set_id].size()
		for count in [2,4]:
			if pieces[set_id].size()>=count:
				var key := str(set_id)+":"+str(count)
				out.sources[key] = pieces[set_id].duplicate()
				out.effects[key] = 1.0
	return out

static func _stats(e:Dictionary) -> Dictionary:
	# Unconditional values only. A normal attack, a spin and a mark never
	# share one damage budget: expose them separately in the comparison.
	return {
		"damage":e.get("base13",0.0)+e.get("aff01",0.0)+2.0*e.get("a01",0.0)-12.0*e.get("uniq_11",0.0),
		"spin_damage":e.get("base31",0.0)+e.get("aff02",0.0)+3.0*e.get("a02",0.0)-18.0*e.get("uniq_01",0.0),
		"draw_damage":5.0*e.get("a06",0.0),
		"mark_damage":3.0*e.get("base27",0.0)+4.0*e.get("a18",0.0),
		"member_attack_speed":2.0*e.get("a13",0.0),
		"attack_speed":-100.0/11.0*e.get("uniq_05",0.0),
		"move_speed":e.get("base19",0.0)+e.get("aff15",0.0)+2.0*e.get("u15",0.0)-8.0*e.get("uniq_02",0.0),
		"crit":e.get("aff04",0.0)+e.get("a19",0.0),
		"reduction":e.get("aff13",0.0),
		"projectile_reduction":e.get("aff14",0.0)+e.get("base34",0.0)+2.0*e.get("d13",0.0),
		"cooldown":e.get("aff16",0.0)+2.0*e.get("u20",0.0),
		"seal_speed":e.get("aff19",0.0)+2.0*e.get("base32",0.0)+3.0*e.get("u10",0.0),
		"hp":e.get("aff09",0.0)+5.0*e.get("base07",0.0)+8.0*e.get("base10",0.0)+8.0*e.get("d01",0.0),
		"hp_percent":-10.0*e.get("uniq_03",0.0),
		"energy":e.get("aff21",0.0)+3.0*e.get("base25",0.0)+4.0*e.get("u01",0.0),
		"pickup":e.get("aff17",0.0)+8.0*e.get("base16",0.0)+10.0*e.get("u07",0.0),
		"pickup_percent":-25.0*e.get("uniq_06",0.0),
	}

static func preview_stats(equipped: Dictionary, role: String, selection: Dictionary = {}) -> Dictionary:
	var out := aggregate(equipped,role,selection)
	out.raw = _stats(out.effects)
	out.actual = {}
	out.clipped = {}
	for stat in out.raw:
		var cap_key := str(stat)
		if stat in ["spin_damage","draw_damage","mark_damage"]:
			cap_key = "damage"
		if stat == "projectile_reduction":
			cap_key = "reduction"
		if stat == "member_attack_speed":
			cap_key = "attack_speed"
		var value: float = out.raw[stat]
		out.actual[stat] = minf(value,float(CAPS.get(cap_key,INF)))
		out.clipped[stat] = value - float(out.actual[stat])
	return out

static func preview_delta(before: Dictionary, after: Dictionary, role: String) -> Dictionary:
	var a: Dictionary = preview_stats(before,role).actual
	var b: Dictionary = preview_stats(after,role).actual
	var diff := {}
	for k in b:
		diff[k] = snappedf(float(b[k])-float(a[k]),0.01)
	return diff
