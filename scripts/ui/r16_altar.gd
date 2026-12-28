extends "res://r15/camp.gd"
## 裝備頁選目標。傳說能力欄可切換同部位的來源，不把另一把同名武器當成原件。
var sources: Array[String] = []
var source_index := 0

func icon(w: RefCounted, key: String) -> Texture2D:
	var base := key.get_slice("#", 0)
	var path: String = w.icon(base) if w.items.has(base) else ""
	if path == "":
		var slot: String = w.items.get(base, {}).get("slot", "")
		path = "res://art/ui/none_%s.png" % slot
		if not ResourceLoader.exists(path): path = "res://art/ui/slot_none.png"
	return load(path)

func mount(host: Node2D, target: String) -> bool:
	var w: RefCounted = host.wardrobe
	var gear: Dictionary = w.items[target]
	var library: Dictionary = host.keep.r15.forge.library
	var applied: String = w.inst.get(target, {}).get("r15_power", "")
	if library.has(applied): sources.append(library[applied].source)
	for id in library:
		var p: Dictionary = library[id]
		if id != applied and p.slot == gear.slot and p.assigned == "" and p.source != target:
			sources.append(p.source)
	for key: String in w.owned:
		var item: Dictionary = w.items[key]
		if item.slot != gear.slot or item.tier not in ["legendary", "gold"]: continue
		if library.has(item.id) or item.get("set", "") != "" or key in w.worn.values(): continue
		if w.locked.has(key) or w.is_unid(key) or w.reserved_hands.has(key): continue
		if not f._has_rule(host.effects.book.items.get(item.id, {})): continue
		if key == target: sources.push_front(key)
		else: sources.append(key)
	if not enter(host, target, icon(w, target)): return false

	body = body.duplicate()
	title_font = title_font.duplicate()
	var sans_set: Array[Font] = [host.ui.sans]
	var title_set: Array[Font] = [host.ui.serif, host.ui.sans]
	body.fallbacks = sans_set
	title_font.fallbacks = title_set
	if not s.forge.pending.is_empty(): page = 2
	elif not host.feature_open(2): page = 1
	refresh()
	return true

func _enchant() -> void:
	if not sources.is_empty():
		source_key = sources[source_index]
		var id := source_key.get_slice("#", 0)
		var texture := icon(game.wardrobe, source_key)
		if s.forge.library.has(id):
			var stored: Dictionary = s.forge.library[id]
			donor = {"key": source_key, "id": id, "name": stored.name, "desc": stored.desc, "icon": texture}
		else:
			donor = _descriptor(source_key, texture)
		_snapshots()
	super._enchant()
	if sources.size() > 1:
		button("prev_source", "上一件", 789, 250, 128, 58)
		button("next_source", "下一件", 1097, 250, 128, 58)

func dispatch(key: String) -> void:
	if key in ["prev_source", "next_source"] and not sources.is_empty():
		source_index = posmod(source_index + (1 if key == "next_source" else -1), sources.size())
		status = ""
		refresh()
		return
	super.dispatch(key)
