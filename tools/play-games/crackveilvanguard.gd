const PATH := "user://v2_first.json"

func snapshot(g) -> String:
	if g.iron.active or g.save_locked or g.cloud.busy or g.mode != "village": return ""
	var raw := read_file(PATH)
	return raw if valid(parse(raw)) else ""

func local_stamp(g) -> String:
	return read_file(PATH).sha256_text() + str(g.ui.page)

func valid(data: Dictionary) -> bool:
	for k in ["worn","keep","points","purse","inst","told","set_collected","pity_miss","hidden_prog","transmog"]:
		if not data.get(k) is Dictionary: return false
	for k in ["owned","locked","unid","hidden_done","unlocked_looks","tier_seen"]:
		if not data.get(k) is Array: return false
	if not numeric(data.points.get("level")) or data.points.level < 1 or data.points.level > 150: return false
	if not numeric(data.get("lamps")) or not data.points.get("spent",{}) is Dictionary: return false
	for v in data.purse.values():
		if not numeric(v): return false
	for v in data.inst.values():
		if not v is Dictionary: return false
	return true

func restore(g, text: String) -> bool:
	if g.iron.active or g.save_locked or g.cloud.busy or g.mode != "village" or g.ui.page != "set": return false
	if not valid(parse(text)): return false
	var old := read_file(PATH)
	if FileAccess.file_exists(PATH) and not replace_file(PATH + ".pgs-before", old): return false
	if not replace_file(PATH, text): return false
	g.save_locked = true
	success()
	g.cloud.replaced.emit()
	return true
