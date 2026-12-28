extends RefCounted
## 純資料工坊。正式版使用下方的 transact 與 refresh_worn。
const FILE := "res://r15/forge.json"
var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var gems: Array = book.gems
var cost: Dictionary = book.cost

func init(s: Dictionary) -> void:
	if not s.has("gold"):
		s.gold = 0
	if not s.has("forge"):
		s.forge = {}
	for name_ in ["stock", "items", "library", "pending"]:
		if not s.forge.has(name_):
			s.forge[name_] = {}

func _result(ok: bool, msg: String) -> Dictionary:
	return {"ok":ok, "msg":msg}

func _valid(kind: int, rank: int) -> bool:
	return kind >= 0 and kind < gems.size() and rank >= 1 and rank <= 6

func gem(kind: int, rank: int) -> Dictionary:
	if not _valid(kind, rank):
		return {}
	var row: Dictionary = gems[kind]
	var result: Dictionary = row.levels[rank - 1].duplicate(true)
	result.merge({"kind":kind, "id":row.id, "name":row.name, "stat":row.stat})
	result.rank = rank
	return result

func _sku(kind: int, rank: int) -> String:
	return "%s:%d" % [gems[kind].id, rank]

func count(s: Dictionary, kind: int, rank: int) -> int:
	if not _valid(kind, rank):
		return 0
	return int(s.get("forge", {}).get("stock", {}).get(_sku(kind, rank), 0))

func _change(s: Dictionary, kind: int, rank: int, amount: int) -> void:
	var sku := _sku(kind, rank)
	var balance := count(s, kind, rank) + amount
	if balance == 0:
		s.forge.stock.erase(sku)
	else:
		s.forge.stock[sku] = balance

func grant(s: Dictionary, kind: int, rank: int = 1, amount: int = 1) -> Dictionary:
	if not _valid(kind, rank) or amount <= 0 or amount > 1000000:
		return _result(false, "請確認寶石種類、等級和數量。")
	init(s)
	_change(s, kind, rank, amount)
	return _result(true, "取得 %d 級%s × %d" % [rank, gems[kind].name, amount])

func fuse(s: Dictionary, kind: int, rank: int) -> Dictionary:
	if not _valid(kind, rank) or rank == 6:
		return _result(false, "寶石最高升到 6 級。")
	if count(s, kind, rank) < int(cost.fuse):
		return _result(false, "需要兩顆同色、同級的寶石。")
	_change(s, kind, rank, -int(cost.fuse))
	_change(s, kind, rank + 1, 1)
	return _result(true, "合成 %d 級%s" % [rank + 1, gems[kind].name])

func _item(s: Dictionary, key: String) -> Dictionary:
	return s.get("forge", {}).get("items", {}).get(key, {})

func _guard(s: Dictionary, key: String) -> String:
	var d := _item(s, key)
	if d.is_empty() or key == "":
		return "這件裝備不在背包裡。"
	if d.get("unid", false):
		return "先回村鑑定這件裝備。"
	if d.get("locked", false):
		return "這件裝備已鎖定。"
	if d.get("busy", false) or d.has("look_only"):
		return "這件裝備目前無法加工。"
	return ""


func _hole(d: Dictionary) -> int:
	var holes: Array = d.get("holes", [])
	for i in holes.size():
		var h: Variant = holes[i]
		if h is Array and h.size() >= 1 and str(h[0]).begins_with("r15_"):
			return i
	return -1

func _stone(d: Dictionary) -> Dictionary:
	var idx := _hole(d)
	if idx < 0:
		return {}
	var h: Array = d.holes[idx]
	if h.size() != 2 or not (h[1] is int or h[1] is float):
		return {}
	for kind in gems.size():
		if h[0] == gems[kind].id:
			return gem(kind, int(h[1]))
	return {}

func glow(s: Dictionary, key: String) -> Dictionary:
	return _stone(_item(s, key))

func socket(s: Dictionary, key: String, kind: int, rank: int) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	var d := _item(s, key)
	var idx := _hole(d)
	var old := _stone(d)
	if idx >= 0 and old.is_empty():
		return _result(false, "無法辨識原本的寶石，已保留鑲嵌。")
	if not old.is_empty() and old.kind == kind and old.rank == rank:
		return _result(false, "已鑲嵌同一種寶石。")
	if count(s, kind, rank) < 1:
		return _result(false, "背包裡沒有這顆寶石。")
	var holes: Array = d.get("holes", []).duplicate(true)
	var stone := [gems[kind].id, rank]
	if idx >= 0:
		holes[idx] = stone
		_change(s, int(old.kind), int(old.rank), 1)
	else:
		holes.append(stone)
	_change(s, kind, rank, -1)
	d.holes = holes
	return _result(true, "已鑲嵌 %d 級%s%s" % [rank, gems[kind].name, "，原石已放回背包。" if idx >= 0 else "。"])

func remove(s: Dictionary, key: String) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	var d := _item(s, key)
	var old := _stone(d)
	if old.is_empty():
		return _result(false, "沒有可拆下的寶石。")
	d.holes.remove_at(_hole(d))
	_change(s, int(old.kind), int(old.rank), 1)
	return _result(true, "%d 級%s已放回背包。" % [old.rank, old.name])


## 相同等級以主手優先。每顆仍在各自的裝備發光，最亮的一顆決定全身光色。
func refresh_worn(w: Variant) -> Dictionary:
	w.growth.drop("r15:gem:")
	var best := {}
	var brightest := {}
	for slot in w.worn:
		var key: String = w.worn[slot]
		var stone := _stone(w.items.get(key, {}))
		if stone.is_empty():
			continue
		if not best.has(stone.id) or stone.rank > best[stone.id].rank:
			best[stone.id] = stone
		if brightest.is_empty() or stone.rank > brightest.rank or (stone.rank == brightest.rank and slot == "mainhand"):
			brightest = stone
	for id in best:
		w.growth.put("r15:gem:" + str(id), best[id].mods)
	return brightest

func tint(base: Dictionary, stone: Dictionary) -> Dictionary:
	if stone.is_empty():
		return base
	var c := Color.from_string(stone.color, Color.WHITE)
	return base.merged({"primary":c, "accent":c.lightened(0.21), "power":float(stone.power)}, true)


## 保留命中、揮刀和地面用的 ability 名稱，避免把顏色字串當成招式。
func light_slots(w: Variant, avatar: Variant, parts: Dictionary) -> void:
	for slot in w.worn:
		var part: String = parts.get(slot, "")
		if not avatar.worn.has(part):
			continue
		var stone := _stone(w.items.get(w.worn[slot], {}))
		if stone.is_empty():
			continue
		var colors := tint({}, stone)
		var pc: Color = colors.primary
		var ac: Color = colors.accent
		for mat in avatar.worn[part].mats:
			mat.set_shader_parameter("ab_primary", Vector3(pc.r, pc.g, pc.b))
			mat.set_shader_parameter("ab_accent", Vector3(ac.r, ac.g, ac.b))
			mat.set_shader_parameter("ab_power", colors.power)
			mat.set_shader_parameter("ab_pattern", float([2, 3, 0, 5, 1, 6, 4][stone.kind]))

func _line(pair: Array) -> String:
	var v := ("%.2f" % float(pair[1])).trim_suffix("0").trim_suffix(".0")
	if book.enchant.has(pair[0]):
		return book.enchant[pair[0]] % v
	return "%s · %s" % [pair[0], v]

func affix(s: Dictionary, key: String, index: int = 0) -> String:
	var lines: Array = _item(s, key).get("aff", [])
	if index < 0 or index >= lines.size():
		return ""
	return _line(lines[index])

func _pay(s: Dictionary, fee: int) -> bool:
	if int(s.gold) < fee:
		return false
	s.gold = int(s.gold) - fee
	return true

# 先過所有驗證，付一次費才產生候選。候選和原值一起存檔，重開不會再抽。
func reroll(s: Dictionary, key: String, index: int = 0) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	if not s.forge.pending.is_empty():
		return _result(false, "請先決定要保留哪一條詞綴。")
	var d := _item(s, key)
	var lines: Array = d.get("aff", [])
	if index < 0 or index >= lines.size():
		return _result(false, "請選一條現有詞綴。")
	if d.has("r15_line") and int(d.r15_line) != index:
		return _result(false, "這件裝備只能重洗第 %d 條。" % (int(d.r15_line) + 1))
	var pool: Array = book.enchant.keys()
	for pair in lines:
		if not pair is Array or pair.size() != 2:
			return _result(false, "無法辨識原本的詞綴，已保留裝備。")
		pool.erase(pair[0])
		if pair[0] == "aff08":
			pool.erase("aff07")
	if pool.is_empty():
		return _result(false, "沒有其他可用的詞綴。")
	if not _pay(s, int(cost.reroll)):
		return _result(false, "重洗需要 %d 金幣。" % int(cost.reroll))
	var tier := clampi(int(d.get("tier_num", 1)), 1, 7)
	var level := clampi(int(d.get("level", 1)), 1, 100)
	var strength := 2 + 2 * tier + int(level / 4.0)
	var candidate := [pool.pick_random(), maxi(1, roundi(strength * randf_range(0.75, 1.25)))]
	s.forge.pending = {"key":key, "index":index, "old":lines.duplicate(true), "new":candidate,
		"before":_line(lines[index]), "after":_line(candidate)}
	return _result(true, "已花 %d 金幣。保留原詞綴或換成新詞綴？" % int(cost.reroll))

func choose(s: Dictionary, accept: bool) -> Dictionary:
	var p: Dictionary = s.get("forge", {}).get("pending", {})
	if p.is_empty():
		return _result(false, "沒有待選的詞綴。")
	if accept:
		var why := _guard(s, p.key)
		if why != "":
			return _result(false, why)
		var d := _item(s, p.key)
		if d.get("aff", []) != p.old:
			return _result(false, "詞綴已改變，請保留原裝備。")
		d.aff[int(p.index)] = p.new
		d.r15_line = int(p.index)
	s.forge.pending = {}
	return _result(true, "已換上新詞綴。" if accept else "已保留原詞綴。")

# 能力只搬動 gear_rules 中的規則與固定加成，裝備本體、星數、洞、外觀和隱藏進度原地保留。
func _has_rule(native: Dictionary) -> bool:
	return not native.get("rules", []).is_empty() or not native.get("mods", {}).is_empty()

func _native(d: Dictionary, key: String) -> Dictionary:
	var native: Dictionary = d.get("native", {})
	if not _has_rule(native):
		return {}
	return {"id":str(d.id), "name":str(d.name), "desc":str(d.get("text", "")),
		"slot":str(d.slot), "job":str(d.get("job", "通用")), "source":key,
		"rules":native.get("rules", []), "mods":native.get("mods", {}), "assigned":""}

func power(s: Dictionary, key: String) -> Dictionary:
	var d := _item(s, key)
	var id: String = d.get("r15_power", "")
	if id != "":
		var stored: Dictionary = s.forge.library.get(id, {})
		return stored.duplicate(true) if stored.get("assigned", "") == key else {}
	if d.get("r15_taken", false):
		return {}
	return _native(d, key).duplicate(true)

func extract(s: Dictionary, key: String) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	var d := _item(s, key)
	if d.get("equipped", false):
		return _result(false, "請先卸下這件裝備。")
	if d.get("tier", d.get("tier_key", "")) not in ["legendary", "gold"] or d.get("set", "") != "":
		return _result(false, "只能萃取傳說單件，套裝與暗金會保留。")
	if d.get("r15_taken", false) or d.get("r15_power", "") != "" or s.forge.library.has(d.id):
		return _result(false, "已收藏這項能力，無須再次萃取。")
	var p := _native(d, key)
	if p.is_empty():
		return _result(false, "這件裝備沒有可萃取的能力。")
	if not _pay(s, int(cost.extract)):
		return _result(false, "萃取需要 %d 金幣。" % int(cost.extract))
	s.forge.library[p.id] = p.duplicate(true)
	d.r15_taken = true
	return _result(true, "已取出%s的能力，原裝備和寶石仍在。" % p.name)

func imprint(s: Dictionary, key: String, id: String) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	var p: Dictionary = s.forge.library.get(id, {})
	if p.is_empty():
		return _result(false, "請先萃取這項能力。")
	if p.assigned != "":
		return _result(false, "能力已裝在別件裝備上，請先收回。")
	var d := _item(s, key)
	if key == p.source or d.slot != p.slot or (p.job != "通用" and d.get("job", "通用") != p.job):
		return _result(false, "請選同職業、同部位的另一件裝備。")
	if int(d.get("tier_num", 1)) >= 6 or d.get("set", "") != "" or d.get("r15_power", "") != "" or _has_rule(d.get("native", {})):
		return _result(false, "請改選沒有特殊能力的普通至史詩裝備。")
	if not _pay(s, int(cost.imprint)):
		return _result(false, "刻印需要 %d 金幣。" % int(cost.imprint))
	d.r15_power = id
	p.assigned = key
	return _result(true, "%s已刻上%s的能力。" % [d.name, p.name])

func release(s: Dictionary, key: String) -> Dictionary:
	var why := _guard(s, key)
	if why != "":
		return _result(false, why)
	var d := _item(s, key)
	var p: Dictionary = s.forge.library.get(d.get("r15_power", ""), {})
	if p.get("assigned", "") != key:
		return _result(false, "這件裝備沒有刻印。")
	p.assigned = ""
	d.erase("r15_power")
	return _result(true, "已收回%s的能力。" % p.name)


## 這一層只拷貝目前選取的一件，不把完整裝備表複製進玩家存檔。
const FIELDS := ["aff", "holes", "r15_line", "r15_taken", "r15_power"]

func snapshot(w: Variant, gear_rules: Dictionary, key: String) -> Dictionary:
	if key not in w.owned or not w.items.has(key):
		return {}
	var d: Dictionary = w.items[key].duplicate(true)
	var q: Dictionary = w.inst.get(key, {})
	for field in FIELDS:
		if q.has(field):
			d[field] = q[field]
	d.native = gear_rules.get(d.id, {})
	d.locked = w.locked.has(key)
	d.unid = w.unid.has(key)
	d.equipped = w.worn.values().has(key)
	d.busy = w.reserved_hands.has(key) or key == w.reid_pending.get("key", "")
	return d.duplicate(true)

func transact(s: Dictionary, w: Variant, gear_rules: Dictionary, key: String, action: String, args: Array = []) -> Dictionary:
	var live := snapshot(w, gear_rules, key)
	if live.is_empty():
		return _result(false, "這件裝備不在背包裡。")
	var work := {"gold":int(w.purse.gold), "forge":s.get("forge", {}).duplicate(true)}
	init(work)
	work.forge.items = {key:live}
	var result := _result(false, "請確認要加工的裝備。")
	match action:
		"socket":
			if args.size() == 2:
				result = socket(work, key, int(args[0]), int(args[1]))
		"remove":
			result = remove(work, key)
		"reroll":
			if args.size() == 1:
				result = reroll(work, key, int(args[0]))
		"choose":
			if args.size() == 1 and args[0] is bool and work.forge.pending.get("key", "") == key:
				result = choose(work, args[0])
		"extract":
			result = extract(work, key)
		"imprint":
			if args.size() == 1:
				result = imprint(work, key, str(args[0]))
		"release":
			result = release(work, key)
	if not result.ok:
		return result
	var q: Dictionary = w.inst.get(key, {}).duplicate(true)
	for field in FIELDS:
		if live.has(field):
			q[field] = live[field]
		else:
			q.erase(field)
	work.forge.items.clear()
	s.forge = work.forge
	s.gold = work.gold
	w.purse.gold = work.gold
	w.inst[key] = q
	w._merge(key)
	w.refresh()
	return result

## 清裝、拆解前加入這道條件，避免遺失寶石／刻印或領走待選詞綴的裝備。
func protected(s: Dictionary, w: Variant, key: String) -> bool:
	var q: Dictionary = w.inst.get(key, {})
	return _hole(q) >= 0 or q.get("r15_power", "") != "" or s.get("forge", {}).get("pending", {}).get("key", "") == key

## 給 effects.load_worn 的 list。原規則的裝備 id 也是冷卻鍵，搬家不會洗掉冷卻。
func effect_row(s: Dictionary, w: Variant, key: String, gear_rules: Dictionary) -> Array:
	var q: Dictionary = w.inst.get(key, {})
	var id: String = w.items[key].id
	var source: String = q.get("r15_power", "")
	if source != "":
		var p: Dictionary = s.get("forge", {}).get("library", {}).get(source, {})
		if p.get("assigned", "") == key and gear_rules.has(source):
			return [source, gear_rules[source]]
	return [id, {} if q.get("r15_taken", false) else gear_rules.get(id, {})]
